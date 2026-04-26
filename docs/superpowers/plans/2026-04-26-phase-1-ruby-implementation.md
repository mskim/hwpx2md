# Phase 1 — Ruby Implementation Catches Up to Spec

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make every Phase-0 golden test pass by implementing the missing HWPX→Markdown features in the Ruby gem, one fixture at a time.

**Architecture:** TDD-driven, fixture-at-a-time. Each task removes one entry from `PHASE_1_SKIPS` in `test/test_golden_parity.rb`, runs the now-unskipped test (which will fail with a specific diff), implements the minimal change to make the test pass, then commits. No big up-front refactor — opportunistic cleanup as the existing `Paragraph#to_txt` method becomes untenable.

**Tech Stack:** Ruby 3.x, nokogiri, rubyzip, minitest. No new runtime dependencies.

**Spec contract:** `spec/hwpx-markdown-spec.md` v1.0.0 (already in repo).

**Phase 0 deliverables:** 15 fixtures in `test/data/`, 15 golden files in `test/golden/` (and `test/golden/image_hc.assets/`, `test/golden/image_hp_legacy.assets/`), parity harness at `test/test_golden_parity.rb`, lint at `test/test_golden_lint.rb`, rake tasks `golden:lint` + `golden:regenerate`, CI script `scripts/check_spec_and_golden_coupled.sh`.

**Phase 1 punch list (PHASE_1_SKIPS labels currently active):**

| Label                                            | Fixture            | Type     |
| ------------------------------------------------ | ------------------ | -------- |
| `phase-0:deviation-colon-aligned-separator`      | `table_simple`     | bug fix  |
| `phase-0:deviation-single-dollar-math`           | `math_basic`       | bug fix  |
| `phase-0:deviation-hyperlink-not-implemented`    | `hyperlink`        | feature  |
| `phase-1:charpr-inline-styles`                   | `styles_basic`     | feature  |
| `phase-1:charpr-inline-styles`                   | `styles_nested`    | feature  |
| `phase-1:toc-heading-mapping`                    | `headings_toc`     | feature  |
| `phase-1:list-detection`                         | `list_bullet`      | feature  |
| `phase-1:list-detection`                         | `list_numbered`    | feature  |
| `phase-1:html-table-fallback`                    | `table_spans`      | feature  |
| `phase-1:asset-extraction-signature`             | `image_hc`         | feature  |
| `phase-1:legacy-hp-img`                          | `image_hp_legacy`  | feature  |
| `phase-1:gfm-footnotes`                          | `footnotes`        | feature  |
| `phase-1:math-fallback`                          | `math_complex`     | feature  |
| `phase-1:sqrt-index-order`                       | `math_sqrt_indexed`| bug fix  |
| `phase-1:all-above`                              | `kitchen_sink`     | integration |

15 entries total. 15 commits expected (one per fixture) plus optional refactor commits as the code evolves.

---

## File Structure

### Modified

| Path                                            | Change |
| ----------------------------------------------- | ------ |
| `lib/eq_to_latex/converter.rb`                  | `convert(dollar_sign: ..., wrap: :inline\|:display)` signature; fix `apply_sqrt` regex producing `\sqrt {[3]} {x}` instead of `\sqrt[3]{x}` |
| `lib/hwpx2md/containers/text_run.rb`            | Real `parse_formatting` reading `charPrIDRef`; nesting-aware `to_markdown` |
| `lib/hwpx2md/containers/paragraph.rb`           | Heading detection, list detection, escape rules, hyperlink rendering, footnote queue, math `$$` wrapping, fenced-fallback path |
| `lib/hwpx2md/containers/table.rb`               | Separator `---` (no colons) for default alignment; HTML `<table>` fallback when any cell has `colSpan>1` or `rowSpan>1` |
| `lib/hwpx2md/containers/table_cell.rb`          | `<br>` for `hp:lineBreak` inside cells; pipe escaping |
| `lib/hwpx2md/containers/image_node.rb`          | Both `hc:img/binaryItemIDRef` and `hp:img/binItemIDRef`; filename scheme `<fixture>-<binItemID>.<ext>` |
| `lib/hwpx2md/document.rb`                       | `to_markdown(assets_dir: nil)` signature; build charPr lookup table at load; build style-name lookup; document-level footnote collection |
| `test/test_golden_parity.rb`                    | Remove entries from `PHASE_1_SKIPS` as each task ships |

### Created

| Path                                            | Purpose |
| ----------------------------------------------- | ------- |
| `lib/hwpx2md/charpr_table.rb`                   | Build `charPrIDRef → {bold, italic, underline, strikethrough, supscript, subscript}` lookup from `header.xml` |
| `lib/hwpx2md/style_table.rb`                    | Build `styleIDRef → style_name` lookup from `header.xml` |
| `lib/hwpx2md/markdown/escaper.rb`               | Centralized escape-rule application per spec |

### Not touched

- `spec/hwpx-markdown-spec.md` (the contract is fixed)
- `test/golden/*` (the goldens are the contract)
- `test/data/*.hwpx` (the fixtures are the contract)
- `docs/superpowers/specs/2026-04-24-hwpx2md-parity-design.md`

---

## Important implementation notes

- **Working directory:** all subagents work in `/Users/mskim/Development/wehanglul/hwpx2md-phase-1` on branch `feat/phase-1-ruby-implementation`. Never touch sibling checkouts at `hwpx2md/` or `hwpx2md-phase-0/`.
- **TDD shape per task:** (1) verify the fixture currently skips, (2) remove its `PHASE_1_SKIPS` entry, (3) run the test and confirm it fails with a specific diff, (4) implement, (5) run the test and confirm it passes, (6) confirm no regression by running the whole parity harness, (7) commit.
- **Pre-existing test failures:** the broader suite has 12 pre-existing failures + 15 errors (CLI tests + db_export tests, unrelated to parity work). Run `bundle exec rake test TEST=test/test_golden_parity.rb` only — do NOT run the whole `rake test` and try to fix unrelated failures.
- **Spec is the contract:** if implementing a feature reveals an ambiguity or contradiction in the spec, STOP and surface to the controller. Do not "fix" the spec or the golden silently.
- **Read existing code before writing:** `lib/hwpx2md/containers/paragraph.rb` has a 60-line `to_txt` method with regex hacks. Add to it minimally; don't rewrite. If a method grows past ~120 lines, propose an extraction in your task report and let the controller decide.
- **Charset:** all text emitted MUST be UTF-8 without BOM, with LF line endings. The harness compares byte-for-byte.

---

## Tasks

### Task 1: Math wrapping `$...$` → `$$...$$`

**Why:** spec says `hp:equation/hp:script` → `$$<latex>$$`. Current `EqToLatex::Converter#convert` defaults to single `$`. Affects 3 fixtures but un-skips only `math_basic` (the others are gated on additional issues).

**Files:**
- Modify: `lib/eq_to_latex/converter.rb` (the `convert` method)
- Modify: `lib/hwpx2md/containers/paragraph.rb` (the `eq2latex` call site)
- Modify: `test/test_golden_parity.rb` (remove `math_basic` from `PHASE_1_SKIPS`)

- [ ] **Step 1: Confirm current skip state**

```bash
cd /Users/mskim/Development/wehanglul/hwpx2md-phase-1
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/math_basic/" 2>&1 | tail -3
```

Expected: `1 runs, 0 assertions, 0 failures, 0 errors, 1 skips` (skipped with `phase-0:deviation-single-dollar-math`).

- [ ] **Step 2: Remove `math_basic` from `PHASE_1_SKIPS`**

Edit `test/test_golden_parity.rb`. In the `PHASE_1_SKIPS` dictionary, delete the line:

```ruby
"math_basic"        => "phase-0:deviation-single-dollar-math",
```

- [ ] **Step 3: Run the test — confirm it FAILS**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/math_basic/" 2>&1 | tail -10
```

Expected: FAIL. The diff should show `$<latex>$` actual vs `$$<latex>$$` expected.

- [ ] **Step 4: Add a flag to `EqToLatex::Converter#convert` for display-style wrapping**

In `lib/eq_to_latex/converter.rb`, change the `convert` method's default and add a `wrap:` keyword:

```ruby
def convert(script, dollar_sign: true, display_mode: false, wrap: :inline)
  result = @processor.pre_process(script)
  result = apply_keyword_commands(result)
  result = apply_unary_commands(result)
  result = apply_block_commands(result)
  result = apply_sqrt(result)
  result = apply_fractions(result)
  result = apply_symbol_replacements(result)
  result = apply_displaystyle(result) if display_mode
  result = @processor.post_process(result)

  case wrap
  when :display then "$$#{result}$$"
  when :inline  then dollar_sign ? "$#{result}$" : result
  when :none    then result
  else raise ArgumentError, "unknown wrap mode: #{wrap.inspect}"
  end
end
```

Keep `dollar_sign:` for backward compatibility with any caller that still uses it.

- [ ] **Step 5: Update `Paragraph#eq2latex` to request display wrapping**

In `lib/hwpx2md/containers/paragraph.rb`, change the call site:

```ruby
def eq2latex(eq_string)
  EqToLatex::Converter.new.convert(eq_string, wrap: :display)
end
```

- [ ] **Step 6: Run the test — confirm it PASSES**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/math_basic/" 2>&1 | tail -3
```

Expected: `1 runs, N assertions, 0 failures, 0 errors, 0 skips`.

- [ ] **Step 7: Run the full parity harness to check for regressions**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb 2>&1 | tail -3
```

Expected: skips drop by 1 (from 15 to 14), failures stay at 0.

- [ ] **Step 8: Commit**

```bash
git add lib/eq_to_latex/converter.rb lib/hwpx2md/containers/paragraph.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
feat: wrap math equations in display-style $$...$$ per spec

The spec maps hp:equation/hp:script → $$<latex>$$. EqToLatex::Converter
now accepts a wrap: keyword (:display | :inline | :none); Paragraph#
eq2latex requests :display. Un-skip math_basic in PHASE_1_SKIPS — the
golden was already authored against the spec.
EOF
)"
```

---

### Task 2: Fix `apply_sqrt` to emit `\sqrt[index]{base}`

**Why:** current output is `\sqrt {[3]} {x}` (brackets nested inside the first brace group). Expected per spec/golden is `\sqrt[3]{x}` for cube root of x. The fixture's golden is `$$\sqrt[3]{x}$$`.

**Files:**
- Modify: `lib/eq_to_latex/converter.rb` (the `apply_sqrt` method)
- Modify: `test/test_golden_parity.rb` (remove `math_sqrt_indexed`)

- [ ] **Step 1: Confirm current skip state**

```bash
cd /Users/mskim/Development/wehanglul/hwpx2md-phase-1
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/math_sqrt_indexed/" 2>&1 | tail -3
```

Expected: 1 skip with `phase-1:sqrt-index-order`.

- [ ] **Step 2: Remove `math_sqrt_indexed` from `PHASE_1_SKIPS`**

In `test/test_golden_parity.rb`, delete the entry.

- [ ] **Step 3: Run — confirm FAIL with brace nesting bug**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/math_sqrt_indexed/" 2>&1 | tail -10
```

Expected diff: actual contains `$$\rm \sqrt {[3]} {x}$$` or similar; expected contains `$$\sqrt[3]{x}$$`.

- [ ] **Step 4: Inspect the buggy method**

`lib/eq_to_latex/converter.rb`, the `apply_sqrt` method. The pattern matches `sqrt A of B` and the replacement is currently:

```ruby
replacement = if index_term
                " \\sqrt [#{base_term}]{#{index_term}} "
              else
                " \\sqrt {#{base_term}} "
              end
```

Two problems:
1. The Hangul source `root 3 of x` makes A=3, B=x. The Ruby variable naming is confusing: `match["base"]` actually holds the *index* (`3`) and `match["index"]` holds the *base/radicand* (`x`). LaTeX wants `\sqrt[index]{base}` where index is in `[]` and base in `{}`. The current emit has these swapped *and* has spaces around `[` that get later wrapped in braces by post-processing.

2. Whitespace around `[` is interpreted by post-processing as a token boundary, so the brackets get wrapped: `[3]` → `{[3]}`. Either remove the whitespace or use a different escape.

- [ ] **Step 5: Rewrite the `apply_sqrt` substitution**

Replace the `replacement = if index_term ... end` block with:

```ruby
replacement = if index_term
                # Pattern is "sqrt A of B" → \sqrt[A]{B}
                # The regex captures A as match["base"] and B as match["index"]
                # but those names refer to the source positions, not LaTeX semantics.
                # In LaTeX, the bracketed value is the index (root degree) and the
                # braced value is the radicand (base). So source A → LaTeX index,
                # source B → LaTeX radicand.
                "\\sqrt[#{base_term}]{#{index_term}}"
              else
                "\\sqrt{#{base_term}}"
              end
```

Note: no leading/trailing spaces; brackets and braces emitted directly without space gaps.

- [ ] **Step 6: Run the test — confirm it PASSES**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/math_sqrt_indexed/" 2>&1 | tail -3
```

Expected: PASS.

- [ ] **Step 7: Run full parity harness**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb 2>&1 | tail -3
```

Expected: skips drop by 1, no new failures.

- [ ] **Step 8: Commit**

```bash
git add lib/eq_to_latex/converter.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
fix(eq_to_latex): emit \sqrt[index]{base} without space-induced brace wrap

apply_sqrt was emitting "\sqrt [3] {x}" with whitespace around the
brackets, which post-processing wrapped into braces, producing
"\sqrt {[3]} {x}". Drop the whitespace and emit "\sqrt[3]{x}" directly.
Un-skip math_sqrt_indexed.
EOF
)"
```

---

### Task 3: Math fenced fallback when EqToLatex raises

**Why:** spec says equations whose `EqToLatex` conversion fails should fall back to `\`\`\`hwp-equation\n<raw>\n\`\`\``. The `math_complex` fixture has equations the converter currently CAN translate (LIM, INT, nested fractions), so this task locks in the fallback path for future failures.

But wait — the implementer note in Phase 0 said `math_complex` actually converts successfully. Need to verify whether the golden expects the converter output OR the fenced fallback. Read the golden first.

**Files:**
- Modify: `lib/hwpx2md/containers/paragraph.rb`
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: Read the golden to determine expected behavior**

```bash
cd /Users/mskim/Development/wehanglul/hwpx2md-phase-1
cat test/golden/math_complex.md
```

Look for `$$...$$` blocks (converter succeeded) vs `\`\`\`hwp-equation\n...\n\`\`\`` blocks (fallback used). The golden authored in Phase 0 should reflect what the spec REQUIRES, but the implementer noted the converter works — verify which form the golden uses.

- [ ] **Step 2: Confirm current skip and run unskipped**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/math_complex/" 2>&1 | tail -3
```

Expected: 1 skip with `phase-1:math-fallback`.

Remove `math_complex` from `PHASE_1_SKIPS` in `test/test_golden_parity.rb`. Re-run:

```bash
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/math_complex/" 2>&1 | tail -10
```

Inspect the diff. Three possible outcomes:
- (a) PASS: the golden uses `$$...$$` and the converter (with Task 1's fix) already produces matching output. No code changes needed; just commit the un-skip.
- (b) FAIL with current converter output close to golden but missing `$$...$$`: Task 1 should have fixed this; investigate.
- (c) FAIL because the golden expects the fenced fallback: implement the fallback.

- [ ] **Step 3 (only if outcome (c)): Implement fenced fallback**

In `lib/hwpx2md/containers/paragraph.rb`, wrap the `eq2latex` call:

```ruby
def eq2latex_or_fallback(eq_string)
  EqToLatex::Converter.new.convert(eq_string, wrap: :display)
rescue StandardError => e
  warn "EqToLatex failed for script: #{e.message}"
  "```hwp-equation\n#{eq_string}\n```"
end
```

Replace the existing `eq2latex(run_node.content)` call with `eq2latex_or_fallback(run_node.content)`.

The fenced block is its own paragraph (no extra wrapping). Note: the leading/trailing newlines may need adjustment per the existing `to_txt` flow — verify by running and comparing diff.

- [ ] **Step 4: Run, confirm PASS**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/math_complex/" 2>&1 | tail -3
```

- [ ] **Step 5: Run full parity harness**

- [ ] **Step 6: Commit**

```bash
git add lib/hwpx2md/containers/paragraph.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
feat: math fenced fallback when EqToLatex conversion fails

Per spec: equations the converter cannot translate emit a fenced
hwp-equation code block with the raw script content. Wraps the
EqToLatex call in rescue; passes through StandardError as the
fallback trigger. Un-skip math_complex.
EOF
)"
```

If outcome (a) (no code changes), commit only the `PHASE_1_SKIPS` removal:

```bash
git add test/test_golden_parity.rb
git commit -m "test: un-skip math_complex (golden already passes after \$\$ fix)"
```

---

### Task 4: Table separator — drop the colons for default alignment

**Why:** current `Table#alignment_separator` emits `:---` (explicit left-align) for cells without an alignment override. Spec says default left-align uses `---` (no colons).

**Files:**
- Modify: `lib/hwpx2md/containers/table.rb`
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: Confirm skip + un-skip**

Confirm `table_simple` skips with `phase-0:deviation-colon-aligned-separator`. Remove from `PHASE_1_SKIPS`.

- [ ] **Step 2: Run, observe FAIL with colon diff**

- [ ] **Step 3: Fix the separator default**

In `lib/hwpx2md/containers/table.rb`, the `to_markdown` method has this block:

```ruby
if has_header?
  table_rows.insert(1, alignment_separator)
else
  separator = "|" + ([":---"] * column_count).join("|") + "|"
  table_rows.insert(1, separator)
end
```

Change `:---` to `---` (the default branch). Also fix `alignment_separator`'s `else` branch (currently returns `:---` for left/default — should return `---`):

```ruby
def alignment_separator
  alignments = column_alignments
  return "" if alignments.empty?

  separators = alignments.map do |align|
    case align
    when 'center' then ':---:'
    when 'right'  then '---:'
    else               '---'   # left or default — no colons per spec
    end
  end

  "|#{separators.join('|')}|"
end
```

Same change in the `to_markdown` `else` branch:

```ruby
separator = "|" + (["---"] * column_count).join("|") + "|"
```

- [ ] **Step 4: Run, confirm PASS**

- [ ] **Step 5: Run full parity harness**

- [ ] **Step 6: Commit**

```bash
git add lib/hwpx2md/containers/table.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
fix(table): emit "---" for default-aligned columns instead of ":---"

GFM convention is that no colons in the separator means default
(left) alignment. The spec mandates this. Both alignment_separator
and the no-header fallback in to_markdown updated. Un-skip
table_simple.
EOF
)"
```

---

### Task 5: HTML `<table>` fallback for cells with `colSpan>1` or `rowSpan>1`

**Why:** GFM pipe tables can't express spans. Spec: any table with `colSpan>1` or `rowSpan>1` falls back to HTML `<table>` with `colspan` / `rowspan` attrs.

**Files:**
- Modify: `lib/hwpx2md/containers/table.rb` (add fallback method)
- Modify: `lib/hwpx2md/containers/table_cell.rb` (read span attrs, emit HTML)
- Possibly modify: `lib/hwpx2md/containers/table_row.rb`
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: Read fixture XML to understand the spans**

```bash
unzip -p test/data/table_spans.hwpx Contents/section0.xml | grep -oE 'colSpan="[0-9]+"|rowSpan="[0-9]+"|hp:cellAddr [^>]*' | head -20
```

Confirms: 1 cell with `colSpan="2"`, 1 cell with `rowSpan="2"`, others with `1`.

Read the golden:

```bash
cat test/golden/table_spans.md
```

The golden uses HTML `<table>` with `colspan` and `rowspan` attrs.

- [ ] **Step 2: Un-skip**

Remove `table_spans` from `PHASE_1_SKIPS`. Run, confirm FAIL.

- [ ] **Step 3: Add `Table#has_spans?` predicate**

In `lib/hwpx2md/containers/table.rb`:

```ruby
def has_spans?
  @node.xpath('.//hp:tc').any? do |tc|
    (tc['colSpan'].to_i > 1) || (tc['rowSpan'].to_i > 1)
  end
end
```

- [ ] **Step 4: Add `Table#to_html_table` fallback**

```ruby
def to_html_table
  html = +"<table>\n"
  rows.each do |row|
    html << "  <tr>\n"
    row.cells.each do |cell|
      next if cell.merged?  # absorbed into a parent merge — skip
      attrs = +""
      attrs << %( colspan="#{cell.col_span}") if cell.col_span > 1
      attrs << %( rowspan="#{cell.row_span}") if cell.row_span > 1
      content = cell.html_content  # plain text or simple inline; no nested tables
      html << "    <td#{attrs}>#{content}</td>\n"
    end
    html << "  </tr>\n"
  end
  html << "</table>\n"
  html
end
```

Make `to_markdown` dispatch:

```ruby
def to_markdown
  return '' if rows.empty?
  return to_html_table if has_spans?

  # ... existing GFM pipe-table code ...
end
```

- [ ] **Step 5: Add cell helpers**

In `lib/hwpx2md/containers/table_cell.rb` (read it first to see existing structure):

```ruby
def col_span
  @node['colSpan']&.to_i || 1
end

def row_span
  @node['rowSpan']&.to_i || 1
end

def merged?
  @node['merged'] == '1'
end

def html_content
  # Strip leading/trailing whitespace, escape HTML special chars
  text = to_markdown_content_or_text  # whatever existing method emits cell text
  text.strip.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;')
end
```

Adapt method names to what `table_cell.rb` actually has — read the file first.

- [ ] **Step 6: Run, confirm PASS**

If the diff fails on whitespace (e.g., trailing newlines, indentation), align the `<table>` output formatting to the golden byte-for-byte.

- [ ] **Step 7: Run full parity harness**

- [ ] **Step 8: Commit**

```bash
git add lib/hwpx2md/containers/table.rb lib/hwpx2md/containers/table_cell.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
feat(table): HTML fallback for cells with colSpan>1 or rowSpan>1

GFM pipe tables cannot express column/row spans. Per spec, any table
containing a cell with colSpan>1 or rowSpan>1 emits as HTML <table>
with colspan/rowspan attributes; merged neighbor cells are skipped.
Un-skip table_spans.
EOF
)"
```

---

### Task 6: Build the charPr lookup table

**Why:** all character-styling tasks depend on a `charPrIDRef` → `{bold, italic, underline, strikethrough, supscript, subscript}` lookup. Build it once at Document load time and pass through.

**Files:**
- Create: `lib/hwpx2md/charpr_table.rb`
- Modify: `lib/hwpx2md/document.rb` (build and expose the table)
- Test: `test/test_charpr_table.rb`

This task makes NO fixture pass on its own — it's infrastructure for Tasks 7 and 8. The harness skip count stays unchanged after this task.

- [ ] **Step 1: Write the failing test**

`test/test_charpr_table.rb`:

```ruby
# frozen_string_literal: true

require "test_helper"
require "hwpx2md/charpr_table"
require "nokogiri"

class CharPrTableTest < Minitest::Test
  HEADER_NS = {
    "hh" => "http://www.hancom.co.kr/hwpml/2011/head"
  }.freeze

  def parse(xml)
    doc = Nokogiri::XML(xml)
    Hwpx2md::CharPrTable.from_header(doc)
  end

  def test_empty_header_returns_empty_table
    table = parse('<hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head"/>')
    assert_equal({}, table.flags)
  end

  def test_bold_flag_picked_up
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head">
        <hh:charProperties itemCnt="1">
          <hh:charPr id="0"><hh:bold/></hh:charPr>
        </hh:charProperties>
      </hh:head>
    XML
    table = parse(xml)
    assert table.flags["0"][:bold]
    refute table.flags["0"][:italic]
  end

  def test_all_flags_picked_up
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head">
        <hh:charProperties itemCnt="1">
          <hh:charPr id="5">
            <hh:bold/>
            <hh:italic/>
            <hh:underline type="SOLID"/>
            <hh:strikeout type="SOLID"/>
            <hh:supscript/>
          </hh:charPr>
        </hh:charProperties>
      </hh:head>
    XML
    table = parse(xml)
    flags = table.flags["5"]
    assert flags[:bold]
    assert flags[:italic]
    assert flags[:underline]
    assert flags[:strikethrough]
    assert flags[:supscript]
    refute flags[:subscript]
  end

  def test_underline_NONE_treated_as_no_underline
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head">
        <hh:charProperties itemCnt="1">
          <hh:charPr id="0"><hh:underline type="NONE"/></hh:charPr>
        </hh:charProperties>
      </hh:head>
    XML
    table = parse(xml)
    refute table.flags["0"][:underline]
  end

  def test_lookup_unknown_id_returns_default_blank_flags
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head"/>
    XML
    table = parse(xml)
    flags = table.lookup("999")
    refute flags[:bold]
    refute flags[:italic]
  end
end
```

- [ ] **Step 2: Run, confirm FAIL with `LoadError` or `NameError`**

```bash
ruby -Ilib -Itest test/test_charpr_table.rb
```

- [ ] **Step 3: Implement `Hwpx2md::CharPrTable`**

Create `lib/hwpx2md/charpr_table.rb`:

```ruby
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
      f[:strikethrough] = !s.nil? && s["type"] != "NONE"
      f[:supscript]     = !node.at_xpath("hh:supscript", NS).nil?
      f[:subscript]     = !node.at_xpath("hh:subscript", NS).nil?
      f
    end
  end
end
```

- [ ] **Step 4: Run tests, confirm PASS**

```bash
ruby -Ilib -Itest test/test_charpr_table.rb
```

Expected: all 5 tests pass.

- [ ] **Step 5: Wire into `Document`**

In `lib/hwpx2md/document.rb`, add to `initialize` (after `load_header`):

```ruby
@charpr_table = CharPrTable.from_header(@header_doc) if @header_doc
```

Add `attr_reader :charpr_table`. Add `require "hwpx2md/charpr_table"` at the top.

Pass it through to paragraphs in `document_properties`:

```ruby
def document_properties
  {
    font_size: font_size,
    charpr_table: @charpr_table,
  }
end
```

- [ ] **Step 6: Run the existing test suite — confirm no regression**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb 2>&1 | tail -3
```

Skip count should be unchanged (still has 14 entries after Task 1 + Task 2; this task adds infra without un-skipping).

Actually wait — be precise about the running count. After Task 1 (`math_basic` un-skipped) and Task 2 (`math_sqrt_indexed` un-skipped) and Task 3 (`math_complex` un-skipped) and Task 4 (`table_simple` un-skipped) and Task 5 (`table_spans` un-skipped), the skip count is `15 - 5 = 10` going into Task 6. Task 6 doesn't change that.

- [ ] **Step 7: Commit**

```bash
git add lib/hwpx2md/charpr_table.rb test/test_charpr_table.rb lib/hwpx2md/document.rb
git commit -m "$(cat <<'EOF'
feat: add CharPrTable for charPrIDRef → style-flags lookup

Parses hh:charPr definitions out of header.xml at Document load time
and exposes a lookup table keyed by charPrIDRef. Returns a frozen
{bold, italic, underline, strikethrough, supscript, subscript} hash
per id, with DEFAULT_FLAGS for unknown ids. Underline/strikeout with
type="NONE" are treated as off. Used by Tasks 7-8 for inline style
rendering.
EOF
)"
```

---

### Task 7: Inline character styles (bold / italic / underline / strikethrough)

**Why:** un-skips `styles_basic`. The golden uses `**bold**`, `*italic*`, `<u>...</u>`, `~~...~~`. Each run reads its `charPrIDRef`, looks up the flags via `CharPrTable`, and wraps text accordingly.

**Escape-rules ordering check (do this BEFORE Step 1):**

Task 16 implements text escape rules and is sequenced after this task. That ordering is fine ONLY if no current fixture's run text contains a Markdown special character (`*`, `_`, `[`, `]`, `<`, `~`, `` ` ``, `\`). If any does, this task's wrapping would coincidentally pass for that fixture even though escaping is missing — and Task 16 would then break it. Verify before proceeding:

```bash
cd /Users/mskim/Development/wehanglul/hwpx2md-phase-1
for f in test/data/*.hwpx; do
  unzip -p "$f" Contents/section0.xml 2>/dev/null | \
    grep -oE '<hp:t[^>]*>[^<]*' | \
    grep -E '[\*_`\[\]<>~\\]' && echo "FOUND special chars in $f"
done
```

If any fixture contains run text with Markdown special chars, STOP and surface to controller — Task 16 must move ahead of this task. As of plan-write time, all fixtures contain plain ASCII / Hangul text only, so this check should produce zero hits.

**Files:**
- Modify: `lib/hwpx2md/containers/paragraph.rb` (or text_run.rb if cleanly possible)
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: Read the golden**

```bash
cat test/golden/styles_basic.md
```

Note exact markdown: which words are wrapped, what nesting (this is Task 7's "no nesting" case; combined nesting is Task 8).

- [ ] **Step 2: Un-skip and run, observe FAIL**

- [ ] **Step 3: Implement run-level styling in `Paragraph#to_txt`**

The current `Paragraph#to_txt` iterates `hp:run` nodes and concatenates their text content directly. Modify the inner block where `run_node.name == 't'` to:

```ruby
elsif run_node.name == 't'
  raw_text = run_node.content
  styled_text = wrap_with_charpr_styling(raw_text, para_run)
  @para_text += styled_text
```

`para_run` is the `hp:run` element being iterated. Add a helper method:

```ruby
def wrap_with_charpr_styling(text, run_node)
  charpr_table = @document_properties[:charpr_table]
  return text unless charpr_table

  charpr_id = run_node["charPrIDRef"]
  flags = charpr_table.lookup(charpr_id)

  # Phase 1 Task 7: bold, italic, underline, strikethrough only
  # (sup/sub + nesting is Task 8)
  out = text
  out = "***#{out}***" if flags[:bold] && flags[:italic]
  out = "**#{out}**"   if flags[:bold] && !flags[:italic]
  out = "*#{out}*"     if flags[:italic] && !flags[:bold]
  out = "~~#{out}~~"   if flags[:strikethrough]
  out = "<u>#{out}</u>" if flags[:underline]
  out
end
```

This applies the basic flag combinations (bold, italic, bold+italic, underline, strikethrough). Sup/sub and full nesting come in Task 8.

- [ ] **Step 4: Run, confirm PASS**

If the diff shows extra wrapping (e.g., empty runs getting wrapped with `**`), guard with `text.strip.empty? ? text : wrapped`.

- [ ] **Step 5: Run full parity harness**

Skip count drops by 1.

- [ ] **Step 6: Commit**

```bash
git add lib/hwpx2md/containers/paragraph.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
feat: inline character styling via charPrIDRef → CharPrTable lookup

Each hp:run reads its charPrIDRef, looks up the bold/italic/underline/
strikethrough flags, and wraps the run's text with **/*/<u>/~~. Bold+
italic combine as ***. This handles the "single-flag and dual flag"
cases; sup/sub + full nesting comes in Task 8. Un-skip styles_basic.
EOF
)"
```

---

### Task 8: Sup/sub + full nesting order

**Why:** un-skips `styles_nested`. The golden uses `<sup>`, `<sub>`, and the maximum-styling case `<u><sup>~~***maximum styling***~~</sup></u>` per the spec's nesting rules.

**Files:**
- Modify: `lib/hwpx2md/containers/paragraph.rb` (the `wrap_with_charpr_styling` helper from Task 7)
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: Un-skip, run, observe FAIL**

- [ ] **Step 2: Rewrite `wrap_with_charpr_styling` for full nesting**

```ruby
def wrap_with_charpr_styling(text, run_node)
  charpr_table = @document_properties[:charpr_table]
  return text unless charpr_table
  return text if text.empty?

  charpr_id = run_node["charPrIDRef"]
  flags = charpr_table.lookup(charpr_id)

  # Spec nesting order (innermost to outermost): bold/italic → strike →
  # sup/sub → underline. HTML wraps Markdown so emphasis delimiters
  # never sit adjacent to HTML tags.
  out = text
  if flags[:bold] && flags[:italic]
    out = "***#{out}***"
  elsif flags[:bold]
    out = "**#{out}**"
  elsif flags[:italic]
    out = "*#{out}*"
  end
  out = "~~#{out}~~"  if flags[:strikethrough]
  out = "<sup>#{out}</sup>" if flags[:supscript]
  out = "<sub>#{out}</sub>" if flags[:subscript]
  out = "<u>#{out}</u>" if flags[:underline]
  out
end
```

- [ ] **Step 3: Run, confirm PASS**

- [ ] **Step 4: Run full parity harness**

- [ ] **Step 5: Commit**

```bash
git add lib/hwpx2md/containers/paragraph.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
feat: full charPr nesting (sup, sub, all-flags combined)

Extend wrap_with_charpr_styling to handle hh:supscript / hh:subscript
and to apply the spec's outer-to-inner nesting order: <u> outermost,
then <sup>/<sub>, then ~~, then ***. HTML wraps Markdown so emphasis
delimiters never abut HTML tags. Un-skip styles_nested.
EOF
)"
```

---

### Task 9: TOC heading detection

**Why:** un-skips `headings_toc`. Map the four canonical 차례 styles to `#`..`####`.

**Files:**
- Create: `lib/hwpx2md/style_table.rb` (style-id → style-name lookup)
- Modify: `lib/hwpx2md/document.rb` (build the table)
- Modify: `lib/hwpx2md/containers/paragraph.rb` (heading detection in `to_txt`)
- Test: `test/test_style_table.rb`
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: TDD `StyleTable`**

`test/test_style_table.rb` (mirror the CharPrTable test pattern):

```ruby
# frozen_string_literal: true

require "test_helper"
require "hwpx2md/style_table"
require "nokogiri"

class StyleTableTest < Minitest::Test
  NS = { "hh" => "http://www.hancom.co.kr/hwpml/2011/head" }.freeze

  def test_lookup_known_id
    xml = <<~XML
      <hh:head xmlns:hh="http://www.hancom.co.kr/hwpml/2011/head">
        <hh:styles itemCnt="2">
          <hh:style id="17" type="PARA" name="차례 제목"/>
          <hh:style id="18" type="PARA" name="차례 1"/>
        </hh:styles>
      </hh:head>
    XML
    table = Hwpx2md::StyleTable.from_header(Nokogiri::XML(xml))
    assert_equal "차례 제목", table.name_for("17")
    assert_equal "차례 1", table.name_for("18")
    assert_nil table.name_for("999")
  end
end
```

Implement in `lib/hwpx2md/style_table.rb`:

```ruby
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
```

Wire into `Document#initialize` similar to CharPrTable. Pass through `document_properties[:style_table]`.

- [ ] **Step 2: Add heading detection to `Paragraph#to_txt`**

At the very start of `to_txt`, before any iteration:

```ruby
def to_txt(_document)
  # Heading detection: if the paragraph's styleIDRef maps to a TOC
  # style, emit the paragraph as a Markdown heading.
  style_id = @node["styleIDRef"]
  if (level = @document_properties[:style_table]&.heading_level_for(style_id))
    text = @node.xpath(".//hp:t").map(&:content).join.strip
    return "#{"#" * level} #{text}\n"
  end

  # ... existing logic ...
end
```

- [ ] **Step 3: Un-skip headings_toc, run, fix any whitespace mismatches**

- [ ] **Step 4: Run full parity harness**

- [ ] **Step 5: Commit**

```bash
git add lib/hwpx2md/style_table.rb test/test_style_table.rb lib/hwpx2md/document.rb lib/hwpx2md/containers/paragraph.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
feat: TOC-style paragraph → Markdown heading mapping

Add StyleTable to look up style names from styleIDRef. Map the four
canonical Korean TOC styles (차례 제목, 차례 1..3) to # / ## / ### / 
####. Detection happens at the top of Paragraph#to_txt; non-TOC
paragraphs fall through to the existing run-iteration logic.
Un-skip headings_toc.
EOF
)"
```

---

### Task 10: Bullet list detection

**Why:** un-skips `list_bullet`. Per the FIXTURES.md note, this fixture is a flat 5-item bullet list — no nesting (HWP's simple 글머리표 has no level concept).

**Files:**
- Modify: `lib/hwpx2md/containers/paragraph.rb`
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: Inspect fixture for the list-marker reference**

The earlier probe showed `hh:bullet` and `hh:numbering` definitions exist in the header, and all 5 paragraphs use `paraPrIDRef="20"`. Inspect the `hh:paraPr id="20"` definition:

```bash
unzip -p test/data/list_bullet.hwpx Contents/header.xml | tr '<' '\n' | grep -A1 'hh:paraPr id="20"'
```

You may find a child element like `<hh:heading type="BULLET"/>` or a `headingType` attribute. Find the precise marker.

- [ ] **Step 2: Un-skip, run, observe FAIL**

- [ ] **Step 3: Detect bullet paragraphs**

Add to `Paragraph#to_txt` (after heading detection but before run iteration):

```ruby
# List detection — bullet lists.
para_pr_id = @node["paraPrIDRef"]
if (kind = list_kind_for_para_pr(para_pr_id)) == :bullet
  text = run_text_only.strip
  return "- #{text}\n"
end
```

Where `list_kind_for_para_pr` reads from a small helper that looks up the paragraph property and returns `:bullet`, `:numbered`, or `nil`:

```ruby
def list_kind_for_para_pr(para_pr_id)
  return nil unless para_pr_id
  para_pr_node = header_doc&.at_xpath(
    "//hh:paraPr[@id='#{para_pr_id}']",
    "hh" => "http://www.hancom.co.kr/hwpml/2011/head"
  )
  return nil unless para_pr_node
  heading = para_pr_node.at_xpath("hh:heading", "hh" => "http://www.hancom.co.kr/hwpml/2011/head")
  return :bullet  if heading && heading["type"] == "BULLET"
  return :numbered if heading && heading["type"] == "NUMBER"
  nil
end
```

If `hh:heading` isn't the right element name (the spec said it might be `headingType` attribute or `hh:numbering`/`numberingIDRef`), adapt by inspection. Read the actual XML.

You'll need the header doc accessible from `Paragraph` — pass it via `document_properties` (add `header_doc: @header_doc` in `Document#document_properties`).

`run_text_only` extracts plain text from the paragraph's runs without applying any styling — used for list-item text. Implement as a small helper that walks `.//hp:t` nodes.

- [ ] **Step 4: Run, fix whitespace**

- [ ] **Step 5: Commit**

```bash
git add lib/hwpx2md/containers/paragraph.rb lib/hwpx2md/document.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
feat: bullet-list paragraph detection

Paragraphs whose paraPr has a child <hh:heading type="BULLET"/> are
emitted as "- text" Markdown list items. The header doc is now
threaded through document_properties for paragraph-level lookups.
Un-skip list_bullet (flat-only by design — HWP simple bullets have
no level concept).
EOF
)"
```

---

### Task 11: Numbered list detection with one nesting level

**Why:** un-skips `list_numbered`. 3 outer + 2 nested. Outer paragraphs have paraPrIDRef=20, nested have paraPrIDRef=21. Both reference the same numbering, but at different levels.

**Files:**
- Modify: `lib/hwpx2md/containers/paragraph.rb`
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: Inspect the fixture's nesting-level encoding**

The golden uses 2-space indent for nested items:

```
1. First
2. Second
  1. Nested first
  2. Nested second
3. Third
```

Determine where the level lives. Likely in the `hh:paraPr id="21"` definition — perhaps an attribute like `start="..."` or a deeper `hh:numbering` reference. Read the XML.

- [ ] **Step 2: Un-skip, run, observe FAIL**

- [ ] **Step 3: Extend `list_kind_for_para_pr` to return both kind AND level**

```ruby
def list_descriptor_for_para_pr(para_pr_id)
  # Returns nil OR [kind, level] where kind is :bullet|:numbered, level >= 0
  # ...
end
```

Implementation depends on what the XML actually exposes. You'll likely need to:
- Look up the paraPr element
- Read its `start` attribute (or whatever level marker exists)
- Possibly cross-reference an `hh:numbering` definition

If you cannot find a deterministic level signal in the XML (i.e., the level depends on the paraPr definition itself, and the only way to distinguish outer from nested paraPrs is by their differences in numbering refs or indent values), STOP and surface to the controller. Do NOT hardcode a fixture-specific mapping like "paraPrIDRef=21 means level 1" — that breaks the parity contract for any future numbered list fixture.

Replace the bullet/numbered check in `to_txt`:

```ruby
desc = list_descriptor_for_para_pr(para_pr_id)
if desc
  kind, level = desc
  text = run_text_only.strip
  prefix = (kind == :bullet) ? "- " : "1. "
  indent = "  " * level
  return "#{indent}#{prefix}#{text}\n"
end
```

- [ ] **Step 4: Number sequencing**

The golden uses LITERAL sequential numbers — `1.`, `2.`, `3.` for outer items and `1.`, `2.` for nested. The Markdown auto-renumber convention (every line as `1.`) is NOT what the golden expects. Verify:

```bash
cat test/golden/list_numbered.md
```

You should see lines starting `1. First`, `2. Second`, `  1. Nested child`, `  2. Another nested child`, `3. Third`.

Track sequence per level. Reset the counter when entering a deeper level (nesting), and continue the parent counter when popping back. Pseudo:

```ruby
counters = Hash.new(0)  # level → next number
runs = paragraphs_in_section.each_with_index do |para, i|
  desc = list_descriptor_for_para_pr(para["paraPrIDRef"])
  next regular_paragraph(para) unless desc
  kind, level = desc
  counters[level] += 1
  reset_deeper_counters!(counters, level)  # nested counters restart on level change
  prefix = (kind == :bullet) ? "- " : "#{counters[level]}. "
  indent = "  " * level
  "#{indent}#{prefix}#{run_text_only(para).strip}"
end
```

Where `reset_deeper_counters!(counters, level)` zeroes any `counters[k]` where `k > level`. The implementation may live in `Document#to_txt` (which sees all paragraphs in order) rather than `Paragraph#to_txt` (which sees one paragraph at a time and can't number).

- [ ] **Step 5: Run, fix whitespace, commit**

```bash
git add lib/hwpx2md/containers/paragraph.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
feat: numbered-list paragraph detection with nesting indent

Paragraphs whose paraPr has hh:heading type="NUMBER" emit as
"<indent>1. <text>" (or sequenced numbers — adapt to golden).
Indent is two spaces per nesting level, derived from the paraPr's
level/start attribute. Un-skip list_numbered.
EOF
)"
```

---

### Task 12: Asset extraction signature `to_markdown(assets_dir:)`

**Why:** un-skips `image_hc`. Phase 0 noted the asset-manifest assertion is inert because `convert()` doesn't pass `assets_dir`. This task adds the signature, extracts images, names them per scheme `<fixture>-<binItemID>.<ext>`, and emits `![](<assets-dir-relative>/<filename>)`.

**Files:**
- Modify: `lib/hwpx2md/document.rb` (`to_markdown(assets_dir: nil)` signature)
- Modify: `lib/hwpx2md/containers/image_node.rb` (read binItemID, emit Markdown link, write asset)
- Modify: `test/test_golden_parity.rb` (test harness wires assets_dir; remove `image_hc` from skips)

- [ ] **Step 1: Update `Document#to_markdown` signature**

```ruby
def to_markdown(assets_dir: nil)
  to_txt(assets_dir: assets_dir)
end

def to_txt(assets_dir: nil)
  # ... pass assets_dir into image rendering ...
end
```

Backward-compat: if assets_dir is nil, images are still emitted as `![](...)` but no file is written.

- [ ] **Step 2: Update the harness so the assets dir is computed ONCE per test**

The current harness (Phase 0) calls `GoldenHelpers.tmp_assets_dir(name)` in the assertion block to get a fresh-and-empty dir, expecting the gem to have populated it. But Phase 0's `convert()` doesn't actually pass the dir to the gem — so the dir always stays empty and the assertion compares `{} == {}`.

For Phase 1, the dir must be created ONCE and reused. Two problems to solve:
1. `tmp_assets_dir(name)` does `rm_rf` on every call. Calling it twice (once in `convert`, once in the assertion) wipes the gem's output.
2. The gem and the assertion need the SAME path string.

Fix: refactor `GoldenHelpers` to split the destructive setup from the read-only path lookup, OR cache the path on the test instance. Pick the simpler one — split the helpers:

In `test/support/golden_helpers.rb`:

```ruby
def tmp_assets_dir(name)
  raise ArgumentError, "unsafe name: #{name.inspect}" if name.to_s.match?(%r{[\\/]|\.\.})
  dir = tmp_assets_path(name)
  FileUtils.rm_rf(dir)
  FileUtils.mkdir_p(dir)
  dir
end

def tmp_assets_path(name)
  raise ArgumentError, "unsafe name: #{name.inspect}" if name.to_s.match?(%r{[\\/]|\.\.})
  File.join(__dir__, "..", "..", "tmp", "golden", "#{name}.assets")
end
```

In `test/test_golden_parity.rb`, restructure each test to:

```ruby
define_method("test_#{name}") do
  skip_reason = PHASE_1_SKIPS[name]
  skip(skip_reason) if skip_reason

  unless File.exist?(fixture_path)
    skip("fixture not yet authored: #{fixture_path}")
  end
  unless File.exist?(golden_path)
    skip("golden not yet authored: #{golden_path}")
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

# ...

def convert(fixture_path, name, assets_dir)
  doc = Hwpx2md::Document.open(fixture_path)
  doc.to_markdown(assets_dir: assets_dir)
end
```

Now the dir is wiped once at the top of the test; both the gem (via `convert`'s `assets_dir` arg) and the assertion (via `actual_assets_dir`) see the same path; no double-wipe.

- [ ] **Step 3: Implement image extraction in `ImageNode`**

Read the existing `lib/hwpx2md/containers/image_node.rb`. Extend it to:
1. Read `binaryItemIDRef` (modern) or `binItemIDRef` (legacy).
2. Resolve the bin-item to a path inside the HWPX zip (e.g., `BinData/imageN.png`).
3. If `assets_dir` is provided, extract the bytes to `<assets_dir>/<fixture>-<binItemID>.<ext>`.
4. Emit `![](<fixture>-<binItemID>.<ext>)` — note: the path in the Markdown is RELATIVE to the assets dir (matching the golden).

Wait — read the golden:

```bash
cat test/golden/image_hc.md
```

The link path is something like `image_hc.assets/image_hc-1.png` relative to the document's location. Adjust the path accordingly. The assets dir name is fixed to `<fixture-basename>.assets/`.

- [ ] **Step 4: Run, confirm PASS (Markdown + asset SHA-256 match)**

- [ ] **Step 5: Commit**

```bash
git add lib/hwpx2md/document.rb lib/hwpx2md/containers/image_node.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
feat: image extraction with assets_dir signature

Document#to_markdown(assets_dir:) writes embedded images to the given
directory using the canonical name <fixture>-<binItemID>.<ext>, and
emits Markdown image links pointing at the relative path. The parity
harness now provides a tmp assets dir per fixture so the SHA-256
manifest assertion becomes live. Un-skip image_hc.
EOF
)"
```

---

### Task 13: Legacy `hp:img / @binItemIDRef` support

**Why:** un-skips `image_hp_legacy`. HWP saves both `hc:img/binaryItemIDRef` (modern) and `hp:img/binItemIDRef` (legacy) tag forms; the gem must handle both as equivalent.

**Files:**
- Modify: `lib/hwpx2md/containers/image_node.rb`
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: Inspect both fixture XMLs**

The Phase 0 probe found that BOTH `image_hc.hwpx` and `image_hp_legacy.hwpx` actually contain `hc:img` references — HWP-Mac doesn't produce true legacy form. Verify:

```bash
unzip -p test/data/image_hp_legacy.hwpx Contents/section0.xml | grep -oE 'hc:img|hp:img|binaryItemIDRef|binItemIDRef'
```

If they're structurally identical, the test passes once Task 12 lands — in which case un-skip and commit. If they differ, generalize the lookup.

- [ ] **Step 2: Un-skip, run**

If PASS: just commit the un-skip.

If FAIL: generalize ImageNode to also accept `hp:img` with `binItemIDRef`. Both attribute names map to the same numeric id.

```ruby
def bin_item_id
  @node["binaryItemIDRef"] || @node["binItemIDRef"]
end
```

- [ ] **Step 3: Commit**

```bash
git add lib/hwpx2md/containers/image_node.rb test/test_golden_parity.rb
git commit -m "feat(image): accept both hc:img/binaryItemIDRef and hp:img/binItemIDRef"
```

---

### Task 14: Hyperlink rendering

**Why:** un-skips `hyperlink`. HWP encodes hyperlinks via `hp:fieldBegin type="HYPERLINK"` ... `hp:fieldEnd` control wrappers around the linked text. The current gem ignores these and emits the linked text as plain text alongside any surrounding plain-text fragments.

**Files:**
- Modify: `lib/hwpx2md/containers/paragraph.rb`
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: Inspect the fixture's HYPERLINK encoding**

```bash
unzip -p test/data/hyperlink.hwpx Contents/section0.xml | tr '<' '\n' | grep -iA1 'hyperlink\|fieldBegin\|fieldEnd'
```

Find the `hp:fieldBegin` element with `type="HYPERLINK"` and one of its attributes (often `hp:parameters` or a parameter list) containing the URL. Locate where the URL is.

Also find `hp:fieldEnd` — runs between begin and end are the link text.

- [ ] **Step 2: Un-skip, run, observe FAIL**

- [ ] **Step 3: Implement hyperlink scanning**

In `Paragraph#to_txt`, before run iteration, scan the paragraph for `hp:fieldBegin[@type="HYPERLINK"]` controls. Build a list of link spans `[start_run_index..end_run_index, url]`. As you iterate runs, when you enter a hyperlink span, accumulate the run text into a buffer; when you exit, emit `[buffer](url)` instead of the raw runs.

Pseudocode:

```ruby
hyperlink_spans = scan_hyperlink_spans(@node)
in_link = nil
buffered_link_text = +""
runs.each_with_index do |run, idx|
  if hyperlink_spans.include?(idx)
    in_link = hyperlink_spans[idx]   # url
    buffered_link_text = +""
  end
  if in_link
    buffered_link_text << run_text(run)
  else
    @para_text << run_text(run)
  end
  if hyperlink_end?(run)
    @para_text << "[#{buffered_link_text}](#{in_link})"
    in_link = nil
  end
end
```

This is rough — adapt to the actual XML structure. The key insight: `hp:fieldBegin` and `hp:fieldEnd` are sibling controls, not wrappers; you have to track state across the run iteration.

- [ ] **Step 4: Run, fix, commit**

```bash
git add lib/hwpx2md/containers/paragraph.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
feat: hyperlink rendering via hp:fieldBegin HYPERLINK control

Scan paragraphs for hp:fieldBegin[@type="HYPERLINK"] / hp:fieldEnd
control pairs. Buffer the run text between them and emit
[text](url) per spec. URL is read from the hp:parameters child of
hp:fieldBegin. Un-skip hyperlink.
EOF
)"
```

---

### Task 15: GFM footnotes

**Why:** un-skips `footnotes`. The fixture has 2 footnote references (num=1 and num=2). Bodies must appear at end of document in document-position order of first reference, NOT numeric id order.

**Files:**
- Modify: `lib/hwpx2md/document.rb` (collect footnotes across paragraphs, append at end)
- Modify: `lib/hwpx2md/containers/paragraph.rb` (emit `[^N]` references)
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: Read the existing footnote handling**

The current `Paragraph#to_txt` already detects footnotes (the `ctrl_node` block) and appends bodies inline at end of paragraph (`@para_text += "[^...]:..."`). This per-paragraph append is wrong per spec — bodies must be at END OF DOCUMENT, ordered by first reference.

- [ ] **Step 2: Refactor: paragraph emits ref, document collects bodies**

Add to `Document#to_txt`:

```ruby
@footnote_queue = []  # [[id, body], ...] in document-position order
```

Pass through `document_properties[:footnote_queue]` (mutable). Paragraphs append to it when they see a footnote control:

```ruby
queue = @document_properties[:footnote_queue]
unless queue.any? { |id, _| id == footnote_number }
  queue << [footnote_number, footnote_text]
end
@para_text += "[^#{footnote_number}]"
```

After all paragraphs are processed, `Document#to_txt` appends the queue as `[^N]: body\n` lines:

```ruby
content_str = content.join("\n")
unless @footnote_queue.empty?
  content_str << "\n\n"
  @footnote_queue.each do |id, body|
    content_str << "[^#{id}]: #{body}\n"
  end
end
content_str
```

- [ ] **Step 3: Remove the legacy per-paragraph footnote-body emission**

Delete this block from `Paragraph#to_txt`:

```ruby
@para_footnotes.each_with_index do |footnote, i|
  @para_text += "\n" if i == 0
  @para_text += "[^#{footnote[1]}]:#{footnote[2]}\n"
  @para_text += "\n"
end
```

(Bodies are now collected at the document level.)

- [ ] **Step 4: Run, confirm PASS**

- [ ] **Step 5: Commit**

```bash
git add lib/hwpx2md/document.rb lib/hwpx2md/containers/paragraph.rb test/test_golden_parity.rb
git commit -m "$(cat <<'EOF'
feat: GFM footnotes — document-level body collection in document order

Move footnote-body emission from per-paragraph append to a document-
level queue. Paragraphs emit [^N] references inline; Document#to_txt
appends [^N]: body lines at the end of the document in the order of
first reference (NOT numeric id order, per spec). Un-skip footnotes.
EOF
)"
```

---

### Task 16: Text escape rules

**Why:** the spec mandates escaping of `\`, `*`, `_`, `` ` ``, `[`, `]`, `<`, `>`, `#`, `~`, `|`. Without escaping, fixture content that happens to contain Markdown special characters would mis-render. None of the current fixtures exercise this directly (the human-authored content is plain), so this task is a defensive pass that may not change any golden output but locks in the contract.

**Files:**
- Create: `lib/hwpx2md/markdown/escaper.rb`
- Modify: `lib/hwpx2md/containers/paragraph.rb` (apply escaping to run text content)
- Test: `test/markdown/test_escaper.rb`

- [ ] **Step 1: TDD `Escaper`**

`test/markdown/test_escaper.rb`:

```ruby
# frozen_string_literal: true

require "test_helper"
require "hwpx2md/markdown/escaper"

class EscaperTest < Minitest::Test
  E = Hwpx2md::Markdown::Escaper

  def test_backslash
    assert_equal '\\\\', E.escape_inline('\\')
  end

  def test_asterisk_underscore_backtick
    assert_equal "\\*\\_\\`", E.escape_inline("*_`")
  end

  def test_brackets_lt
    assert_equal "\\[\\]\\<", E.escape_inline("[]<")
  end

  def test_tilde
    assert_equal "\\~", E.escape_inline("~")
  end

  def test_hash_only_at_paragraph_start
    assert_equal "\\# Heading-like text", E.escape_paragraph_start("# Heading-like text")
    assert_equal "Inline # not escaped", E.escape_paragraph_start("Inline # not escaped")
  end

  def test_pipe_in_table_cell
    assert_equal "a\\|b", E.escape_table_cell("a|b")
  end

  def test_no_double_escape
    assert_equal "\\\\\\*", E.escape_inline("\\*")  # backslash + asterisk
  end
end
```

- [ ] **Step 2: Implement**

`lib/hwpx2md/markdown/escaper.rb`:

```ruby
# frozen_string_literal: true

module Hwpx2md
  module Markdown
    module Escaper
      module_function

      INLINE_CHARS = ['\\', '*', '_', '`', '[', ']', '<', '~'].freeze
      INLINE_REGEX = Regexp.new('([' + Regexp.escape(INLINE_CHARS.join) + '])')

      def escape_inline(text)
        text.gsub(INLINE_REGEX, '\\\\\\1')
      end

      def escape_paragraph_start(text)
        return text unless text.start_with?('#') || text.start_with?('>')
        '\\' + text
      end

      def escape_table_cell(text)
        text.gsub('|', '\\|')
      end
    end
  end
end
```

- [ ] **Step 3: Apply at run-text emission time**

CRITICAL: `Hwpx2md::Markdown::Escaper.escape_inline` is called ONLY on the raw text content of `hp:t` nodes — never on built-up Markdown buffers, never on the gem's own emitted markup like `<u>`/`<sup>`/`<table>`/`<td colspan=…>` (which Tasks 5, 7, 8 emit). If you apply it to a built-up paragraph string, you will escape the gem's own HTML and produce broken output.

In `Paragraph#to_txt`, the single spot where `@para_text += run_node.content` becomes:

```ruby
escaped = Hwpx2md::Markdown::Escaper.escape_inline(run_node.content)
@para_text += escaped
```

When Task 7's `wrap_with_charpr_styling` is also active, the order is:

```ruby
escaped = Hwpx2md::Markdown::Escaper.escape_inline(run_node.content)
styled  = wrap_with_charpr_styling(escaped, para_run)
@para_text += styled
```

Escape FIRST, wrap SECOND — wrappers are gem output, not source content. The wrapping characters (`*`, `~`, `<u>`) themselves are never escaped because they're not in the source text.

- [ ] **Step 4: Run full parity harness — all currently-passing tests must STILL pass**

If any golden's expected output didn't include escapes that the implementation now produces, that means the human-authored golden missed the escape — but for our actual fixtures, the content is plain enough that no escaping triggers. Verify zero regressions.

- [ ] **Step 5: Commit**

```bash
git add lib/hwpx2md/markdown/escaper.rb test/markdown/test_escaper.rb lib/hwpx2md/containers/paragraph.rb
git commit -m "$(cat <<'EOF'
feat: apply spec text-escape rules at run emission

Add Markdown::Escaper module with escape_inline (\, *, _, `, [, ], <, ~),
escape_paragraph_start (# and > only at line start), and
escape_table_cell (| inside cells). Escaping is applied to HWPX-
sourced text BEFORE charPr wrappers so the emitted **/*/<u> tags
themselves are never escaped. No fixture currently exercises a
visible escape — task locks in the contract for future content.
EOF
)"
```

---

### Task 17: Final integration — `kitchen_sink`

**Why:** un-skips `kitchen_sink`. By this point all 14 individual constructs work; this task verifies they integrate correctly in one document.

**Files:**
- Modify: `test/test_golden_parity.rb`

- [ ] **Step 1: Un-skip `kitchen_sink`**

Remove the entry from `PHASE_1_SKIPS` in `test/test_golden_parity.rb`. There should now be ZERO entries in `PHASE_1_SKIPS`.

- [ ] **Step 2: Run, observe what fails**

```bash
cd /Users/mskim/Development/wehanglul/hwpx2md-phase-1
bundle exec rake test TEST=test/test_golden_parity.rb TESTOPTS="--name=/kitchen_sink/" 2>&1 | tail -40
```

The diff will reveal interaction bugs between Tasks 1-16. Common possibilities:
- Footnote bodies appearing before a heading that follows the last reference
- Bold-italic-strikethrough nesting around plain text adjacent to a hyperlink
- Image emitted before its assets dir was checked

Investigate and fix. Each fix is a sub-step, ideally one fix per commit.

- [ ] **Step 3: Iterate fix → run → fix until kitchen_sink passes**

For each issue: identify which Task 1-16 component is responsible, fix it minimally, commit with message `fix: <component> — <symptom> in kitchen_sink`. Re-run.

**Escalation budget:** if more than 3 distinct fix commits are needed to make `kitchen_sink` pass, STOP and surface to the controller. More than 3 means there's a structural integration issue that warrants a design discussion, not patch-as-you-go. The cumulative "fix kitchen_sink" cost is also a signal that one of Tasks 1-16 was implemented in a way that doesn't compose well — better to revisit it explicitly than to accumulate workarounds.

- [ ] **Step 4: Run full parity harness — all 15 fixtures must pass**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb 2>&1 | tail -3
```

Expected: `15 runs, N assertions, 0 failures, 0 errors, 0 skips`.

- [ ] **Step 5: Verify `golden:lint` still passes**

```bash
bundle exec rake golden:lint
```

- [ ] **Step 6: Commit the un-skip + any final integration tweaks**

```bash
git add test/test_golden_parity.rb [any other files modified during integration]
git commit -m "$(cat <<'EOF'
test: un-skip kitchen_sink — full Phase 1 feature parity reached

All 15 canonical fixtures now pass the byte-exact golden parity test.
PHASE_1_SKIPS is empty.
EOF
)"
```

---

## Deferred to Phase 1.x or Phase 2

The following spec rules are NOT exercised by any current fixture and are intentionally deferred. Phase 1 implements only what the goldens require.

- **Whitespace collapse** (spec § Whitespace handling): "runs of two or more internal spaces collapse to one" plus the codepoint table (NBSP, U+3000, hp:tab, hp:fwSpace). No fixture currently has multi-space text or `hp:tab`/`hp:fwSpace` elements. Defer; add a fixture (`whitespace_edge.hwpx`) and a Phase 1.x task when needed.
- **Soft line break** (`hp:lineBreak` → two trailing spaces + `\n` outside tables; `<br>` inside tables): no fixture currently contains `hp:lineBreak`. Defer.
- **Horizontal rule** (HWPX divider control → `---`): no fixture exercises it. Defer.
- **Paragraph alignment dropping**: spec says paragraph alignment is intentionally dropped; no test asserts this drop happens. Defer (or accept as implicitly verified by passing fixtures that have no alignment).

If implementing Phase 1 reveals that one of these affects a currently-passing fixture (e.g., a fixture's run text contains a multi-space sequence that the spec says must collapse but the gem currently passes through verbatim), STOP and surface to controller before "fixing" — the golden may need to be regenerated as a Phase 0 deviation amendment.

## Final gate (after Task 17)

- [ ] **Final 0: Capture pre-Phase-1 baseline test counts**

Find the parent commit of the first Phase-1 commit and run the test suite against it to lock the baseline:

```bash
cd /Users/mskim/Development/wehanglul/hwpx2md-phase-1
first_phase1_sha=$(git log --all --format="%H %s" | \
  grep -E "^[0-9a-f]+ feat: wrap math equations" | awk '{print $1}' | tail -1)
[ -n "$first_phase1_sha" ] || { echo "ERROR: cannot locate first Phase-1 commit"; exit 1; }
baseline_sha="${first_phase1_sha}^"

git stash --include-untracked >/dev/null 2>&1 || true
git checkout "$baseline_sha"
bundle exec rake test 2>&1 | tail -5 > /tmp/phase1-baseline.txt
git checkout -
git stash pop 2>/dev/null || true
cat /tmp/phase1-baseline.txt
```

Expected baseline (post-Phase-0): 276 runs / ~12 failures / ~15 errors / ~20 skips. Record exact numbers.

- [ ] **Final 1: Confirm no regression in broader test suite**

```bash
cd /Users/mskim/Development/wehanglul/hwpx2md-phase-1
bundle exec rake test 2>&1 | tail -5 > /tmp/phase1-current.txt
cat /tmp/phase1-current.txt

baseline_failures=$(grep -oE '[0-9]+ failures' /tmp/phase1-baseline.txt | head -1 | awk '{print $1}')
current_failures=$(grep -oE '[0-9]+ failures' /tmp/phase1-current.txt | head -1 | awk '{print $1}')
baseline_errors=$(grep -oE '[0-9]+ errors' /tmp/phase1-baseline.txt | head -1 | awk '{print $1}')
current_errors=$(grep -oE '[0-9]+ errors' /tmp/phase1-current.txt | head -1 | awk '{print $1}')

[ "$current_failures" -le "$baseline_failures" ] && [ "$current_errors" -le "$baseline_errors" ] || \
  { echo "REGRESSION: failures $baseline_failures→$current_failures, errors $baseline_errors→$current_errors"; exit 1; }
echo "NO REGRESSION"
```

The pre-existing CLI failures + db_export errors should remain at the baseline count. Total run count should INCREASE because previously-skipped parity tests now execute.

- [ ] **Final 2: Confirm parity harness alone**

```bash
bundle exec rake test TEST=test/test_golden_parity.rb 2>&1 | tail -3
```

Expected: `15 runs / 0 failures / 0 errors / 0 skips`.

- [ ] **Final 3: Confirm `golden:lint` passes**

- [ ] **Final 4: Confirm spec/golden coupling lint passes for the branch**

```bash
./scripts/check_spec_and_golden_coupled.sh main HEAD
```

Should report `OK` (no spec changes in Phase 1, so the "spec changed but no goldens updated" branch is irrelevant).

---

## Phase 1 completion criteria

- All 15 entries removed from `PHASE_1_SKIPS`.
- `bundle exec rake test TEST=test/test_golden_parity.rb` reports 15 runs, 0 failures, 0 errors, 0 skips.
- `bundle exec rake golden:lint` passes.
- No regressions in the broader `rake test` (pre-existing failures unchanged).
- Branch `feat/phase-1-ruby-implementation` ready to merge into `main` (after `feat/phase-0-parity-contract` lands).

## What ships to Phase 2

- Submodule wiring of `hwpx2md` into `hwpx2md-extension/vendor/hwpx2md-spec/`. Phase 2 is the TS extension catching up to the same goldens.
