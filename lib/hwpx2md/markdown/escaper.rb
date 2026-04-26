# frozen_string_literal: true

module Hwpx2md
  module Markdown
    module Escaper
      module_function

      # Escape characters that are special in Markdown inline context.
      # Applies to HWPX hp:t source text only — never to gem-emitted markup.
      # Single-pass regex to avoid double-escaping.
      def escape_inline(text)
        text.gsub(/[\\*_`\[\]<~]/) { |c| "\\#{c}" }
      end

      # Escape > and # when they appear at the start of a paragraph's text.
      def escape_paragraph_start(text)
        return text if text.empty?
        first = text[0]
        return "\\#{text}" if first == '#' || first == '>'
        text
      end

      # Escape | inside table cells only.
      def escape_table_cell(text)
        text.gsub('|', '\\|')
      end
    end
  end
end
