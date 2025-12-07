#!/usr/bin/env ruby
# frozen_string_literal: true

# Query Content Locations from Database
#
# Simple script to query paragraph and table locations from an exported SQLite database.
# This is faster than parsing HWPX directly when you have an existing database.
#
# Usage:
#   ruby -Ilib examples/query_content_locations.rb document.db
#   ruby -Ilib examples/query_content_locations.rb document.db --page 1
#   ruby -Ilib examples/query_content_locations.rb document.db --multi-page

require 'hwpx2md'

def hwp_to_mm(hwp_units)
  return 0.0 unless hwp_units
  (hwp_units / 7200.0 * 25.4).round(2)
end

def print_paragraph_location(para, db)
  puts "Paragraph ##{para[:id]}"
  puts "  Page: #{para[:page_number] || 'unknown'}"
  puts "  Position: (#{hwp_to_mm(para[:horz_pos])}mm, #{hwp_to_mm(para[:vert_pos])}mm)"
  puts "  Size: #{hwp_to_mm(para[:horz_size])}mm x #{hwp_to_mm(para[:vert_size])}mm"
  puts "  Text: \"#{para[:plain_text].to_s[0..50]}\"" unless para[:plain_text].to_s.empty?
  puts
end

def print_table_location(table, db)
  # Get first cell's paragraph position as table position reference
  cells = db.instance_variable_get(:@db).execute(<<~SQL, [table[:id]])
    SELECT tc.*, tr.row_index
    FROM table_cells tc
    JOIN table_rows tr ON tc.row_id = tr.id
    WHERE tr.table_id = ?
    ORDER BY tr.row_index, tc.column_index
    LIMIT 1
  SQL

  puts "Table ##{table[:id]}"
  puts "  Dimensions: #{table[:row_count]} rows x #{table[:column_count]} columns"
  puts "  Preview: \"#{table[:markdown_text].to_s[0..50]}...\""
  puts
end

def print_image_location(image, db)
  puts "Image ##{image[:id]}: #{image[:original_filename]}"
  puts "  Page: #{image[:page_number] || 'unknown'}"
  puts "  Position: (#{hwp_to_mm(image[:horz_offset])}mm, #{hwp_to_mm(image[:vert_offset])}mm)"
  puts "  Size: #{hwp_to_mm(image[:width])}mm x #{hwp_to_mm(image[:height])}mm"
  puts "  Original: #{image[:original_width]}px x #{image[:original_height]}px"
  puts "  Wrap: #{image[:text_wrap]}" if image[:text_wrap]
  puts "  Caption: \"#{image[:caption].to_s[0..50]}\"" if image[:caption]
  puts
end

# ===========================================
# Main
# ===========================================

if ARGV.empty?
  puts "Usage: ruby -Ilib examples/query_content_locations.rb <database.db> [options]"
  puts
  puts "Options:"
  puts "  --page N       Show content on page N only"
  puts "  --multi-page   Show content that might span multiple pages"
  puts "  --summary      Show summary statistics only"
  puts
  exit 1
end

db_path = ARGV[0]

unless File.exist?(db_path)
  puts "Error: Database not found: #{db_path}"
  exit 1
end

begin
  db = Hwpx2md::DbExport::Database.new(db_path)

  puts "=" * 60
  puts "Content Locations: #{db.filename}"
  puts "=" * 60
  puts

  info = db.document_info
  puts "Document Info:"
  puts "  Paragraphs: #{info[:paragraph_count]}"
  puts "  Tables: #{info[:table_count]}"
  puts "  Images: #{info[:image_count]}"
  puts "  Total Pages: #{db.page_count}"
  puts

  if ARGV.include?('--summary')
    # Just show summary
    puts "Page Distribution:"
    (1..db.page_count).each do |page|
      paras = db.paragraphs_on_page(page)
      puts "  Page #{page}: #{paras.count} paragraphs"
    end

  elsif ARGV.include?('--page')
    page_idx = ARGV.index('--page')
    page_num = ARGV[page_idx + 1].to_i

    puts "-" * 60
    puts "Page #{page_num}"
    puts "-" * 60
    puts

    db.paragraphs_on_page(page_num).each do |para|
      print_paragraph_location(para, db)
    end

  elsif ARGV.include?('--multi-page')
    # Find paragraphs with large vertical size (might span pages)
    content_height = info[:page_height].to_i - info[:margin_top].to_i - info[:margin_bottom].to_i

    puts "Content that may span pages (height > 50% of page):"
    puts "-" * 60

    db.paragraphs.each do |para|
      next unless para[:vert_size]
      if para[:vert_size] > content_height * 0.5
        print_paragraph_location(para, db)
        puts "  ** Large content - may span pages **"
        puts
      end
    end

  else
    # Show all content by page
    (1..db.page_count).each do |page|
      puts "-" * 60
      puts "Page #{page}"
      puts "-" * 60
      puts

      puts "Paragraphs:"
      db.paragraphs_on_page(page).each do |para|
        print_paragraph_location(para, db)
      end

      images = db.images_on_page(page)
      if images.any?
        puts "Images:"
        images.each do |image|
          print_image_location(image, db)
        end
      end
    end

    # Show tables
    puts "-" * 60
    puts "Tables"
    puts "-" * 60
    puts

    db.tables.each do |table|
      print_table_location(table, db)
    end

    # Show all images summary
    puts "-" * 60
    puts "All Images"
    puts "-" * 60
    puts

    db.images.each do |image|
      print_image_location(image, db)
    end
  end

  db.close

rescue StandardError => e
  puts "Error: #{e.message}"
  puts e.backtrace.first(5).join("\n")
  exit 1
end
