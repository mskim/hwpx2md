# frozen_string_literal: true

module Hwpx2md
  class CharPrTable
    NS = { "hh" => "http://www.hancom.co.kr/hwpml/2011/head" }.freeze
    DEFAULT_FLAGS = {
      bold: false, italic: false, underline: false,
      strikethrough: false, supscript: false, subscript: false
    }.freeze

    attr_reader :flags

    def self.from_header(header_doc)
      flags = {}
      header_doc.xpath("//hh:charPr", NS).each do |node|
        id = node["id"]
        flags[id] = parse_one(node)
      end
      new(flags)
    end

    def initialize(flags)
      @flags = flags.freeze
    end

    def lookup(id)
      @flags[id] || DEFAULT_FLAGS
    end

    def self.parse_one(node)
      f = DEFAULT_FLAGS.dup
      f[:bold]          = !node.at_xpath("hh:bold", NS).nil?
      f[:italic]        = !node.at_xpath("hh:italic", NS).nil?
      u = node.at_xpath("hh:underline", NS)
      f[:underline]     = !u.nil? && u["type"] != "NONE"
      s = node.at_xpath("hh:strikeout", NS)
      f[:strikethrough] = !s.nil? && s["shape"] != "NONE"
      f[:supscript]     = !node.at_xpath("hh:supscript", NS).nil?
      f[:subscript]     = !node.at_xpath("hh:subscript", NS).nil?
      f
    end
  end
end
