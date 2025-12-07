#!/usr/bin/env ruby
# frozen_string_literal: true

# Examples: Extracting footnotes from HWPX documents
#
# Run: ruby -Ilib examples/footnote_examples.rb path/to/document.hwpx

require 'hwpx2md'

# ===========================================
# Example 1: Direct extraction from Document
# ===========================================

def example_direct_extraction(hwpx_path)
  puts "=" * 60
  puts "Example 1: Direct footnote extraction from Document"
  puts "=" * 60

  doc = Hwpx2md::Document.new(hwpx_path)

  # Iterate through paragraphs and extract footnotes
  doc.doc.xpath('//hs:sec//hp:p').each_with_index do |p_node, para_idx|
    footnotes_in_para = []

    # Footnotes are inside hp:ctrl nodes
    p_node.xpath('.//hp:ctrl').each do |ctrl_node|
      footnote_node = ctrl_node.at_xpath('.//hp:footNote')
      next unless footnote_node

      auto_num = footnote_node.at_xpath('.//hp:autoNum')
      footnote_number = auto_num ? auto_num['num'] : nil
      footnote_text = ctrl_node.at_xpath('.//hp:t')&.content

      if footnote_number
        footnotes_in_para << {
          number: footnote_number.to_i,
          text: footnote_text
        }
      end
    end

    # Print paragraphs that have footnotes
    if footnotes_in_para.any?
      para_text = p_node.xpath('.//hp:t[not(ancestor::hp:ctrl)]').map(&:content).join
      puts "\nParagraph #{para_idx + 1}: #{para_text[0..50]}..."
      footnotes_in_para.each do |fn|
        puts "  [^#{fn[:number]}]: #{fn[:text]}"
      end
    end
  end
end

# ===========================================
# Example 2: Using Paragraph container class
# ===========================================

def example_using_paragraph_class(hwpx_path)
  puts "\n" + "=" * 60
  puts "Example 2: Using Paragraph class (to_txt includes footnotes)"
  puts "=" * 60

  doc = Hwpx2md::Document.new(hwpx_path)

  doc.paragraphs.each_with_index do |paragraph, idx|
    # to_txt returns text with [^N] markers and footnote definitions
    text_with_footnotes = paragraph.to_txt(doc)

    # Check if paragraph has footnotes (contains [^N] pattern)
    if text_with_footnotes =~ /\[\^\d+\]/
      puts "\nParagraph #{idx + 1}:"
      puts text_with_footnotes
      puts "-" * 40
    end
  end
end

# ===========================================
# Example 3: Export to SQLite and query
# ===========================================

def example_database_query(hwpx_path)
  puts "\n" + "=" * 60
  puts "Example 3: Export to SQLite database and query footnotes"
  puts "=" * 60

  require 'tmpdir'

  Dir.mktmpdir do |tmpdir|
    db_path = File.join(tmpdir, 'document.db')

    # Export to database
    db = Hwpx2md::DbExport::Database.create(hwpx_path, db_path)

    puts "\nDocument: #{db.filename}"
    puts "Total footnotes: #{db.footnotes.count}"

    # List all footnotes
    puts "\nAll footnotes:"
    db.footnotes.each do |fn|
      puts "  [^#{fn[:footnote_number]}]: #{fn[:footnote_text]}"
      puts "    (from paragraph ##{fn[:source_paragraph_id]})"
    end

    # Find paragraphs with footnotes
    puts "\nParagraphs containing footnotes:"
    db.paragraphs.select { |p| p[:has_footnotes] == 1 }.each do |para|
      puts "  Paragraph ##{para[:id]}: #{para[:plain_text][0..50]}..."

      # Get the footnote references in this paragraph
      db.text_runs(para[:id]).select { |tr| tr[:run_type] == 'footnote' }.each do |tr|
        fn = db.footnote(tr[:footnote_id])
        puts "    #{tr[:text_content]} -> #{fn[:footnote_text]}" if fn
      end
    end

    # Search within footnotes
    if ARGV[1]
      search_term = ARGV[1]
      puts "\nSearching footnotes for '#{search_term}':"
      results = db.search(search_term).select { |r| r[:type] == :footnote }
      results.each do |r|
        puts "  [^#{r[:number]}]: #{r[:match]}"
      end
    end

    db.close
  end
end

# ===========================================
# Example 4: Build footnote index
# ===========================================

def example_build_footnote_index(hwpx_path)
  puts "\n" + "=" * 60
  puts "Example 4: Build a footnote index/glossary"
  puts "=" * 60

  require 'tmpdir'

  Dir.mktmpdir do |tmpdir|
    db_path = File.join(tmpdir, 'document.db')
    db = Hwpx2md::DbExport::Database.create(hwpx_path, db_path)

    # Build index: footnote -> paragraph context
    index = {}

    db.footnotes.each do |fn|
      para = db.paragraph(fn[:source_paragraph_id])
      index[fn[:footnote_number]] = {
        text: fn[:footnote_text],
        context: para ? para[:plain_text][0..100] : nil
      }
    end

    # Print as markdown footnote list
    puts "\n## Footnotes\n"
    index.sort_by { |num, _| num }.each do |num, data|
      puts "[^#{num}]: #{data[:text]}"
      puts "    _Context: #{data[:context]}..._\n" if data[:context]
    end

    db.close
  end
end

# ===========================================
# Example 5: Extract footnotes to JSON
# ===========================================

def example_export_to_json(hwpx_path)
  puts "\n" + "=" * 60
  puts "Example 5: Export footnotes to JSON"
  puts "=" * 60

  require 'tmpdir'
  require 'json'

  Dir.mktmpdir do |tmpdir|
    db_path = File.join(tmpdir, 'document.db')
    db = Hwpx2md::DbExport::Database.create(hwpx_path, db_path)

    footnotes_data = db.footnotes.map do |fn|
      para = db.paragraph(fn[:source_paragraph_id])
      {
        number: fn[:footnote_number],
        text: fn[:footnote_text],
        source_paragraph: {
          id: fn[:source_paragraph_id],
          preview: para ? para[:plain_text][0..100] : nil
        }
      }
    end

    json_output = JSON.pretty_generate({
      document: db.filename,
      footnote_count: footnotes_data.count,
      footnotes: footnotes_data
    })

    puts json_output

    # Optionally save to file
    # File.write('footnotes.json', json_output)

    db.close
  end
end

# ===========================================
# Main: Run all examples
# ===========================================

if ARGV.empty?
  puts "Usage: ruby -Ilib examples/footnote_examples.rb <path-to-hwpx-file> [search-term]"
  puts ""
  puts "Examples:"
  puts "  ruby -Ilib examples/footnote_examples.rb document.hwpx"
  puts "  ruby -Ilib examples/footnote_examples.rb document.hwpx 'search term'"
  exit 1
end

hwpx_path = ARGV[0]

unless File.exist?(hwpx_path)
  puts "Error: File not found: #{hwpx_path}"
  exit 1
end

begin
  example_direct_extraction(hwpx_path)
  example_using_paragraph_class(hwpx_path)
  example_database_query(hwpx_path)
  example_build_footnote_index(hwpx_path)
  example_export_to_json(hwpx_path)
rescue => e
  puts "Error: #{e.message}"
  puts e.backtrace.first(5).join("\n")
end
