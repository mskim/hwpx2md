# frozen_string_literal: true

require 'sqlite3'
require 'json'
require 'fileutils'
require_relative 'schema'
require_relative 'exporter'

module Hwpx2md
  module DbExport
    # Query API for HWPX document database
    class Database
      attr_reader :db_path

      # Open an existing database
      # @param db_path [String] path to SQLite database file
      def initialize(db_path)
        raise ArgumentError, "Database not found: #{db_path}" unless File.exist?(db_path)

        @db_path = db_path
        @db = SQLite3::Database.new(db_path)
        @db.results_as_hash = true
      end

      # Create a new database from HWPX file
      # @param hwpx_path [String] path to HWPX file
      # @param db_path [String] path to output database (optional)
      # @param image_mode [Symbol] :path, :blob, or :both
      # @return [Database] new database instance
      def self.create(hwpx_path, db_path = nil, image_mode: :both)
        db_path ||= hwpx_path.sub(/\.hwpx$/i, '.db')

        doc = Hwpx2md::Document.new(hwpx_path)
        exporter = Exporter.new(db_path, image_mode: image_mode)
        exporter.export(doc)

        new(db_path)
      end

      # Close database connection
      def close
        @db&.close
      end

      # ============================================
      # Document Info
      # ============================================

      # Get document metadata
      # @return [Hash] document information
      def document_info
        row = @db.get_first_row('SELECT * FROM document_info WHERE id = 1')
        return nil unless row

        symbolize_keys(row)
      end

      # Get filename
      # @return [String]
      def filename
        document_info&.dig(:filename)
      end

      # ============================================
      # Content Queries
      # ============================================

      # Get all content elements in order
      # @return [Array<Hash>] ordered content elements
      def content_elements
        @db.execute('SELECT * FROM content_elements ORDER BY sequence').map { |r| symbolize_keys(r) }
      end

      # Get all paragraphs
      # @return [Array<Hash>]
      def paragraphs
        @db.execute('SELECT * FROM paragraphs ORDER BY id').map { |r| symbolize_keys(r) }
      end

      # Get paragraph by ID
      # @param id [Integer]
      # @return [Hash, nil]
      def paragraph(id)
        row = @db.get_first_row('SELECT * FROM paragraphs WHERE id = ?', [id])
        row ? symbolize_keys(row) : nil
      end

      # Find paragraphs matching criteria
      # @param text [String] text to search for (LIKE match)
      # @param alignment [String, nil] filter by alignment
      # @return [Array<Hash>]
      def find_paragraphs(text: nil, alignment: nil)
        conditions = []
        params = []

        if text
          conditions << 'plain_text LIKE ?'
          params << "%#{text}%"
        end

        if alignment
          conditions << 'alignment = ?'
          params << alignment
        end

        sql = 'SELECT * FROM paragraphs'
        sql += " WHERE #{conditions.join(' AND ')}" if conditions.any?
        sql += ' ORDER BY id'

        @db.execute(sql, params).map { |r| symbolize_keys(r) }
      end

      # Get text runs for a paragraph
      # @param paragraph_id [Integer]
      # @return [Array<Hash>]
      def text_runs(paragraph_id)
        @db.execute(
          'SELECT * FROM text_runs WHERE paragraph_id = ? ORDER BY sequence',
          [paragraph_id]
        ).map { |r| symbolize_keys(r) }
      end

      # ============================================
      # Table Queries
      # ============================================

      # Get all tables
      # @return [Array<Hash>]
      def tables
        @db.execute('SELECT * FROM tables ORDER BY id').map { |r| symbolize_keys(r) }
      end

      # Get table by ID
      # @param id [Integer]
      # @return [Hash, nil]
      def table(id)
        row = @db.get_first_row('SELECT * FROM tables WHERE id = ?', [id])
        return nil unless row

        result = symbolize_keys(row)
        result[:column_alignments] = JSON.parse(result[:column_alignments]) if result[:column_alignments]
        result[:column_widths] = JSON.parse(result[:column_widths]) if result[:column_widths]
        result
      end

      # Get table as 2D array
      # @param id [Integer]
      # @return [Array<Array<String>>]
      def table_as_array(id)
        rows = @db.execute(<<~SQL, [id])
          SELECT tr.row_index, tc.column_index, tc.plain_text
          FROM table_rows tr
          JOIN table_cells tc ON tc.row_id = tr.id
          WHERE tr.table_id = ?
          ORDER BY tr.row_index, tc.column_index
        SQL

        return [] if rows.empty?

        # Find dimensions
        max_row = rows.map { |r| r['row_index'] }.max
        max_col = rows.map { |r| r['column_index'] }.max

        # Build 2D array
        result = Array.new(max_row + 1) { Array.new(max_col + 1, '') }
        rows.each do |row|
          result[row['row_index']][row['column_index']] = row['plain_text'] || ''
        end

        result
      end

      # Get rows for a table
      # @param table_id [Integer]
      # @return [Array<Hash>]
      def table_rows(table_id)
        @db.execute(
          'SELECT * FROM table_rows WHERE table_id = ? ORDER BY row_index',
          [table_id]
        ).map { |r| symbolize_keys(r) }
      end

      # Get cells for a row
      # @param row_id [Integer]
      # @return [Array<Hash>]
      def table_cells(row_id)
        @db.execute(
          'SELECT * FROM table_cells WHERE row_id = ? ORDER BY column_index',
          [row_id]
        ).map { |r| symbolize_keys(r) }
      end

      # ============================================
      # Image Queries
      # ============================================

      # Get all images
      # @return [Array<Hash>]
      def images
        @db.execute(<<~SQL).map { |r| symbolize_keys(r) }
          SELECT id, bin_item_id, source_path, original_filename, file_extension,
                 mime_type, original_width, original_height, width, height,
                 page_number, vert_offset, horz_offset, vert_rel_to, horz_rel_to,
                 vert_align, horz_align, text_wrap, text_flow, z_order,
                 extracted_path, caption, alt_text, paragraph_id
          FROM images ORDER BY id
        SQL
      end

      # Get image by ID
      # @param id [Integer]
      # @return [Hash, nil]
      def image(id)
        row = @db.get_first_row(<<~SQL, [id])
          SELECT id, bin_item_id, source_path, original_filename, file_extension,
                 mime_type, original_width, original_height, width, height,
                 page_number, vert_offset, horz_offset, vert_rel_to, horz_rel_to,
                 vert_align, horz_align, text_wrap, text_flow, z_order,
                 extracted_path, caption, alt_text, paragraph_id
          FROM images WHERE id = ?
        SQL
        row ? symbolize_keys(row) : nil
      end

      # Get images on a specific page
      # @param page_number [Integer]
      # @return [Array<Hash>]
      def images_on_page(page_number)
        @db.execute(
          'SELECT * FROM images WHERE page_number = ? ORDER BY vert_offset, horz_offset',
          [page_number]
        ).map { |r| symbolize_keys(r) }
      end

      # Get image position information
      # @param id [Integer]
      # @return [Hash, nil] with position and size data
      def image_position(id)
        row = @db.get_first_row(<<~SQL, [id])
          SELECT page_number, vert_offset, horz_offset, width, height,
                 vert_rel_to, horz_rel_to, vert_align, horz_align
          FROM images WHERE id = ?
        SQL
        row ? symbolize_keys(row) : nil
      end

      # Get image bounding rectangle
      # @param id [Integer]
      # @return [Hash, nil] { page:, x:, y:, width:, height: } in HWP units
      def image_rect(id)
        pos = image_position(id)
        return nil unless pos

        {
          page: pos[:page_number],
          x: pos[:horz_offset] || 0,
          y: pos[:vert_offset] || 0,
          width: pos[:width] || 0,
          height: pos[:height] || 0
        }
      end

      # Get image binary data
      # @param id [Integer]
      # @return [String, nil] binary image data
      def image_data(id)
        @db.get_first_value('SELECT image_data FROM images WHERE id = ?', [id])
      end

      # Extract all images to directory
      # @param output_dir [String] directory to save images
      # @return [Hash<Integer, String>] map of image id to extracted path
      def extract_images(output_dir)
        FileUtils.mkdir_p(output_dir)
        result = {}

        @db.execute('SELECT id, original_filename, file_extension, image_data FROM images WHERE image_data IS NOT NULL').each do |row|
          filename = row['original_filename'] || "image_#{row['id']}#{row['file_extension']}"
          path = File.join(output_dir, filename)

          File.binwrite(path, row['image_data'])
          result[row['id']] = path

          # Update extracted_path in database
          @db.execute('UPDATE images SET extracted_path = ? WHERE id = ?', [path, row['id']])
        end

        result
      end

      # ============================================
      # Footnote Queries
      # ============================================

      # Get all footnotes
      # @return [Array<Hash>]
      def footnotes
        @db.execute('SELECT * FROM footnotes ORDER BY footnote_number').map { |r| symbolize_keys(r) }
      end

      # Get footnote by number
      # @param number [Integer]
      # @return [Hash, nil]
      def footnote(number)
        row = @db.get_first_row('SELECT * FROM footnotes WHERE footnote_number = ?', [number])
        row ? symbolize_keys(row) : nil
      end

      # ============================================
      # Math Queries
      # ============================================

      # Get all math nodes
      # @return [Array<Hash>]
      def math_nodes
        @db.execute('SELECT * FROM math_nodes ORDER BY id').map { |r| symbolize_keys(r) }
      end

      # Get math node by ID
      # @param id [Integer]
      # @return [Hash, nil]
      def math_node(id)
        row = @db.get_first_row('SELECT * FROM math_nodes WHERE id = ?', [id])
        row ? symbolize_keys(row) : nil
      end

      # Get all paragraphs that contain math equations
      # @return [Array<Hash>]
      def paragraphs_with_math
        @db.execute(<<~SQL).map { |r| symbolize_keys(r) }
          SELECT * FROM paragraphs WHERE has_math = 1 ORDER BY id
        SQL
      end

      # Get all math nodes in a specific paragraph
      # @param paragraph_id [Integer]
      # @return [Array<Hash>]
      def math_in_paragraph(paragraph_id)
        @db.execute(<<~SQL, [paragraph_id]).map { |r| symbolize_keys(r) }
          SELECT m.*, tr.sequence, tr.paragraph_id
          FROM math_nodes m
          JOIN text_runs tr ON tr.math_node_id = m.id
          WHERE tr.paragraph_id = ?
          ORDER BY tr.sequence
        SQL
      end

      # Search equations by text (searches both original and LaTeX)
      # @param query [String] search query
      # @return [Array<Hash>]
      def search_equations(query)
        pattern = "%#{query}%"
        @db.execute(<<~SQL, [pattern, pattern]).map { |r| symbolize_keys(r) }
          SELECT m.*, tr.paragraph_id, tr.sequence
          FROM math_nodes m
          LEFT JOIN text_runs tr ON tr.math_node_id = m.id
          WHERE m.equation_text LIKE ? OR m.latex_formula LIKE ?
          ORDER BY m.id
        SQL
      end

      # Get math summary statistics
      # @return [Hash]
      def math_summary
        total = @db.get_first_value('SELECT COUNT(*) FROM math_nodes')
        paragraphs_with = @db.get_first_value('SELECT COUNT(*) FROM paragraphs WHERE has_math = 1')
        {
          total_equations: total,
          paragraphs_with_math: paragraphs_with
        }
      end

      # ============================================
      # Search
      # ============================================

      # Full-text search across all content
      # @param text [String] search query
      # @return [Array<Hash>] search results with type and location
      def search(text)
        results = []
        pattern = "%#{text}%"

        # Search paragraphs
        @db.execute(
          'SELECT id, plain_text FROM paragraphs WHERE plain_text LIKE ?',
          [pattern]
        ).each do |row|
          results << {
            type: :paragraph,
            id: row['id'],
            text: row['plain_text'],
            match: extract_match(row['plain_text'], text)
          }
        end

        # Search table cells
        @db.execute(<<~SQL, [pattern]).each do |row|
          SELECT tc.id, tc.plain_text, tr.table_id, tr.row_index, tc.column_index
          FROM table_cells tc
          JOIN table_rows tr ON tc.row_id = tr.id
          WHERE tc.plain_text LIKE ?
        SQL
          results << {
            type: :table_cell,
            id: row['id'],
            table_id: row['table_id'],
            row: row['row_index'],
            column: row['column_index'],
            text: row['plain_text'],
            match: extract_match(row['plain_text'], text)
          }
        end

        # Search footnotes
        @db.execute(
          'SELECT id, footnote_number, footnote_text FROM footnotes WHERE footnote_text LIKE ?',
          [pattern]
        ).each do |row|
          results << {
            type: :footnote,
            id: row['id'],
            number: row['footnote_number'],
            text: row['footnote_text'],
            match: extract_match(row['footnote_text'], text)
          }
        end

        results
      end

      # ============================================
      # Style Queries
      # ============================================

      # Get all paragraph styles
      # @return [Array<Hash>]
      def paragraph_styles
        @db.execute('SELECT * FROM paragraph_styles ORDER BY id').map { |r| symbolize_keys(r) }
      end

      # Get paragraph style by ID
      # @param style_id [String, Integer]
      # @return [Hash, nil]
      def paragraph_style(style_id)
        row = @db.get_first_row('SELECT * FROM paragraph_styles WHERE style_id = ?', [style_id.to_s])
        row ? symbolize_keys(row) : nil
      end

      # Get paragraph style by name
      # @param name [String]
      # @return [Hash, nil]
      def paragraph_style_by_name(name)
        row = @db.get_first_row('SELECT * FROM paragraph_styles WHERE style_name = ? OR english_name = ?', [name, name])
        row ? symbolize_keys(row) : nil
      end

      # Get all character styles
      # @return [Array<Hash>]
      def character_styles
        @db.execute('SELECT * FROM character_styles ORDER BY id').map { |r| symbolize_keys(r) }
      end

      # Get character style by ID
      # @param style_id [String, Integer]
      # @return [Hash, nil]
      def character_style(style_id)
        row = @db.get_first_row('SELECT * FROM character_styles WHERE style_id = ?', [style_id.to_s])
        row ? symbolize_keys(row) : nil
      end

      # Get character style by name
      # @param name [String]
      # @return [Hash, nil]
      def character_style_by_name(name)
        row = @db.get_first_row('SELECT * FROM character_styles WHERE style_name = ? OR english_name = ?', [name, name])
        row ? symbolize_keys(row) : nil
      end

      # Get raw character properties (charPr entries)
      # @return [Array<Hash>]
      def character_properties
        @db.execute("SELECT * FROM character_styles WHERE style_id LIKE 'charPr_%' ORDER BY id").map { |r| symbolize_keys(r) }
      end

      # Get character property by ID
      # @param char_pr_id [Integer]
      # @return [Hash, nil]
      def character_property(char_pr_id)
        row = @db.get_first_row("SELECT * FROM character_styles WHERE style_id = ?", ["charPr_#{char_pr_id}"])
        row ? symbolize_keys(row) : nil
      end

      # Get font definitions
      # @return [Array<Hash>]
      def font_definitions
        @db.execute('SELECT * FROM font_definitions ORDER BY id').map { |r| symbolize_keys(r) }
      end

      # Get fonts by language
      # @param language [String] 'hangul', 'latin', 'hanja', 'symbol', etc.
      # @return [Array<Hash>]
      def fonts_by_language(language)
        @db.execute('SELECT * FROM font_definitions WHERE language = ? ORDER BY id', [language.to_s]).map { |r| symbolize_keys(r) }
      end

      # Get font by name
      # @param font_name [String]
      # @return [Hash, nil]
      def font_by_name(font_name)
        row = @db.get_first_row('SELECT * FROM font_definitions WHERE font_name = ?', [font_name])
        row ? symbolize_keys(row) : nil
      end

      # Get all styles summary
      # @return [Hash] with counts and lists
      def styles_summary
        {
          paragraph_style_count: @db.get_first_value('SELECT COUNT(*) FROM paragraph_styles'),
          character_style_count: @db.get_first_value("SELECT COUNT(*) FROM character_styles WHERE style_id NOT LIKE 'charPr_%'"),
          character_property_count: @db.get_first_value("SELECT COUNT(*) FROM character_styles WHERE style_id LIKE 'charPr_%'"),
          font_count: @db.get_first_value('SELECT COUNT(*) FROM font_definitions'),
          languages: @db.execute('SELECT DISTINCT language FROM font_definitions').map { |r| r['language'] }
        }
      end

      # ============================================
      # Export
      # ============================================

      # Export content as markdown
      # @return [String]
      def to_markdown
        result = []

        content_elements.each do |element|
          case element[:element_type]
          when 'paragraph'
            para = paragraph(element[:element_id])
            result << (para[:markdown_text] || para[:plain_text]) if para
          when 'table'
            tbl = table(element[:element_id])
            result << tbl[:markdown_text] if tbl
          end
        end

        result.join("\n")
      end

      # Export content as HTML
      # @return [String]
      def to_html
        content = to_markdown
        require 'kramdown'

        html_content = Kramdown::Document.new(content).to_html

        <<~HTML
          <!DOCTYPE html>
          <html>
          <head>
            <meta charset="UTF-8">
            <title>#{filename}</title>
            <style>
              body { font-family: Arial, sans-serif; line-height: 1.6; max-width: 800px; margin: 40px auto; padding: 0 20px; }
              table { border-collapse: collapse; width: 100%; margin: 20px 0; }
              th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
              th { background-color: #f5f5f5; }
              tr:nth-child(even) { background-color: #f9f9f9; }
            </style>
          </head>
          <body>
            #{html_content}
          </body>
          </html>
        HTML
      end

      # ============================================
      # Bookmarks
      # ============================================

      # Get all bookmarks
      # @return [Array<Hash>]
      def bookmarks
        @db.execute('SELECT * FROM bookmarks ORDER BY id').map { |r| symbolize_keys(r) }
      end

      # Get bookmark by name
      # @param name [String]
      # @return [Hash, nil]
      def bookmark(name)
        row = @db.get_first_row('SELECT * FROM bookmarks WHERE name = ?', [name])
        row ? symbolize_keys(row) : nil
      end

      # ============================================
      # Position Queries (hp:linesegarray data)
      # ============================================

      # Get paragraphs on a specific page
      # @param page_number [Integer] 1-based page number
      # @return [Array<Hash>]
      def paragraphs_on_page(page_number)
        @db.execute(
          'SELECT * FROM paragraphs WHERE page_number = ? ORDER BY vert_pos',
          [page_number]
        ).map { |r| symbolize_keys(r) }
      end

      # Get position information for a paragraph
      # @param id [Integer]
      # @return [Hash, nil] with :page_number, :vert_pos, :horz_pos, :vert_size, :horz_size, :baseline, :text_height
      def paragraph_position(id)
        row = @db.get_first_row(
          'SELECT page_number, vert_pos, horz_pos, vert_size, horz_size, baseline, text_height FROM paragraphs WHERE id = ?',
          [id]
        )
        row ? symbolize_keys(row) : nil
      end

      # Get content within a vertical position range
      # @param vert_start [Integer] start vertical position (HWP units)
      # @param vert_end [Integer] end vertical position (HWP units)
      # @return [Array<Hash>]
      def paragraphs_in_area(vert_start, vert_end)
        @db.execute(
          'SELECT * FROM paragraphs WHERE vert_pos >= ? AND vert_pos <= ? ORDER BY vert_pos',
          [vert_start, vert_end]
        ).map { |r| symbolize_keys(r) }
      end

      # Get total page count (based on max page_number)
      # @return [Integer]
      def page_count
        @db.get_first_value('SELECT MAX(page_number) FROM paragraphs') || 0
      end

      # Convert HWP units to inches (1/7200 inch)
      # @param hwp_units [Integer]
      # @return [Float] inches
      def hwp_to_inches(hwp_units)
        hwp_units.to_f / 7200.0
      end

      # Convert HWP units to millimeters
      # @param hwp_units [Integer]
      # @return [Float] millimeters
      def hwp_to_mm(hwp_units)
        hwp_to_inches(hwp_units) * 25.4
      end

      # ============================================
      # Line Segment Queries (multi-page content)
      # ============================================

      # Get all line segments for a paragraph
      # @param paragraph_id [Integer]
      # @return [Array<Hash>]
      def line_segments(paragraph_id)
        @db.execute(
          'SELECT * FROM line_segments WHERE paragraph_id = ? ORDER BY sequence',
          [paragraph_id]
        ).map { |r| symbolize_keys(r) }
      end

      # Get line segments on a specific page
      # @param page_number [Integer]
      # @return [Array<Hash>]
      def line_segments_on_page(page_number)
        @db.execute(
          'SELECT * FROM line_segments WHERE page_number = ? ORDER BY vert_pos',
          [page_number]
        ).map { |r| symbolize_keys(r) }
      end

      # Check if paragraph spans multiple pages
      # @param paragraph_id [Integer]
      # @return [Boolean]
      def paragraph_spans_pages?(paragraph_id)
        pages = @db.execute(
          'SELECT DISTINCT page_number FROM line_segments WHERE paragraph_id = ? AND page_number IS NOT NULL',
          [paragraph_id]
        ).map { |r| r['page_number'] }
        pages.size > 1
      end

      # Get all pages a paragraph appears on
      # @param paragraph_id [Integer]
      # @return [Array<Integer>]
      def paragraph_pages(paragraph_id)
        @db.execute(
          'SELECT DISTINCT page_number FROM line_segments WHERE paragraph_id = ? AND page_number IS NOT NULL ORDER BY page_number',
          [paragraph_id]
        ).map { |r| r['page_number'] }
      end

      # Get bounding rectangles for paragraph on each page
      # @param paragraph_id [Integer]
      # @return [Hash<Integer, Hash>] page_number => { x:, y:, width:, height: }
      def paragraph_rects(paragraph_id)
        result = {}

        line_segments(paragraph_id).each do |seg|
          page = seg[:page_number]
          next unless page

          result[page] ||= { min_x: Float::INFINITY, min_y: Float::INFINITY,
                             max_x: 0, max_y: 0 }

          x = seg[:horz_pos] || 0
          y = seg[:vert_pos] || 0
          w = seg[:horz_size] || 0
          h = seg[:vert_size] || 0

          result[page][:min_x] = [result[page][:min_x], x].min
          result[page][:min_y] = [result[page][:min_y], y].min
          result[page][:max_x] = [result[page][:max_x], x + w].max
          result[page][:max_y] = [result[page][:max_y], y + h].max
        end

        result.transform_values do |bounds|
          {
            x: bounds[:min_x],
            y: bounds[:min_y],
            width: bounds[:max_x] - bounds[:min_x],
            height: bounds[:max_y] - bounds[:min_y]
          }
        end
      end

      # Find paragraphs that span multiple pages
      # @return [Array<Hash>]
      def multi_page_paragraphs
        sql = <<~SQL
          SELECT p.*, COUNT(DISTINCT ls.page_number) as page_span
          FROM paragraphs p
          JOIN line_segments ls ON ls.paragraph_id = p.id
          WHERE ls.page_number IS NOT NULL
          GROUP BY p.id
          HAVING page_span > 1
          ORDER BY p.id
        SQL

        @db.execute(sql).map { |r| symbolize_keys(r) }
      end

      private

      def symbolize_keys(hash)
        hash.transform_keys(&:to_sym)
      end

      def extract_match(text, query, context: 50)
        return '' unless text

        index = text.downcase.index(query.downcase)
        return '' unless index

        start_pos = [0, index - context].max
        end_pos = [text.length, index + query.length + context].min

        prefix = start_pos > 0 ? '...' : ''
        suffix = end_pos < text.length ? '...' : ''

        "#{prefix}#{text[start_pos...end_pos]}#{suffix}"
      end
    end
  end
end
