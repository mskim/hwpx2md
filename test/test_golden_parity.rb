# frozen_string_literal: true

require "test_helper"
require "digest"
require "fileutils"
require "hwpx2md"

class GoldenParityTest < Minitest::Test
  FIXTURES_DIR = File.expand_path("data", __dir__)
  GOLDEN_DIR   = File.expand_path("golden", __dir__)

  # The corpus is enumerated with Dir[], so a corpus that fails to arrive
  # produces zero tests and a green run. This is the counterpart to
  # MIN_FIXTURES in the TypeScript port's golden-parity.test.ts, and it exists
  # for the same reason: a suite that can pass while measuring nothing is worse
  # than no suite, because it is believed.
  MIN_FIXTURES = 17

  # Maps fixture basename -> optional skip reason.
  # Entries with a non-nil value are skipped; Phase 1 will un-skip by
  # removing the entry or setting it to nil.
  PHASE_1_SKIPS = {
    "hyperlink"         => nil,
    "styles_basic"      => nil,
    "headings_toc"      => nil,
    "list_bullet"       => nil,
    "list_numbered"     => nil,
    "table_spans"       => nil,
    "image_hc"          => nil,
    "image_hp_legacy"   => nil,
    "footnotes"         => nil,
    "kitchen_sink"      => nil,
  }.freeze

  Dir[File.join(FIXTURES_DIR, "*.hwpx")].sort.each do |fixture_path|
    name = File.basename(fixture_path, ".hwpx")
    golden_path = File.join(GOLDEN_DIR, "#{name}.md")

    define_method("test_#{name}") do
      skip_reason = PHASE_1_SKIPS[name]
      skip(skip_reason) if skip_reason

      # FLUNK, never skip. A skip here is indistinguishable from a pass in the
      # runner's summary, and that is not hypothetical: the corpus ran green for
      # 15 fixtures over a defect that dropped 96 images and 1,796 characters,
      # because nothing in it exercised the construct. A missing golden means
      # this fixture measures NOTHING — say so loudly.
      unless File.exist?(fixture_path)
        flunk("fixture missing: #{fixture_path}")
      end
      unless File.exist?(golden_path)
        flunk("golden missing for #{name}: #{golden_path} — author it from the " \
              "gem's output and READ it before committing")
      end

      # Wipe & recreate the assets dir ONCE before conversion.
      actual_assets_dir = GoldenHelpers.tmp_assets_dir(name)
      actual_md = convert(fixture_path, name, actual_assets_dir)
      expected_md = File.read(golden_path, mode: "rb").force_encoding("UTF-8")

      assert_equal(expected_md, actual_md, "markdown mismatch for fixture #{name}")

      expected_assets_dir = File.join(GOLDEN_DIR, "#{name}.assets")
      assert_equal(
        GoldenHelpers.asset_manifest(expected_assets_dir),
        GoldenHelpers.asset_manifest(actual_assets_dir),
        "asset manifest mismatch for #{name}:\n" \
          "  expected: #{GoldenHelpers.asset_manifest(expected_assets_dir).inspect}\n" \
          "  actual:   #{GoldenHelpers.asset_manifest(actual_assets_dir).inspect}"
      )
    end
  end

  def test_corpus_is_present
    found = Dir[File.join(FIXTURES_DIR, "*.hwpx")].size
    assert_operator(
      found, :>=, MIN_FIXTURES,
      "expected at least #{MIN_FIXTURES} fixtures in #{FIXTURES_DIR}, found #{found}. " \
      "Raise MIN_FIXTURES when you add one; never lower it to make a run green."
    )
  end

  private

  def convert(fixture_path, name, assets_dir)
    doc = Hwpx2md::Document.open(fixture_path)
    doc.to_markdown(assets_dir: assets_dir)
  end
end
