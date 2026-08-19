# Changelog

## v0.3.0 — mixed-content paragraphs

Four defects, every one invisible to the 15-fixture corpus because it contained
none of the constructs. **This changes output for documents that already
converted "successfully".**

  - table cells can hold IMAGES. A cell harvested .//hp:t and nothing else, so a
    cell containing a plate rendered &nbsp;. Chapter 07 of the 485-page reference
    manuscript is 52 pages of exactly that: 99 pics over 94 embedded BinData
    entries, all discarded. The walker compounded it by returning at the table
    branch before ever looking for pics, so free-standing pics in those
    paragraphs went too. After: 99 references, 94 assets, 3 &nbsp;.
  - a pic's CAPTION is its alt text, not prose of the paragraph beside it. It
    lives at hp:pic > hp:caption > hp:subList > hp:p > hp:run > hp:t, and every
    query in Paragraph used a descendant axis — so the caption was spliced into
    the middle of the sentence next to it ("우리나" + "이 태 섭" + "라는") AND
    emitted a second time when its own run was visited. Nine call sites.
  - caption() read only the FIRST hp:t. Indistinguishable from correct across all
    11 captions in the reference book because the extra nodes are whitespace; a
    caption split across two styled runs lost everything after the first.
  - table cell paragraphs join with a SPACE. to_markdown used `text`, a bare join
    of .//hp:t, so a two-paragraph cell read "(이화회관)서울특별시" as one word.
    Now uses text_for_html. `text` and `to_s` are untouched — db_export consumes
    them for an unrelated surface.

Corpus grown 15 -> 18 with fixtures cut from a real Korean manuscript, each
watched red before its fix. The parity harness now FLUNKS rather than skips on a
missing golden, and has a MIN_FIXTURES guard: a suite that can pass while
measuring nothing is worse than no suite, because it is believed.

## v0.2.0
  - Phase 0: spec/hwpx-markdown-spec.md v1.0.0 + 15 fixture corpus + 15 byte-exact goldens
  - Phase 1: full Markdown contract — bold, italic, underline, strikethrough,
    sup/sub with HTML-outer-Markdown-inner nesting; TOC heading mapping
    (차례 제목 → #, 차례 1..3 → ##/###/####); bullet + numbered lists with
    per-level sequential counter; HTML <table> fallback for spans;
    image extraction with <fixture>-<binItemID>.<ext> naming; hyperlink
    rendering; GFM footnotes (document-position order); math display
    wrapping ($$LaTeX$$) via EqToLatex with apply_sqrt fix; fenced
    hwp-equation fallback; text escape rules
  - parity test harness with 15 byte-exact golden assertions

## v0.0.4
  - eq_to_latex added
    - parse eqn math to latex math
  
## v0.0.3
  - footnote parsing

## v0.0.1
  - implemented 
    - document.rb
      - def to_markdown
      - def build_styles_hash

    - paragaph.rb
      - def to_markdown(document)

    - text_run.rb 
      - def to_markdown