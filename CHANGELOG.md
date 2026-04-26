# Changelog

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