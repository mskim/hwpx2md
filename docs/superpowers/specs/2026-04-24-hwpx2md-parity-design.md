# hwpx2md ↔ hwpx2md-extension Feature Parity Design

Date: 2026-04-24
Status: Approved (awaiting spec-review loop)

## Summary

The Ruby gem `hwpx2md` and the TypeScript VSCode extension `hwpx2md-extension`
both convert HWPX (Hangul Word Processor XML) files to Markdown, but diverged
during independent development. The Ruby gem parses only paragraph-level
structure and silently drops all character-level styling (despite `TextRun`
containing stubbed `parse_formatting` code that *would* emit `**bold**` and
`*italic*` if populated). The TypeScript extension extracts bold, italic, and
underline from `hh:charPr` definitions, but lacks footnotes and emits raw
Hangul equation source instead of LaTeX.

This design aligns both implementations to a single written contract, keeps
them in sync through shared golden fixtures, and promotes the Ruby gem repo
as the single source of truth for the spec and test corpus.

## Goals

- Both implementations produce byte-identical Markdown output from identical
  `.hwpx` input, for every fixture in the shared corpus.
- Parity is enforced automatically: drift causes CI to fail on the side that
  regressed.
- Adding a new HWPX construct is a single workflow: update spec, add fixture,
  add golden, implement on both sides.
- The VSCode extension remains self-contained (no runtime Ruby dependency).

## Non-goals

- Visual rendering fidelity to HWPX's original appearance.
- Round-trip conversion (Markdown → HWPX).
- Supporting HWPX color, font size, font family, or paragraph alignment
  attributes in the Markdown output.
- Performance parity between the two implementations.

## Architecture

Two independent implementations, one shared contract.

- **`hwpx2md` (Ruby gem)** is the source-of-truth repo. It hosts:
  - `spec/hwpx-markdown-spec.md` — the written mapping contract
  - `test/data/*.hwpx` — input fixtures
  - `test/golden/*.md` (and optional `*.assets/` subdirs) — expected output
- **`hwpx2md-extension` (TypeScript)** consumes those three directories via
  a sparse git submodule mounted at `vendor/hwpx2md-spec/`. It does not see
  any Ruby source code.
- Each side has its own test runner. Both assert byte-equality against the
  shared golden files.
- No shared runtime code, no FFI, no shell-out. Two parsers, one contract.

## HWPX → Markdown mapping contract

The spec file `spec/hwpx-markdown-spec.md` will codify the table below,
plus the escape rules and edge-case notes that follow it. This table *is* the
contract both implementations must satisfy.

### Character-run styling

Styling is read from the `hh:charPr` definition referenced by each
`hp:run/@charPrIDRef`. Inline character overrides on individual runs that
are not expressed through a referenced `hh:charPr` are ignored.

| HWPX source                                        | Markdown                    |
| -------------------------------------------------- | --------------------------- |
| `hh:charPr/hh:bold`                                | `**text**`                  |
| `hh:charPr/hh:italic`                              | `*text*`                    |
| bold + italic                                      | `***text***`                |
| `hh:charPr/hh:underline[@type!="NONE"]`            | `<u>text</u>`               |
| `hh:charPr/hh:strikeout[@type!="NONE"]`            | `~~text~~`                  |
| `hh:charPr/@position="SUPERSCRIPT"`                | `<sup>text</sup>`           |
| `hh:charPr/@position="SUBSCRIPT"`                  | `<sub>text</sub>`           |
| `hh:charPr/@textColor`                             | ignored (no output)         |
| `hh:charPr/@height` (font size)                    | ignored (no output)         |
| `hh:charPr/@fontRef` (font family)                 | ignored (no output)         |

**Nesting order** when multiple flags are set on the same run (outer → inner):

```
<u>~~<sup>***text***</sup>~~</u>
```

Underline is always outermost because it uses HTML tags; strikethrough next
because it's GFM-specific; super/subscript next (HTML); bold/italic innermost
(closest to the text).

### Paragraph-level styling

Detection is by `hp:p/@styleIDRef` → `hh:style/@name` lookup in `header.xml`.
Exact-name match on the canonical HWP style names below; no fuzzy matching.

| HWP style name   | English name   | Markdown |
| ---------------- | -------------- | -------- |
| `차례 제목`      | TOC Heading    | `# `     |
| `차례 1`         | TOC 1          | `## `    |
| `차례 2`         | TOC 2          | `### `   |
| `차례 3`         | TOC 3          | `#### `  |

Any paragraph whose style name is not in the table emits as a normal
paragraph (text + blank line). List-item paragraphs (see below) override
this default.

**Note on `개요 N` (Outline) styles:** HWP also defines `개요 1`..`개요 10`
which structurally serve as document-level headings in many non-TOC
workflows. This spec v1.0 intentionally does not map them, per project
direction. They are candidates for a v1.1 extension if real-world fixtures
need them.

### List items

A paragraph is emitted as a list item when `hp:p/hh:paraPr` references a
bullet or numbering definition via `@headingType` / `@headingIdRef` /
`@listIDRef` (exact attribute names to be locked in during Phase 1 from
live fixture inspection).

| HWPX paragraph kind       | Markdown prefix |
| ------------------------- | --------------- |
| bullet list paragraph     | `- `            |
| numbered list paragraph   | `1. `           |

Nesting depth is taken from the paragraph's outline/indent level and emits
as 2-space indentation per level.

### Block constructs

| HWPX source                                   | Markdown                                            |
| --------------------------------------------- | --------------------------------------------------- |
| `hp:p` (default)                              | run text + blank line between paragraphs            |
| `hp:lineBreak` inside a run                   | two trailing spaces + `\n` (GFM soft break)         |
| `hp:tbl` with all spans == 1                  | GFM pipe table, cells left-aligned                  |
| `hp:tbl` with any `colSpan` > 1 or `rowSpan` > 1 | HTML `<table>` fallback with `colspan`/`rowspan`  |
| `hc:img` (modern)                             | `![](<assets>/basename)` + image extracted          |
| `hp:img` with `binItemIDRef` (legacy)         | same as `hc:img`                                    |
| `hp:equation/hp:script`                       | `$$<latex>$$` via `EqToLatex`; on failure, fenced fallback (below) |
| footnote `hp:ctrl` with id N                  | reference emits `[^N]`, body emits `[^N]: ...` at end of document |
| hyperlink run                                 | `[text](url)`                                       |
| HWPX divider control                          | `---` on its own line                               |

**Math fenced fallback** (when `EqToLatex` raises):

````
```hwp-equation
<raw hp:script source>
```
````

An implementation warning is logged but the conversion does not fail.

### Attributes that are intentionally dropped

- Paragraph alignment (`hh:paraPr/@align`) — no portable markdown equivalent.
- Character color, font size, font family — per project direction.
- Indent and margins that aren't list-level structure.
- Revision marks, comments, document metadata (author, title, etc.).

### Text escape rules

Applied to the literal text content of every run before styling is wrapped
around it. Both implementations MUST apply these rules in the same order.

| Character | Escaped form | When |
| --------- | ------------ | ---- |
| `\`       | `\\`         | always |
| `*`       | `\*`         | always |
| `_`       | `\_`         | always |
| `` ` ``   | `` \` ``     | always |
| `[`       | `\[`         | always |
| `]`       | `\]`         | always |
| `<`       | `\<`         | always (to keep `<` literal vs. HTML) |
| `>`       | `\>`         | when at start of line (blockquote) |
| `#`       | `\#`         | when at start of line |
| `~`       | `\~`         | always (strikethrough collision) |
| `|`       | `\|`         | inside table cells only |

Whitespace rule: runs of two or more internal spaces collapse to one; leading
and trailing whitespace within a paragraph is stripped. Paragraph boundaries
always emit as a blank line.

## Repository layout

### `hwpx2md` (Ruby gem, source of truth) — additions

```
hwpx2md/
├── spec/
│   └── hwpx-markdown-spec.md
├── test/
│   ├── data/               # input fixtures
│   └── golden/             # one .md (and optional .assets/) per fixture
```

Fixture corpus (initial set):

```
test/data/
├── styles_basic.hwpx         # bold / italic / underline / strikethrough
├── styles_nested.hwpx        # bold+italic, underline+bold, super/subscript
├── headings_toc.hwpx         # 차례 제목 + 차례 1..3
├── list_bullet.hwpx
├── list_numbered.hwpx
├── table_simple.hwpx
├── table_spans.hwpx          # exercises HTML fallback
├── image_hc.hwpx             # modern hc:img
├── image_hp_legacy.hwpx      # legacy hp:img
├── footnotes.hwpx
├── math_basic.hwpx
├── math_complex.hwpx         # exercises fenced-fallback path
├── hyperlink.hwpx
└── kitchen_sink.hwpx         # everything together
```

Each fixture has exactly one companion `.md` golden file. Fixtures that
extract images also have a `<name>.assets/` directory whose contents are
compared by filename list plus SHA-256 of each file.

### `hwpx2md-extension` (TypeScript) — additions

```
hwpx2md-extension/
├── vendor/
│   └── hwpx2md-spec/                # git submodule → hwpx2md.git
│       ├── spec/
│       ├── test/data/
│       └── test/golden/
├── .gitmodules
└── scripts/
    └── update-spec.sh
```

`.gitmodules`:

```
[submodule "vendor/hwpx2md-spec"]
    path = vendor/hwpx2md-spec
    url = <hwpx2md repo URL>
    branch = main
```

After `git submodule init`, the post-init hook applies sparse checkout:

```
git -C vendor/hwpx2md-spec sparse-checkout set spec test/data test/golden
```

This excludes the Ruby source tree from the extension repo's checkout.

### Update workflow

1. Change lands in `hwpx2md` main: spec edit, new fixture, or updated golden.
2. `hwpx2md-extension`: `scripts/update-spec.sh` bumps the submodule commit
   and runs the TS test suite.
3. If the TS implementation is not yet at parity, tests fail. Fix the TS
   side before merging the submodule bump.

## Testing oracle

### Ruby side

A single new test file `test/test_golden_parity.rb` walks every fixture:

```ruby
Dir["test/data/*.hwpx"].each do |fixture|
  name = File.basename(fixture, ".hwpx")
  it "matches golden output for #{name}" do
    doc = Hwpx2md::Document.open(fixture)
    assets_dir = "tmp/golden/#{name}.assets"
    actual_md = doc.to_markdown(assets_dir: assets_dir)
    expected_md = File.read("test/golden/#{name}.md")
    _(actual_md).must_equal(expected_md)
    _(asset_manifest(assets_dir))
      .must_equal(asset_manifest("test/golden/#{name}.assets"))
  end
end
```

A `rake golden:regenerate` task writes current output as the new golden set.
Used when the spec intentionally changes. A CI lint enforces that a commit
touching `spec/hwpx-markdown-spec.md` also touches at least one file under
`test/golden/` (and vice versa).

### TypeScript side

`test/golden-parity.test.ts` mirrors the Ruby test against
`vendor/hwpx2md-spec/test/data/*.hwpx` and
`vendor/hwpx2md-spec/test/golden/*.md`. An `npm run golden:regenerate`
command writes output to a scratch `tmp/` directory and diffs against the
submodule's goldens — it never writes into the submodule. All authoritative
spec and golden edits happen on the Ruby side.

### Asset comparison

- Directory listing equality (sorted file names).
- SHA-256 of each file byte-identical.
- No re-encoding of embedded images on either side.

### Optional cross-check CI

A GitHub Action in the extension repo clones both projects, runs each
fixture through both implementations into scratch directories, and diffs
the outputs against each other. Catches the case where both sides drift in
the same direction against a stale golden.

### Explicitly not tested

- Visual rendering of the Markdown output.
- Warning/stderr text. Only Markdown bytes and asset SHAs.
- Performance.

## Phased rollout

Each phase ends in a shippable state (both sides green, no half-migrated
features).

### Phase 0 — Bootstrap the contract (Ruby repo only)

- Write `spec/hwpx-markdown-spec.md` codifying the mapping table and escape
  rules above.
- Create or rename fixtures to the canonical set listed under "Fixture
  corpus."
- Generate initial goldens from current Ruby output, then hand-correct each
  one to match the spec.
- Commit when `rake test` is green.
- No changes to the extension yet.

### Phase 1 — Ruby implementation catches up to spec

- Implement `TextRun#parse_formatting` properly:
  - Read `hp:run/@charPrIDRef`, look up matching `hh:charPr` in
    `header.xml`.
  - Extract bold, italic, underline (type != NONE), strikethrough,
    super/subscript.
  - Populate `@formatting` hash that existing predicate methods consume.
- Fix `TextRun#to_markdown` nesting so it emits
  `<u>~~<sup>***text***</sup>~~</u>` for fully styled runs.
- Implement paragraph heading detection (`styleIDRef` → `hh:style/@name`
  exact match against 차례 table).
- Implement list-item detection (paragraph numbering/bullet ref).
- Add dual image-tag support (`hc:img` + legacy `hp:img`).
- Add GFM footnote output (`[^N]` references; bodies appended at document
  end).
- Add HTML `<table>` fallback for tables with any span > 1.
- Wire `$$...$$` emission through existing `EqToLatex`; add fenced fallback
  on conversion failure.
- Add the text escape rules to run emission.
- **Gate:** every Ruby golden test passes byte-exact.

### Phase 2 — Wire the submodule into the extension

- Add `vendor/hwpx2md-spec` submodule with sparse checkout of `spec/`,
  `test/data/`, `test/golden/`.
- Add `scripts/update-spec.sh` and a `npm run test:parity` command.
- Extension tests will fail for everything it doesn't yet support — that's
  expected and fixed in Phase 3.

### Phase 3 — TypeScript implementation catches up to spec

- Extend `parseCharPrTable` in `src/converters/hwpx/ingest/styles.ts` to
  capture strikethrough, super/subscript. Keep color/size/font ignored.
- Implement paragraph heading detection matching the 차례 table.
- Implement list-item detection with 2-space-per-level indentation.
- Implement footnote reference + body emission.
- Port `lib/eq_to_latex/` from Ruby to TypeScript (new module under
  `src/converters/hwpx/eq_to_latex/`). Fallback to fenced `hwp-equation`
  block on conversion failure.
- Add HTML `<table>` fallback for span > 1 cases.
- Apply the shared escape rules.
- **Gate:** every TS golden test passes byte-exact against the
  submodule-pinned goldens.

### Phase 4 — Cross-check CI

- Add the optional dual-converter GitHub Action in the extension repo.
- Release: `hwpx2md` gem version bump + `hwpx2md-extension` marketplace
  version bump, both referencing the same `spec/hwpx-markdown-spec.md`
  version header.

### Phase 5 — Ongoing maintenance

- Any new HWPX construct: spec change + fixture + golden land in `hwpx2md`
  first. Extension bumps submodule, TS side implements, both sides green
  before either releases.
- Never add a feature to only one side.

## `EqToLatex` porting decision

**Decision: port Ruby `lib/eq_to_latex/` to TypeScript in Phase 3.**

The existing converter is mostly keyword-map tables (`syntax.rb`) and
regex passes (`processor.rb`, `converter.rb`), which translate directly to
TypeScript. Alternatives considered and rejected:

- **Shell out to Ruby from the extension** — Zero duplication but forces
  end users to have Ruby installed for math fidelity. Rejected.
- **Compile to WASM** — Best runtime UX, heaviest upfront cost, introduces
  a build-toolchain dependency the extension doesn't otherwise need.
  Rejected for v1.0; reconsider if TS port proves unmaintainable.
- **Defer math entirely** — TS keeps fenced `hwp-equation` forever.
  Rejected because it violates the "never add a feature to only one side"
  rule.

The TS port is one-time work; the regex tables don't change often enough
to make ongoing maintenance a burden.

## Open items

- The exact HWPX attributes that mark a paragraph as a list item (bullet
  vs. numbered, nesting depth) need to be locked in during Phase 1 by
  inspecting live fixtures, then frozen into the spec.
- Canonical handling of empty table cells, trailing whitespace, and
  Windows vs. Unix line endings in golden files will be decided when the
  first goldens are generated and committed.
- Whether golden files should be UTF-8 with BOM or without. (Default:
  without.)
