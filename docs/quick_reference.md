# hwpx2md Quick Reference

## Installation

```ruby
# Gemfile
gem 'hwpx2md'

# Or install directly
gem install hwpx2md
```

## Basic Usage

```ruby
require 'hwpx2md'

doc = Hwpx2md::Document.new("document.hwpx")

# Convert
doc.to_markdown      # => String
doc.to_html          # => String

# Save
doc.save_as_markdown("output.md")
doc.save_as_html("output.html")
```

## Content Access

```ruby
doc.paragraphs       # => Array of Paragraph objects
doc.tables           # => Array of Table objects
doc.has_images?      # => true/false
doc.image_count      # => Integer
```

## Paragraphs

```ruby
doc.paragraphs.each do |para|
  para.to_s              # Plain text
  para.to_txt(doc)       # Markdown with footnotes
  para.font_size         # Font size in points
end
```

## Tables

```ruby
doc.tables.each do |table|
  table.row_count        # Number of rows
  table.column_count     # Number of columns
  table.has_header?      # Has header row?
  table.to_markdown      # Markdown table

  table.rows.each do |row|
    row.cells.each do |cell|
      cell.text          # Cell content
      cell.spans         # [col_span, row_span]
    end
  end
end
```

## Footnotes (from XML)

```ruby
doc.doc.xpath('//hp:ctrl[.//hp:footNote]').each do |ctrl|
  number = ctrl.at_xpath('.//hp:autoNum')['num']
  text = ctrl.at_xpath('.//hp:t')&.content
  puts "[^#{number}]: #{text}"
end
```

## Images

```ruby
# Extract all images
doc.extract_images("./images/", naming: :descriptive)

# Access metadata
doc.image_extractor.bin_items.each do |id, info|
  puts "#{id}: #{info[:path]}"
end
```

## Math Equations

```ruby
# Direct extraction from HWPX
doc.doc.xpath('//hp:script').each do |node|
  hangul = node.content
  latex = EqToLatex::Converter.new.convert(hangul)
  puts "$#{latex}$"
end

# EqToLatex Converter options
converter = EqToLatex::Converter.new
converter.convert('x sup 2')                    # => "$x^{2}$"
converter.convert('a over b', dollar_sign: false)  # => "\dfrac{a}{b}"
converter.convert('sum', display_mode: true)   # => "$\displaystyle \sum$"

# Sample conversions:
#   'x sup 2'           => '$x^{2}$'
#   '{a+b} over {c+d}'  => '$\dfrac{a+b}{c+d}$'
#   'sqrt {x}'          => '$\sqrt{x}$'
#   'sum from 1 to n'   => '$\sum_{1}^{n}$'
#   'alpha + beta'      => '$\alpha + \beta$'
```

## Styles

```ruby
# Paragraph styles
doc.paragraph_styles.each do |style|
  puts "#{style[:id]}: #{style[:name]}"
  props = style[:properties]
  puts "  Alignment: #{props[:horizontal_align]}" if props
end

# Character styles
doc.character_styles.each do |style|
  props = style[:properties]
  puts "#{style[:name]}: #{props[:height_pt]}pt" if props
end

# Font definitions
doc.font_definitions.each do |lang, fonts|
  fonts.each { |f| puts "#{lang}: #{f[:face]}" }
end

# Export styles to YAML
style_extractor = doc.instance_variable_get(:@style_extractor)
style_extractor.save_to("./styles/")  # Creates YAML files
```

## Database Export

```ruby
# Export
db = Hwpx2md::DbExport::Database.create("doc.hwpx", "doc.db")

# Query
db.document_info         # Document metadata
db.paragraphs            # All paragraphs
db.tables                # All tables
db.table_as_array(1)     # Table as 2D array
db.footnotes             # All footnotes
db.search("keyword")     # Full-text search

# Position queries
db.page_count            # Total pages
db.paragraphs_on_page(1) # Paragraphs on page 1
db.paragraph_position(1) # Position data for paragraph
db.hwp_to_mm(7200)       # Convert HWP units to mm (25.4)

# Multi-page content
db.line_segments(1)          # All line segments for paragraph
db.paragraph_spans_pages?(1) # Does paragraph span pages?
db.paragraph_pages(1)        # Pages paragraph appears on
db.paragraph_rects(1)        # Bounding rect per page
db.multi_page_paragraphs     # Find all multi-page paragraphs

# Image position queries
db.images_on_page(1)         # Images on page 1
db.image_position(1)         # Position data for image
db.image_rect(1)             # Bounding rect { page:, x:, y:, width:, height: }

# Math queries
db.math_nodes                # All math equations
db.math_node(1)              # Get equation by ID
db.paragraphs_with_math      # Find paragraphs containing math
db.math_in_paragraph(1)      # Get equations in specific paragraph
db.search_equations('sum')   # Search by equation text or LaTeX
db.math_summary              # { total_equations:, paragraphs_with_math: }

# Style queries
db.paragraph_styles          # All paragraph styles
db.paragraph_style('0')      # Get style by ID
db.paragraph_style_by_name('본문')  # Get style by name
db.character_styles          # All character styles (named styles only)
db.character_style('0')      # Get character style by ID
db.character_properties      # All character properties (charPr entries)
db.character_property('charPr_0')  # Get specific charPr
db.font_definitions          # All font definitions
db.fonts_by_language('hangul')    # Fonts for specific language
db.font_by_name('맑은 고딕')       # Get font by name
db.styles_summary            # Summary counts of all style types

# Export
db.to_markdown           # Regenerate markdown
db.to_html               # Regenerate HTML

db.close
```

## Raw XML Access

```ruby
# Nokogiri document
xml = doc.doc

# XPath queries (use hp: namespace)
xml.xpath('//hp:p')           # All paragraphs
xml.xpath('//hp:tbl')         # All tables
xml.xpath('//hp:t')           # All text nodes
xml.xpath('//hp:script')      # All equations
xml.xpath('//hp:pic')         # All images
```

## HWPX Structure

```
# Content (Contents/section*.xml)
hp:p          Paragraph
  hp:run        Text run (charPrIDRef="0")
    hp:t          Text content
    hp:ctrl       Control (contains footnotes)
      hp:footNote   Footnote
        hp:autoNum    Footnote number
        hp:t          Footnote text
    hp:script     Math equation
  hp:linesegarray Line position data
    hp:lineseg      Per-line position (pageNum, textPos, vertPos...)

hp:tbl        Table
  hp:tr         Row
    hp:tc         Cell
      hp:subList    Cell content container
        hp:p          Paragraph in cell

hp:pic        Image
  hp:pos        Position (vertRelTo, horzRelTo, vertOffset...)
  hp:sz         Size (width, height in HWP units)
  hp:imgRect    Image source (hc:img/@binItemIDRef)

# Styles (Contents/header.xml)
hh:refList      Style definitions container
  hh:fontfaces    Font definitions
    hh:fontface     Font (lang="hangul", hh:font face="맑은 고딕")
  hh:charProperties  Character properties
    hh:charPr       Character property set (id="0")
  hh:paraProperties  Paragraph properties
    hh:paraPr       Paragraph property set
  hh:styles       Named styles
    hh:style        Style (type="para" or "char", id="0", name="본문")
```

## CLI Usage

```bash
# Convert to markdown
hwpx2md document.hwpx

# Convert to HTML
hwpx2md document.hwpx --html

# Specify output
hwpx2md document.hwpx -o output.md

# Extract images
hwpx2md document.hwpx --images ./images/
```
