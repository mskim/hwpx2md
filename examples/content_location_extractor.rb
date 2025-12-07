#!/usr/bin/env ruby
# frozen_string_literal: true

# Content Location Extractor
#
# Extracts the exact location of paragraphs and tables from HWPX documents,
# including page numbers and bounding rectangles. Handles content that spans
# multiple pages.
#
# Usage:
#   ruby -Ilib examples/content_location_extractor.rb document.hwpx
#   ruby -Ilib examples/content_location_extractor.rb document.hwpx --json
#   ruby -Ilib examples/content_location_extractor.rb document.hwpx --csv

require 'hwpx2md'
require 'json'

module Hwpx2md
  # Extracts content locations from HWPX documents
  class ContentLocationExtractor
    # Rectangle representing a content area
    Rect = Struct.new(:x, :y, :width, :height, :page) do
      def to_h
        { x: x, y: y, width: width, height: height, page: page }
      end

      def to_mm
        {
          x_mm: (x / 7200.0 * 25.4).round(2),
          y_mm: (y / 7200.0 * 25.4).round(2),
          width_mm: (width / 7200.0 * 25.4).round(2),
          height_mm: (height / 7200.0 * 25.4).round(2),
          page: page
        }
      end
    end

    # Content element with location data
    ContentLocation = Struct.new(:type, :index, :text_preview, :rects, :total_height) do
      def spans_multiple_pages?
        pages.size > 1
      end

      def pages
        rects.map(&:page).uniq.sort
      end

      def to_h
        {
          type: type,
          index: index,
          text_preview: text_preview,
          pages: pages,
          spans_multiple_pages: spans_multiple_pages?,
          total_height_mm: (total_height / 7200.0 * 25.4).round(2),
          areas: rects.map(&:to_mm)
        }
      end
    end

    attr_reader :document, :page_info, :content_locations

    def initialize(hwpx_path)
      @document = Hwpx2md::Document.new(hwpx_path)
      @page_info = extract_page_info
      @content_locations = []
      extract_all_locations
    end

    # Get page dimensions and margins
    def extract_page_info
      sec_pr = @document.doc.at_xpath('//hp:secPr')
      page_pr = sec_pr&.at_xpath('.//hp:pagePr')
      margin = page_pr&.at_xpath('.//hp:margin')

      {
        width: page_pr&.[]('width')&.to_i || 59528,
        height: page_pr&.[]('height')&.to_i || 84186,
        margin_top: margin&.[]('top')&.to_i || 5668,
        margin_bottom: margin&.[]('bottom')&.to_i || 4252,
        margin_left: margin&.[]('left')&.to_i || 8504,
        margin_right: margin&.[]('right')&.to_i || 8504,
        content_height: nil # calculated below
      }.tap do |info|
        info[:content_height] = info[:height] - info[:margin_top] - info[:margin_bottom]
      end
    end

    # Calculate page number from vertical position
    def calculate_page(vert_pos)
      return 1 if vert_pos <= 0

      # Page number is 1-based
      (vert_pos / @page_info[:content_height]).floor + 1
    end

    # Calculate position within page (relative to content area top)
    def position_in_page(vert_pos)
      vert_pos % @page_info[:content_height]
    end

    # Extract locations for all content
    def extract_all_locations
      para_index = 0
      table_index = 0
      image_index = 0

      @document.doc.xpath('//hs:sec/*').each do |node|
        case node.name
        when 'p'
          table_node = node.at_xpath('.//hp:tbl')
          if table_node
            location = extract_table_location(table_node, table_index)
            @content_locations << location
            table_index += 1
          else
            # Check for images in paragraph
            node.xpath('.//hp:pic').each do |pic_node|
              location = extract_image_location(pic_node, image_index)
              @content_locations << location if location
              image_index += 1
            end

            location = extract_paragraph_location(node, para_index)
            @content_locations << location if location
            para_index += 1
          end
        end
      end
    end

    # Extract paragraph location with all line segments
    def extract_paragraph_location(p_node, index)
      text = p_node.xpath('.//hp:t[not(ancestor::hp:ctrl)]').map(&:content).join
      return nil if text.strip.empty? && p_node.xpath('.//hp:pic').empty?

      line_segs = p_node.xpath('.//hp:lineseg')
      return nil if line_segs.empty?

      rects = []
      total_height = 0

      # Group line segments by page
      page_groups = {}

      line_segs.each do |seg|
        vert_pos = seg['vertpos']&.to_i || 0
        horz_pos = seg['horzpos']&.to_i || 0
        vert_size = seg['vertsize']&.to_i || 1000
        horz_size = seg['horzsize']&.to_i || 0

        page = calculate_page(vert_pos)
        page_groups[page] ||= { min_x: Float::INFINITY, min_y: Float::INFINITY,
                                 max_x: 0, max_y: 0 }

        y_in_page = position_in_page(vert_pos)

        # Update bounding box for this page
        page_groups[page][:min_x] = [page_groups[page][:min_x], horz_pos].min
        page_groups[page][:min_y] = [page_groups[page][:min_y], y_in_page].min
        page_groups[page][:max_x] = [page_groups[page][:max_x], horz_pos + horz_size].max
        page_groups[page][:max_y] = [page_groups[page][:max_y], y_in_page + vert_size].max

        total_height += vert_size
      end

      # Create rectangles for each page
      page_groups.each do |page, bounds|
        rects << Rect.new(
          bounds[:min_x],
          bounds[:min_y],
          bounds[:max_x] - bounds[:min_x],
          bounds[:max_y] - bounds[:min_y],
          page
        )
      end

      ContentLocation.new(:paragraph, index, text[0..50], rects.sort_by(&:page), total_height)
    end

    # Extract image location
    def extract_image_location(pic_node, index)
      # Get binary item reference for identification
      img_node = pic_node.at_xpath('.//hc:img')
      bin_item_id = img_node&.[]('binaryItemIDRef')
      return nil unless bin_item_id

      # Get display size
      sz = pic_node.at_xpath('.//hp:sz')
      width = sz&.[]('width')&.to_i || 0
      height = sz&.[]('height')&.to_i || 0

      # Get position
      pos = pic_node.at_xpath('.//hp:pos')
      vert_offset = pos&.[]('vertOffset')&.to_i || 0
      horz_offset = pos&.[]('horzOffset')&.to_i || 0
      vert_rel_to = pos&.[]('vertRelTo')

      # Calculate absolute position and page
      absolute_vert = vert_offset
      if vert_rel_to != 'PAPER'
        # For paragraph-relative, add parent paragraph's position
        parent_p = pic_node.ancestors('p').first
        parent_lineseg = parent_p&.at_xpath('.//hp:lineseg')
        if parent_lineseg
          para_vert_pos = parent_lineseg['vertpos']&.to_i || 0
          absolute_vert = para_vert_pos + vert_offset
        end
      end

      page = calculate_page(absolute_vert)
      y_in_page = position_in_page(absolute_vert)

      # Get caption/description
      caption = pic_node.at_xpath('.//hp:shapeComment')&.content
      text_preview = caption ? caption[0..50] : "Image: #{bin_item_id}"

      rects = [Rect.new(horz_offset, y_in_page, width, height, page)]

      ContentLocation.new(:image, index, text_preview, rects, height)
    end

    # Extract table location
    def extract_table_location(t_node, index)
      # Get table dimensions from hp:sz
      sz = t_node.at_xpath('.//hp:sz')
      width = sz&.[]('width')&.to_i || 0
      height = sz&.[]('height')&.to_i || 0

      # Get table position from hp:pos
      pos = t_node.at_xpath('.//hp:pos')
      vert_offset = pos&.[]('vertOffset')&.to_i || 0
      horz_offset = pos&.[]('horzOffset')&.to_i || 0

      # Get text preview from cells
      text_preview = t_node.xpath('.//hp:tc//hp:t').map(&:content).join(' ')[0..50]

      # For tables, also check lineseg of parent paragraph
      parent_p = t_node.ancestors('p').first
      first_lineseg = parent_p&.at_xpath('.//hp:lineseg')
      base_vert_pos = first_lineseg&.[]('vertpos')&.to_i || vert_offset

      rects = []

      # Calculate how many pages the table spans
      start_page = calculate_page(base_vert_pos)
      end_page = calculate_page(base_vert_pos + height)

      if start_page == end_page
        # Table fits on one page
        rects << Rect.new(
          horz_offset,
          position_in_page(base_vert_pos),
          width,
          height,
          start_page
        )
      else
        # Table spans multiple pages
        remaining_height = height
        current_pos = base_vert_pos

        (start_page..end_page).each do |page|
          y_in_page = position_in_page(current_pos)
          available_height = @page_info[:content_height] - y_in_page
          page_height = [remaining_height, available_height].min

          rects << Rect.new(
            horz_offset,
            y_in_page,
            width,
            page_height,
            page
          )

          remaining_height -= page_height
          current_pos += page_height
        end
      end

      ContentLocation.new(:table, index, text_preview, rects, height)
    end

    # Get all content on a specific page
    def content_on_page(page_number)
      @content_locations.select { |loc| loc.pages.include?(page_number) }
    end

    # Get content that spans multiple pages
    def multi_page_content
      @content_locations.select(&:spans_multiple_pages?)
    end

    # Get total page count
    def page_count
      @content_locations.flat_map(&:pages).max || 1
    end

    # Export to JSON
    def to_json
      JSON.pretty_generate({
        document: File.basename(@document.zip.name),
        page_info: {
          width_mm: (@page_info[:width] / 7200.0 * 25.4).round(2),
          height_mm: (@page_info[:height] / 7200.0 * 25.4).round(2),
          content_height_mm: (@page_info[:content_height] / 7200.0 * 25.4).round(2),
          margins_mm: {
            top: (@page_info[:margin_top] / 7200.0 * 25.4).round(2),
            bottom: (@page_info[:margin_bottom] / 7200.0 * 25.4).round(2),
            left: (@page_info[:margin_left] / 7200.0 * 25.4).round(2),
            right: (@page_info[:margin_right] / 7200.0 * 25.4).round(2)
          }
        },
        total_pages: page_count,
        content_count: {
          paragraphs: @content_locations.count { |c| c.type == :paragraph },
          tables: @content_locations.count { |c| c.type == :table },
          images: @content_locations.count { |c| c.type == :image }
        },
        multi_page_content_count: multi_page_content.count,
        content: @content_locations.map(&:to_h)
      })
    end

    # Export to CSV
    def to_csv
      lines = ["type,index,text_preview,page,x_mm,y_mm,width_mm,height_mm,spans_pages"]

      @content_locations.each do |loc|
        loc.rects.each do |rect|
          mm = rect.to_mm
          preview = loc.text_preview.to_s.gsub('"', '""')[0..30]
          lines << [
            loc.type,
            loc.index,
            "\"#{preview}\"",
            rect.page,
            mm[:x_mm],
            mm[:y_mm],
            mm[:width_mm],
            mm[:height_mm],
            loc.spans_multiple_pages?
          ].join(',')
        end
      end

      lines.join("\n")
    end

    # Print summary report
    def print_report
      puts "=" * 70
      puts "Content Location Report"
      puts "=" * 70
      puts
      puts "Document: #{File.basename(@document.zip.name)}"
      puts "Page Size: #{(@page_info[:width] / 7200.0 * 25.4).round(1)}mm x #{(@page_info[:height] / 7200.0 * 25.4).round(1)}mm"
      puts "Content Area Height: #{(@page_info[:content_height] / 7200.0 * 25.4).round(1)}mm"
      puts "Total Pages: #{page_count}"
      puts
      puts "-" * 70
      puts "Content Summary"
      puts "-" * 70
      puts "Paragraphs: #{@content_locations.count { |c| c.type == :paragraph }}"
      puts "Tables: #{@content_locations.count { |c| c.type == :table }}"
      puts "Images: #{@content_locations.count { |c| c.type == :image }}"
      puts "Multi-page content: #{multi_page_content.count}"
      puts

      # Print content by page
      (1..page_count).each do |page|
        puts "-" * 70
        puts "Page #{page}"
        puts "-" * 70

        content_on_page(page).each do |loc|
          rect = loc.rects.find { |r| r.page == page }
          mm = rect.to_mm

          type_str = loc.type.to_s.capitalize.ljust(10)
          page_info = loc.spans_multiple_pages? ? " [spans pages #{loc.pages.join(', ')}]" : ""

          puts "  #{type_str} ##{loc.index}#{page_info}"
          puts "    Position: (#{mm[:x_mm]}mm, #{mm[:y_mm]}mm)"
          puts "    Size: #{mm[:width_mm]}mm x #{mm[:height_mm]}mm"
          puts "    Text: \"#{loc.text_preview}\"" if loc.text_preview && !loc.text_preview.empty?
          puts
        end
      end

      # Highlight multi-page content
      if multi_page_content.any?
        puts "=" * 70
        puts "Multi-Page Content Details"
        puts "=" * 70

        multi_page_content.each do |loc|
          puts
          puts "#{loc.type.to_s.capitalize} ##{loc.index}: spans pages #{loc.pages.join(', ')}"
          puts "  Total height: #{loc.to_h[:total_height_mm]}mm"
          puts "  Text: \"#{loc.text_preview}\""
          puts "  Areas by page:"

          loc.rects.each do |rect|
            mm = rect.to_mm
            puts "    Page #{rect.page}: (#{mm[:x_mm]}, #{mm[:y_mm]}) - #{mm[:width_mm]}mm x #{mm[:height_mm]}mm"
          end
        end
      end
    end
  end
end

# ===========================================
# Main: Run extractor
# ===========================================

if ARGV.empty?
  puts "Usage: ruby -Ilib examples/content_location_extractor.rb <hwpx-file> [options]"
  puts
  puts "Options:"
  puts "  --json    Output as JSON"
  puts "  --csv     Output as CSV"
  puts "  --page N  Show only content on page N"
  puts
  puts "Examples:"
  puts "  ruby -Ilib examples/content_location_extractor.rb document.hwpx"
  puts "  ruby -Ilib examples/content_location_extractor.rb document.hwpx --json > locations.json"
  puts "  ruby -Ilib examples/content_location_extractor.rb document.hwpx --csv > locations.csv"
  puts "  ruby -Ilib examples/content_location_extractor.rb document.hwpx --page 2"
  exit 1
end

hwpx_path = ARGV[0]

unless File.exist?(hwpx_path)
  puts "Error: File not found: #{hwpx_path}"
  exit 1
end

begin
  extractor = Hwpx2md::ContentLocationExtractor.new(hwpx_path)

  if ARGV.include?('--json')
    puts extractor.to_json
  elsif ARGV.include?('--csv')
    puts extractor.to_csv
  elsif ARGV.include?('--page')
    page_idx = ARGV.index('--page')
    page_num = ARGV[page_idx + 1].to_i

    puts "Content on Page #{page_num}:"
    puts "-" * 50

    extractor.content_on_page(page_num).each do |loc|
      rect = loc.rects.find { |r| r.page == page_num }
      mm = rect.to_mm

      puts "#{loc.type.to_s.capitalize} ##{loc.index}"
      puts "  Position: (#{mm[:x_mm]}mm, #{mm[:y_mm]}mm)"
      puts "  Size: #{mm[:width_mm]}mm x #{mm[:height_mm]}mm"
      puts "  Text: \"#{loc.text_preview}\"" if loc.text_preview
      puts
    end
  else
    extractor.print_report
  end
rescue StandardError => e
  puts "Error: #{e.message}"
  puts e.backtrace.first(5).join("\n")
  exit 1
end
