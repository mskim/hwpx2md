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

- **Verify the `Document.open` API before Task 5.** The harness uses
  `Hwpx2md::Document.open(path)` — confirm it exists by running
  `grep -n 'def self.open' lib/hwpx2md/document.rb` first. If the actual
  API is different (e.g. `Hwpx2md::Document.new(path)`), update every
  Ruby snippet in Tasks 5, 6, 7 before executing.
- **Fixture authoring:** each `.hwpx` fixture is a real HWP file. You cannot synthesize them programmatically without a HWP writer. The human operator will author them by hand in Hangul Word using the style names exactly as specified (`차례 제목`, `차례 1`, etc.). When a task says "author fixture," the agent should produce a checklist of what the fixture must contain and hand off to the human; the task is considered complete when the human commits the `.hwpx` file and the agent verifies the expected HWPX structure with a quick `unzip -p <fixture> Contents/section0.xml | grep …` probe.
- **Golden authoring:** goldens are hand-written to match the spec's expected output, NOT generated from current gem output (except for fixtures that exercise only already-supported constructs). This is the authoritative "what should happen" record.
- **Skipped tests:** Phase 0 ships with tests for new constructs in `skip` state. Each skip call includes a string literal `"phase-1:<construct>"` so Phase 1 can `grep skip` and un-skip by search.
- **Line endings:** all text files committed with LF. `.gitattributes`
  (authored in Task 3) locks this across platforms.
- **Fixture PII/licensing:** `test/data/*.hwpx` files are checked into
  the public repo. Keep fixture content synthetic — no real personal
  data, no third-party copyrighted text. Note this expectation in
  `FIXTURES.md` (Task 4).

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

### Task 3: Add `.gitignore` entry and `.gitattributes`

**Files:**
- Modify: `.gitignore`
- Create or modify: `.gitattributes`

- [ ] **Step 1: Append to `.gitignore`**

Ensure `.gitignore` contains:

```
tmp/
```

If the file doesn't already ignore `tmp/`, append it.

- [ ] **Step 2: Create or update `.gitattributes`**

Ensure `.gitattributes` at the repo root contains:

```
# Golden files MUST be LF-only, regardless of contributor platform.
spec/hwpx-markdown-spec.md  text eol=lf
test/golden/**/*.md         text eol=lf
# HWPX fixtures are zip archives — treat as binary.
test/data/*.hwpx            binary
```

Rationale: a contributor editing a golden on Windows would otherwise
introduce CRLF silently through git's core.autocrlf behavior, breaking
byte-exact golden comparison on CI.

- [ ] **Step 3: Commit**

```bash
git add .gitignore .gitattributes
git commit -m "chore: ignore tmp/ and lock LF line endings for goldens"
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

- [ ] **Step 5: Produce an authoring hand-off for the human operator**

After renaming, emit a concrete handoff to the human. Agents cannot
author `.hwpx` files because doing so requires running HWP/Hangul
Word. Write the handoff as a markdown block printed to stdout AND
appended to `test/data/FIXTURES.md` under a new `## Authoring
queue` section:

```markdown
## Authoring queue (for human operator)

The following fixtures need to be authored in Hangul Word. For each:
1. Open Hangul Word.
2. Apply the specified styles.
3. Save As… `.hwpx` format to `test/data/<name>.hwpx`.
4. Run `unzip -p test/data/<name>.hwpx Contents/section0.xml | head -c 2000`
   and paste into the completion note.
5. Commit and tick the box.

- [ ] styles_basic.hwpx — three paragraphs: bold, italic, underline,
      strikethrough (one each, alone).
- [ ] styles_nested.hwpx — paragraphs combining bold+italic,
      underline+bold, superscript, subscript.
- [ ] headings_toc.hwpx — one "차례 제목", two "차례 1", two "차례 2",
      one "차례 3".
- [ ] list_bullet.hwpx — flat bullet list + one nested level.
- [ ] list_numbered.hwpx — flat numbered list + one nested level.
- [ ] table_spans.hwpx — table with one colSpan=2 and one rowSpan=2.
- [ ] image_hc.hwpx — paragraph with an embedded image (modern
      hc:img form, the default on current HWP versions).
- [ ] image_hp_legacy.hwpx — same, using the legacy hp:img form (may
      require saving from an older HWP or editing the XML manually).
- [ ] footnotes.hwpx — two footnote references where id=7 is
      referenced before id=3 (or any non-numeric order).
- [ ] math_complex.hwpx — equation deliberately using syntax the
      Ruby EqToLatex converter cannot translate (forces fenced
      fallback path).
- [ ] math_sqrt_indexed.hwpx — a 3rd root of x written via Hangul
      equation editor.
- [ ] hyperlink.hwpx — one external hyperlink.
- [ ] kitchen_sink.hwpx — a single document containing one example
      of each of the above.
```

After printing, the agent stops and surfaces this list to the human.
Subsequent tasks are resilient to missing fixtures (each guards with
`test -f test/data/<name>.hwpx`), so the agent CAN proceed with
Tasks 5, 8, and 9, but Tasks 6, 7, and 10 will only pass fully once
the human has authored the required fixtures.

**Gate for Task 4:** `FIXTURES.md` exists with the authoring queue,
any existing `.hwpx` files renamed to canonical names, handoff
delivered to the human.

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
    "image_hc"          => "phase-1:asset-extraction-signature",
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

Phase-0 fixtures are fixtures that (a) the current Ruby gem can already
convert without code changes and (b) do NOT require asset extraction
(which has no Phase-0 API surface). Concrete set: `table_simple`,
`math_basic`, `hyperlink`. `image_hc` is deferred to Phase 1 because
asset-manifest comparison requires an `assets_dir:` argument to
`to_markdown` that Phase 1 adds.

This task is one commit per fixture so progress is granular.

**Files (per fixture):**
- Create: `test/golden/<name>.md`

- [ ] **Step 1: Author `test/golden/table_simple.md`**

```bash
test -f test/data/table_simple.hwpx || { echo "fixture missing — skip this step until human authors it"; exit 0; }
ruby -Ilib -rhwpx2md -e "puts Hwpx2md::Document.open('test/data/table_simple.hwpx').to_markdown" \
  > /tmp/table_simple-raw.md
```

Open `/tmp/table_simple-raw.md` alongside `spec/hwpx-markdown-spec.md`.
Verify against the spec's table section. If spec-correct, move to
`test/golden/table_simple.md`:

```bash
mv /tmp/table_simple-raw.md test/golden/table_simple.md
```

If the current gem output deviates from the spec, hand-correct the
file in place and record the deviation in `test/data/FIXTURES.md`
under a new `## Phase-0 deviations` section — these become Phase 1
bugs to fix.

Verify the golden:

```bash
grep -l $'\r' test/golden/table_simple.md && { echo "BAD: CR in golden"; exit 1; } || true
head -c3 test/golden/table_simple.md | od -An -c | grep -q '357 273 277' && { echo "BAD: BOM"; exit 1; } || true
[ "$(tail -c1 test/golden/table_simple.md | od -An -c | tr -d ' ')" = "\\n" ] || { echo "BAD: no trailing LF"; exit 1; }
```

Run the harness:

```bash
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/table_simple/"
```

Expected: PASS.

Commit:

```bash
git add test/golden/table_simple.md test/data/FIXTURES.md
git commit -m "test: add golden for table_simple (phase-0)"
```

- [ ] **Step 2: Author `test/golden/math_basic.md`**

Repeat Step 1's procedure for `math_basic`:

```bash
test -f test/data/math_basic.hwpx || { echo "fixture missing"; exit 0; }
ruby -Ilib -rhwpx2md -e "puts Hwpx2md::Document.open('test/data/math_basic.hwpx').to_markdown" > /tmp/math_basic-raw.md
# hand-audit against spec, then:
mv /tmp/math_basic-raw.md test/golden/math_basic.md
grep -l $'\r' test/golden/math_basic.md && { echo "BAD: CR"; exit 1; } || true
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/math_basic/"
git add test/golden/math_basic.md && git commit -m "test: add golden for math_basic (phase-0)"
```

- [ ] **Step 3: Author `test/golden/hyperlink.md`**

Same procedure for `hyperlink`:

```bash
test -f test/data/hyperlink.hwpx || { echo "fixture missing"; exit 0; }
ruby -Ilib -rhwpx2md -e "puts Hwpx2md::Document.open('test/data/hyperlink.hwpx').to_markdown" > /tmp/hyperlink-raw.md
mv /tmp/hyperlink-raw.md test/golden/hyperlink.md
grep -l $'\r' test/golden/hyperlink.md && { echo "BAD: CR"; exit 1; } || true
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/hyperlink/"
git add test/golden/hyperlink.md && git commit -m "test: add golden for hyperlink (phase-0)"
```

- [ ] **Step 4: Run the full parity harness**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb
```

Expected: phase-0 fixtures PASS, phase-1 fixtures SKIP with `phase-1:*`
reasons, any missing fixture SKIPS with `fixture not yet authored`.
Zero failures.

---

### Task 7: Author Phase-1 goldens (expected output per spec)

For each fixture in `PHASE_1_SKIPS`, author a golden that describes what
the spec SAYS the output should be — even though the current gem can't
produce it yet. One commit per fixture to keep the diff auditable.

**Procedure (applied to every sub-step below):**

1. Verify the fixture exists. If it doesn't, skip the sub-step with a
   note "awaiting human authoring" — do not author a golden for a
   fixture that doesn't yet have a `.hwpx` source, because you can't
   verify its structure matches what the golden claims.
2. Author `test/golden/<name>.md` by hand, following
   `spec/hwpx-markdown-spec.md` (mapping table, escape rules, whitespace
   rules, nesting order).
3. Verify no CR, no BOM, trailing LF (same checks as Task 6).
4. Run `bundle exec rake test TEST=test/test_golden_parity.rb`. The new
   golden's test should SKIP (gated on `PHASE_1_SKIPS`), not fail.
5. Commit with message `test: add phase-1 golden for <name>`.

- [ ] **Step 1: Author `styles_basic.md`**

Constructs: bold, italic, underline, strikethrough in separate paragraphs
and combined in one paragraph.

Reference shape (adjust to match actual fixture contents):

```markdown
Plain paragraph.

**Bold paragraph.**

*Italic paragraph.*

<u>Underlined paragraph.</u>

~~Struck-through paragraph.~~

Paragraph with **bold**, *italic*, <u>underlined</u>, and ~~strike~~ words.
```

- [ ] **Step 2: Author `styles_nested.md`**

Constructs: bold+italic same run, underline+bold, super/subscript. Apply
the nesting order from the spec: HTML outermost, Markdown innermost.

Reference:

```markdown
***Bold and italic together.***

<u>**Underlined and bold.**</u>

Water H<sub>2</sub>O and squared x<sup>2</sup>.

Everything: <u><sup>~~***maximum styling***~~</sup></u>.
```

- [ ] **Step 3: Author `headings_toc.md`**

Constructs: one `차례 제목`, two `차례 1`, two `차례 2`, one `차례 3`.

Reference:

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

- [ ] **Step 4: Author `list_bullet.md`**

Reference:

```markdown
- First item
- Second item
  - Nested child
  - Another nested child
- Third item
```

- [ ] **Step 5: Author `list_numbered.md`**

Reference:

```markdown
1. First
2. Second
  1. Nested first
  2. Nested second
3. Third
```

- [ ] **Step 6: Author `table_spans.md`**

Constructs: HTML `<table>` fallback because GFM pipe syntax can't express
colSpan/rowSpan.

Reference (exact content depends on fixture):

```markdown
<table>
  <tr><td colspan="2">Header spanning two columns</td><td>Third</td></tr>
  <tr><td>A</td><td rowspan="2">Spans two rows</td><td>B</td></tr>
  <tr><td>C</td><td>D</td></tr>
</table>
```

- [ ] **Step 7: Author `image_hc.md` AND its assets directory**

Constructs: modern `<hc:img>`, image asset extraction with
`<fixture>-<binItemID>.<ext>` naming.

1. Inspect the fixture:
   ```bash
   unzip -l test/data/image_hc.hwpx | grep BinData
   ```
   Note the binItemID numbers and original extensions.

2. Author `test/golden/image_hc.md` with reference-style image links:

   ```markdown
   A paragraph with an image.

   ![](image_hc.assets/image_hc-1.png)

   Trailing paragraph.
   ```

3. Create `test/golden/image_hc.assets/` and copy the expected image
   bytes from the HWPX zip:

   ```bash
   mkdir -p test/golden/image_hc.assets
   unzip -p test/data/image_hc.hwpx BinData/<original-name>.png \
     > test/golden/image_hc.assets/image_hc-1.png
   ```

   The filename `image_hc-1.png` matches the spec's scheme
   `<fixture>-<binItemID>.<ext>`. Adjust to match the actual binItemID.

4. Commit both the `.md` and the `.assets/` directory together.

- [ ] **Step 8: Author `image_hp_legacy.md` AND its assets directory**

Same procedure as Step 7 but with the legacy `<hp:img binItemIDRef>`
fixture. Output shape is identical.

- [ ] **Step 9: Author `footnotes.md`**

Constructs: two footnote refs; bodies appear at end of document in
first-reference-position order, NOT numeric id order.

Reference (for a fixture where footnote id=7 is referenced before id=3):

```markdown
First paragraph with a footnote[^7].

Second paragraph with another footnote[^3] here.

[^7]: Body of the first-referenced footnote.
[^3]: Body of the second-referenced footnote.
```

- [ ] **Step 10: Author `math_complex.md`**

Constructs: math that triggers `EqToLatex` failure → fenced fallback.

Reference:

````markdown
Before the equation.

```hwp-equation
<raw hp:script source here>
```

After the equation.
````

The raw source MUST be copied verbatim from the fixture's `hp:script`
contents. Extract it with:

```bash
unzip -p test/data/math_complex.hwpx Contents/section0.xml | \
  ruby -rnokogiri -e 'puts Nokogiri::XML($stdin).xpath("//hp:script", "hp" => "http://www.hancom.co.kr/hwpml/2011/paragraph").map(&:content)'
```

- [ ] **Step 11: Author `math_sqrt_indexed.md`**

Constructs: `\sqrt[n]{x}` base/index ordering. This golden locks in the
CORRECT LaTeX — index in brackets, base in braces.

Reference (for fixture containing 3rd root of x):

```markdown
The cube root of x: $$\sqrt[3]{x}$$.
```

Because the current Ruby `EqToLatex#apply_sqrt` has the base/index
swapped, running the Phase-0 gem against this fixture would produce
`\sqrt[x]{3}`, which does NOT match this golden. That's expected — the
test is in `PHASE_1_SKIPS` precisely because Phase 1 fixes the bug. The
golden captures what the output SHOULD be.

- [ ] **Step 12: Author `kitchen_sink.md`**

Constructs: all of the above combined into one document. This golden is
authored last because it stitches the content patterns from Steps 1–11.
Keep it small enough to hand-audit — one of each construct is enough.

- [ ] **Step 13: Run the full parity harness**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb
```

Expected: Phase-0 fixtures PASS, all Phase-1 fixtures SKIP with
`phase-1:*` reasons. Zero failures. No golden lint complaints (Task 8
will add the formal lint).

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

- [ ] **Step 2: Make it executable**

```bash
chmod +x scripts/check_spec_and_golden_coupled.sh
```

- [ ] **Step 3: Smoke-test all three branches of the script**

The script has three cases: both touched (OK), only spec touched (FAIL),
only golden touched (WARN). Exercise each in a throwaway branch so the
checks are actually proven, not just vacuously passed.

```bash
set -e
start_branch=$(git rev-parse --abbrev-ref HEAD)
start_sha=$(git rev-parse HEAD)

# Case A: only spec touched → must exit 1
git checkout -b _tmp_spec_only
echo "# test edit" >> spec/hwpx-markdown-spec.md
git add spec/hwpx-markdown-spec.md
git commit -m "tmp: spec only"
set +e
./scripts/check_spec_and_golden_coupled.sh "$start_sha" HEAD
rc=$?
set -e
[ $rc -eq 1 ] || { echo "BUG: spec-only case should fail, got exit $rc"; exit 1; }

# Case B: only golden touched → must exit 0 (warn, not fail)
git checkout "$start_branch"
git branch -D _tmp_spec_only
git checkout -b _tmp_golden_only
# pick any existing golden to touch — skip case B if none yet exist
first_golden=$(ls test/golden/*.md 2>/dev/null | head -1)
[ -n "$first_golden" ] || { echo "SKIP case B: no goldens committed yet"; git checkout "$start_branch"; git branch -D _tmp_golden_only; echo "SMOKE TEST PARTIAL (re-run after Task 6)"; exit 0; }
echo "" >> "$first_golden"
git add "$first_golden"
git commit -m "tmp: golden only"
./scripts/check_spec_and_golden_coupled.sh "$start_sha" HEAD || \
  { echo "BUG: golden-only case should warn-but-pass"; exit 1; }

# Case C: both touched → must exit 0
echo "# test edit" >> spec/hwpx-markdown-spec.md
git add spec/hwpx-markdown-spec.md
git commit -m "tmp: both"
./scripts/check_spec_and_golden_coupled.sh "$start_sha" HEAD || \
  { echo "BUG: both-touched case should pass"; exit 1; }

# Cleanup
git checkout "$start_branch"
git branch -D _tmp_golden_only
echo "SMOKE TEST PASSED"
```

Expected: final output `SMOKE TEST PASSED`. If any case fails, FIX THE
SCRIPT (not the test) — the three branches are the contract.

- [ ] **Step 4: Commit**

```bash
git add scripts/check_spec_and_golden_coupled.sh
git commit -m "ci: enforce spec and golden files change together"
```

---

### Task 10: Final gate — run the whole test suite

**Files:**
- None.

- [ ] **Step 1: Record the baseline pass count BEFORE any Phase-0 work is committed**

Find the commit immediately before the first Phase-0 commit (the one
titled `spec: add hwpx-markdown-spec v1.0.0 contract`) and run the
tests against it to lock in a baseline:

```bash
first_phase0_sha=$(git log --all --format="%H %s" | \
  grep "hwpx-markdown-spec v1.0.0 contract" | awk '{print $1}' | tail -1)
if [ -z "$first_phase0_sha" ]; then
  echo "ERROR: cannot locate first Phase-0 commit — aborting baseline capture"
  exit 1
fi
baseline_sha="${first_phase0_sha}^"

git stash --include-untracked >/dev/null 2>&1 || true
git checkout "$baseline_sha"
bundle exec rake test 2>&1 | tail -3 > /tmp/phase0-baseline.txt
git checkout -
git stash pop 2>/dev/null || true

cat /tmp/phase0-baseline.txt
[ -s /tmp/phase0-baseline.txt ] || { echo "ERROR: empty baseline capture"; exit 1; }
```

Extract the `N runs, M assertions, X failures, Y errors, Z skips` line.
That's the baseline. If the baseline file is empty, STOP — the
regression gate at Step 3 would be vacuous.

- [ ] **Step 2: Run `rake test` on the current (post-Phase-0) tree**

```bash
bundle exec rake test 2>&1 | tee /tmp/phase0-current.txt
```

Expected:
- All pre-existing tests still pass.
- New `GoldenParityTest` passes for Phase-0 fixtures (the ones with
  committed goldens, excluding `image_hc`).
- New `GoldenParityTest` skips for Phase-1 fixtures and
  missing-fixture cases.
- `GoldenLintTest` passes.
- `GoldenHelpersTest` passes.

If any pre-existing test FAILS, STOP. Phase 0 must not regress the gem.

- [ ] **Step 3: Compare baseline vs. current**

```bash
baseline_failures=$(grep -oE '[0-9]+ failures' /tmp/phase0-baseline.txt | awk '{print $1}')
current_failures=$(grep -oE '[0-9]+ failures' /tmp/phase0-current.txt | awk '{print $1}')
baseline_errors=$(grep -oE '[0-9]+ errors' /tmp/phase0-baseline.txt | awk '{print $1}')
current_errors=$(grep -oE '[0-9]+ errors' /tmp/phase0-current.txt | awk '{print $1}')

[ "$current_failures" = "$baseline_failures" ] && \
[ "$current_errors" = "$baseline_errors" ] || \
  { echo "REGRESSION: failures/errors moved from $baseline_failures/$baseline_errors to $current_failures/$current_errors"; exit 1; }
```

Expected: no regression in failures or errors.

- [ ] **Step 4: Count skips**

```bash
grep -oE '[0-9]+ skips' /tmp/phase0-current.txt
```

Expected: a count equal to the number of entries in `PHASE_1_SKIPS`
that have fixture files committed, plus any fixtures not yet authored
(which skip with `fixture not yet authored`). Record the number in the
Phase 0 completion commit message.

- [ ] **Step 5: Run `golden:lint`**

```bash
bundle exec rake golden:lint
```

Expected: passes.

- [ ] **Step 6: Final commit closing Phase 0**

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
