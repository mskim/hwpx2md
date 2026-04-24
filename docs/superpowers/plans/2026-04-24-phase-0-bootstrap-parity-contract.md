# Phase 0 — Bootstrap the Parity Contract Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Produce the written HWPX→Markdown mapping spec (`spec/hwpx-markdown-spec.md`), author the canonical fixture corpus and golden files, and wire a golden-parity test runner — without changing any implementation code yet.

**Architecture:** Phase 0 creates the *contract*. Goldens are authored in two tiers: (1) constructs the current Ruby gem already supports, whose goldens must pass today; (2) constructs the gem does NOT yet support (inline styling, TOC headings, lists, footnotes, dual-image-tag, strikethrough/sup/sub, HTML table fallback, escape rules), whose tests ship in `skip` state and are un-skipped during Phase 1. This avoids the chicken-and-egg where goldens exist that no implementation matches.

**Tech Stack:** Ruby 3.x, minitest, nokogiri, rubyzip. No new runtime dependencies.

**Spec reference:** `docs/superpowers/specs/2026-04-24-hwpx2md-parity-design.md`

---

## File Structure

### Created

| Path | Purpose |
| ---- | ------- |
| `spec/hwpx-markdown-spec.md` | Human-readable contract. Copy of the design doc's contract sections (mapping tables, escape rules, whitespace rules, dropped-construct list, determinism requirements). Pinned by version header. |
| `test/golden/<fixture>.md` | Expected Markdown output, one per fixture. LF line endings, UTF-8 no-BOM, final trailing newline. |
| `test/golden/<fixture>.assets/*` | Expected extracted images, byte-identical to what the implementation produces. Optional per fixture. |
| `test/test_golden_parity.rb` | Single minitest file that walks `test/data/*.hwpx`, converts each, byte-diffs against `test/golden/<name>.md`, and SHA-256-diffs assets. Tests for Phase-1 constructs ship with `skip`. |
| `test/support/golden_helpers.rb` | Helpers: `asset_manifest(dir)` (sorted name + SHA256), `read_golden(name)`, `write_golden(name, content)`, `tmp_assets_dir(name)`. |
| `Rakefile` (additions) | New tasks `golden:regenerate` (writes current output as goldens) and `golden:lint` (enforces LF endings, no BOM, trailing newline). |
| `scripts/check_spec_and_golden_coupled.sh` | CI lint: a commit that edits `spec/hwpx-markdown-spec.md` MUST also touch `test/golden/`, and vice versa. |

### New fixture files (binary, authored by hand in HWP Word)

| Path | Constructs it exercises |
| ---- | ----------------------- |
| `test/data/styles_basic.hwpx` | Bold, italic, underline, strikethrough — each alone and in sequence (separate runs). |
| `test/data/styles_nested.hwpx` | Bold+italic same run, underline+bold, super/subscript. |
| `test/data/headings_toc.hwpx` | One `차례 제목`, two `차례 1`, two `차례 2`, one `차례 3`. |
| `test/data/list_bullet.hwpx` | Flat bullet list + one level of nesting. |
| `test/data/list_numbered.hwpx` | Flat numbered list + one level of nesting. |
| `test/data/table_simple.hwpx` | 3×3 table, no spans. |
| `test/data/table_spans.hwpx` | Table with one cell having `colSpan=2` and another with `rowSpan=2`. |
| `test/data/image_hc.hwpx` | Uses modern `<hc:img>` tag. |
| `test/data/image_hp_legacy.hwpx` | Uses legacy `<hp:img>` tag. |
| `test/data/footnotes.hwpx` | Two footnote references, referenced out of numeric order. |
| `test/data/math_basic.hwpx` | Simple equation (fraction, integral). |
| `test/data/math_complex.hwpx` | Equation that triggers `EqToLatex` conversion failure (to lock in the fenced-fallback path). |
| `test/data/math_sqrt_indexed.hwpx` | Indexed square root, e.g. `\sqrt[3]{x}`, to lock in base/index ordering. |
| `test/data/hyperlink.hwpx` | One external hyperlink. |
| `test/data/kitchen_sink.hwpx` | Document combining all of the above. |

### Modified

| Path | Change |
| ---- | ------ |
| `test/test_helper.rb` | `require "support/golden_helpers"`. |
| `Rakefile` | Add `golden:*` tasks. |
| `.gitignore` | Add `tmp/golden/` scratch directory. |

### Not touched in Phase 0

- `lib/hwpx2md/**` — all implementation changes are Phase 1.
- `lib/eq_to_latex/**` — the `apply_sqrt` bug is noted but not fixed until Phase 1.

---

## Important implementation notes for the worker

- **Fixture authoring:** each `.hwpx` fixture is a real HWP file. You cannot synthesize them programmatically without a HWP writer. The human operator will author them by hand in Hangul Word using the style names exactly as specified (`차례 제목`, `차례 1`, etc.). When a task says "author fixture," the agent should produce a checklist of what the fixture must contain and hand off to the human; the task is considered complete when the human commits the `.hwpx` file and the agent verifies the expected HWPX structure with a quick `unzip -p <fixture> Contents/section0.xml | grep …` probe.
- **Golden authoring:** goldens are hand-written to match the spec's expected output, NOT generated from current gem output (except for fixtures that exercise only already-supported constructs). This is the authoritative "what should happen" record.
- **Skipped tests:** Phase 0 ships with tests for new constructs in `skip` state. Each skip call includes a string literal `"phase-1:<construct>"` so Phase 1 can `grep skip` and un-skip by search.
- **Line endings:** all text files committed with LF. Configure `.gitattributes` with `*.md text eol=lf` if macOS default differs.

---

## Tasks

### Task 1: Create `spec/hwpx-markdown-spec.md` (the contract)

**Files:**
- Create: `spec/hwpx-markdown-spec.md`
- Source (already exists): `docs/superpowers/specs/2026-04-24-hwpx2md-parity-design.md`

- [ ] **Step 1: Extract the contract sections from the design doc**

Open `docs/superpowers/specs/2026-04-24-hwpx2md-parity-design.md`. Copy the following sections into a new spec file under `spec/`:

- `## HWPX → Markdown mapping contract` (everything under this heading)
- `## Determinism requirements`

The copy MUST be self-contained — don't reference the design doc for any normative text. The design doc describes WHY and HOW we'll execute the rollout; the spec file describes WHAT the output must be.

- [ ] **Step 2: Add a version header to the spec**

Prepend this header to `spec/hwpx-markdown-spec.md`:

```markdown
# HWPX → Markdown Mapping Specification

**Version:** 1.0.0
**Last reviewed:** 2026-04-24
**Status:** Active

This document defines the byte-level contract that both
`hwpx2md` (Ruby gem) and `hwpx2md-extension` (VSCode/TypeScript)
MUST satisfy. A commit that changes this file MUST also touch
`test/golden/` (and vice versa).

---
```

- [ ] **Step 3: Verify the spec has no dangling references**

Read the new file end-to-end. Ensure no `see section …` or `see design doc …` pointers remain.

- [ ] **Step 4: Commit**

```bash
git add spec/hwpx-markdown-spec.md
git commit -m "$(cat <<'EOF'
spec: add hwpx-markdown-spec v1.0.0 contract

Extract the normative mapping, escape, whitespace, determinism, and
dropped-construct sections from the design doc into a standalone spec
file. This file is the byte-level contract both implementations must
satisfy; commits that change it must also touch test/golden/.
EOF
)"
```

---

### Task 2: Add `test/support/golden_helpers.rb`

**Files:**
- Create: `test/support/golden_helpers.rb`
- Modify: `test/test_helper.rb`

- [ ] **Step 1: Write the failing test for `asset_manifest`**

Create `test/support/golden_helpers_test.rb`:

```ruby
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
end
```

- [ ] **Step 2: Run the test and verify it fails**

```bash
ruby -Ilib -Itest test/support/golden_helpers_test.rb
```

Expected: FAIL with `NameError: uninitialized constant GoldenHelpers` or equivalent.

- [ ] **Step 3: Implement `GoldenHelpers.asset_manifest`**

Create `test/support/golden_helpers.rb`:

```ruby
# frozen_string_literal: true

require "digest"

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
    dir = File.join(__dir__, "..", "..", "tmp", "golden", "#{name}.assets")
    FileUtils.rm_rf(dir)
    FileUtils.mkdir_p(dir)
    dir
  end
end
```

- [ ] **Step 4: Wire into `test_helper.rb`**

Edit `test/test_helper.rb`:

```ruby
#!/usr/bin/env ruby
# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "hwpx2md"
require "fileutils"

require "minitest/autorun"
require_relative "support/golden_helpers"
```

- [ ] **Step 5: Run the test and verify it passes**

```bash
ruby -Ilib -Itest test/support/golden_helpers_test.rb
```

Expected: `3 runs, 3 assertions, 0 failures, 0 errors`.

- [ ] **Step 6: Commit**

```bash
git add test/support/golden_helpers.rb test/support/golden_helpers_test.rb test/test_helper.rb
git commit -m "test: add golden_helpers with asset_manifest sha256 diffing"
```

---

### Task 3: Add `.gitignore` entry for scratch assets

**Files:**
- Modify: `.gitignore`

- [ ] **Step 1: Append to `.gitignore`**

Ensure `.gitignore` contains:

```
tmp/
```

If the file doesn't already ignore `tmp/`, append it.

- [ ] **Step 2: Commit**

```bash
git add .gitignore
git commit -m "chore: ignore tmp/ for golden regeneration scratch"
```

---

### Task 4: Inventory the canonical fixture corpus

This task reconciles existing `test/data/*.hwpx` files with the canonical corpus list. Some canonical names may already exist (perhaps as `sample_table.hwpx` vs. required `table_simple.hwpx`); others need to be authored.

**Files:**
- Create: `test/data/FIXTURES.md` (an inventory checklist)
- Possibly rename: existing `test/data/*.hwpx` files

- [ ] **Step 1: List what exists today**

```bash
ls test/data/*.hwpx
```

Record the output.

- [ ] **Step 2: Write the inventory document**

Create `test/data/FIXTURES.md`:

```markdown
# Fixture Inventory

Canonical corpus per `docs/superpowers/specs/2026-04-24-hwpx2md-parity-design.md`.
Each fixture MUST be authored by hand in Hangul Word to exercise the
constructs listed in its row.

| Canonical name | Status | Source / mapping | Constructs |
| -------------- | ------ | ---------------- | ---------- |
| styles_basic.hwpx | TODO | — | bold / italic / underline / strikethrough, each alone |
| styles_nested.hwpx | TODO | — | bold+italic same run, underline+bold, sup/sub |
| headings_toc.hwpx | TODO | — | 차례 제목 + 차례 1..3 hierarchy |
| list_bullet.hwpx | TODO | — | flat bullets + one nest level |
| list_numbered.hwpx | TODO | — | flat numbered + one nest level |
| table_simple.hwpx | RENAME | sample_table.hwpx → table_simple.hwpx if semantics match | 3×3 table, no spans |
| table_spans.hwpx | TODO | — | one colSpan=2, one rowSpan=2 |
| image_hc.hwpx | TODO | — | modern hc:img |
| image_hp_legacy.hwpx | TODO | — | legacy hp:img |
| footnotes.hwpx | TODO | — | two refs, out of numeric order |
| math_basic.hwpx | RENAME | sample_math.hwpx → math_basic.hwpx if semantics match | fraction + integral |
| math_complex.hwpx | TODO | — | equation that forces EqToLatex failure |
| math_sqrt_indexed.hwpx | TODO | — | \sqrt[3]{x} to lock in base/index order |
| hyperlink.hwpx | TODO | — | one external hyperlink |
| kitchen_sink.hwpx | TODO | — | all of the above combined |

## Authoring procedure (per fixture)

1. Open HWP (Hangul Word Processor), use the canonical style names listed.
2. Save as `.hwpx`.
3. Run: `unzip -p test/data/<name>.hwpx Contents/section0.xml > /tmp/check.xml && head -c 2000 /tmp/check.xml`
   to sanity-check the output.
4. For fixtures that SHOULD contain a specific construct, grep the XML:
   - bold/italic/etc.: `grep 'hh:bold\|hh:italic\|hh:underline\|hh:strikeout' Contents/header.xml`
   - TOC styles: `grep 'name="차례' Contents/header.xml`
   - Tables: `grep 'hp:tbl' Contents/section0.xml`
5. Commit the `.hwpx` file in a single-file commit.
```

- [ ] **Step 3: Commit**

```bash
git add test/data/FIXTURES.md
git commit -m "test: add fixture inventory checklist for canonical corpus"
```

- [ ] **Step 4: Rename any existing fixtures that match canonical names by semantics**

If `test/data/sample_table.hwpx` exercises a 3×3 no-span table:

```bash
git mv test/data/sample_table.hwpx test/data/table_simple.hwpx
```

If `test/data/sample_math.hwpx` exercises a basic fraction/integral:

```bash
git mv test/data/sample_math.hwpx test/data/math_basic.hwpx
```

Update `FIXTURES.md` status column from `RENAME` to `RENAMED`. Commit:

```bash
git add test/data/FIXTURES.md test/data/
git commit -m "test: rename existing fixtures to canonical corpus names"
```

- [ ] **Step 5: Flag TODO fixtures to the human operator**

After this task, surface to the human a list of fixtures marked `TODO` in `FIXTURES.md`. The human authors them in HWP, commits, and signals when each is done. Subsequent tasks assume the fixtures exist.

**Gate for Task 4:** `FIXTURES.md` exists, all existing `.hwpx` files are renamed to canonical names, and the human has been told what to author.

---

### Task 5: Write the golden-parity test harness (skipping all tests initially)

**Files:**
- Create: `test/test_golden_parity.rb`

- [ ] **Step 1: Write the test skeleton**

```ruby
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
    "styles_basic"      => "phase-1:charpr-inline-styles",
    "styles_nested"     => "phase-1:charpr-inline-styles",
    "headings_toc"      => "phase-1:toc-heading-mapping",
    "list_bullet"       => "phase-1:list-detection",
    "list_numbered"     => "phase-1:list-detection",
    "table_spans"       => "phase-1:html-table-fallback",
    "image_hp_legacy"   => "phase-1:legacy-hp-img",
    "footnotes"         => "phase-1:gfm-footnotes",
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

      expected_assets_dir = File.join(GOLDEN_DIR, "#{name}.assets")
      actual_assets_dir   = GoldenHelpers.tmp_assets_dir(name)
      assert_equal(
        GoldenHelpers.asset_manifest(expected_assets_dir),
        GoldenHelpers.asset_manifest(actual_assets_dir),
        "asset manifest mismatch for fixture #{name}"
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
```

- [ ] **Step 2: Run the harness**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb
```

Expected: every test either passes, skips with `phase-1:...`, or skips with `fixture not yet authored`. Zero failures.

If the existing `Hwpx2md::Document#to_markdown` raises on any currently-committed fixture, STOP and surface to the human — Phase 0 must not regress the existing gem.

- [ ] **Step 3: Commit**

```bash
git add test/test_golden_parity.rb
git commit -m "test: add golden-parity harness with phase-1 tests skipped"
```

---

### Task 6: Author goldens for Phase-0 (already-supported) fixtures

For each fixture NOT in `PHASE_1_SKIPS`, author a golden file that matches current gem output (hand-inspected against the spec). Fixtures in this set: `table_simple`, `image_hc`, `math_basic`, `hyperlink`.

**Files (per fixture):**
- Create: `test/golden/<name>.md`
- Optional create: `test/golden/<name>.assets/*.png`

- [ ] **Step 1: Dump current output for each Phase-0 fixture**

```bash
for name in table_simple image_hc math_basic hyperlink; do
  ruby -Ilib -rhwpx2md -e "puts Hwpx2md::Document.open('test/data/${name}.hwpx').to_markdown" \
    > /tmp/${name}-raw.md
done
```

- [ ] **Step 2: For each fixture, hand-audit the output against the spec**

Open `/tmp/<name>-raw.md` alongside `spec/hwpx-markdown-spec.md`. Verify:

1. LF line endings (`file /tmp/<name>-raw.md` should not say "CRLF").
2. UTF-8 without BOM (`file /tmp/<name>-raw.md | grep -v BOM`).
3. Trailing newline exactly once.
4. The content matches the spec's mapping for the constructs in the fixture.

If the current output is already spec-correct, copy `/tmp/<name>-raw.md` to `test/golden/<name>.md`. If it deviates, correct it to match the spec and document the deviation in `test/data/FIXTURES.md` (that deviation becomes a bug to fix in Phase 1).

- [ ] **Step 3: Verify final golden files**

```bash
for f in test/golden/*.md; do
  file "$f" | grep -q "UTF-8" || { echo "BAD encoding: $f"; exit 1; }
  tail -c1 "$f" | od -An -c | grep -q "\\\\n" || { echo "NO trailing LF: $f"; exit 1; }
done
```

Expected: no failures.

- [ ] **Step 4: Run the parity harness**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb
```

Expected: all Phase-0 fixtures PASS. Phase-1 fixtures skip.

- [ ] **Step 5: Commit**

```bash
git add test/golden/
git commit -m "test: add phase-0 goldens for currently-supported constructs"
```

---

### Task 7: Author Phase-1 goldens (expected output per spec)

For each fixture in `PHASE_1_SKIPS`, author a golden that describes what the spec SAYS the output should be — even though the current gem can't produce it yet.

**Files (per fixture):**
- Create: `test/golden/<name>.md`

- [ ] **Step 1: For each phase-1 fixture, construct the expected Markdown by hand**

This is where the spec is exercised. Follow the mapping table and escape rules in `spec/hwpx-markdown-spec.md`.

Example for `styles_basic.md`:

```markdown
Plain paragraph.

**Bold paragraph.**

*Italic paragraph.*

<u>Underlined paragraph.</u>

~~Struck-through paragraph.~~

Paragraph with **bold**, *italic*, <u>underlined</u>, and ~~strike~~ words.
```

Example for `headings_toc.md`:

```markdown
# Document Title

## Part One

Introductory paragraph.

### Chapter 1

Chapter content.

### Chapter 2

More content.

## Part Two

#### Deep section

Deepest content.
```

For each fixture, produce the file under `test/golden/<name>.md`.

- [ ] **Step 2: Lint the golden files**

```bash
for f in test/golden/*.md; do
  file "$f" | grep -q "UTF-8" || { echo "BAD: $f"; exit 1; }
done
```

- [ ] **Step 3: Run the parity harness**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb
```

Expected: Phase-0 fixtures still pass; Phase-1 fixtures still skip (goldens now exist but the test is gated on the skip entry, which Phase 1 will remove).

- [ ] **Step 4: Commit**

```bash
git add test/golden/
git commit -m "test: add phase-1 goldens describing spec-required output"
```

---

### Task 8: Add `golden:regenerate` and `golden:lint` Rake tasks

**Files:**
- Modify: `Rakefile`

- [ ] **Step 1: Write failing test for `golden:lint`**

Create `test/test_golden_lint.rb`:

```ruby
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
```

- [ ] **Step 2: Run the lint test and verify it passes**

```bash
bundle exec rake test TEST=test/test_golden_lint.rb
```

Expected: `3 runs, 3 assertions, 0 failures`.

If any golden fails a lint rule, fix the golden file (not the test). Then re-run.

- [ ] **Step 3: Add the `golden:regenerate` Rake task**

Append to `Rakefile`:

```ruby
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
    require "rake/testtask"
    sh "ruby -Ilib -Itest test/test_golden_lint.rb"
  end
end
```

- [ ] **Step 4: Smoke-test both tasks**

```bash
bundle exec rake golden:lint
```

Expected: passes.

`golden:regenerate` is destructive — do NOT run it unless the human says to. Document this in the task's `desc` (already done above).

- [ ] **Step 5: Commit**

```bash
git add Rakefile test/test_golden_lint.rb
git commit -m "rake: add golden:regenerate and golden:lint tasks"
```

---

### Task 9: Add the spec/golden coupling CI lint

**Files:**
- Create: `scripts/check_spec_and_golden_coupled.sh`

- [ ] **Step 1: Write the script**

Create `scripts/check_spec_and_golden_coupled.sh`:

```bash
#!/usr/bin/env bash
# Fails if a commit touches spec/hwpx-markdown-spec.md without
# touching test/golden/ (or vice versa). Runs against the PR's
# diff range.
set -euo pipefail

BASE_SHA="${1:-origin/main}"
HEAD_SHA="${2:-HEAD}"

changed=$(git diff --name-only "$BASE_SHA".."$HEAD_SHA")

touched_spec=false
touched_golden=false

while IFS= read -r f; do
  case "$f" in
    spec/hwpx-markdown-spec.md) touched_spec=true ;;
    test/golden/*)              touched_golden=true ;;
  esac
done <<< "$changed"

if $touched_spec && ! $touched_golden; then
  echo "ERROR: spec changed but no goldens updated." >&2
  exit 1
fi

if $touched_golden && ! $touched_spec; then
  echo "WARN: goldens changed but spec not updated — is this a bug fix?" >&2
  # Warning only, not a hard failure.
fi

echo "OK: spec/golden coupling check passed."
```

- [ ] **Step 2: Make it executable and smoke-test**

```bash
chmod +x scripts/check_spec_and_golden_coupled.sh
./scripts/check_spec_and_golden_coupled.sh HEAD~1 HEAD
```

Expected: prints `OK: spec/golden coupling check passed.`

- [ ] **Step 3: Commit**

```bash
git add scripts/check_spec_and_golden_coupled.sh
git commit -m "ci: enforce spec and golden files change together"
```

---

### Task 10: Final gate — run the whole test suite

**Files:**
- None.

- [ ] **Step 1: Run `rake test`**

```bash
bundle exec rake test
```

Expected:
- All pre-existing tests still pass.
- New `GoldenParityTest` passes for Phase-0 fixtures.
- New `GoldenParityTest` skips for Phase-1 fixtures with `phase-1:*` reasons.
- `GoldenLintTest` passes.
- `GoldenHelpersTest` passes.

If any pre-existing test FAILS, STOP. Phase 0 must not regress the gem.

- [ ] **Step 2: Count skips**

```bash
bundle exec rake test 2>&1 | grep -c "Skipped"
```

Expected: a count equal to the number of entries in `PHASE_1_SKIPS` plus any fixtures not yet authored. Record the number in the Phase 0 completion commit message.

- [ ] **Step 3: Run `golden:lint`**

```bash
bundle exec rake golden:lint
```

Expected: passes.

- [ ] **Step 4: Final commit closing Phase 0**

If any loose ends were fixed during the gate run, commit them:

```bash
git add -A
git commit -m "$(cat <<'EOF'
test: phase 0 complete — contract + fixtures + goldens in place

Contract codified at spec/hwpx-markdown-spec.md v1.0.0. Fixture corpus
and goldens in test/data/ and test/golden/. Phase 1 tests ship
skipped, gated on phase-1:* labels that Phase 1 un-skips.
EOF
)"
```

---

## Completion criteria for Phase 0

- `spec/hwpx-markdown-spec.md` exists with version header and all contract sections.
- `test/data/FIXTURES.md` exists and all canonical fixtures either exist or are marked `TODO` with a clear authoring checklist.
- Every existing `.hwpx` has a sibling `.md` golden.
- `test/test_golden_parity.rb` passes for Phase-0 fixtures and skips Phase-1 fixtures with `phase-1:*` labels.
- `test/test_golden_lint.rb` passes.
- `rake golden:regenerate` and `rake golden:lint` tasks exist and work.
- `scripts/check_spec_and_golden_coupled.sh` exists and passes on HEAD~1..HEAD.
- No pre-existing tests have regressed.

## What ships to Phase 1

- The `PHASE_1_SKIPS` list is Phase 1's to-do list (un-skip = implement).
- Any "deviation" notes in `FIXTURES.md` from Task 6 are Phase 1 bugs to fix.
- `apply_sqrt` base/index bug fix + `math_sqrt_indexed` golden is already set up; Phase 1 fixes the implementation.

## Open items NOT in Phase 0

- Ruby implementation of charPr parsing (Phase 1).
- Submodule setup in hwpx2md-extension (Phase 2).
- TypeScript catch-up + EqToLatex port (Phase 3).
- Cross-check CI action (Phase 4).

Plans for Phases 1–4 will be authored when Phase 0 ships.
