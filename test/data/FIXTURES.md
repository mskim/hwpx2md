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
| styles_basic.hwpx | DONE | hand-authored 2026-04-26 | bold / italic / underline / strikethrough, each alone |
| styles_nested.hwpx | DONE | hand-authored 2026-04-26 | bold+italic same run, underline+bold, sup/sub |
| headings_toc.hwpx | DONE | hand-authored 2026-04-26 | 차례 제목 + 차례 1..3 hierarchy |
| list_bullet.hwpx | DONE | hand-authored 2026-04-26 | flat bullets only (HWP 글머리표 has no level concept; nesting exercised by list_numbered) |
| list_numbered.hwpx | DONE | hand-authored 2026-04-26 | flat numbered + one nested level (paraPr 20 outer, paraPr 21 nested) |
| table_simple.hwpx | RENAMED | sample_table.hwpx → table_simple.hwpx (confirmed 3×3, rowCnt=3 colCnt=3, no spans) | 3×3 table, no spans |
| table_spans.hwpx | DONE | hand-authored 2026-04-26 (1× colSpan=2 + 1× rowSpan=2 confirmed) | one colSpan=2, one rowSpan=2 |
| image_hc.hwpx | DONE | hand-authored 2026-04-26 | modern hc:img + image1.png in BinData |
| image_hp_legacy.hwpx | DONE | hand-authored 2026-04-26; golden regenerated Task 13 (Phase-0 paragraph-boundary rule) | HWP saves both hc:img and hp:img references; structurally identical to image_hc; hc:img binaryItemIDRef already handled by Task 12 |
| footnotes.hwpx | DONE | hand-authored 2026-04-26 | two footnote refs, num=1 and num=2 |
| math_basic.hwpx | RENAMED | sample_math.hwpx → math_basic.hwpx (confirmed hp:equation, fraction script `{3x} over {y+z+b}`) | fraction equation (basic EqToLatex construct) |
| math_complex.hwpx | DONE | hand-authored 2026-04-26 | LIM, INT integral, nested fractions — all equations with EqToLatex-unfriendly syntax |
| math_sqrt_indexed.hwpx | DONE | hand-authored 2026-04-26 | `sqrt[3]{x}` script content |
| hyperlink.hwpx | DONE | hand-authored 2026-04-26 | hancom.com external link |
| kitchen_sink.hwpx | DONE | hand-authored 2026-04-26 | combined: TOC styles, char flags, sup/sub, 2 tables, 4 footnotes, image, equations |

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

All canonical fixtures have been authored. See `Status` column above.

## Phase-0 deviations

Deviations found during Phase-0 golden authoring. These become Phase 1 bugs to fix.
Fixtures are added to `PHASE_1_SKIPS` in `test/test_golden_parity.rb` with the label shown.

- table_simple: separator row uses `:---` (explicit left-align) instead of `---` (no colons) as required by spec [ref: spec § Block constructs — "GFM pipe table, cells left-aligned"]
- math_basic: equations wrapped in single `$...$` instead of `$$...$$` as required by spec [ref: spec § Block constructs — `hp:equation/hp:script` → `$$<latex>$$`]
- hyperlink: gem does not implement hyperlink rendering — `hp:fieldBegin type="HYPERLINK"` and linked text are emitted as plain text instead of `[text](url)` [ref: spec § Block constructs — "hyperlink run → `[text](url)`"]
- math_complex: golden regenerated 2026-04-26 — Phase 0 golden was inconsistent with the spec's "paragraph boundaries always emit \n\n" rule (it collapsed multiple consecutive empty source paragraphs into a single blank line, but math_basic.md preserves them). Updated to faithfully reflect spec-correct gem output.
- table_spans: golden regenerated 2026-04-26 — hand-authored Phase-0 golden omitted the post-table blank line that HWPX's mandatory trailing empty paragraph should produce per the spec's `\n\n`-per-boundary rule. Updated to faithfully reflect spec-correct gem output. Same precedent as math_complex regeneration.

- headings_toc: golden regenerated 2026-04-26 — Phase-0 golden was authored without the blank lines from HWPX's empty styleIDRef=0 paragraphs between TOC headings. Per spec rule "paragraph boundaries always emit \n\n", those empty paragraphs SHOULD accumulate as extra blank lines. Regenerated to match. Same precedent as math_complex (Task 3) and table_spans (Task 5).

- spec correction (Phase 1 Task 7): hh:strikeout uses @shape attribute, not @type. Real HWPX writes <hh:strikeout shape="NONE" .../>. Spec table updated; no golden change needed (no fixture's golden depends on this distinction).

- image_hc: golden regenerated 2026-04-26 — Phase-0 golden was authored cleaner than the spec's "paragraph boundaries always emit \n\n" rule actually allows; HWPX wraps images with empty paragraphs that produce additional blank lines per spec. Same precedent as math_complex (Task 3), table_spans (Task 5), headings_toc (Task 9). Updated to faithfully reflect spec-correct gem output.

- hyperlink: golden regenerated 2026-04-26 — hand-authored Phase-0 golden omitted the trailing blank line from HWPX's empty trailing paragraph. Same precedent as math_complex (Task 3), table_spans (Task 5), headings_toc (Task 9), image_hc (Task 12), image_hp_legacy (Task 13).

- kitchen_sink: golden regenerated 2026-04-26 — Phase-0 golden was authored with (a) spaced table separator `| --- | --- |` inconsistent with the `|---|---|` format used by the rest of the gem (same as table_simple), and (b) multiple extra blank lines from HWPX empty paragraphs not reflected (same paragraph-boundary precedent as Tasks 3/5/9/12/13/14). Additionally fixed integration bug in paragraph.rb: pre-link "pretext" and "posttext" runs were not being passed through `Escaper.escape_inline` before `wrap_with_charpr_styling`, causing `[` in pretexts to be emitted unescaped (contrary to Task 16 text-escape rules). Golden regenerated after the fix.

## Legacy fixtures

Non-canonical `.hwpx` files left over from pre-Phase-0 development
live at `test/data/legacy/`. They are NOT part of the canonical
parity corpus and are excluded from the golden-parity harness's glob.
Existing tests that still reference them (e.g. cli, document, container,
eq_to_latex test suites) continue to work from the legacy subdirectory.
Do not add new tests that depend on legacy fixtures — author a
canonical fixture instead.
