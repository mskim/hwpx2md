# frozen_string_literal: true

module Hwpx2md
  class StyleTable
    NS = { "hh" => "http://www.hancom.co.kr/hwpml/2011/head" }.freeze
    TOC_HEADING_LEVEL = {
      "차례 제목" => 1,
      "차례 1"   => 2,
      "차례 2"   => 3,
      "차례 3"   => 4,
    }.freeze

    attr_reader :names

    def self.from_header(header_doc)
      names = {}
      header_doc.xpath("//hh:style", NS).each do |node|
        names[node["id"]] = node["name"]
      end
      new(names)
    end

    def initialize(names)
      @names = names.freeze
    end

    def name_for(id)
      @names[id]
    end

    def heading_level_for(id)
      TOC_HEADING_LEVEL[name_for(id)]
    end
  end
end
