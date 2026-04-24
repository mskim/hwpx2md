# Fixture Inventory

Canonical corpus per `docs/superpowers/specs/2026-04-24-hwpx2md-parity-design.md`.
Each fixture MUST be authored by hand in Hangul Word to exercise the
constructs listed in its row.

## Licensing and PII

All `test/data/*.hwpx` files are checked into the public repo. Keep
fixture content synthetic — no real personal data, no third-party
copyrighted text.

## Existing files — validity notes

Files checked with `file`; only valid Zip data can be used as fixtures:

| File | Type |
| ---- | ---- |
| sample1.hwpx | valid zip |
| sample3.hwpx | valid zip |
| sample_math.hwpx | valid zip |
| sample_table.hwpx | valid zip |
| 여기는 제목입니다.hwpx | valid zip |
| book.hwpx | raw XML (not usable) |
| dos.hwpx | raw XML (not usable) |
| dosword.hwpx | raw XML (not usable) |
| hwpx_book.hwpx | raw XML (not usable) |
| paul.hwpx | raw XML (not usable) |
| paul_fromMS4.hwpx | raw XML (not usable) |
| r.hwpx | raw XML (not usable) |
| sample_equation.hwpx | raw XML (not usable) |
| sample_equation2.hwpx | raw XML (not usable) |
| short.hwpx | raw XML (not usable) |
| short_sample.hwpx | raw XML (not usable) |

## Naming convention

Fixture basenames MUST be ASCII-safe slugs (lowercase, underscores,
no spaces or non-ASCII characters). The harness uses the basename
to generate a Ruby test method name via `define_method`, and
non-ASCII or whitespace-containing names produce brittle method
names that `minitest --name` filtering struggles with. Existing
non-canonical files like `여기는 제목입니다.hwpx` are legacy and
should not be used as fixtures.

## Canonical corpus

| Canonical name | Status | Source / mapping | Constructs |
| -------------- | ------ | ---------------- | ---------- |
| styles_basic.hwpx | TODO | — | bold / italic / underline / strikethrough, each alone |
| styles_nested.hwpx | TODO | — | bold+italic same run, underline+bold, sup/sub |
| headings_toc.hwpx | TODO | — | 차례 제목 + 차례 1..3 hierarchy |
| list_bullet.hwpx | TODO | — | flat bullets + one nest level |
| list_numbered.hwpx | TODO | — | flat numbered + one nest level |
| table_simple.hwpx | RENAMED | sample_table.hwpx → table_simple.hwpx (confirmed 3×3, rowCnt=3 colCnt=3, no spans) | 3×3 table, no spans |
| table_spans.hwpx | TODO | — | one colSpan=2, one rowSpan=2 |
| image_hc.hwpx | TODO | — | modern hc:img |
| image_hp_legacy.hwpx | TODO | — | legacy hp:img |
| footnotes.hwpx | TODO | — | two refs, out of numeric order |
| math_basic.hwpx | RENAMED | sample_math.hwpx → math_basic.hwpx (confirmed hp:equation, fraction script `{3x} over {y+z+b}`) | fraction equation (basic EqToLatex construct) |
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

## Authoring queue (for human operator)

The following fixtures need to be authored in Hangul Word. For each:
1. Open Hangul Word.
2. Apply the specified styles.
3. Save As... `.hwpx` format to `test/data/<name>.hwpx`.
4. Run `unzip -p test/data/<name>.hwpx Contents/section0.xml | head -c 2000`
   and paste into the completion note.
5. Commit and tick the box.

- [ ] styles_basic.hwpx — three paragraphs: bold, italic, underline, strikethrough (one each, alone).
- [ ] styles_nested.hwpx — paragraphs combining bold+italic, underline+bold, superscript, subscript.
- [ ] headings_toc.hwpx — one "차례 제목", two "차례 1", two "차례 2", one "차례 3".
- [ ] list_bullet.hwpx — flat bullet list + one nested level.
- [ ] list_numbered.hwpx — flat numbered list + one nested level.
- [ ] table_spans.hwpx — table with one colSpan=2 and one rowSpan=2.
- [ ] image_hc.hwpx — paragraph with an embedded image (modern hc:img form, default on current HWP).
- [ ] image_hp_legacy.hwpx — same, using legacy hp:img form.
- [ ] footnotes.hwpx — two footnote references where id=7 is referenced before id=3.
- [ ] math_complex.hwpx — equation using syntax the Ruby EqToLatex cannot translate.
- [ ] math_sqrt_indexed.hwpx — a 3rd root of x via Hangul equation editor.
- [ ] hyperlink.hwpx — one external hyperlink.
- [ ] kitchen_sink.hwpx — one example of each of the above in a single document.

## Phase-0 deviations

Deviations found during Phase-0 golden authoring. These become Phase 1 bugs to fix.
Fixtures are added to `PHASE_1_SKIPS` in `test/test_golden_parity.rb` with the label shown.

- table_simple: separator row uses `:---` (explicit left-align) instead of `---` (no colons) as required by spec [ref: spec § Block constructs — "GFM pipe table, cells left-aligned"]
- math_basic: equations wrapped in single `$...$` instead of `$$...$$` as required by spec [ref: spec § Block constructs — `hp:equation/hp:script` → `$$<latex>$$`]

## Legacy fixtures

Non-canonical `.hwpx` files left over from pre-Phase-0 development
live at `test/data/legacy/`. They are NOT part of the canonical
parity corpus and are excluded from the golden-parity harness's glob.
Existing tests that still reference them (e.g. cli, document, container,
eq_to_latex test suites) continue to work from the legacy subdirectory.
Do not add new tests that depend on legacy fixtures — author a
canonical fixture instead.
