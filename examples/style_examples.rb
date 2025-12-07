#!/usr/bin/env ruby
# frozen_string_literal: true

# Examples: Working with styles in HWPX documents
#
# Run: ruby -Ilib examples/style_examples.rb path/to/document.hwpx
#
# This script demonstrates:
# 1. Extracting styles directly from HWPX using StyleExtractor
# 2. Exporting styles to YAML files
# 3. Querying styles from SQLite database
# 4. Finding paragraphs that use specific styles
# 5. Analyzing font usage

require 'hwpx2md'
require 'tmpdir'
require 'yaml'

# ===========================================
# Example 1: Direct extraction using StyleExtractor
# ===========================================

def example_direct_extraction(hwpx_path)
  puts "=" * 70
  puts "Example 1: Direct Style Extraction from HWPX"
  puts "=" * 70
  puts

  doc = Hwpx2md::Document.new(hwpx_path)

  # Get paragraph styles
  puts "Paragraph Styles:"
  puts "-" * 50
  doc.paragraph_styles.each do |style|
    next if style[:raw_properties]

    puts "  Style ID: #{style[:id]}"
    puts "    Name: #{style[:name]}"
    puts "    English Name: #{style[:english_name]}" if style[:english_name]

    if style[:properties]
      props = style[:properties]
      puts "    Alignment: #{props[:horizontal_align]}" if props[:horizontal_align]
      puts "    Line Spacing: #{props[:line_spacing_value]}% (#{props[:line_spacing_type]})" if props[:line_spacing_value]
    end
    puts
  end

  # Get character styles
  puts "Character Styles:"
  puts "-" * 50
  doc.character_styles.each do |style|
    next if style[:raw_properties]

    puts "  Style ID: #{style[:id]}"
    puts "    Name: #{style[:name]}"

    if style[:properties]
      props = style[:properties]
      puts "    Font Size: #{props[:height_pt]}pt" if props[:height_pt]
      puts "    Text Color: #{props[:text_color]}" if props[:text_color]
    end
    puts
  end

  # Get fonts
  puts "Font Definitions:"
  puts "-" * 50
  doc.font_definitions.each do |language, fonts|
    puts "  #{language.to_s.capitalize}:"
    fonts.each do |font|
      puts "    [#{font[:id]}] #{font[:face]} (#{font[:type]})"
    end
  end
  puts
end

# ===========================================
# Example 2: Export styles to YAML files
# ===========================================

def example_export_to_yaml(hwpx_path)
  puts "=" * 70
  puts "Example 2: Export Styles to YAML"
  puts "=" * 70
  puts

  doc = Hwpx2md::Document.new(hwpx_path)

  Dir.mktmpdir do |tmpdir|
    style_dir = File.join(tmpdir, 'styles')

    # Use StyleExtractor's save_to method
    style_extractor = doc.instance_variable_get(:@style_extractor)
    if style_extractor
      files = style_extractor.save_to(style_dir)
      puts "Exported #{files.length} style files to: #{style_dir}"
      files.each { |f| puts "  - #{File.basename(f)}" }

      # Show document properties YAML
      puts
      puts "Document Properties:"
      puts "-" * 50
      doc_props = YAML.load_file(File.join(style_dir, 'document_properties.yml'))
      puts doc_props.to_yaml
    else
      puts "StyleExtractor not available"
    end
  end
end

# ===========================================
# Example 3: Query styles from database
# ===========================================

def example_database_query(hwpx_path)
  puts "=" * 70
  puts "Example 3: Query Styles from Database"
  puts "=" * 70
  puts

  Dir.mktmpdir do |tmpdir|
    db_path = File.join(tmpdir, 'document.db')

    # Export to database
    db = Hwpx2md::DbExport::Database.create(hwpx_path, db_path)

    # Get styles summary
    summary = db.styles_summary
    puts "Styles Summary:"
    puts "-" * 50
    puts "  Paragraph Styles: #{summary[:paragraph_style_count]}"
    puts "  Character Styles: #{summary[:character_style_count]}"
    puts "  Character Properties: #{summary[:character_property_count]}"
    puts "  Font Definitions: #{summary[:font_count]}"
    puts "  Languages: #{summary[:languages].join(', ')}"
    puts

    # List all paragraph styles
    puts "Paragraph Styles in Database:"
    puts "-" * 50
    db.paragraph_styles.each do |style|
      puts "  [#{style[:style_id]}] #{style[:style_name]}"
      puts "    Alignment: #{style[:horizontal_align]}" if style[:horizontal_align]
      puts "    Line Spacing: #{style[:line_spacing_percent]}%" if style[:line_spacing_percent]
    end
    puts

    # List character properties
    puts "Character Properties (font sizes):"
    puts "-" * 50
    db.character_properties.each do |prop|
      puts "  #{prop[:style_id]}: #{prop[:font_size_pt]}pt, color: #{prop[:text_color]}"
    end
    puts

    # List fonts by language
    puts "Fonts by Language:"
    puts "-" * 50
    %w[hangul latin hanja symbol].each do |lang|
      fonts = db.fonts_by_language(lang)
      next if fonts.empty?

      puts "  #{lang.capitalize}:"
      fonts.each do |font|
        puts "    - #{font[:font_name]} (#{font[:font_type]})"
      end
    end

    db.close
  end
end

# ===========================================
# Example 4: Find content by style
# ===========================================

def example_find_by_style(hwpx_path)
  puts "=" * 70
  puts "Example 4: Find Paragraphs by Style Reference"
  puts "=" * 70
  puts

  doc = Hwpx2md::Document.new(hwpx_path)

  # Get style references from paragraphs
  style_usage = Hash.new { |h, k| h[k] = [] }

  doc.doc.xpath('//hs:sec//hp:p').each_with_index do |p_node, idx|
    style_id = p_node['styleIDRef']
    char_pr_id = p_node.at_xpath('.//hp:run')&.[]('charPrIDRef')
    text = p_node.xpath('.//hp:t[not(ancestor::hp:ctrl)]').map(&:content).join[0..50]

    next if text.strip.empty?

    style_usage[style_id] << { index: idx, char_pr: char_pr_id, text: text }
  end

  puts "Paragraphs grouped by style ID:"
  puts "-" * 50
  style_usage.each do |style_id, paragraphs|
    puts "  Style #{style_id}: #{paragraphs.count} paragraphs"
    paragraphs.first(3).each do |para|
      puts "    [#{para[:index]}] charPr=#{para[:char_pr]}: \"#{para[:text]}...\""
    end
    puts "    ... and #{paragraphs.count - 3} more" if paragraphs.count > 3
    puts
  end
end

# ===========================================
# Example 5: Analyze font usage
# ===========================================

def example_font_analysis(hwpx_path)
  puts "=" * 70
  puts "Example 5: Font Usage Analysis"
  puts "=" * 70
  puts

  Dir.mktmpdir do |tmpdir|
    db_path = File.join(tmpdir, 'document.db')
    db = Hwpx2md::DbExport::Database.create(hwpx_path, db_path)

    # Analyze font sizes used
    puts "Font Size Distribution:"
    puts "-" * 50

    sizes = db.character_properties.map { |p| p[:font_size_pt] }.compact
    if sizes.any?
      size_counts = sizes.group_by(&:itself).transform_values(&:count)
      size_counts.sort.each do |size, count|
        bar = '#' * [count * 2, 40].min
        puts "  #{size.to_s.rjust(5)}pt: #{bar} (#{count})"
      end
    else
      puts "  No font size data available"
    end
    puts

    # Analyze colors used
    puts "Text Colors Used:"
    puts "-" * 50
    colors = db.character_properties.map { |p| p[:text_color] }.compact.uniq
    colors.each { |c| puts "  #{c}" }
    puts

    # Show font families
    puts "Font Families:"
    puts "-" * 50
    db.font_definitions.group_by { |f| f[:font_name] }.each do |name, entries|
      langs = entries.map { |e| e[:language] }.uniq.join(', ')
      puts "  #{name}"
      puts "    Languages: #{langs}"
    end

    db.close
  end
end

# ===========================================
# Example 6: Export styles to JSON
# ===========================================

def example_export_to_json(hwpx_path)
  puts "=" * 70
  puts "Example 6: Export Styles to JSON"
  puts "=" * 70
  puts

  require 'json'

  Dir.mktmpdir do |tmpdir|
    db_path = File.join(tmpdir, 'document.db')
    db = Hwpx2md::DbExport::Database.create(hwpx_path, db_path)

    styles_data = {
      document: db.filename,
      summary: db.styles_summary,
      paragraph_styles: db.paragraph_styles,
      character_styles: db.character_styles.reject { |s| s[:style_id]&.start_with?('charPr_') },
      character_properties: db.character_properties,
      fonts: db.font_definitions.group_by { |f| f[:language] }
    }

    json_output = JSON.pretty_generate(styles_data)
    puts json_output[0..2000]
    puts "..." if json_output.length > 2000

    # Optionally save to file
    # File.write('styles.json', json_output)

    db.close
  end
end

# ===========================================
# Main: Run all examples
# ===========================================

if ARGV.empty?
  puts "Usage: ruby -Ilib examples/style_examples.rb <path-to-hwpx-file>"
  puts
  puts "Examples:"
  puts "  ruby -Ilib examples/style_examples.rb document.hwpx"
  exit 1
end

hwpx_path = ARGV[0]

unless File.exist?(hwpx_path)
  puts "Error: File not found: #{hwpx_path}"
  exit 1
end

begin
  example_direct_extraction(hwpx_path)
  example_export_to_yaml(hwpx_path)
  example_database_query(hwpx_path)
  example_find_by_style(hwpx_path)
  example_font_analysis(hwpx_path)
  example_export_to_json(hwpx_path)
rescue StandardError => e
  puts "Error: #{e.message}"
  puts e.backtrace.first(5).join("\n")
end
