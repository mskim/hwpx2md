# frozen_string_literal: true

require_relative "../test_helper"
require "tmpdir"
require "fileutils"

class TestDbExport < Minitest::Test
  def setup
    @test_file_path = File.join(File.dirname(__FILE__), "..", "sample_table.hwpx")
    skip "sample_table.hwpx not found" unless File.exist?(@test_file_path)
  end

  # ============================================
  # Schema Tests
  # ============================================

  def test_schema_create_database
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "test.db")
      db = Hwpx2md::DbExport::Schema.create_database(db_path)

      assert File.exist?(db_path)
      assert_instance_of SQLite3::Database, db

      # Verify tables exist
      tables = db.execute("SELECT name FROM sqlite_master WHERE type='table' ORDER BY name")
      table_names = tables.map { |t| t['name'] || t[0] }

      assert_includes table_names, 'document_info'
      assert_includes table_names, 'paragraphs'
      assert_includes table_names, 'tables'
      assert_includes table_names, 'images'

      db.close
    end
  end

  # ============================================
  # Exporter Tests
  # ============================================

  def test_exporter_creates_database
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "export_test.db")

      doc = Hwpx2md::Document.new(@test_file_path)
      exporter = Hwpx2md::DbExport::Exporter.new(db_path, image_mode: :both)
      result_path = exporter.export(doc)

      assert_equal db_path, result_path
      assert File.exist?(db_path)
    end
  end

  def test_exporter_stores_document_info
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "export_test.db")

      doc = Hwpx2md::Document.new(@test_file_path)
      exporter = Hwpx2md::DbExport::Exporter.new(db_path)
      exporter.export(doc)

      db = SQLite3::Database.new(db_path)
      db.results_as_hash = true

      info = db.get_first_row("SELECT * FROM document_info WHERE id = 1")
      assert_equal "sample_table.hwpx", info['filename']
      assert info['paragraph_count'] >= 0
      assert info['table_count'] >= 0

      db.close
    end
  end

  def test_exporter_stores_tables
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "export_test.db")

      doc = Hwpx2md::Document.new(@test_file_path)
      exporter = Hwpx2md::DbExport::Exporter.new(db_path)
      exporter.export(doc)

      db = SQLite3::Database.new(db_path)
      db.results_as_hash = true

      tables = db.execute("SELECT * FROM tables")
      refute_empty tables

      # Check table has rows
      rows = db.execute("SELECT * FROM table_rows WHERE table_id = ?", [tables.first['id']])
      refute_empty rows

      # Check rows have cells
      cells = db.execute("SELECT * FROM table_cells WHERE row_id = ?", [rows.first['id']])
      refute_empty cells

      db.close
    end
  end

  def test_exporter_stores_content_elements
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "export_test.db")

      doc = Hwpx2md::Document.new(@test_file_path)
      exporter = Hwpx2md::DbExport::Exporter.new(db_path)
      exporter.export(doc)

      db = SQLite3::Database.new(db_path)
      db.results_as_hash = true

      elements = db.execute("SELECT * FROM content_elements ORDER BY sequence")
      refute_empty elements

      # Verify sequence is unique
      sequences = elements.map { |e| e['sequence'] }
      assert_equal sequences, sequences.uniq

      db.close
    end
  end

  # ============================================
  # Database Query API Tests
  # ============================================

  def test_database_create_from_hwpx
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "api_test.db")

      database = Hwpx2md::DbExport::Database.create(@test_file_path, db_path)

      assert_instance_of Hwpx2md::DbExport::Database, database
      assert File.exist?(db_path)

      database.close
    end
  end

  def test_database_document_info
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "api_test.db")
      database = Hwpx2md::DbExport::Database.create(@test_file_path, db_path)

      info = database.document_info

      assert_instance_of Hash, info
      assert_equal "sample_table.hwpx", info[:filename]
      assert info.key?(:paragraph_count)
      assert info.key?(:table_count)

      database.close
    end
  end

  def test_database_paragraphs
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "api_test.db")
      database = Hwpx2md::DbExport::Database.create(@test_file_path, db_path)

      paragraphs = database.paragraphs

      assert_instance_of Array, paragraphs
      # May or may not have paragraphs depending on document structure

      database.close
    end
  end

  def test_database_tables
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "api_test.db")
      database = Hwpx2md::DbExport::Database.create(@test_file_path, db_path)

      tables = database.tables

      assert_instance_of Array, tables
      refute_empty tables

      # Check table structure
      table = tables.first
      assert table[:row_count] > 0
      assert table[:column_count] > 0

      database.close
    end
  end

  def test_database_table_as_array
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "api_test.db")
      database = Hwpx2md::DbExport::Database.create(@test_file_path, db_path)

      tables = database.tables
      skip "No tables in document" if tables.empty?

      table_array = database.table_as_array(tables.first[:id])

      assert_instance_of Array, table_array
      refute_empty table_array
      assert_instance_of Array, table_array.first

      # Should contain table cell data
      assert_includes table_array.flatten.join, "1-1"

      database.close
    end
  end

  def test_database_content_elements
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "api_test.db")
      database = Hwpx2md::DbExport::Database.create(@test_file_path, db_path)

      elements = database.content_elements

      assert_instance_of Array, elements
      refute_empty elements

      # Verify ordering
      sequences = elements.map { |e| e[:sequence] }
      assert_equal sequences.sort, sequences

      database.close
    end
  end

  def test_database_to_markdown
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "api_test.db")
      database = Hwpx2md::DbExport::Database.create(@test_file_path, db_path)

      markdown = database.to_markdown

      assert_instance_of String, markdown
      # Should contain table markers
      assert_includes markdown, "|"

      database.close
    end
  end

  def test_database_to_html
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "api_test.db")
      database = Hwpx2md::DbExport::Database.create(@test_file_path, db_path)

      html = database.to_html

      assert_instance_of String, html
      assert_includes html, "<!DOCTYPE html>"
      assert_includes html, "<table>"

      database.close
    end
  end

  def test_database_search
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "api_test.db")
      database = Hwpx2md::DbExport::Database.create(@test_file_path, db_path)

      # Search for table cell content
      results = database.search("1-1")

      assert_instance_of Array, results
      # Should find in table cells
      refute_empty results

      database.close
    end
  end

  def test_database_find_paragraphs
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "api_test.db")
      database = Hwpx2md::DbExport::Database.create(@test_file_path, db_path)

      # Find paragraphs containing text
      results = database.find_paragraphs(text: "1")

      assert_instance_of Array, results

      database.close
    end
  end

  # ============================================
  # Round-trip Tests
  # ============================================

  def test_markdown_round_trip
    Dir.mktmpdir do |tmpdir|
      db_path = File.join(tmpdir, "roundtrip.db")

      # Get original markdown
      doc = Hwpx2md::Document.new(@test_file_path)
      original_markdown = doc.to_markdown

      # Export to DB and convert back
      database = Hwpx2md::DbExport::Database.create(@test_file_path, db_path)
      db_markdown = database.to_markdown

      # Both should contain the same table content
      assert_includes original_markdown, "1-1"
      assert_includes db_markdown, "1-1"

      database.close
    end
  end
end
