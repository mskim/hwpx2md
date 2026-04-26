# frozen_string_literal: true

require "test_helper"
require "digest"
require "fileutils"
require "hwpx2md"

class GoldenParityTest < Minitest::Test
  FIXTURES_DIR = File.expand_path("data", __dir__)
  GOLDEN_DIR   = File.expand_path("golden", __dir__)

  # Maps fixture basename -> optional skip reason.
  # Entries with a non-nil value are skipped; Phase 1 will un-skip by
  # removing the entry or setting it to nil.
  PHASE_1_SKIPS = {
    "hyperlink"         => "phase-0:deviation-hyperlink-not-implemented",
    "styles_basic"      => "phase-1:charpr-inline-styles",
    "styles_nested"     => "phase-1:charpr-inline-styles",
    "headings_toc"      => "phase-1:toc-heading-mapping",
    "list_bullet"       => "phase-1:list-detection",
    "list_numbered"     => "phase-1:list-detection",
    "table_simple"      => "phase-0:deviation-colon-aligned-separator",
    "table_spans"       => "phase-1:html-table-fallback",
    "image_hc"          => "phase-1:asset-extraction-signature",
    "image_hp_legacy"   => "phase-1:legacy-hp-img",
    "footnotes"         => "phase-1:gfm-footnotes",
    "math_basic"        => "phase-0:deviation-single-dollar-math",
    "math_complex"      => "phase-1:math-fallback",
    "math_sqrt_indexed" => "phase-1:sqrt-index-order",
    "kitchen_sink"      => "phase-1:all-above",
  }.freeze

  Dir[File.join(FIXTURES_DIR, "*.hwpx")].sort.each do |fixture_path|
    name = File.basename(fixture_path, ".hwpx")
    golden_path = File.join(GOLDEN_DIR, "#{name}.md")

    define_method("test_#{name}") do
      skip_reason = PHASE_1_SKIPS[name]
      skip(skip_reason) if skip_reason

      unless File.exist?(fixture_path)
        skip("fixture not yet authored: #{fixture_path}")
      end
      unless File.exist?(golden_path)
        skip("golden not yet authored: #{golden_path}")
      end

      actual_md = convert(fixture_path, name)
      expected_md = File.read(golden_path, mode: "rb").force_encoding("UTF-8")

      assert_equal(expected_md, actual_md,
        "markdown mismatch for fixture #{name}")

      # Phase 0 note: convert() does not yet pass assets_dir into the Ruby gem,
      # so this assertion currently compares empty manifests. Phase 1 wires
      # assets_dir through Hwpx2md::Document#to_markdown and this becomes live.
      expected_assets_dir = File.join(GOLDEN_DIR, "#{name}.assets")
      actual_assets_dir   = GoldenHelpers.tmp_assets_dir(name)
      assert_equal(
        GoldenHelpers.asset_manifest(expected_assets_dir),
        GoldenHelpers.asset_manifest(actual_assets_dir),
        "asset manifest mismatch for #{name}:\n" \
          "  expected: #{GoldenHelpers.asset_manifest(expected_assets_dir).inspect}\n" \
          "  actual:   #{GoldenHelpers.asset_manifest(actual_assets_dir).inspect}"
      )
    end
  end

  private

  def convert(fixture_path, name)
    doc = Hwpx2md::Document.open(fixture_path)
    # Phase 0 uses the existing Document#to_markdown surface.
    # Phase 1 will replace this with a signature that accepts assets_dir.
    doc.to_markdown
  end
end
