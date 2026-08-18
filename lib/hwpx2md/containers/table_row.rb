require 'hwpx2md/containers/table_cell'
require 'hwpx2md/containers/container'

module Hwpx2md
  module Elements
    module Containers
      class TableRow
        include Container
        include Elements::Element

        def self.tag
          'tr'
        end

        def initialize(node)
          @node = node
          @properties_tag = ''
        end

        # Array of cells contained within row
        def cells
          @node.xpath('hp:tc').map {|c_node| Containers::TableCell.new(c_node) }
        end

        # Get cells with their spans taken into account
        def expanded_cells
          result = []
          current_cells = cells

          # Build a set of positions that are ABSORBED by another cell's span.
          # A cell at (col, row) with colSpan=cs, rowSpan=rs absorbs all positions
          # (col+c, row+r) for c in 0..cs-1, r in 0..rs-1, EXCEPT its own (col, row).
          skip_positions = {}
          current_cells.each do |cell|
            col, row = cell.position
            col_span, row_span = cell.spans
            next unless cell.merged?

            (0...col_span).each do |c|
              (0...row_span).each do |r|
                next if c == 0 && r == 0  # skip the cell's own position
                skip_positions[[col + c, row + r]] = true
              end
            end
          end

          current_cells.each do |cell|
            col, row = cell.position
            next if skip_positions[[col, row]]
            result << cell
          end

          result
        end

        # Return cells for HTML emission — excludes absorbed cells (same logic as expanded_cells)
        def cells_for_html
          expanded_cells
        end

        def to_markdown(bin_items: {}, image_paths: {})
          cells_md = expanded_cells.map do |cell|
            cell.to_markdown(bin_items: bin_items, image_paths: image_paths)
          end
          "| " + cells_md.join(" | ") + " |"
        end

        alias_method :to_txt, :to_markdown
        
      end
    end
  end
end
