# HWPX Fixture Authoring Guide

Detailed per-fixture content specifications. Author each file in Hangul
Word Processor (HWP) and save as `.hwpx` format. Save paths are in
`test/data/<name>.hwpx`.

**Golden rule:** keep content synthetic — no real names, no real
addresses, no third-party copyrighted text. English placeholder text
is fine; Korean is only needed where the construct requires it
(heading styles, Korean punctuation).

**After saving each file**, verify with:

```bash
unzip -l test/data/<name>.hwpx | grep Contents
# Expected: Contents/header.xml and Contents/section0.xml present
```

If `unzip` reports "not a zipfile," the save format was wrong — HWP
may have saved as legacy `.hwp` binary. Use File → Save As and pick
"HWPX (*.hwpx)".

---

## 1. `hyperlink.hwpx`

**Purpose:** one external hyperlink in a paragraph.

**Content — exactly one paragraph:**

```
Visit Hangul Word Processor's site for more info.
```

**Formatting:**

- Select the text "Hangul Word Processor's site" (or just "site").
- Insert → Hyperlink (or Ctrl+K).
- Type URL: `https://www.hancom.com/`
- OK.

**Verify:**

```bash
unzip -p test/data/hyperlink.hwpx Contents/section0.xml | grep -o 'hp:hyperlink\|href\|https'
```

Expected: at least one hit.

---

## 2. `styles_basic.hwpx`

**Purpose:** bold, italic, underline, strikethrough — each applied
alone to a separate paragraph, plus one paragraph with all four
combined in sequence (NOT nested).

**Content — six paragraphs, one per line:**

```
Plain paragraph.
Bold paragraph.
Italic paragraph.
Underlined paragraph.
Struck-through paragraph.
Paragraph with bold, italic, underlined, and strike words.
```

**Formatting:**

- Paragraph 1 ("Plain paragraph."): no formatting.
- Paragraph 2: select all text, apply **Bold** (Ctrl+B).
- Paragraph 3: select all, apply *Italic* (Ctrl+I).
- Paragraph 4: select all, apply Underline (Ctrl+U).
- Paragraph 5: select all, apply Strikethrough.
- Paragraph 6: the word "bold" is Bold only. The word "italic" is
  Italic only. The word "underlined" is Underlined only. The word
  "strike" is Strikethrough only. The commas and "and" between them
  have NO formatting.

**Verify:**

```bash
unzip -p test/data/styles_basic.hwpx Contents/header.xml | grep -o 'hh:bold\|hh:italic\|hh:underline\|hh:strikeout' | sort -u
```

Expected: all four appear.

---

## 3. `styles_nested.hwpx`

**Purpose:** multiple character flags on the SAME run (combined
styling), plus super/subscript.

**Content — four paragraphs:**

```
Bold and italic together.
Underlined and bold.
Water H2O and squared x2.
Everything: maximum styling.
```

**Formatting:**

- Paragraph 1: select all text, apply Bold AND Italic.
- Paragraph 2: select all, apply Underline AND Bold.
- Paragraph 3: in "H2O", make the "2" subscript. In "x2", make the
  "2" superscript.
- Paragraph 4: on "maximum styling", apply Bold + Italic + Underline +
  Strikethrough all at once (nested styling).

**Verify:**

```bash
unzip -p test/data/styles_nested.hwpx Contents/header.xml | \
  grep -o 'hh:bold\|hh:italic\|hh:underline\|hh:strikeout\|position'
```

Expected: bold, italic, underline, strikeout, and `position`
(for sup/sub) all appear.

---

## 4. `headings_toc.hwpx`

**Purpose:** exercise the Korean Table-of-Contents style hierarchy
that the spec maps to Markdown headings.

**Content — seven paragraphs using specific HWP built-in styles:**

| # | Text                      | Style (Korean name)  | Output |
| - | ------------------------- | -------------------- | ------ |
| 1 | Document Title            | `차례 제목`           | `#`    |
| 2 | Part One                  | `차례 1`              | `##`   |
| 3 | Introductory paragraph.   | (default body)       | text   |
| 4 | Chapter 1                 | `차례 2`              | `###`  |
| 5 | Chapter content.          | (default body)       | text   |
| 6 | Chapter 2                 | `차례 2`              | `###`  |
| 7 | Deep section              | `차례 3`              | `####` |

**How to apply a style in HWP:**

1. Click the paragraph.
2. Open the Paragraph Styles panel (F6, or the style dropdown in the
   toolbar).
3. Select the style name from the list. The canonical names are:
   - `차례 제목` (TOC Heading)
   - `차례 1` (TOC 1)
   - `차례 2` (TOC 2)
   - `차례 3` (TOC 3)
4. These styles ship with HWP by default under the "차례" group in
   the style panel.

**Verify:**

```bash
unzip -p test/data/headings_toc.hwpx Contents/header.xml | grep -o 'name="차례[^"]*"' | sort -u
```

Expected: `name="차례 제목"`, `name="차례 1"`, `name="차례 2"`,
`name="차례 3"`.

---

## 5. `list_bullet.hwpx`

**Purpose:** flat bullet list plus one nested level.

**Content — five bulleted lines in this visual shape:**

```
• First item
• Second item
    • Nested child
    • Another nested child
• Third item
```

**Formatting:**

- Select all five lines, apply the bullet-list format (the bullet
  button in the toolbar, or Format → Bullets and Numbering).
- Select lines 3 and 4 ("Nested child", "Another nested child"),
  press Tab to demote them one level (or use Increase Indent in the
  toolbar).

**Verify:**

```bash
unzip -p test/data/list_bullet.hwpx Contents/section0.xml | \
  grep -o 'hp:numbering\|hh:heading\|BULLET\|headingType'
```

Expected: some form of bullet marker or numbering attribute present.

---

## 6. `list_numbered.hwpx`

**Purpose:** flat numbered list plus one nested level.

**Content — five numbered lines:**

```
1. First
2. Second
    1. Nested first
    2. Nested second
3. Third
```

**Formatting:**

- Select all lines, apply the numbered-list format (the 1-2-3
  button or Format → Bullets and Numbering → Numbered).
- Lines 3-4 ("Nested first", "Nested second"): press Tab to demote.
  They should renumber to `1.` and `2.` at the inner level.

**Verify:** same `grep` as `list_bullet.hwpx`, but the values should
differ (`NUMBER` / numeric indicator instead of `BULLET`).

---

## 7. `table_spans.hwpx`

**Purpose:** table with cells that span multiple columns and rows.
Forces the HTML `<table>` fallback (GFM pipe tables can't express
spans).

**Content — a 3-column × 3-row table:**

| Row | Col 1                       | Col 2                          | Col 3    |
| --- | --------------------------- | ------------------------------ | -------- |
| 1   | Header spanning two columns | (merged with Col 1)            | Third    |
| 2   | A                           | Spans two rows (merged down)   | B        |
| 3   | C                           | (merged from row 2)            | D        |

**How to create merged cells in HWP:**

1. Insert → Table, choose 3 columns × 3 rows.
2. Type the text into each cell as shown.
3. Row 1: select the two leftmost cells (Col 1 and Col 2 in row 1),
   right-click → Merge Cells.
4. Col 2: select cells in rows 2 and 3 of column 2, right-click →
   Merge Cells.

**Verify:**

```bash
unzip -p test/data/table_spans.hwpx Contents/section0.xml | \
  grep -oE 'colSpan="[0-9]+"|rowSpan="[0-9]+"' | sort -u
```

Expected: at least one `colSpan="2"` and one `rowSpan="2"`.

---

## 8. `image_hc.hwpx`

**Purpose:** one embedded image using the modern `hc:img` tag form
(default in current HWP versions).

**Content — two paragraphs with an image between them:**

```
A paragraph with an image.

[image here]

Trailing paragraph.
```

**Formatting:**

- Type "A paragraph with an image." and press Enter.
- Insert → Image → Picture. Pick any small PNG or JPG (under 100 KB
  preferred, synthetic/public-domain). A simple shape exported from
  a drawing app works.
- After inserting, press Enter and type "Trailing paragraph."

**Verify:**

```bash
unzip -l test/data/image_hc.hwpx | grep BinData
unzip -p test/data/image_hc.hwpx Contents/section0.xml | grep -o 'hc:img\|binaryItemIDRef'
```

Expected: at least one `BinData/*.png` (or `.jpg`) entry, and `hc:img`
reference in the section XML.

---

## 9. `image_hp_legacy.hwpx`

**Purpose:** one embedded image using the LEGACY `hp:img` tag form.

This is the tricky one: modern HWP versions save images as `hc:img`
by default. To get the legacy form, you need to either:

- **Option A:** save from an older HWP version (HWP 2010 or earlier).
- **Option B:** start from `image_hc.hwpx`, open as zip, hand-edit
  `Contents/section0.xml`, replace the `hc:img` tag with `hp:img`
  and the attribute `binaryItemIDRef` with `binItemIDRef`, repack.

**Option B step-by-step:**

```bash
cp test/data/image_hc.hwpx test/data/image_hp_legacy.hwpx
cd /tmp && rm -rf legacy_probe && mkdir legacy_probe && cd legacy_probe
unzip /Users/mskim/Development/wehanglul/hwpx2md-phase-0/test/data/image_hp_legacy.hwpx
# Edit Contents/section0.xml:
#   <hc:img ... binaryItemIDRef="..."/>  →  <hp:img ... binItemIDRef="..."/>
# (adjust both the namespace prefix and the attribute name)
# Then repack:
zip -r /Users/mskim/Development/wehanglul/hwpx2md-phase-0/test/data/image_hp_legacy.hwpx \
  mimetype Contents META-INF settings.xml version.xml content.hpf
```

**Verify:**

```bash
unzip -p test/data/image_hp_legacy.hwpx Contents/section0.xml | grep -o 'hp:img\|binItemIDRef'
```

Expected: `hp:img` and `binItemIDRef` present (NOT `hc:img` or
`binaryItemIDRef`).

If Option B feels fiddly, tell the controller and we'll defer this
fixture; the `hc:img` case covers the common path for Phase 0.

---

## 10. `footnotes.hwpx`

**Purpose:** two footnote references where the one referenced FIRST
has a HIGHER footnote id than the one referenced second. This locks
in the spec's rule that bodies are emitted in document-position order,
not numeric id order.

**Content — two paragraphs with inline footnote refs:**

```
First paragraph with a footnote[here].

Second paragraph with another footnote[here] here.
```

**Formatting:**

- Type "First paragraph with a footnote", then Insert → Footnote.
  Type the body: "Body of the first-referenced footnote."
- In HWP, the first footnote typically gets id=1. We need the FIRST
  reference to have a HIGHER id than the second. Workaround: insert
  footnotes in reverse order, then cut-and-paste the references to
  swap their positions. Easiest path:
  1. Start with "Second paragraph with another footnote" and insert
     a footnote there first. Body: "Body of the second-referenced
     footnote." This becomes id=1.
  2. Move cursor up to end of "First paragraph with a footnote" and
     insert another footnote. Body: "Body of the first-referenced
     footnote." This becomes id=2.
  3. Check: the text containing id=2 should appear first in the
     document, and id=1 second.

If that's too fiddly, any two footnotes will do — we'll adjust the
golden to match the actual id order.

**Verify:**

```bash
unzip -p test/data/footnotes.hwpx Contents/section0.xml | \
  grep -oE 'hp:footNote|num="[0-9]+"' | head -20
```

Expected: at least two `hp:footNote` hits with distinct `num` values.

---

## 11. `math_complex.hwpx`

**Purpose:** an equation the Ruby `EqToLatex` converter CANNOT
translate, so it falls back to the fenced `hwp-equation` code block.

**Content — one paragraph with one equation:**

```
Consider the expression below.

[equation here]
```

**Formatting — the equation:**

Use HWP's Equation editor (Insert → Object → Equation, or Ctrl+N, M).
Type an expression that uses HANGUL EQUATION KEYWORDS not handled
by the current `EqToLatex` converter. Good candidates:

- `LIM_{x -> 0} {sin x} over x` (limit + trigonometric)
- `INT_a^b f(x) dx + sum_{k=1}^n k^2` (integral + summation combined)
- Any Hangul-specific keyword like `부정적분` (indefinite integral) or
  similar Korean-language math keywords
- Nested fractions: `{{a over b} over {c over d}}`

Include an INTEGRAL somewhere, since `math_basic.hwpx` has only
fractions (see FIXTURES.md note).

**Verify:**

```bash
unzip -p test/data/math_complex.hwpx Contents/section0.xml | grep -c 'hp:equation\|hp:script'
```

Expected: at least 2 hits (one equation tag + one script tag).

---

## 12. `math_sqrt_indexed.hwpx`

**Purpose:** an indexed square root, i.e. the cube root of x. This
locks in the base/index ordering. The current `EqToLatex` has a bug
where base and index are swapped; the golden captures the CORRECT
output (`\sqrt[3]{x}`), Phase 1 fixes the bug.

**Content — one paragraph:**

```
The cube root of x: [equation here].
```

**Formatting — the equation:**

In HWP's Equation editor, enter:

```
root 3 of x
```

Or use the palette to insert a root symbol with index 3 and base x.
The resulting Hangul-equation script should contain `root` and `3`
and `x` in that order.

**Verify:**

```bash
unzip -p test/data/math_sqrt_indexed.hwpx Contents/section0.xml | \
  grep -oE 'root|sqrt|\\\\sqrt'
```

Expected: at least one `root` hit.

---

## 13. `kitchen_sink.hwpx`

**Purpose:** one document containing one example of EACH construct
above. This is the fixture that validates everything works together.

**Content — roughly 15–20 paragraphs:**

```
# Document Title (차례 제목 style)

## Part One (차례 1 style)

Introductory paragraph with **bold**, *italic*, <u>underlined</u>,
and ~~struck-through~~ words.

### Chapter 1 (차례 2 style)

Paragraph with ***bold-italic*** and <sup>superscript</sup> text.

A bullet list:
• Item one
• Item two

A numbered list:
1. First
2. Second

| Col A | Col B |
| ---   | ---   |
| a1    | b1    |
| a2    | b2    |

A simple equation: [fraction equation]

A footnote reference[here] demonstrating GFM footnotes.

A hyperlink: Visit [the HWP site](https://www.hancom.com/).

And an embedded image:

[image here]

[^footnote body at end of document]
```

Apply formatting following the rules from fixtures 2–12 above. One
example of each construct is sufficient — keep it tight.

**Verify:**

```bash
unzip -p test/data/kitchen_sink.hwpx Contents/section0.xml | wc -l
```

Expected: at least 200 lines of XML (non-trivial document).

---

## Completion checklist

Tick each off as you save the `.hwpx`:

- [ ] `hyperlink.hwpx`
- [ ] `styles_basic.hwpx`
- [ ] `styles_nested.hwpx`
- [ ] `headings_toc.hwpx`
- [ ] `list_bullet.hwpx`
- [ ] `list_numbered.hwpx`
- [ ] `table_spans.hwpx`
- [ ] `image_hc.hwpx`
- [ ] `image_hp_legacy.hwpx` (defer if Option B is too fiddly)
- [ ] `footnotes.hwpx`
- [ ] `math_complex.hwpx` (include an integral!)
- [ ] `math_sqrt_indexed.hwpx`
- [ ] `kitchen_sink.hwpx`

When a fixture lands in `test/data/`, run the `unzip` verification
command listed under its section. If the grep matches, the fixture
is structurally correct. Tell the controller and it will dispatch a
golden-authoring subagent for that fixture.
