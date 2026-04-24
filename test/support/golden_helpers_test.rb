# frozen_string_literal: true

require "test_helper"
require "fileutils"
require "digest"

class GoldenHelpersTest < Minitest::Test
  def setup
    @tmp = Dir.mktmpdir
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  def test_asset_manifest_empty_dir
    assert_equal({}, GoldenHelpers.asset_manifest(@tmp))
  end

  def test_asset_manifest_sorted_with_sha
    File.binwrite(File.join(@tmp, "b.png"), "B")
    File.binwrite(File.join(@tmp, "a.png"), "A")
    manifest = GoldenHelpers.asset_manifest(@tmp)
    assert_equal ["a.png", "b.png"], manifest.keys
    assert_equal Digest::SHA256.hexdigest("A"), manifest["a.png"]
    assert_equal Digest::SHA256.hexdigest("B"), manifest["b.png"]
  end

  def test_asset_manifest_missing_dir_returns_empty
    assert_equal({}, GoldenHelpers.asset_manifest(File.join(@tmp, "nope")))
  end

  def test_tmp_assets_dir_rejects_path_traversal
    assert_raises(ArgumentError) { GoldenHelpers.tmp_assets_dir("../etc") }
    assert_raises(ArgumentError) { GoldenHelpers.tmp_assets_dir("foo/bar") }
  end
end
