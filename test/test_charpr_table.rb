# frozen_string_literal: true

require "test_helper"
require "hwpx2md/charpr_table"
require "nokogiri"

class CharPrTableTest < Minitest::Test
  HEADER_NS = {
    "hh" => "http://www.hancom.co.kr/hwpml/2011/head"
  }.freeze

  def parse(xml)
    doc = Nokogiri::XML(xml)
    Hwpx2md::CharPrTable.from_header(doc)
  end

  def test_empty_header_returns_empty_table
    table = parse('<hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head"/>')
    assert_equal({}, table.flags)
  end

  def test_bold_flag_picked_up
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head">
        <hh:charProperties itemCnt="1">
          <hh:charPr id="0"><hh:bold/></hh:charPr>
        </hh:charProperties>
      </hh:head>
    XML
    table = parse(xml)
    assert table.flags["0"][:bold]
    refute table.flags["0"][:italic]
  end

  def test_all_flags_picked_up
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head">
        <hh:charProperties itemCnt="1">
          <hh:charPr id="5">
            <hh:bold/>
            <hh:italic/>
            <hh:underline type="SOLID"/>
            <hh:strikeout shape="SOLID"/>
            <hh:supscript/>
          </hh:charPr>
        </hh:charProperties>
      </hh:head>
    XML
    table = parse(xml)
    flags = table.flags["5"]
    assert flags[:bold]
    assert flags[:italic]
    assert flags[:underline]
    assert flags[:strikethrough]
    assert flags[:supscript]
    refute flags[:subscript]
  end

  def test_underline_NONE_treated_as_no_underline
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head">
        <hh:charProperties itemCnt="1">
          <hh:charPr id="0"><hh:underline type="NONE"/></hh:charPr>
        </hh:charProperties>
      </hh:head>
    XML
    table = parse(xml)
    refute table.flags["0"][:underline]
  end

  def test_strikeout_NONE_treated_as_no_strikethrough
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head">
        <hh:charProperties itemCnt="1">
          <hh:charPr id="0"><hh:strikeout shape="NONE"/></hh:charPr>
        </hh:charProperties>
      </hh:head>
    XML
    table = parse(xml)
    refute table.flags["0"][:strikethrough]
  end

  def test_lookup_unknown_id_returns_default_blank_flags
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head"/>
    XML
    table = parse(xml)
    flags = table.lookup("999")
    refute flags[:bold]
    refute flags[:italic]
  end
end
