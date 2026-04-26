# frozen_string_literal: true

require "digest"
require "fileutils"

module GoldenHelpers
  module_function

  # Returns { "filename" => "sha256hex", ... } sorted by filename.
  # Missing or non-existent dir returns {}.
  def asset_manifest(dir)
    return {} unless dir && Dir.exist?(dir)
    Dir.children(dir).sort.each_with_object({}) do |name, h|
      path = File.join(dir, name)
      next unless File.file?(path)
      h[name] = Digest::SHA256.file(path).hexdigest
    end
  end

  def read_golden(name)
    File.read(golden_path("#{name}.md"), mode: "rb").force_encoding("UTF-8")
  end

  def golden_path(rel)
    File.join(__dir__, "..", "golden", rel)
  end

  def tmp_assets_dir(name)
    raise ArgumentError, "unsafe name: #{name.inspect}" if name.to_s.match?(%r{[\\/]|\.\.})
    dir = File.join(__dir__, "..", "..", "tmp", "golden", "#{name}.assets")
    FileUtils.rm_rf(dir)
    FileUtils.mkdir_p(dir)
    dir
  end

  def tmp_assets_path(name)
    raise ArgumentError, "unsafe name: #{name.inspect}" if name.to_s.match?(%r{[\\/]|\.\.})
    File.join(__dir__, "..", "..", "tmp", "golden", "#{name}.assets")
  end
end
