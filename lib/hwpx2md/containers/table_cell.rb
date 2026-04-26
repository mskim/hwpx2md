require 'hwpx2md/containers/text_run'
require 'hwpx2md/containers/container'

module Hwpx2md
  module Elements
    module Containers
      class TableCell
        include Container
        include Elements::Element

        def self.tag
          'tc'
        end

        def initialize(node)
          @node = node
          @properties_tag = 'tcPr'
        end

        # Return text of paragraph's cell
        def to_s
          @node.xpath('.//hp:t').map(&:text).join('')
        end

        # Array of paragraphs contained within cell
        def paragraphs
          @node.xpath('.//hp:p').map {|p_node| Containers::Paragraph.new(p_node) }
        end

        # Iterate over each text run within a paragraph's cell
        def each_paragraph
          paragraphs.each { |tr| yield(tr) }
        end
        
        alias_method :text, :to_s

        # Get vertical alignment of the cell
        def vertical_align
          sublist = @node.at_xpath('hp:subList')
          sublist ? sublist['vertAlign']&.downcase : 'center'
        end

        # Get horizontal alignment of the cell
        def horizontal_align
          paragraph = paragraphs.first
          return 'left' unless paragraph
          
          para_align = paragraph.instance_variable_get(:@node)&.at_xpath('hp:pPr')&.[]('align')&.downcase
          para_align || 'left'
        end

        # Get cell span information
        def spans
          col_span = (@node['colSpan'] || @node.at_xpath('hp:cellSpan/@colSpan')&.value || '1').to_i
          row_span = (@node['rowSpan'] || @node.at_xpath('hp:cellSpan/@rowSpan')&.value || '1').to_i
          [col_span, row_span]
        end

        # Check if cell is merged
        def merged?
          spans[0] > 1 || spans[1] > 1
        end

        # Get cell position
        def position
          addr_node = @node.at_xpath('hp:cellAddr')
          return [0, 0] unless addr_node
          
          col = addr_node['colAddr']&.to_i || 0
          row = addr_node['rowAddr']&.to_i || 0
          [col, row]
        end

        # Return text with proper escaping for markdown table cells
        def to_markdown
          content = text.strip
          content = content.gsub('|', '\\|') # Escape pipe characters
          content = '&nbsp;' if content.empty? # Use non-breaking space for empty cells
          content
        end

        # Return text joining paragraphs with a space (for HTML rendering)
        def text_for_html
          parts = @node.xpath('.//hp:p').map { |p| p.xpath('.//hp:t').map(&:text).join('').strip }.reject(&:empty?)
          parts.join(' ')
        end

        # Emit <td> with colspan/rowspan attributes for HTML table fallback
        def to_html_td
          attrs = +""
          col_span, row_span = spans
          attrs << %( colspan="#{col_span}") if col_span > 1
          attrs << %( rowspan="#{row_span}") if row_span > 1
          inner = text_for_html
          inner = inner.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;')
          "<td#{attrs}>#{inner}</td>"
        end

      end
    end
  end
end
