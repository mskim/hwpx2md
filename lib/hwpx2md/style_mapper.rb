# frozen_string_literal: true

module Hwpx2md
  # Maps paragraph styles to markdown formatting
  class StyleMapper
    HEADING_STYLES = {
      'TOC Heading' => 1,
      '차례 제목' => 1,
      'TOC 1' => 2,
      '차례 1' => 2,
      'TOC 2' => 3,
      '차례 2' => 3,
      'TOC 3' => 4,
      '차례 3' => 4,
      'TOC 4' => 5,
      '차례 4' => 5,
      'TOC 5' => 6,
      '차례 5' => 6
    }.freeze

    def initialize(paragraph_styles, character_styles)
      @styles = build_style_lookup(paragraph_styles)
      @char_styles = build_char_style_lookup(character_styles)
    end

    # Convert text to markdown based on style
    def to_markdown(style_id, text)
      return text if text.strip.empty?

      style = @styles[style_id]
      return text unless style

      # Try heading detection
      if heading_level = detect_heading_level(style)
        return "#{'#' * heading_level} #{text}"
      end

      # Try list detection
      if list_info = detect_list(style)
        indent = '  ' * list_info[:level]
        return "#{indent}- #{text}"
      end

      # Regular paragraph
      text
    end

    private

    def build_style_lookup(paragraph_styles)
      styles = {}
      paragraph_styles.each do |style|
        next if style[:raw_properties]
        styles[style[:id]] = style
      end
      styles
    end

    def build_char_style_lookup(character_styles)
      styles = {}
      # Find raw_properties entry
      raw = character_styles.find { |s| s[:raw_properties] }
      return styles unless raw

      raw[:raw_properties].each do |id, props|
        styles[id] = props
      end
      styles
    end

    def detect_heading_level(style)
      # Check by style name (Korean or English)
      if style[:name] && HEADING_STYLES[style[:name]]
        return HEADING_STYLES[style[:name]]
      end

      if style[:english_name] && HEADING_STYLES[style[:english_name]]
        return HEADING_STYLES[style[:english_name]]
      end

      # Fallback: detect by font size
      detect_heading_by_font_size(style)
    end

    def detect_heading_by_font_size(style)
      char_pr_id = style[:char_pr_id]
      return nil unless char_pr_id

      char_props = @char_styles[char_pr_id]
      return nil unless char_props

      font_size = char_props[:height_pt]
      return nil unless font_size

      # Typical heading sizes (adjust as needed)
      case font_size
      when 16..Float::INFINITY then 1  # 16pt+ = H1
      when 13..15 then 2               # 13-15pt = H2
      when 11..12 then 3               # 11-12pt = H3
      else nil
      end
    end

    def detect_list(style)
      props = style[:properties]
      return nil unless props

      # Check for outline/numbered list style
      heading_type = props[:heading_type]
      return nil unless heading_type == 'OUTLINE'

      level = props[:heading_level] || 0

      { level: level, type: :bullet }
    end
  end
end
