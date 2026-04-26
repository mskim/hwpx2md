# frozen_string_literal: true

require "test_helper"
require "hwpx2md/style_table"
require "nokogiri"

class StyleTableTest < Minitest::Test
  NS = { "hh" => "http://www.hancom.co.kr/hwpml/2011/head" }.freeze

  def parse(xml)
    Hwpx2md::StyleTable.from_header(Nokogiri::XML(xml))
  end

  def test_empty_header_returns_empty_table
    table = parse('<hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head"/>')
    assert_nil table.name_for("0")
    assert_nil table.heading_level_for("0")
  end

  def test_lookup_known_id_by_name
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head">
        <hh:styles itemCnt="2">
          <hh:style id="17" type="PARA" name="차례 제목"/>
          <hh:style id="18" type="PARA" name="차례 1"/>
        </hh:styles>
      </hh:head>
    XML
    table = parse(xml)
    assert_equal "차례 제목", table.name_for("17")
    assert_equal "차례 1", table.name_for("18")
    assert_nil table.name_for("999")
  end

  def test_heading_level_for_toc_styles
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head">
        <hh:styles itemCnt="4">
          <hh:style id="17" type="PARA" name="차례 제목"/>
          <hh:style id="18" type="PARA" name="차례 1"/>
          <hh:style id="19" type="PARA" name="차례 2"/>
          <hh:style id="20" type="PARA" name="차례 3"/>
        </hh:styles>
      </hh:head>
    XML
    table = parse(xml)
    assert_equal 1, table.heading_level_for("17")
    assert_equal 2, table.heading_level_for("18")
    assert_equal 3, table.heading_level_for("19")
    assert_equal 4, table.heading_level_for("20")
  end

  def test_heading_level_for_non_toc_returns_nil
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head">
        <hh:styles itemCnt="1">
          <hh:style id="0" type="PARA" name="바탕글"/>
        </hh:styles>
      </hh:head>
    XML
    table = parse(xml)
    assert_nil table.heading_level_for("0")
  end
end
