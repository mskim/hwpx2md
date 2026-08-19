require "hwpx2md/containers/text_run"
require "hwpx2md/containers/container"
require "hwpx2md/markdown/escaper"

# ^<\?xml (.|\n)*?</hp:secPr> -> delete
# <hp:footNote number="([0-9]*)" (.|\n)*?<hp:autoNum num="([0-9]*)" (.|\n)*?<hp:t>((.)*?)</hp:t>(.|\n)*?</hp:footNote>    -> [^$1] "[^$3]$5" # 주석처리
# <[/]?hp:ctrl> -> delete
# <[/]?hp:run>  -> delete
# <hp:run (.)*?"[/]?>  -> delete
# <[/]?hp:p>  -> delete
# <hp:p (.)*?"[/]?>  -> delete
# <hp:colPr (.)*?"[/]?> -> delete
# </hs:sec>  -> delete
# <hp:pageNum (.)*?"[/]?>  -> delete

# <hp:linesegarray>(.|\n)*?</hp:linesegarray> -> \n
# <hp:lineBreak/>  -> \n

# <[/]?hp:t>  -> delete

module Hwpx2md
  module Elements
    module Containers
      # Paragraph of Document
      RUNS_PATTERNS = //
      LINE_SEG_ARRAY = //
      CONTROLS_PATTERNS = //

      class Paragraph
        include Container
        include Elements::Element
        attr_reader :paragraph_footnotes, :footnote_number, :text_with_footnote

        # Child elements: pPr, r, fldSimple, hlink, subDoc
        # http://msdn.microsoft.com/en-us/library/office/ee364458(v=office.11).aspx
        def initialize(node, document_properties = {})
          @node = node
          @properties_tag = "pPr"
          @document_properties = document_properties
          @font_size = @document_properties[:font_size]
          @paragraph_footnotes = []
        end

        # Excludes anything living inside an hp:pic.
        #
        # An hp:pic carries its own caption at
        #   hp:pic > hp:caption > hp:subList > hp:p > hp:run > hp:t
        # and every query below uses a descendant axis, which reaches it. Left
        # unscoped, the caption is spliced into the middle of the sentence it
        # sits beside AND emitted a second time when its own run is visited at
        # paragraph level — "우리나" + "이 태 섭" + "라는", then the name again.
        # Caption text belongs to the image, as alt text, and nowhere else.
        NOT_IN_PIC = "[not(ancestor::hp:pic)]"

        def self.tag
          "p"
        end

        # Array of text runs contained within paragraph
        def text_runs
          runs = @node.xpath(".//hp:run#{NOT_IN_PIC}")
          runs.map do |r|
            text_nodes = r.xpath(".//hp:t#{NOT_IN_PIC}|.//hp:ctrl//hp:footNote")
            text_nodes.each do |t_node|
              if t_node.name == "t"
                Containers::TextRun.new(t_node, @document_properties)
              elsif t_node.name == "footNote"
                Containers::FootnoteNode.new(t_node, @document_properties)
              elsif t_node.name == "script"
                Containers::MathNode.new(t_node, @document_properties)
              end
            end
          end
        end

        def eq2latex(eq_string)
          EqToLatex::Converter.new.convert(eq_string, wrap: :display)
        end

        def to_txt(_document)
          # Heading detection: if the paragraph's styleIDRef maps to a TOC
          # style, emit the paragraph as a Markdown heading.
          style_id = @node["styleIDRef"]
          style_table = @document_properties[:style_table]
          if style_table && (level = style_table.heading_level_for(style_id))
            text = @node.xpath(".//hp:t#{NOT_IN_PIC}").map(&:content).join.strip
            return "#{"#" * level} #{text}\n"
          end

          # Bullet/numbered list detection: paraPr with hh:heading type="BULLET"/"NUMBER"
          desc = list_descriptor_for_para_pr
          if desc && desc[0] == :bullet
            text = run_text_only.strip
            indent = "  " * desc[1]
            return "#{indent}- #{text}"
          end
          if desc && desc[0] == :numbered
            text = run_text_only.strip
            return { type: :numbered_item, level: desc[1], text: text }
          end

          @para_footnote_numbers = []
          @para_footnotes = []
          @para_text = ""

          # Build hyperlink spans
          link_spans = scan_hyperlink_spans
          link_buffer = nil
          current_url = nil
          # Sets of run indices to skip normal processing for
          skip_run_indices = link_spans.flat_map { |s| (s[:begin]..s[:end]).to_a }.to_set

          para_nodes = @node.xpath(".//hp:run#{NOT_IN_PIC}|.//hp:linesegarray")
          para_nodes.each_with_index do |para_run, run_idx|
            if para_run.path =~ /hp:run/
              # Handle the run containing fieldBegin: emit pretexts, then start buffering
              if (span = link_spans.find { |s| s[:begin_run_idx] == run_idx })
                span[:begin_run_pretexts].each do |pretext|
                  escaped = Hwpx2md::Markdown::Escaper.escape_inline(pretext)
                  styled = wrap_with_charpr_styling(escaped, para_run)
                  @para_text += styled
                end
                link_buffer = +""
                current_url = span[:url]
                next  # Skip normal processing for this run
              end

              # Handle the run containing fieldEnd: emit link, then emit posttexts
              if link_buffer && (span = link_spans.find { |s| s[:end_run_idx] == run_idx })
                @para_text += "[#{link_buffer}](#{current_url})"
                link_buffer = nil
                current_url = nil
                span[:end_run_posttexts].each do |posttext|
                  escaped = Hwpx2md::Markdown::Escaper.escape_inline(posttext)
                  styled = wrap_with_charpr_styling(escaped, para_run)
                  @para_text += styled
                end
                next  # Skip normal processing for this run
              end

              # For runs inside a link span, buffer text only
              if link_buffer && skip_run_indices.include?(run_idx)
                para_run.xpath(".//hp:t#{NOT_IN_PIC}").each do |t|
                  link_buffer += t.content
                end
                next
              end

              run_nodes = para_run.xpath(".//hp:ctrl#{NOT_IN_PIC}|.//hp:t#{NOT_IN_PIC}|.//hp:script#{NOT_IN_PIC}")
              run_nodes.each do |run_node|
                if run_node.path =~ /hp:ctrl/
                  ctrl_node = run_node
                  ctrl_children = run_node.xpath(".//hp:footNote|.//hp:t")
                  ctrl_children.each do |ctrl_child|
                    if ctrl_child.path =~ /hp:footNote/
                      auto_num_node = ctrl_node.at_xpath(".//hp:autoNum")
                      next unless auto_num_node
                      footnote_number = auto_num_node.attributes["num"].value
                      unless @para_footnote_numbers.include?(footnote_number)
                        @para_text.chomp!
                        @para_text += "[^#{footnote_number}]"
                        @para_footnote_numbers << footnote_number
                      end
                      footnote_text_node = ctrl_node.at_xpath(".//hp:t")
                      queue = @document_properties[:footnote_queue]
                      if queue && footnote_text_node && !queue.any? { |n, _| n == footnote_number }
                        queue << [footnote_number, footnote_text_node.content.strip]
                      end
                    else
                      # this is special characters
                      # binding.pry
                    end
                  end
                # elsif run_node.path =~ /hp:t/
                elsif run_node.name == 't'
                  escaped = Hwpx2md::Markdown::Escaper.escape_inline(run_node.content)
                  styled  = wrap_with_charpr_styling(escaped, para_run)
                  @para_text += styled
                elsif run_node.name == 'script'
                  latex = eq2latex(run_node.content)
                  @para_text += latex
                end
              end
            elsif para_run.path =~ /hp:linesegarray/
              @para_text += "\n"
            end
          end
          @para_text
        end

        # Return text of paragraph
        def to_s
          text_runs.map(&:text).join("")
        end

        # Iterate over each text run within a paragraph
        def each_text_run(&block)
          text_runs.each(&block)
        end

        def aligned_left?
          ["left", nil].include?(alignment)
        end

        def aligned_right?
          alignment == "right"
        end

        def aligned_center?
          alignment == "center"
        end

        def font_size
          size_tag = @node.xpath("w:pPr//w:sz").first
          size_tag ? size_tag.attributes["val"].value.to_i / 2 : @font_size
        end

        alias text to_s

        private

        # Scan the paragraph for hp:fieldBegin[@type="HYPERLINK"] / hp:fieldEnd pairs.
        # Returns an array of hashes:
        #   { begin: run_idx, end: run_idx, url: String,
        #     begin_run_pretexts: [text,...], end_run_posttexts: [text,...] }
        # begin/end are the first and last run indices whose hp:t nodes are link text.
        # begin_run_pretexts: hp:t content in the fieldBegin run BEFORE the ctrl.
        # end_run_posttexts: hp:t content in the fieldEnd run AFTER the ctrl.
        def scan_hyperlink_spans
          para_nodes = @node.xpath(".//hp:run#{NOT_IN_PIC}|.//hp:linesegarray")
          pending = {}  # fieldid -> span hash
          spans = []

          para_nodes.each_with_index do |node, idx|
            next unless node.path =~ /hp:run/

            node.xpath(".//hp:ctrl[.//hp:fieldBegin[@type='HYPERLINK']]").each do |ctrl|
              fb = ctrl.at_xpath(".//hp:fieldBegin[@type='HYPERLINK']")
              url = extract_hyperlink_url(fb)
              next unless url
              field_id = fb["fieldid"]
              # Collect hp:t nodes in this run that appear BEFORE this ctrl
              pretexts = ctrl.xpath("preceding-sibling::hp:t").map(&:content)
              pending[field_id] = {
                begin: idx + 1,  # link text starts in the NEXT run
                url: url,
                begin_run_pretexts: pretexts,
                begin_run_idx: idx
              }
            end

            node.xpath(".//hp:ctrl[.//hp:fieldEnd]").each do |ctrl|
              fe = ctrl.at_xpath(".//hp:fieldEnd")
              field_id = fe["fieldid"]
              if (span_start = pending.delete(field_id))
                # Collect hp:t nodes in this run AFTER this ctrl
                posttexts = ctrl.xpath("following-sibling::hp:t").map(&:content)
                spans << {
                  begin: span_start[:begin],
                  end: idx - 1,  # link text ends in the PREVIOUS run
                  url: span_start[:url],
                  begin_run_pretexts: span_start[:begin_run_pretexts],
                  begin_run_idx: span_start[:begin_run_idx],
                  end_run_posttexts: posttexts,
                  end_run_idx: idx
                }
              end
            end
          end

          spans
        end

        # Extract URL from hp:fieldBegin parameters.
        # The Command stringParam has format: |https\://example.com/;0;0;0;
        def extract_hyperlink_url(field_begin_node)
          cmd_node = field_begin_node.at_xpath(".//hp:stringParam[@name='Command']|.//stringParam[@name='Command']")
          return nil unless cmd_node

          raw = cmd_node.content.strip
          # Format: |https\://example.com/;0;0;0; OR https://example.com
          # Strip leading pipe, unescape \:, strip trailing ;...
          url = raw.sub(/\A\|/, "").gsub("\\:", ":").split(";").first
          url&.strip
        end

        def run_text_only
          @node.xpath(".//hp:t#{NOT_IN_PIC}").map(&:content).join
        end

        def list_descriptor_for_para_pr
          para_pr_id = @node["paraPrIDRef"]
          return nil unless para_pr_id

          header_doc = @document_properties[:header_doc]
          return nil unless header_doc

          ns = { "hh" => "http://www.hancom.co.kr/hwpml/2011/head" }
          para_pr_node = header_doc.at_xpath("//hh:paraPr[@id='#{para_pr_id}']", ns)
          return nil unless para_pr_node

          heading = para_pr_node.at_xpath("hh:heading", ns)
          return nil unless heading

          level = (heading["level"] || "0").to_i
          id_ref = heading["idRef"]

          # Heuristic: distinguish real numbered lists from heading-style outline numbering.
          # HWPX paraPrs that reference an hh:numbering definition with start="0" are
          # treated as actual lists; start>0 is treated as heading-style and skipped here.
          # This is the only signal currently available, but a valid list authored to
          # start at 1 (e.g., Author chooses "start at 1" in HWP UI) would be silently
          # suppressed. If a fixture surfaces this case, replace with a more reliable
          # signal (e.g., numId usage pattern or a dedicated listStyle attribute).
          if id_ref && id_ref != "0"
            numbering_node = header_doc.at_xpath("//hh:numbering[@id='#{id_ref}']", ns)
            if numbering_node && (numbering_node["start"] || "0").to_i > 0
              return nil
            end
          end

          case heading["type"]
          when "BULLET" then [:bullet, level]
          when "NUMBER" then [:numbered, level]
          else nil
          end
        end

        def wrap_with_charpr_styling(text, run_node)
          charpr_table = @document_properties[:charpr_table]
          return text unless charpr_table
          return text if text.empty?

          charpr_id = run_node["charPrIDRef"]
          flags = charpr_table.lookup(charpr_id)

          # Spec nesting order (innermost to outermost):
          # bold/italic → strikethrough → sup/sub → underline.
          # HTML wraps Markdown so emphasis delimiters never sit adjacent to
          # HTML tags (CommonMark emphasis rules).
          out = text
          if flags[:bold] && flags[:italic]
            out = "***#{out}***"
          elsif flags[:bold]
            out = "**#{out}**"
          elsif flags[:italic]
            out = "*#{out}*"
          end
          out = "~~#{out}~~"        if flags[:strikethrough]
          out = "<sup>#{out}</sup>" if flags[:supscript]
          out = "<sub>#{out}</sub>" if flags[:subscript]
          out = "<u>#{out}</u>"     if flags[:underline]
          out
        end

        # Returns the alignment if any, or nil if left
        def alignment
          alignment_tag = @node.xpath(".//w:jc").first
          alignment_tag ? alignment_tag.attributes["val"].value : nil
        end
      end
    end
  end
end
