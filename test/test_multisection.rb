# frozen_string_literal: true

require "test_helper"
require "hwpx2md"
require "tmpdir"
require "zip"

# Regression: an HWPX produced by Hancom splits content into multiple
# Contents/sectionN.xml files. The converter must read ALL sections, not just
# section0.xml.
class MultiSectionTest < Minitest::Test
  NS = 'xmlns:hp="http://www.hancom.co.kr/hwpml/2011/paragraph" ' \
       'xmlns:hs="http://www.hancom.co.kr/hwpml/2011/section" ' \
       'xmlns:hc="http://www.hancom.co.kr/hwpml/2011/core"'

  def section_xml(text)
    %(<?xml version="1.0" encoding="UTF-8" standalone="yes" ?>) +
      %(<hs:sec #{NS}><hp:p><hp:run><hp:t>#{text}</hp:t></hp:run></hp:p></hs:sec>)
  end

  # Build a minimal multi-section .hwpx with the given per-section texts.
  # Returns the path; the file lives under @tmpdir (cleaned in teardown).
  def build_hwpx(texts)
    @tmpdir ||= Dir.mktmpdir("hwpx_multisection")
    path = File.join(@tmpdir, "multisection-#{texts.length}-#{texts.hash.abs}.hwpx")
    Zip::File.open(path, create: true) do |zip|
      texts.each_with_index do |t, i|
        zip.get_output_stream("Contents/section#{i}.xml") { |o| o.write(section_xml(t)) }
      end
    end
    path
  end

  def teardown
    FileUtils.remove_entry(@tmpdir) if @tmpdir && Dir.exist?(@tmpdir)
  end

  def test_reads_text_from_every_section
    path = build_hwpx(%w[ALPHASECTION BETASECTION GAMMASECTION])
    md = Hwpx2md::Document.new(path).to_markdown.to_s
    assert_includes md, "ALPHASECTION", "section0 text missing"
    assert_includes md, "BETASECTION",  "section1 text missing (only section0 was read)"
    assert_includes md, "GAMMASECTION", "section2 text missing"
  end

  # section10 must sort AFTER section9, not lexicographically before it.
  def test_sections_are_ordered_numerically_not_lexically
    texts = (0..11).map { |i| "SECZZ#{format('%02d', i)}" }
    path = build_hwpx(texts)
    md = Hwpx2md::Document.new(path).to_markdown.to_s
    positions = texts.map { |t| md.index(t) }
    assert positions.all?, "every section's text should be present: #{positions.inspect}"
    assert_equal positions, positions.compact.sort, "sections must appear in numeric order (section10 after section9)"
  end
end
