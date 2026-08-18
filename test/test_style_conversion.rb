require 'test_helper'

class TestStyleConversion < Minitest::Test
  def setup
    # Use a sample file with known heading and list styles
    @sample_file = File.expand_path('../../test/data/sample_headings.hwpx', __dir__)
  end

  def test_heading_conversion_h1
    skip "Sample file needed" unless File.exist?(@sample_file)

    doc = Hwpx2md::Document.new(@sample_file)
    markdown = doc.to_markdown

    # Should detect H1 headings (차례 제목 or TOC Heading style)
    assert_match(/^# /, markdown, "Should convert TOC Heading style to H1")
  end

  def test_heading_conversion_h2
    skip "Sample file needed" unless File.exist?(@sample_file)

    doc = Hwpx2md::Document.new(@sample_file)
    markdown = doc.to_markdown

    # Should detect H2 headings (차례 1 or TOC 1 style)
    assert_match(/^## /, markdown, "Should convert TOC 1 style to H2")
  end

  def test_heading_conversion_h3
    skip "Sample file needed" unless File.exist?(@sample_file)

    doc = Hwpx2md::Document.new(@sample_file)
    markdown = doc.to_markdown

    # Should detect H3 headings (차례 2 or TOC 2 style)
    assert_match(/^### /, markdown, "Should convert TOC 2 style to H3")
  end

  def test_list_conversion
    skip "Sample file needed" unless File.exist?(@sample_file)

    doc = Hwpx2md::Document.new(@sample_file)
    markdown = doc.to_markdown

    # Should detect list items (개요 1 or Outline 1 style)
    assert_match(/^- /, markdown, "Should convert Outline 1 style to list item")
  end

  def test_nested_list_conversion
    skip "Sample file needed" unless File.exist?(@sample_file)

    doc = Hwpx2md::Document.new(@sample_file)
    markdown = doc.to_markdown

    # Should detect nested list items (개요 2 or Outline 2 style)
    assert_match(/^  - /, markdown, "Should convert Outline 2 style to nested list item")
  end

  def test_style_mapper_initialization
    # Test that StyleMapper is properly initialized
    doc = Hwpx2md::Document.new(File.expand_path('../data/sample_table.hwpx', __dir__))

    style_mapper = doc.instance_variable_get(:@style_mapper)
    assert_kind_of Hwpx2md::StyleMapper, style_mapper, "StyleMapper should be initialized"
  end

  def test_paragraph_without_style_mapping
    # Test that paragraphs without style mapping still work
    doc = Hwpx2md::Document.new(File.expand_path('../data/sample_table.hwpx', __dir__))
    markdown = doc.to_markdown

    # Should still produce output even without heading/list styles
    refute_empty markdown, "Should produce markdown output for regular paragraphs"
  end
end
