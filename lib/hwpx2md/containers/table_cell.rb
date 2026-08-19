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

        # ImageNodes for the pics living in THIS cell.
        #
        # A cell used to harvest .//hp:t and nothing else, so a cell holding a
        # plate rendered &nbsp;. Chapter 07 of the reference manuscript is 52
        # pages of exactly that: 96 in-cell pics over 94 embedded BinData
        # entries, every one discarded.
        def image_nodes(bin_items)
          @node.xpath('.//hp:pic').map do |pic_node|
            Elements::Containers::ImageNode.new(pic_node, bin_items: bin_items)
          end
        end

        # Return the cell's images and text, escaped for a markdown table cell.
        #
        # Uses text_for_html for the text, NOT `text`: it strips per paragraph,
        # rejects empties and joins with a space, so a two-paragraph cell reads
        # "(이화회관) 서울특별시" rather than running the words together. `text`
        # and `to_s` are deliberately left alone — db_export/exporter.rb
        # consumes them for a production surface unrelated to markdown.
        def to_markdown(bin_items: {}, image_paths: {})
          parts = image_nodes(bin_items).filter_map do |img|
            path = image_paths[img.bin_item_id]
            next nil unless img.valid? && path

            img.to_markdown(path).chomp
          end
          # Stripped: the no-hp:p fallback returns raw hp:t, so a
          # whitespace-only cell must still read as empty and render &nbsp;.
          content = text_for_html.strip
          parts << content unless content.empty?
          return '&nbsp;' if parts.empty? # Non-breaking space for empty cells

          # Escape the COMPOSED cell, not just the text: a caption containing a
          # pipe would otherwise break the row. Asset paths cannot contain one.
          parts.join(' ').gsub('|', '\\|')
        end

        # Return text joining paragraphs with a space (for HTML rendering)
        #
        # NOT_IN_PIC: a pic's caption is its alt text, not text of the cell
        # holding it — without this a captioned plate renders its caption twice.
        def text_for_html
          para_nodes = @node.xpath('.//hp:p')
          # A cell with no hp:p at all — harvest its hp:t directly. Without this
          # fallback a bare <hp:tc><hp:t>…</hp:t></hp:tc> yields "", which reads
          # as an empty cell and renders &nbsp;. Mirrors TableCell.from in the
          # TypeScript port, which has had the same else-branch all along.
          return @node.xpath('.//hp:t[not(ancestor::hp:pic)]').map(&:text).join('') if para_nodes.empty?

          parts = para_nodes.map { |p| p.xpath('.//hp:t[not(ancestor::hp:pic)]').map(&:text).join('').strip }.reject(&:empty?)
          parts.join(' ')
        end

        # Emit <td> with colspan/rowspan attributes for HTML table fallback
        def to_html_td(bin_items: {}, image_paths: {})
          attrs = +""
          col_span, row_span = spans
          attrs << %( colspan="#{col_span}") if col_span > 1
          attrs << %( rowspan="#{row_span}") if row_span > 1
          parts = image_nodes(bin_items).filter_map do |img|
            path = image_paths[img.bin_item_id]
            next nil unless img.valid? && path

            img.to_html(path)
          end
          inner = text_for_html.strip
          inner = inner.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;')
          parts << inner unless inner.empty?
          "<td#{attrs}>#{parts.join(' ')}</td>"
        end

      end
    end
  end
end
