# frozen_string_literal: true

require "test_helper"

class GoldenLintTest < Minitest::Test
  GOLDEN_DIR = File.expand_path("golden", __dir__)

  def test_all_goldens_use_lf_endings
    Dir[File.join(GOLDEN_DIR, "*.md")].each do |f|
      refute File.binread(f).include?("\r"),
        "golden #{File.basename(f)} contains CR (should be LF-only)"
    end
  end

  def test_all_goldens_have_trailing_newline
    Dir[File.join(GOLDEN_DIR, "*.md")].each do |f|
      content = File.binread(f)
      next if content.empty?
      assert_equal "\n", content[-1],
        "golden #{File.basename(f)} missing trailing newline"
    end
  end

  def test_all_goldens_have_no_bom
    Dir[File.join(GOLDEN_DIR, "*.md")].each do |f|
      head = File.binread(f, 3)
      refute_equal "\xEF\xBB\xBF".b, head,
        "golden #{File.basename(f)} has UTF-8 BOM"
    end
  end
end
