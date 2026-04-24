require 'rake'
require 'rake/testtask'
require 'bundler/gem_tasks'

Rake::TestTask.new(:test) do |t|
  t.libs << 'test'
  t.libs << 'lib'
  t.test_files = FileList['test/**/test_*.rb']
end

desc 'Run tests.'
task default: :test

desc "Open an irb session preloaded with this library."
task :console do
  sh "irb -I lib/ -r hwpx2md"
end

namespace :golden do
  desc "Regenerate all goldens from current converter output (DESTRUCTIVE)"
  task :regenerate do
    require "hwpx2md"
    require "fileutils"
    fixtures_dir = File.expand_path("test/data", __dir__)
    golden_dir   = File.expand_path("test/golden", __dir__)
    FileUtils.mkdir_p(golden_dir)

    Dir[File.join(fixtures_dir, "*.hwpx")].sort.each do |fixture|
      name = File.basename(fixture, ".hwpx")
      md = Hwpx2md::Document.open(fixture).to_markdown
      md += "\n" unless md.end_with?("\n")
      File.binwrite(File.join(golden_dir, "#{name}.md"), md)
      puts "regenerated: #{name}.md"
    end
  end

  desc "Lint goldens (LF endings, no BOM, trailing newline)"
  task :lint do
    sh "ruby -Ilib -Itest test/test_golden_lint.rb"
  end
end
