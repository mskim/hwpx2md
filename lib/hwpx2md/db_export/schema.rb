# frozen_string_literal: true

require 'sqlite3'

module Hwpx2md
  module DbExport
    # SQL schema definitions for HWPX document storage
    module Schema
      TABLES = {
        document_info: <<~SQL,
          CREATE TABLE IF NOT EXISTS document_info (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            filename TEXT NOT NULL,
            original_path TEXT,
            default_font_size INTEGER,
            page_width INTEGER,
            page_height INTEGER,
            margin_top INTEGER,
            margin_bottom INTEGER,
            margin_left INTEGER,
            margin_right INTEGER,
            paragraph_count INTEGER DEFAULT 0,
            table_count INTEGER DEFAULT 0,
            image_count INTEGER DEFAULT 0,
            footnote_count INTEGER DEFAULT 0,
            image_storage_mode TEXT DEFAULT 'path' CHECK(image_storage_mode IN ('path', 'blob', 'both')),
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
          )
        SQL

        content_elements: <<~SQL,
          CREATE TABLE IF NOT EXISTS content_elements (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            element_type TEXT NOT NULL CHECK(element_type IN ('paragraph', 'table', 'image')),
            element_id INTEGER NOT NULL,
            sequence INTEGER NOT NULL UNIQUE
          )
        SQL

        paragraphs: <<~SQL,
          CREATE TABLE IF NOT EXISTS paragraphs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            plain_text TEXT,
            markdown_text TEXT,
            html_text TEXT,
            alignment TEXT CHECK(alignment IN ('left', 'center', 'right', 'justify')),
            font_size INTEGER,
            style_id TEXT,
            indent_left INTEGER DEFAULT 0,
            indent_right INTEGER DEFAULT 0,
            indent_first_line INTEGER DEFAULT 0,
            line_spacing REAL,
            has_footnotes INTEGER DEFAULT 0,
            has_images INTEGER DEFAULT 0,
            has_math INTEGER DEFAULT 0,
            -- Position data from hp:linesegarray (HWP units: 1/7200 inch)
            page_number INTEGER,
            vert_pos INTEGER,
            horz_pos INTEGER,
            vert_size INTEGER,
            horz_size INTEGER,
            baseline INTEGER,
            text_height INTEGER
          )
        SQL

        text_runs: <<~SQL,
          CREATE TABLE IF NOT EXISTS text_runs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            paragraph_id INTEGER NOT NULL,
            sequence INTEGER NOT NULL,
            run_type TEXT NOT NULL CHECK(run_type IN ('text', 'footnote', 'math', 'image')),
            text_content TEXT,
            is_bold INTEGER DEFAULT 0,
            is_italic INTEGER DEFAULT 0,
            is_underline INTEGER DEFAULT 0,
            is_strikethrough INTEGER DEFAULT 0,
            is_superscript INTEGER DEFAULT 0,
            is_subscript INTEGER DEFAULT 0,
            font_size INTEGER,
            font_name TEXT,
            font_color TEXT,
            background_color TEXT,
            hyperlink_url TEXT,
            hyperlink_id TEXT,
            footnote_id INTEGER,
            math_node_id INTEGER,
            image_id INTEGER,
            FOREIGN KEY (paragraph_id) REFERENCES paragraphs(id) ON DELETE CASCADE,
            FOREIGN KEY (footnote_id) REFERENCES footnotes(id),
            FOREIGN KEY (math_node_id) REFERENCES math_nodes(id),
            FOREIGN KEY (image_id) REFERENCES images(id)
          )
        SQL

        tables: <<~SQL,
          CREATE TABLE IF NOT EXISTS tables (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            row_count INTEGER NOT NULL,
            column_count INTEGER NOT NULL,
            has_header INTEGER DEFAULT 0,
            column_alignments TEXT,
            column_widths TEXT,
            markdown_text TEXT,
            html_text TEXT
          )
        SQL

        table_rows: <<~SQL,
          CREATE TABLE IF NOT EXISTS table_rows (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            table_id INTEGER NOT NULL,
            row_index INTEGER NOT NULL,
            is_header INTEGER DEFAULT 0,
            row_height INTEGER,
            FOREIGN KEY (table_id) REFERENCES tables(id) ON DELETE CASCADE
          )
        SQL

        table_cells: <<~SQL,
          CREATE TABLE IF NOT EXISTS table_cells (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            row_id INTEGER NOT NULL,
            column_index INTEGER NOT NULL,
            col_addr INTEGER,
            row_addr INTEGER,
            col_span INTEGER DEFAULT 1,
            row_span INTEGER DEFAULT 1,
            is_merged INTEGER DEFAULT 0,
            plain_text TEXT,
            vertical_align TEXT CHECK(vertical_align IN ('top', 'center', 'bottom')),
            horizontal_align TEXT CHECK(horizontal_align IN ('left', 'center', 'right', 'justify')),
            background_color TEXT,
            border_top TEXT,
            border_bottom TEXT,
            border_left TEXT,
            border_right TEXT,
            padding INTEGER,
            FOREIGN KEY (row_id) REFERENCES table_rows(id) ON DELETE CASCADE
          )
        SQL

        cell_paragraphs: <<~SQL,
          CREATE TABLE IF NOT EXISTS cell_paragraphs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            cell_id INTEGER NOT NULL,
            sequence INTEGER NOT NULL,
            plain_text TEXT,
            alignment TEXT,
            FOREIGN KEY (cell_id) REFERENCES table_cells(id) ON DELETE CASCADE
          )
        SQL

        footnotes: <<~SQL,
          CREATE TABLE IF NOT EXISTS footnotes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            footnote_number INTEGER NOT NULL UNIQUE,
            footnote_text TEXT,
            source_paragraph_id INTEGER,
            source_text_run_id INTEGER,
            FOREIGN KEY (source_paragraph_id) REFERENCES paragraphs(id)
          )
        SQL

        math_nodes: <<~SQL,
          CREATE TABLE IF NOT EXISTS math_nodes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            equation_text TEXT,
            latex_formula TEXT,
            mathml TEXT,
            math_format TEXT
          )
        SQL

        images: <<~SQL,
          CREATE TABLE IF NOT EXISTS images (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            bin_item_id TEXT NOT NULL,
            source_path TEXT,
            original_filename TEXT,
            file_extension TEXT,
            mime_type TEXT,
            -- Original dimensions (pixels)
            original_width INTEGER,
            original_height INTEGER,
            -- Display dimensions (HWP units)
            width INTEGER,
            height INTEGER,
            -- Position data (HWP units)
            page_number INTEGER,
            vert_offset INTEGER,
            horz_offset INTEGER,
            vert_rel_to TEXT,
            horz_rel_to TEXT,
            vert_align TEXT,
            horz_align TEXT,
            -- Wrapping
            text_wrap TEXT,
            text_flow TEXT,
            z_order INTEGER,
            -- Storage
            extracted_path TEXT,
            image_data BLOB,
            caption TEXT,
            alt_text TEXT,
            -- Source paragraph
            paragraph_id INTEGER,
            FOREIGN KEY (paragraph_id) REFERENCES paragraphs(id)
          )
        SQL

        bookmarks: <<~SQL,
          CREATE TABLE IF NOT EXISTS bookmarks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            paragraph_id INTEGER,
            text_position INTEGER,
            FOREIGN KEY (paragraph_id) REFERENCES paragraphs(id)
          )
        SQL

        paragraph_styles: <<~SQL,
          CREATE TABLE IF NOT EXISTS paragraph_styles (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            style_id TEXT NOT NULL UNIQUE,
            style_name TEXT,
            english_name TEXT,
            -- Paragraph properties reference
            para_pr_id INTEGER,
            char_pr_id INTEGER,
            next_style_id INTEGER,
            language_id INTEGER,
            -- Alignment
            horizontal_align TEXT,
            vertical_align TEXT,
            -- Line spacing
            line_spacing_type TEXT,
            line_spacing_value INTEGER,
            -- Margins (HWP units)
            margin_left INTEGER,
            margin_right INTEGER,
            margin_top INTEGER,
            margin_bottom INTEGER,
            indent_first_line INTEGER,
            -- Other
            tab_pr_id INTEGER,
            heading_type TEXT,
            heading_level INTEGER,
            -- Converted values
            line_spacing_percent REAL,
            margin_left_mm REAL,
            margin_right_mm REAL
          )
        SQL

        character_styles: <<~SQL,
          CREATE TABLE IF NOT EXISTS character_styles (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            style_id TEXT NOT NULL UNIQUE,
            style_name TEXT,
            english_name TEXT,
            char_pr_id INTEGER,
            -- Font size
            height_hwp INTEGER,
            font_size_pt REAL,
            -- Colors
            text_color TEXT,
            shade_color TEXT,
            background_color TEXT,
            -- Font references by language
            font_hangul_id INTEGER,
            font_latin_id INTEGER,
            font_hanja_id INTEGER,
            font_symbol_id INTEGER,
            -- Formatting
            is_bold INTEGER DEFAULT 0,
            is_italic INTEGER DEFAULT 0,
            is_underline INTEGER DEFAULT 0,
            is_strikethrough INTEGER DEFAULT 0,
            is_superscript INTEGER DEFAULT 0,
            is_subscript INTEGER DEFAULT 0,
            -- Underline details
            underline_type TEXT,
            underline_shape TEXT,
            underline_color TEXT,
            -- Strikeout details
            strikeout_shape TEXT,
            strikeout_color TEXT,
            -- Other
            use_kerning INTEGER DEFAULT 0,
            outline_type TEXT,
            shadow_type TEXT
          )
        SQL

        font_definitions: <<~SQL,
          CREATE TABLE IF NOT EXISTS font_definitions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            language TEXT,
            font_name TEXT NOT NULL,
            font_type TEXT
          )
        SQL

        line_segments: <<~SQL
          CREATE TABLE IF NOT EXISTS line_segments (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            paragraph_id INTEGER NOT NULL,
            sequence INTEGER NOT NULL,
            page_number INTEGER,
            text_pos INTEGER,
            vert_pos INTEGER,
            horz_pos INTEGER,
            vert_size INTEGER,
            horz_size INTEGER,
            baseline INTEGER,
            text_height INTEGER,
            spacing INTEGER,
            flags INTEGER,
            FOREIGN KEY (paragraph_id) REFERENCES paragraphs(id) ON DELETE CASCADE
          )
        SQL
      }.freeze

      INDEXES = [
        'CREATE INDEX IF NOT EXISTS idx_content_elements_seq ON content_elements(sequence)',
        'CREATE INDEX IF NOT EXISTS idx_paragraphs_text ON paragraphs(plain_text)',
        'CREATE INDEX IF NOT EXISTS idx_text_runs_para ON text_runs(paragraph_id, sequence)',
        'CREATE INDEX IF NOT EXISTS idx_table_rows ON table_rows(table_id, row_index)',
        'CREATE INDEX IF NOT EXISTS idx_table_cells ON table_cells(row_id, column_index)',
        'CREATE INDEX IF NOT EXISTS idx_cell_paras ON cell_paragraphs(cell_id, sequence)',
        'CREATE INDEX IF NOT EXISTS idx_footnotes_num ON footnotes(footnote_number)',
        'CREATE INDEX IF NOT EXISTS idx_images_bin ON images(bin_item_id)',
        'CREATE INDEX IF NOT EXISTS idx_images_page ON images(page_number)',
        'CREATE INDEX IF NOT EXISTS idx_bookmarks_name ON bookmarks(name)',
        'CREATE INDEX IF NOT EXISTS idx_para_styles ON paragraph_styles(style_id)',
        'CREATE INDEX IF NOT EXISTS idx_char_styles ON character_styles(style_id)',
        'CREATE INDEX IF NOT EXISTS idx_fonts ON font_definitions(language)',
        'CREATE INDEX IF NOT EXISTS idx_line_segments_para ON line_segments(paragraph_id, sequence)',
        'CREATE INDEX IF NOT EXISTS idx_line_segments_page ON line_segments(page_number)'
      ].freeze

      class << self
        # Create all tables and indexes in the database
        # @param db [SQLite3::Database] the database connection
        def create_tables!(db)
          db.execute('PRAGMA foreign_keys = ON')

          TABLES.each_value do |sql|
            db.execute(sql)
          end

          INDEXES.each do |sql|
            db.execute(sql)
          end
        end

        # Create a new database with schema at the specified path
        # @param db_path [String] path to the database file
        # @return [SQLite3::Database] the database connection
        def create_database(db_path)
          db = SQLite3::Database.new(db_path)
          db.results_as_hash = true
          create_tables!(db)
          db
        end
      end
    end
  end
end
