# frozen_string_literal: true

require 'sqlite3'
require 'json'
require_relative 'schema'

module Hwpx2md
  module DbExport
    # Exports HWPX document content to SQLite database
    class Exporter
      attr_reader :db_path, :image_mode

      # Initialize exporter with database path and options
      # @param db_path [String] path to SQLite database file
      # @param image_mode [Symbol] :path, :blob, or :both for image storage
      def initialize(db_path, image_mode: :both)
        @db_path = db_path
        @image_mode = image_mode
        @db = nil
        @sequence = 0
      end

      # Export document to database
      # @param document [Hwpx2md::Document] the document to export
      # @return [String] path to created database
      def export(document)
        @document = document
        create_database!

        @db.transaction do
          export_document_info
          export_styles
          export_content
          update_counts
        end

        @db_path
      ensure
        @db&.close
      end

      private

      def create_database!
        File.delete(@db_path) if File.exist?(@db_path)
        @db = Schema.create_database(@db_path)
      end

      def export_document_info
        page_props = @document.page_properties

        sql = <<~SQL
          INSERT INTO document_info (
            id, filename, original_path, default_font_size,
            page_width, page_height, margin_top, margin_bottom,
            margin_left, margin_right, image_storage_mode
          ) VALUES (1, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        SQL

        params = [
          @document.zip.name.is_a?(String) ? File.basename(@document.zip.name) : 'document.hwpx',
          @document.zip.name.is_a?(String) ? @document.zip.name : nil,
          @document.font_size,
          page_props[:page_width],
          page_props[:page_height],
          page_props[:margin_top],
          page_props[:margin_bottom],
          page_props[:margin_left],
          page_props[:margin_right],
          @image_mode.to_s
        ]

        @db.execute(sql, params)
      end

      def export_styles
        export_paragraph_styles
        export_character_styles
        export_font_definitions
      end

      def export_paragraph_styles
        sql = <<~SQL
          INSERT INTO paragraph_styles (
            style_id, style_name, english_name, para_pr_id, char_pr_id,
            next_style_id, language_id, horizontal_align, vertical_align,
            line_spacing_type, line_spacing_value, margin_left, margin_right,
            margin_top, margin_bottom, indent_first_line, tab_pr_id,
            heading_type, heading_level, line_spacing_percent
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        SQL

        @document.paragraph_styles.each do |style|
          next if style[:raw_properties] # Skip raw properties entry

          props = style[:properties] || {}

          # Calculate line spacing percent
          line_spacing_percent = nil
          if props[:line_spacing_type] == 'PERCENT' && props[:line_spacing_value]
            line_spacing_percent = props[:line_spacing_value].to_f
          end

          params = [
            style[:id].to_s,
            style[:name],
            style[:english_name],
            style[:para_pr_id],
            style[:char_pr_id],
            style[:next_style_id],
            style[:language_id],
            props[:horizontal_align],
            props[:vertical_align],
            props[:line_spacing_type],
            props[:line_spacing_value],
            props[:margin_left],
            props[:margin_right],
            props[:margin_top],
            props[:margin_bottom],
            props[:indent_first_line],
            props[:tab_pr_id],
            props[:heading_type],
            props[:heading_level],
            line_spacing_percent
          ]
          @db.execute(sql, params)
        end
      end

      def export_character_styles
        sql = <<~SQL
          INSERT INTO character_styles (
            style_id, style_name, english_name, char_pr_id,
            height_hwp, font_size_pt, text_color, shade_color,
            is_underline, underline_type, underline_shape, underline_color,
            is_strikethrough, strikeout_shape, strikeout_color, use_kerning
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        SQL

        @document.character_styles.each do |style|
          next if style[:raw_properties] # Skip raw properties entry

          props = style[:properties] || {}
          underline = props[:underline] || {}
          strikeout = props[:strikeout] || {}

          # Check if underline/strikeout is active
          has_underline = underline[:type] && underline[:type] != 'NONE' ? 1 : 0
          has_strikeout = strikeout[:shape] && strikeout[:shape] != 'NONE' ? 1 : 0

          params = [
            style[:id].to_s,
            style[:name],
            style[:english_name],
            style[:char_pr_id],
            props[:height],
            props[:height_pt],
            props[:text_color],
            props[:shade_color],
            has_underline,
            underline[:type],
            underline[:shape],
            underline[:color],
            has_strikeout,
            strikeout[:shape],
            strikeout[:color],
            props[:use_kerning] ? 1 : 0
          ]
          @db.execute(sql, params)
        end

        # Also export raw character properties
        export_character_properties
      end

      def export_character_properties
        # Export raw character properties (charPr) for reference
        raw_props = @document.character_styles.find { |s| s[:raw_properties] }
        return unless raw_props

        sql = <<~SQL
          INSERT INTO character_styles (
            style_id, style_name, height_hwp, font_size_pt,
            text_color, shade_color, is_underline, underline_type,
            underline_shape, underline_color, is_strikethrough,
            strikeout_shape, strikeout_color, use_kerning
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        SQL

        raw_props[:raw_properties].each do |id, props|
          underline = props[:underline] || {}
          strikeout = props[:strikeout] || {}

          has_underline = underline[:type] && underline[:type] != 'NONE' ? 1 : 0
          has_strikeout = strikeout[:shape] && strikeout[:shape] != 'NONE' ? 1 : 0

          params = [
            "charPr_#{id}",
            "Character Property #{id}",
            props[:height],
            props[:height_pt],
            props[:text_color],
            props[:shade_color],
            has_underline,
            underline[:type],
            underline[:shape],
            underline[:color],
            has_strikeout,
            strikeout[:shape],
            strikeout[:color],
            props[:use_kerning] ? 1 : 0
          ]
          @db.execute(sql, params)
        end
      end

      def export_font_definitions
        sql = <<~SQL
          INSERT INTO font_definitions (language, font_name, font_type)
          VALUES (?, ?, ?)
        SQL

        @document.font_definitions.each do |language, fonts|
          fonts.each do |font|
            @db.execute(sql, [language.to_s, font[:name], font[:type]])
          end
        end
      end

      def export_content
        @sequence = 0
        image_paths = @document.image_extractor&.relative_paths || {}

        # Parse main section content in order
        @document.doc.xpath('//hs:sec/*').each do |node|
          case node.name
          when 'p'
            # Check if paragraph contains a table
            table_node = node.at_xpath('.//hp:tbl')
            if table_node
              export_table(table_node)
            else
              export_paragraph(node, image_paths)
            end
          end
        end

        # Export standalone images
        export_images
      end

      def export_paragraph(p_node, image_paths = {})
        paragraph = Elements::Containers::Paragraph.new(p_node, @document.document_properties)

        plain_text = paragraph.to_s
        markdown_text = begin
          paragraph.to_txt(@document)
        rescue StandardError
          plain_text
        end

        # Detect footnotes, math, images
        has_footnotes = p_node.xpath('.//hp:footNote').any? ? 1 : 0
        has_math = p_node.xpath('.//hp:script').any? ? 1 : 0
        has_images = p_node.xpath('.//hp:pic').any? ? 1 : 0

        # Extract position data from hp:linesegarray
        position_data = extract_lineseg_data(p_node)

        sql = <<~SQL
          INSERT INTO paragraphs (
            plain_text, markdown_text, html_text, alignment, font_size,
            style_id, has_footnotes, has_images, has_math,
            page_number, vert_pos, horz_pos, vert_size, horz_size, baseline, text_height
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        SQL

        params = [
          plain_text,
          markdown_text,
          nil, # html_text - generate on demand
          nil, # alignment
          paragraph.font_size,
          nil, # style_id
          has_footnotes,
          has_images,
          has_math,
          position_data[:page_number],
          position_data[:vert_pos],
          position_data[:horz_pos],
          position_data[:vert_size],
          position_data[:horz_size],
          position_data[:baseline],
          position_data[:text_height]
        ]

        @db.execute(sql, params)
        paragraph_id = @db.last_insert_row_id

        # Add content element for ordering
        @sequence += 1
        @db.execute(
          'INSERT INTO content_elements (element_type, element_id, sequence) VALUES (?, ?, ?)',
          ['paragraph', paragraph_id, @sequence]
        )

        # Export text runs
        export_text_runs(p_node, paragraph_id)

        # Export footnotes from this paragraph
        export_footnotes_from_paragraph(p_node, paragraph_id)

        # Export all line segments for multi-page tracking
        export_line_segments(p_node, paragraph_id)

        paragraph_id
      end

      def export_line_segments(p_node, paragraph_id)
        sql = <<~SQL
          INSERT INTO line_segments (
            paragraph_id, sequence, page_number, text_pos,
            vert_pos, horz_pos, vert_size, horz_size,
            baseline, text_height, spacing, flags
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        SQL

        page_props = @document.page_properties
        page_height = page_props[:page_height] || 84186

        p_node.xpath('.//hp:lineseg').each_with_index do |seg, idx|
          vert_pos = seg['vertpos']&.to_i
          page_number = vert_pos && page_height > 0 ? (vert_pos / page_height) + 1 : nil

          params = [
            paragraph_id,
            idx,
            page_number,
            seg['textpos']&.to_i,
            vert_pos,
            seg['horzpos']&.to_i,
            seg['vertsize']&.to_i,
            seg['horzsize']&.to_i,
            seg['baseline']&.to_i,
            seg['textheight']&.to_i,
            seg['spacing']&.to_i,
            seg['flags']&.to_i
          ]

          @db.execute(sql, params)
        end
      end

      def export_text_runs(p_node, paragraph_id)
        run_sequence = 0

        sql = <<~SQL
          INSERT INTO text_runs (
            paragraph_id, sequence, run_type, text_content,
            is_bold, is_italic, is_underline, is_strikethrough,
            is_superscript, is_subscript, font_size, font_name,
            font_color, background_color, hyperlink_url, hyperlink_id,
            footnote_id, math_node_id, image_id
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        SQL

        # Process runs following the same pattern as paragraph.rb
        p_node.xpath('.//hp:run').each do |run|
          # Process ctrl nodes (contain footnotes) and direct text/script nodes
          run.xpath('.//hp:ctrl|.//hp:t[not(ancestor::hp:ctrl)]|.//hp:script[not(ancestor::hp:ctrl)]').each do |node|
            run_sequence += 1

            case node.name
            when 't'
              # Regular text (not inside ctrl/footnote)
              params = [
                paragraph_id, run_sequence, 'text', node.content,
                0, 0, 0, 0, 0, 0,
                nil, nil, nil, nil,
                nil, nil,
                nil, nil, nil
              ]
              @db.execute(sql, params)

            when 'ctrl'
              # Control node - check for footnote inside
              footnote_node = node.at_xpath('.//hp:footNote')
              if footnote_node
                auto_num = footnote_node.at_xpath('.//hp:autoNum')
                footnote_number = auto_num ? auto_num['num'].to_i : nil
                params = [
                  paragraph_id, run_sequence, 'footnote', "[^#{footnote_number}]",
                  0, 0, 0, 0, 0, 0,
                  nil, nil, nil, nil,
                  nil, nil,
                  footnote_number, nil, nil
                ]
                @db.execute(sql, params)
              end

            when 'script'
              equation_text = node.content
              latex = begin
                EqToLatex::Converter.new.convert(equation_text, wrap: :inline)
              rescue StandardError
                equation_text
              end

              # Insert math node first
              @db.execute(
                'INSERT INTO math_nodes (equation_text, latex_formula, mathml, math_format) VALUES (?, ?, ?, ?)',
                [equation_text, latex, nil, nil]
              )
              math_node_id = @db.last_insert_row_id

              params = [
                paragraph_id, run_sequence, 'math', latex,
                0, 0, 0, 0, 0, 0,
                nil, nil, nil, nil,
                nil, nil,
                nil, math_node_id, nil
              ]
              @db.execute(sql, params)
            end
          end
        end
      end

      def export_footnotes_from_paragraph(p_node, paragraph_id)
        sql = <<~SQL
          INSERT INTO footnotes (
            footnote_number, footnote_text, source_paragraph_id, source_text_run_id
          ) VALUES (?, ?, ?, ?)
        SQL

        # Footnotes are inside hp:ctrl nodes: hp:ctrl/hp:footNote/hp:autoNum + hp:t
        p_node.xpath('.//hp:ctrl').each do |ctrl_node|
          footnote_node = ctrl_node.at_xpath('.//hp:footNote')
          next unless footnote_node

          auto_num = footnote_node.at_xpath('.//hp:autoNum')
          footnote_number = auto_num ? auto_num['num']&.to_i : nil
          # The footnote text is in hp:t inside the ctrl node (same level or inside footNote)
          footnote_text = ctrl_node.at_xpath('.//hp:t')&.content

          next unless footnote_number

          # Check if footnote already exists (avoid duplicates)
          existing = @db.get_first_value('SELECT id FROM footnotes WHERE footnote_number = ?', [footnote_number])
          next if existing

          @db.execute(sql, [footnote_number, footnote_text, paragraph_id, nil])
        end
      end

      def export_table(t_node)
        table = Elements::Containers::Table.new(t_node)

        sql = <<~SQL
          INSERT INTO tables (
            row_count, column_count, has_header,
            column_alignments, column_widths, markdown_text, html_text
          ) VALUES (?, ?, ?, ?, ?, ?, ?)
        SQL

        params = [
          table.row_count,
          table.column_count,
          table.has_header? ? 1 : 0,
          table.column_alignments.to_json,
          nil, # column_widths
          table.to_markdown,
          nil # html_text
        ]

        @db.execute(sql, params)
        table_id = @db.last_insert_row_id

        # Add content element for ordering
        @sequence += 1
        @db.execute(
          'INSERT INTO content_elements (element_type, element_id, sequence) VALUES (?, ?, ?)',
          ['table', table_id, @sequence]
        )

        # Export rows
        table.rows.each_with_index do |row, row_index|
          export_table_row(row, table_id, row_index, table.has_header? && row_index == 0)
        end

        table_id
      end

      def export_table_row(row, table_id, row_index, is_header)
        @db.execute(
          'INSERT INTO table_rows (table_id, row_index, is_header, row_height) VALUES (?, ?, ?, ?)',
          [table_id, row_index, is_header ? 1 : 0, nil]
        )
        row_id = @db.last_insert_row_id

        # Export cells
        row.cells.each_with_index do |cell, col_index|
          export_table_cell(cell, row_id, col_index)
        end

        row_id
      end

      def export_table_cell(cell, row_id, col_index)
        col_span, row_span = cell.spans
        col_addr, row_addr = cell.position

        sql = <<~SQL
          INSERT INTO table_cells (
            row_id, column_index, col_addr, row_addr,
            col_span, row_span, is_merged, plain_text,
            vertical_align, horizontal_align,
            background_color, border_top, border_bottom,
            border_left, border_right, padding
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        SQL

        params = [
          row_id, col_index, col_addr, row_addr,
          col_span, row_span, cell.merged? ? 1 : 0, cell.text,
          cell.vertical_align, cell.horizontal_align,
          nil, nil, nil, nil, nil, nil
        ]

        @db.execute(sql, params)
        cell_id = @db.last_insert_row_id

        # Export cell paragraphs
        cell.paragraphs.each_with_index do |para, seq|
          @db.execute(
            'INSERT INTO cell_paragraphs (cell_id, sequence, plain_text, alignment) VALUES (?, ?, ?, ?)',
            [cell_id, seq, para.to_s, nil]
          )
        end

        cell_id
      end

      def export_images
        sql = <<~SQL
          INSERT INTO images (
            bin_item_id, source_path, original_filename, file_extension,
            mime_type, original_width, original_height, width, height,
            page_number, vert_offset, horz_offset, vert_rel_to, horz_rel_to,
            vert_align, horz_align, text_wrap, text_flow, z_order,
            extracted_path, image_data, caption, alt_text, paragraph_id
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        SQL

        page_props = @document.page_properties
        page_height = page_props[:page_height] || 84186

        # Find all hp:pic elements and extract position data
        @document.doc.xpath('//hp:pic').each do |pic_node|
          # Get binary item reference
          img_node = pic_node.at_xpath('.//hc:img')
          bin_item_id = img_node&.[]('binaryItemIDRef')
          next unless bin_item_id

          # Get source path from bin_items
          bin_items = @document.image_extractor&.bin_items || {}
          info = bin_items[bin_item_id] || {}
          source_path = info[:path]

          original_filename = File.basename(source_path) if source_path
          file_extension = File.extname(source_path) if source_path

          # Determine MIME type
          mime_type = case file_extension&.downcase
                      when '.png' then 'image/png'
                      when '.jpg', '.jpeg' then 'image/jpeg'
                      when '.gif' then 'image/gif'
                      when '.bmp' then 'image/bmp'
                      else 'application/octet-stream'
                      end

          # Get original size
          org_sz = pic_node.at_xpath('.//hp:orgSz')
          original_width = org_sz&.[]('width')&.to_i
          original_height = org_sz&.[]('height')&.to_i

          # Get display size
          sz = pic_node.at_xpath('.//hp:sz')
          width = sz&.[]('width')&.to_i
          height = sz&.[]('height')&.to_i

          # Get position
          pos = pic_node.at_xpath('.//hp:pos')
          vert_offset = pos&.[]('vertOffset')&.to_i
          horz_offset = pos&.[]('horzOffset')&.to_i
          vert_rel_to = pos&.[]('vertRelTo')
          horz_rel_to = pos&.[]('horzRelTo')
          vert_align = pos&.[]('vertAlign')
          horz_align = pos&.[]('horzAlign')

          # Calculate page number from vertical offset
          page_number = nil
          if vert_offset && vert_rel_to == 'PAPER' && page_height > 0
            page_number = (vert_offset / page_height) + 1
          elsif vert_offset && page_height > 0
            # For paragraph-relative, get parent paragraph's position
            parent_p = pic_node.ancestors('p').first
            parent_lineseg = parent_p&.at_xpath('.//hp:lineseg')
            if parent_lineseg
              para_vert_pos = parent_lineseg['vertpos']&.to_i || 0
              absolute_vert = para_vert_pos + vert_offset
              page_number = (absolute_vert / page_height) + 1
            end
          end

          # Get wrapping info
          text_wrap = pic_node['textWrap']
          text_flow = pic_node['textFlow']
          z_order = pic_node['zOrder']&.to_i

          # Get caption from shapeComment
          caption = pic_node.at_xpath('.//hp:shapeComment')&.content

          # Find parent paragraph ID
          parent_p = pic_node.ancestors('p').first
          paragraph_id = nil
          if parent_p
            # Look up paragraph by matching content
            parent_text = parent_p.xpath('.//hp:t[not(ancestor::hp:ctrl)]').map(&:content).join
            result = @db.get_first_row(
              'SELECT id FROM paragraphs WHERE plain_text = ? OR plain_text LIKE ? LIMIT 1',
              [parent_text, "%#{parent_text[0..20]}%"]
            )
            paragraph_id = result['id'] if result
          end

          # Get image data if needed
          image_data = nil
          if [:blob, :both].include?(@image_mode) && source_path
            begin
              entry = @document.zip.find_entry(source_path)
              image_data = entry.get_input_stream.read if entry
            rescue StandardError
              # Skip if can't read image
            end
          end

          params = [
            bin_item_id, source_path, original_filename, file_extension,
            mime_type, original_width, original_height, width, height,
            page_number, vert_offset, horz_offset, vert_rel_to, horz_rel_to,
            vert_align, horz_align, text_wrap, text_flow, z_order,
            nil, image_data, caption, nil, paragraph_id
          ]

          @db.execute(sql, params)
        end
      end

      def update_counts
        paragraph_count = @db.get_first_value('SELECT COUNT(*) FROM paragraphs')
        table_count = @db.get_first_value('SELECT COUNT(*) FROM tables')
        image_count = @db.get_first_value('SELECT COUNT(*) FROM images')
        footnote_count = @db.get_first_value('SELECT COUNT(*) FROM footnotes')

        sql = <<~SQL
          UPDATE document_info SET
            paragraph_count = ?,
            table_count = ?,
            image_count = ?,
            footnote_count = ?,
            updated_at = CURRENT_TIMESTAMP
          WHERE id = 1
        SQL

        @db.execute(sql, [paragraph_count, table_count, image_count, footnote_count])
      end

      # Extract position data from hp:linesegarray
      # @param p_node [Nokogiri::XML::Node] paragraph node
      # @return [Hash] position data with page_number, vert_pos, horz_pos, etc.
      def extract_lineseg_data(p_node)
        result = {
          page_number: nil,
          vert_pos: nil,
          horz_pos: nil,
          vert_size: nil,
          horz_size: nil,
          baseline: nil,
          text_height: nil
        }

        # Find the first lineseg element (primary position)
        lineseg = p_node.at_xpath('.//hp:lineseg')
        return result unless lineseg

        # Extract position values (HWP units: 1/7200 inch)
        result[:vert_pos] = lineseg['vertpos']&.to_i
        result[:horz_pos] = lineseg['horzpos']&.to_i
        result[:vert_size] = lineseg['vertsize']&.to_i
        result[:horz_size] = lineseg['horzsize']&.to_i
        result[:baseline] = lineseg['baseline']&.to_i
        result[:text_height] = lineseg['textheight']&.to_i

        # Calculate page number from vertical position and page height
        if result[:vert_pos]
          page_props = @document.page_properties
          page_height = page_props[:page_height]
          if page_height && page_height > 0
            # Page number is 1-based
            result[:page_number] = (result[:vert_pos] / page_height) + 1
          end
        end

        result
      end
    end
  end
end
