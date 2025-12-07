# HWPX Document Structure and Ruby Usage Guide

This document explains the internal structure of HWPX files and how to use Ruby scripts to extract and manipulate content.

## Table of Contents

1. [HWPX File Structure](#hwpx-file-structure)
2. [XML Namespaces](#xml-namespaces)
3. [Document Elements](#document-elements)
4. [Ruby API Overview](#ruby-api-overview)
5. [Working with Paragraphs](#working-with-paragraphs)
6. [Working with Tables](#working-with-tables)
7. [Working with Footnotes](#working-with-footnotes)
8. [Working with Images](#working-with-images)
9. [Working with Math Equations](#working-with-math-equations)
10. [Database Export](#database-export)

---

## HWPX File Structure

HWPX is the XML-based format for Hangul Word Processor (한글). It's a ZIP archive containing XML files:

```
document.hwpx (ZIP archive)
├── Contents/
│   ├── header.xml          # Document metadata, binary item references
│   ├── section0.xml        # Main document content
│   ├── section1.xml        # Additional sections (if any)
│   └── ...
├── BinData/
│   ├── BIN0001.png         # Embedded images
│   ├── BIN0002.jpg
│   └── ...
├── Preview/
│   └── PrvImage.png        # Document preview thumbnail
└── mimetype                 # MIME type declaration
```

### Key Files

| File | Purpose |
|------|---------|
| `Contents/header.xml` | Document properties, font definitions, binary item mappings |
| `Contents/section*.xml` | Actual document content (paragraphs, tables, images) |
| `BinData/*` | Embedded binary files (images, OLE objects) |

---

## XML Namespaces

HWPX uses several XML namespaces:

| Prefix | Namespace | Purpose |
|--------|-----------|---------|
| `hp:` | Hangul Processor | Main content elements (paragraphs, runs, tables) |
| `hs:` | Hangul Section | Section-level elements |
| `hc:` | Hangul Common | Common/shared elements |

Example XML structure:
```xml
<hs:sec>
  <hp:p>
    <hp:run>
      <hp:t>Hello World</hp:t>
    </hp:run>
  </hp:p>
</hs:sec>
```

---

## Document Elements

### Paragraph Structure (`hp:p`)

```xml
<hp:p>
  <hp:pPr>                     <!-- Paragraph properties -->
    <hp:align>center</hp:align>
  </hp:pPr>
  <hp:run>                     <!-- Text run container -->
    <hp:t>Regular text</hp:t>  <!-- Text content -->
  </hp:run>
  <hp:run>
    <hp:t charStyleIDRef="1">Bold text</hp:t>
  </hp:run>
  <hp:linesegarray/>           <!-- Line break -->
</hp:p>
```

### Table Structure (`hp:tbl`)

```xml
<hp:tbl>
  <hp:tblGrid>
    <hp:gridCol w="1000"/>     <!-- Column definitions -->
    <hp:gridCol w="2000"/>
  </hp:tblGrid>
  <hp:tr>                      <!-- Table row -->
    <hp:tc>                    <!-- Table cell -->
      <hp:cellAddr colAddr="0" rowAddr="0"/>
      <hp:cellSpan colSpan="1" rowSpan="1"/>
      <hp:subList>
        <hp:p>                 <!-- Cell content (paragraphs) -->
          <hp:run><hp:t>Cell text</hp:t></hp:run>
        </hp:p>
      </hp:subList>
    </hp:tc>
  </hp:tr>
</hp:tbl>
```

### Footnote Structure (`hp:footNote`)

```xml
<hp:run>
  <hp:ctrl>                    <!-- Control wrapper -->
    <hp:footNote>
      <hp:autoNum num="1"/>    <!-- Footnote number -->
      <hp:t>Footnote text content here</hp:t>
    </hp:footNote>
  </hp:ctrl>
</hp:run>
```

### Image Structure (`hp:pic`)

```xml
<hp:pic>
  <hp:picPr>
    <hp:sz cx="100000" cy="50000"/>  <!-- Dimensions in HWP units -->
  </hp:picPr>
  <hp:imgRect>
    <hp:img binItemIDRef="BIN0001"/>  <!-- Reference to BinData file -->
  </hp:imgRect>
</hp:pic>
```

### Math Equation Structure (`hp:script`)

```xml
<hp:run>
  <hp:script>a ^2 + b ^2 = c ^2</hp:script>  <!-- Hangul equation syntax -->
</hp:run>
```

---

## Ruby API Overview

### Basic Usage

```ruby
require 'hwpx2md'

# Open document
doc = Hwpx2md::Document.new("document.hwpx")

# Convert to formats
markdown = doc.to_markdown
html = doc.to_html

# Save output
doc.save_as_markdown("output.md")
doc.save_as_html("output.html")

# Access raw XML
doc.doc  # => Nokogiri::XML::Document
```

### Document Properties

```ruby
doc = Hwpx2md::Document.new("document.hwpx")

# Document metadata
doc.font_size              # => Default font size (points)
doc.page_properties        # => { page_width:, page_height:, margins... }
doc.paragraph_styles       # => Array of paragraph style definitions
doc.character_styles       # => Array of character style definitions
doc.font_definitions       # => Hash of fonts by language

# Content counts
doc.has_images?            # => true/false
doc.image_count            # => Number of images
doc.paragraphs.count       # => Number of paragraphs
doc.tables.count           # => Number of tables
```

---

## Working with Paragraphs

### Iterating Paragraphs

```ruby
doc = Hwpx2md::Document.new("document.hwpx")

# Using container class
doc.paragraphs.each do |paragraph|
  puts paragraph.to_s           # Plain text
  puts paragraph.to_txt(doc)    # Markdown with footnotes
  puts paragraph.font_size      # Font size
  puts paragraph.alignment      # left, center, right
end

# Using raw XML
doc.doc.xpath('//hs:sec/hp:p').each do |p_node|
  # Extract all text
  text = p_node.xpath('.//hp:t').map(&:content).join
  puts text
end
```

### Extracting Text Runs with Formatting

```ruby
doc.doc.xpath('//hs:sec//hp:p').each do |p_node|
  p_node.xpath('.//hp:run').each do |run|
    run.xpath('.//hp:t').each do |t_node|
      text = t_node.content
      style_ref = t_node['charStyleIDRef']
      puts "#{text} (style: #{style_ref})"
    end
  end
end
```

### Finding Paragraphs by Content

```ruby
# Search for paragraphs containing specific text
doc.doc.xpath('//hs:sec//hp:p').select do |p_node|
  text = p_node.xpath('.//hp:t').map(&:content).join
  text.include?("search term")
end
```

---

## Working with Tables

### Basic Table Access

```ruby
doc = Hwpx2md::Document.new("document.hwpx")

doc.tables.each do |table|
  puts "Rows: #{table.row_count}, Columns: #{table.column_count}"
  puts "Has header: #{table.has_header?}"
  puts table.to_markdown
end
```

### Extracting Table Data as Array

```ruby
doc.tables.each do |table|
  table.rows.each_with_index do |row, row_idx|
    row.cells.each_with_index do |cell, col_idx|
      puts "[#{row_idx},#{col_idx}] = #{cell.text}"
    end
  end
end
```

### Table Cell Properties

```ruby
table = doc.tables.first
table.rows.each do |row|
  row.cells.each do |cell|
    puts "Text: #{cell.text}"
    puts "Position: #{cell.position}"        # [col, row]
    puts "Span: #{cell.spans}"               # [col_span, row_span]
    puts "Merged: #{cell.merged?}"
    puts "V-Align: #{cell.vertical_align}"   # top, center, bottom
    puts "H-Align: #{cell.horizontal_align}" # left, center, right
  end
end
```

### Converting Table to Hash

```ruby
def table_to_hash(table)
  headers = table.rows.first.cells.map(&:text)

  table.rows[1..].map do |row|
    headers.zip(row.cells.map(&:text)).to_h
  end
end

# Usage
data = table_to_hash(doc.tables.first)
# => [{"Name" => "John", "Age" => "30"}, {"Name" => "Jane", "Age" => "25"}]
```

---

## Working with Footnotes

### Extracting Footnotes from XML

```ruby
doc = Hwpx2md::Document.new("document.hwpx")

footnotes = []

doc.doc.xpath('//hs:sec//hp:p').each do |p_node|
  # Get paragraph text (excluding footnote content)
  para_text = p_node.xpath('.//hp:t[not(ancestor::hp:ctrl)]').map(&:content).join

  # Find footnotes in this paragraph
  p_node.xpath('.//hp:ctrl').each do |ctrl_node|
    footnote_node = ctrl_node.at_xpath('.//hp:footNote')
    next unless footnote_node

    auto_num = footnote_node.at_xpath('.//hp:autoNum')
    number = auto_num ? auto_num['num'].to_i : nil
    text = ctrl_node.at_xpath('.//hp:t')&.content

    footnotes << {
      number: number,
      text: text,
      paragraph_context: para_text[0..100]
    }
  end
end

footnotes.each do |fn|
  puts "[^#{fn[:number]}]: #{fn[:text]}"
end
```

### Using Paragraph Class

```ruby
doc = Hwpx2md::Document.new("document.hwpx")

doc.paragraphs.each do |paragraph|
  # to_txt includes footnote markers [^N] and definitions
  text_with_footnotes = paragraph.to_txt(doc)

  if text_with_footnotes =~ /\[\^\d+\]/
    puts text_with_footnotes
  end
end
```

### Building Footnote Index

```ruby
def extract_footnotes(doc)
  index = {}

  doc.doc.xpath('//hp:ctrl[.//hp:footNote]').each do |ctrl|
    auto_num = ctrl.at_xpath('.//hp:footNote//hp:autoNum')
    number = auto_num['num'].to_i if auto_num
    text = ctrl.at_xpath('.//hp:t')&.content

    index[number] = text if number
  end

  index.sort.to_h
end

footnotes = extract_footnotes(doc)
footnotes.each do |num, text|
  puts "[^#{num}]: #{text}"
end
```

---

## Working with Images

### Checking for Images

```ruby
doc = Hwpx2md::Document.new("document.hwpx")

if doc.has_images?
  puts "Document contains #{doc.image_count} images"
end
```

### Extracting Images

```ruby
# Extract all images to a directory
doc.extract_images("./output/images", naming: :descriptive)

# Naming options:
#   :sequential  - image_001.png, image_002.jpg
#   :original    - keeps original filename from HWPX
#   :descriptive - page1_img1.png (default)
```

### Accessing Image Metadata

```ruby
doc.image_extractor.bin_items.each do |id, info|
  puts "ID: #{id}"
  puts "Path in archive: #{info[:path]}"
  puts "Format: #{info[:format]}"
end
```

### Finding Images in Document

```ruby
doc.doc.xpath('//hp:pic').each do |pic_node|
  # Get dimensions
  sz = pic_node.at_xpath('.//hp:sz')
  width = sz['cx'].to_i if sz   # In HWP units (1/7200 inch)
  height = sz['cy'].to_i if sz

  # Get binary reference
  img = pic_node.at_xpath('.//hp:img')
  bin_item_id = img['binItemIDRef'] if img

  puts "Image: #{bin_item_id}, Size: #{width}x#{height}"
end
```

---

## Working with Math Equations

### Extracting Equations

```ruby
doc = Hwpx2md::Document.new("document.hwpx")

doc.doc.xpath('//hp:script').each do |script_node|
  hangul_eq = script_node.content

  # Convert to LaTeX
  latex = EqToLatex::Converter.new.convert(hangul_eq)

  puts "Original: #{hangul_eq}"
  puts "LaTeX: #{latex}"
end
```

### Hangul Equation Syntax

Common Hangul equation patterns:

| Hangul | LaTeX | Meaning |
|--------|-------|---------|
| `a ^2` | `a^{2}` | Superscript |
| `a _2` | `a_{2}` | Subscript |
| `a over b` | `\frac{a}{b}` | Fraction |
| `sqrt a` | `\sqrt{a}` | Square root |
| `sum` | `\sum` | Summation |
| `int` | `\int` | Integral |
| `alpha` | `\alpha` | Greek letters |

### Batch Converting Equations

```ruby
def extract_all_equations(doc)
  equations = []

  doc.doc.xpath('//hp:script').each do |node|
    original = node.content
    latex = EqToLatex::Converter.new.convert(original)

    equations << {
      original: original,
      latex: latex,
      display: "$#{latex}$"
    }
  end

  equations
end
```

---

## Database Export

### Exporting to SQLite

```ruby
require 'hwpx2md'

# Method 1: Using Database.create
db = Hwpx2md::DbExport::Database.create(
  "document.hwpx",
  "output.db",
  image_mode: :both  # :path, :blob, or :both
)

# Method 2: Using Exporter directly
doc = Hwpx2md::Document.new("document.hwpx")
exporter = Hwpx2md::DbExport::Exporter.new("output.db", image_mode: :both)
exporter.export(doc)
db = Hwpx2md::DbExport::Database.new("output.db")
```

### Database Schema Overview

```
document_info     - Document metadata (single row)
content_elements  - Ordered content references
paragraphs        - Paragraph content and properties
text_runs         - Text segments within paragraphs
tables            - Table structure
table_rows        - Table rows
table_cells       - Table cells
cell_paragraphs   - Paragraphs within cells
footnotes         - Footnote content
math_nodes        - Math equations (original + LaTeX)
images            - Image metadata and optional BLOB
bookmarks         - Named locations
paragraph_styles  - Style definitions
character_styles  - Character formatting styles
font_definitions  - Font mappings
```

### Querying the Database

```ruby
db = Hwpx2md::DbExport::Database.new("output.db")

# Document info
info = db.document_info
puts "File: #{info[:filename]}"
puts "Paragraphs: #{info[:paragraph_count]}"

# Get all paragraphs
db.paragraphs.each do |p|
  puts p[:plain_text]
end

# Find specific content
results = db.find_paragraphs(text: "search term")

# Get tables
db.tables.each do |t|
  puts "Table: #{t[:row_count]}x#{t[:column_count]}"
  array = db.table_as_array(t[:id])
  # array is 2D: [["header1", "header2"], ["row1col1", "row1col2"], ...]
end

# Get footnotes
db.footnotes.each do |fn|
  puts "[^#{fn[:footnote_number]}]: #{fn[:footnote_text]}"
end

# Full-text search
db.search("keyword").each do |result|
  puts "Found in #{result[:type]}: #{result[:match]}"
end

# Export back to formats
markdown = db.to_markdown
html = db.to_html

db.close
```

### Extracting Images from Database

```ruby
db = Hwpx2md::DbExport::Database.new("output.db")

# List images
db.images.each do |img|
  puts "#{img[:original_filename]} (#{img[:mime_type]})"
end

# Extract all images with BLOB data
paths = db.extract_images("./extracted_images/")
# => { 1 => "./extracted_images/image1.png", 2 => "..." }

# Get single image binary
data = db.image_data(1)
File.binwrite("image.png", data) if data

db.close
```

---

## Complete Example Script

```ruby
#!/usr/bin/env ruby
require 'hwpx2md'

def analyze_document(path)
  doc = Hwpx2md::Document.new(path)

  puts "=" * 60
  puts "Document Analysis: #{File.basename(path)}"
  puts "=" * 60

  # Basic stats
  puts "\n## Statistics"
  puts "- Paragraphs: #{doc.paragraphs.count}"
  puts "- Tables: #{doc.tables.count}"
  puts "- Images: #{doc.image_count}"

  # Page properties
  props = doc.page_properties
  puts "\n## Page Properties"
  puts "- Size: #{props[:page_width]}x#{props[:page_height]} (HWP units)"

  # Tables
  if doc.tables.any?
    puts "\n## Tables"
    doc.tables.each_with_index do |table, i|
      puts "Table #{i+1}: #{table.row_count}x#{table.column_count}"
    end
  end

  # Footnotes
  footnotes = []
  doc.doc.xpath('//hp:ctrl[.//hp:footNote]').each do |ctrl|
    num = ctrl.at_xpath('.//hp:autoNum')&.[]('num')
    text = ctrl.at_xpath('.//hp:t')&.content
    footnotes << { number: num, text: text } if num
  end

  if footnotes.any?
    puts "\n## Footnotes"
    footnotes.each { |fn| puts "[^#{fn[:number]}]: #{fn[:text]}" }
  end

  # Math equations
  equations = doc.doc.xpath('//hp:script').map(&:content)
  if equations.any?
    puts "\n## Math Equations"
    equations.each_with_index do |eq, i|
      latex = EqToLatex::Converter.new.convert(eq)
      puts "#{i+1}. #{eq} → $#{latex}$"
    end
  end
end

# Run
if ARGV[0]
  analyze_document(ARGV[0])
else
  puts "Usage: ruby script.rb document.hwpx"
end
```

---

## Tips and Best Practices

1. **Always close documents** - Use blocks or ensure cleanup:
   ```ruby
   Hwpx2md::Document.open("file.hwpx") do |doc|
     # work with doc
   end
   ```

2. **Handle encoding** - HWPX content is UTF-8:
   ```ruby
   File.write("output.md", doc.to_markdown, encoding: 'UTF-8')
   ```

3. **XPath with namespaces** - Use namespace prefixes:
   ```ruby
   doc.doc.xpath('//hp:p')      # Correct
   doc.doc.xpath('//p')         # Won't work
   ```

4. **Check for nil** - Content may be missing:
   ```ruby
   text = node.at_xpath('.//hp:t')&.content || ''
   ```

5. **Database for large documents** - Export to SQLite for complex queries:
   ```ruby
   db = Hwpx2md::DbExport::Database.create("large.hwpx", "large.db")
   # Query efficiently with SQL
   ```
