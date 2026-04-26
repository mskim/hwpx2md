# HWPX → Markdown Mapping Specification

**Version:** 1.0.0
**Last reviewed:** 2026-04-24
**Status:** Active

This document defines the byte-level contract that both
`hwpx2md` (Ruby gem) and `hwpx2md-extension` (VSCode/TypeScript)
MUST satisfy. A commit that changes this file MUST also touch
`test/golden/` (and vice versa).

---

## HWPX → Markdown mapping contract

### Character-run styling

Styling is read from the `hh:charPr` definition referenced by each
`hp:run/@charPrIDRef`. Styling attributes that appear directly on `hp:run`
or its descendants rather than through a referenced `hh:charPr` definition
are ignored (for example, an ad-hoc `bold="true"` on `hp:run` that is not
mediated by `charPrIDRef` produces no `**` wrapping).

| HWPX source                                        | Markdown                    |
| -------------------------------------------------- | --------------------------- |
| `hh:charPr/hh:bold`                                | `**text**`                  |
| `hh:charPr/hh:italic`                              | `*text*`                    |
| bold + italic                                      | `***text***`                |
| `hh:charPr/hh:underline[@type!="NONE"]`            | `<u>text</u>`               |
| `hh:charPr/hh:strikeout[@type!="NONE"]`            | `~~text~~`                  |
| `hh:charPr/hh:supscript`                           | `<sup>text</sup>`           |
| `hh:charPr/hh:subscript`                           | `<sub>text</sub>`           |
| `hh:charPr/@textColor`                             | ignored (no output)         |
| `hh:charPr/@height` (font size)                    | ignored (no output)         |
| `hh:charPr/@fontRef` (font family)                 | ignored (no output)         |

**Nesting order** when multiple flags are set on the same run (outer → inner):

```
<u><sup>~~***text***~~</sup></u>
```

All HTML tags are outermost, all Markdown delimiters innermost. This
arrangement is deliberate: CommonMark's emphasis rules require `*` and `_`
delimiters to be flanked by whitespace or punctuation, and adjacency to
HTML tags (`<sup>***` or `***</sup>`) breaks emphasis parsing on several
renderers (including GitHub's). Keeping Markdown inside HTML ensures every
emphasis delimiter wraps plain text only.

Specific outer-to-inner order:

1. `<u>` underline (HTML, outermost)
2. `<sup>` / `<sub>` (HTML; mutually exclusive)
3. `~~` strikethrough (GFM)
4. `***` bold + italic (Markdown, innermost, wrapping text)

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

A paragraph is emitted as a list item when `hp:p` carries paragraph
properties referencing a bullet or numbering definition. The default
attribute set the spec starts with:

- `hp:p/@paraPrIDRef` → `hh:paraPr` whose child `hh:heading/@type` is
  `BULLET` or `NUMBER`, OR
- `hp:p/@paraPrIDRef` → `hh:paraPr` with a non-zero `hh:numbering/@id`.

These defaults will be validated against live fixtures during Phase 1 and
corrected in-spec if HWPX actually uses a different attribute path; if
correction is needed, Phase 0 goldens for `list_bullet.hwpx` and
`list_numbered.hwpx` are regenerated as part of that correction commit.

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
| `hp:lineBreak` inside a run                   | two trailing spaces + `\n` (GFM soft break) outside tables; `<br>` inside GFM pipe-table cells |
| `hp:tbl` with all spans == 1                  | GFM pipe table, cells left-aligned                  |
| `hp:tbl` with any `colSpan` > 1 or `rowSpan` > 1 | HTML `<table>` fallback with `colspan`/`rowspan`  |
| `hc:img` (modern)                             | `![](<assets>/<fixture>-<binItemID>.<ext>)` + image extracted |
| `hp:img` with `binItemIDRef` (legacy)         | same as `hc:img`                                    |
| `hp:equation/hp:script`                       | `$$<latex>$$` via `EqToLatex`; on failure, fenced fallback (below) |
| footnote `hp:ctrl` with id N                  | reference emits `[^N]`; bodies emit `[^N]: ...` at end of document in **document-position order of first reference** (not numeric id order) |
| hyperlink run                                 | `[text](url)`                                       |
| HWPX divider control                          | `---` on its own line                               |

**Math fenced fallback** (when `EqToLatex` raises):

````
```hwp-equation
<raw hp:script source>
```
````

An implementation warning is logged but the conversion does not fail.

### Attributes and elements that are intentionally dropped

Both implementations MUST drop the following silently (no warning, no
output). Explicit enumeration prevents the failure mode where one side
passes unknown content through as raw text while the other strips it.

- Paragraph alignment (`hh:paraPr/@align`) — no portable Markdown equivalent.
- Character color (`@textColor`, `@shadeColor`), font size (`@height`),
  font family (`@fontRef`) — per project direction.
- Indent and margins that aren't list-level structure.
- Revision marks, comments, document metadata (author, title, etc.).
- `hp:ctrl` variants other than footnotes: page breaks (`@ctrlId="pb"`),
  column breaks, section breaks, bookmarks, index entries, auto-numbering
  fields (`hp:fieldBegin` / `hp:fieldEnd`), cross-references.
- `hp:ruby` ruby annotations — render the base text only, drop the ruby.
- `hp:markpenBegin` / `hp:markpenEnd` highlighter markers — drop the
  markers, keep the text.
- Vertical-text run variants — render horizontally.
- Headers, footers, page numbers.

New HWPX constructs encountered during implementation that are not yet in
the mapping or drop-list MUST be added to this list explicitly before
either implementation silently handles them.

### Text escape rules

Applied to the literal text content of every run (the characters that
came from HWPX `hp:t` text nodes) **before** any Markdown or HTML wrapper
is applied around them. Escape rules apply ONLY to HWPX-sourced text
content — they MUST NOT be applied to wrapper characters the emitter
generates (`**`, `*`, `~~`, `<u>`, `<sup>`, `<table>`, `[^N]`, etc.).
Stated differently: wrapping happens after escaping, and the wrapper
characters themselves are never escaped.

Both implementations MUST apply these rules in the order listed.

| Character | Escaped form | When |
| --------- | ------------ | ---- |
| `\`       | `\\`         | always |
| `*`       | `\*`         | always |
| `_`       | `\_`         | always |
| `` ` ``   | `` \` ``     | always |
| `[`       | `\[`         | always |
| `]`       | `\]`         | always |
| `<`       | `\<`         | always (to keep `<` literal vs. HTML) |
| `>`       | `\>`         | when at the start of the paragraph's emitted text or immediately after a `hp:lineBreak` (to prevent blockquote misinterpretation) |
| `#`       | `\#`         | when at the start of the paragraph's emitted text or immediately after a `hp:lineBreak` (to prevent heading misinterpretation) |
| `~`       | `\~`         | always (strikethrough collision) |
| `|`       | `\|`         | inside table cells only |

### Whitespace handling

The following codepoints are treated as *collapsible whitespace* — runs of
two or more in sequence collapse to a single regular space (U+0020):

| Codepoint | Name              |
| --------- | ----------------- |
| U+0020    | Regular space     |
| U+0009    | Tab               |
| U+00A0    | Non-breaking space (NBSP) |

The following HWPX elements and codepoints are *preserved verbatim* and
are NOT collapsed:

| Source          | Emitted as                                         |
| --------------- | -------------------------------------------------- |
| `hp:tab`        | U+0009 tab character, literal                      |
| `hp:fwSpace`    | U+3000 ideographic space, literal                  |
| U+3000 in `hp:t` | U+3000, literal (common in Korean typography)     |
| U+200B..U+200D  | Zero-width chars, literal                          |

Leading and trailing collapsible whitespace within a paragraph is stripped
after collapse. Paragraph boundaries always emit as a single blank line
(`\n\n`).

**Tab vs. `hp:tab` asymmetry:** a U+0009 tab character appearing inside a
text run (`hp:t`) is collapsible whitespace (it becomes a regular space
when runs of whitespace collapse). An `hp:tab` *element* is a structural
tab and emits as a literal U+0009 in the output. These are different
sources with different semantics; both implementations must respect the
distinction.

## Determinism requirements

Byte-exact golden comparison only works if both implementations emit
identical bytes for identical inputs. The following rules close the gaps
where the two language runtimes could otherwise diverge.

**File encoding:** UTF-8, no byte-order mark.

**Line endings:** LF (`\n`) only. Golden files MUST NOT contain CR. CI
enforces this via a pre-commit lint.

**Trailing newline:** every golden `.md` ends with exactly one `\n`.

**Footnote body ordering:** bodies appear at the end of the document in
document-position order of their first reference, not by numeric id.

**Image extraction:**

- Filename scheme: `<fixture-basename>-<binItemID>.<original-extension>`
  e.g. `kitchen_sink-3.png`. This avoids collisions when multiple HWPX
  `BinData/` entries share a basename.
- Images are extracted raw from the HWPX zip. Neither implementation
  re-encodes (no Pillow, no sharp, no mini_magick, no ImageMagick). SHA-256
  equality depends on this.
- The `<fixture>.assets/` directory listing is compared by sorted file name
  plus SHA-256 of each file.

**Floating-point numbers** (e.g. in generated LaTeX): MUST use fixed
formatting, never the language's default-precision float stringifier. Spec
the exact format in this file when the first fixture needs it.
