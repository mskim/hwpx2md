# Database Schema Reference

The `Hwpx2md::DbExport` module exports HWPX documents to SQLite databases. Each database stores one document.

## Entity Relationship Diagram

```
┌─────────────────┐
│  document_info  │ (single row)
└────────┬────────┘
         │
         ├──────────────────────────────────────┐
         │                                      │
         ▼                                      ▼
┌─────────────────┐                    ┌─────────────────┐
│content_elements │                    │     styles      │
│  (ordering)     │                    │  (3 tables)     │
└────────┬────────┘                    └─────────────────┘
         │
    ┌────┴────┬──────────┐
    ▼         ▼          ▼
┌────────┐ ┌──────┐ ┌────────┐
│paragra-│ │tables│ │images  │
│  phs   │ │      │ │        │
└───┬────┘ └──┬───┘ └────────┘
    │         │
    ▼         ▼
┌────────┐ ┌──────────┐
│text_   │ │table_rows│
│ runs   │ └────┬─────┘
└───┬────┘      │
    │           ▼
    │      ┌──────────┐
    │      │table_    │
    │      │  cells   │
    │      └────┬─────┘
    │           │
    ▼           ▼
┌────────┐ ┌──────────────┐
│footnot-│ │cell_         │
│  es    │ │  paragraphs  │
└────────┘ └──────────────┘
┌────────┐
│math_   │
│ nodes  │
└────────┘
```

## Tables

### document_info

Single row containing document metadata.

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Always 1 (enforced) |
| filename | TEXT | Original filename |
| original_path | TEXT | Full path to source file |
| default_font_size | INTEGER | Default font size (points) |
| page_width | INTEGER | Page width (HWP units) |
| page_height | INTEGER | Page height (HWP units) |
| margin_top | INTEGER | Top margin |
| margin_bottom | INTEGER | Bottom margin |
| margin_left | INTEGER | Left margin |
| margin_right | INTEGER | Right margin |
| paragraph_count | INTEGER | Total paragraphs |
| table_count | INTEGER | Total tables |
| image_count | INTEGER | Total images |
| footnote_count | INTEGER | Total footnotes |
| image_storage_mode | TEXT | 'path', 'blob', or 'both' |
| created_at | DATETIME | Export timestamp |
| updated_at | DATETIME | Last update |

### content_elements

Maintains document order for interleaved content.

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| element_type | TEXT | 'paragraph', 'table', or 'image' |
| element_id | INTEGER | FK to respective table |
| sequence | INTEGER | Order in document (unique) |

### paragraphs

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| plain_text | TEXT | Plain text content |
| markdown_text | TEXT | Markdown with formatting |
| html_text | TEXT | HTML output (optional) |
| alignment | TEXT | 'left', 'center', 'right', 'justify' |
| font_size | INTEGER | Font size (points) |
| style_id | TEXT | Reference to paragraph_styles |
| indent_left | INTEGER | Left indent |
| indent_right | INTEGER | Right indent |
| indent_first_line | INTEGER | First line indent |
| line_spacing | REAL | Line spacing multiplier |
| has_footnotes | INTEGER | 1 if contains footnotes |
| has_images | INTEGER | 1 if contains images |
| has_math | INTEGER | 1 if contains equations |
| page_number | INTEGER | Calculated page number (1-based) |
| vert_pos | INTEGER | Vertical position (HWP units) |
| horz_pos | INTEGER | Horizontal position (HWP units) |
| vert_size | INTEGER | Vertical size (HWP units) |
| horz_size | INTEGER | Horizontal size (HWP units) |
| baseline | INTEGER | Baseline position (HWP units) |
| text_height | INTEGER | Text height (HWP units) |

### text_runs

Individual text segments within paragraphs.

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| paragraph_id | INTEGER | FK to paragraphs |
| sequence | INTEGER | Order within paragraph |
| run_type | TEXT | 'text', 'footnote', 'math', 'image' |
| text_content | TEXT | The actual text |
| is_bold | INTEGER | 0 or 1 |
| is_italic | INTEGER | 0 or 1 |
| is_underline | INTEGER | 0 or 1 |
| is_strikethrough | INTEGER | 0 or 1 |
| is_superscript | INTEGER | 0 or 1 |
| is_subscript | INTEGER | 0 or 1 |
| font_size | INTEGER | Font size override |
| font_name | TEXT | Font name |
| font_color | TEXT | Hex color |
| background_color | TEXT | Hex color |
| hyperlink_url | TEXT | Link URL |
| hyperlink_id | TEXT | HWPX link ID |
| footnote_id | INTEGER | FK to footnotes (for run_type='footnote') |
| math_node_id | INTEGER | FK to math_nodes (for run_type='math') |
| image_id | INTEGER | FK to images (for run_type='image') |

### tables

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| row_count | INTEGER | Number of rows |
| column_count | INTEGER | Number of columns |
| has_header | INTEGER | 1 if first row is header |
| column_alignments | TEXT | JSON array of alignments |
| column_widths | TEXT | JSON array of widths |
| markdown_text | TEXT | Pre-rendered markdown |
| html_text | TEXT | Pre-rendered HTML |

### table_rows

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| table_id | INTEGER | FK to tables |
| row_index | INTEGER | 0-based row position |
| is_header | INTEGER | 1 if header row |
| row_height | INTEGER | Height (HWP units) |

### table_cells

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| row_id | INTEGER | FK to table_rows |
| column_index | INTEGER | 0-based column position |
| col_addr | INTEGER | Actual column in grid |
| row_addr | INTEGER | Actual row in grid |
| col_span | INTEGER | Columns spanned |
| row_span | INTEGER | Rows spanned |
| is_merged | INTEGER | 1 if merged cell |
| plain_text | TEXT | Cell text content |
| vertical_align | TEXT | 'top', 'center', 'bottom' |
| horizontal_align | TEXT | 'left', 'center', 'right', 'justify' |
| background_color | TEXT | Hex color |
| border_* | TEXT | Border styles |
| padding | INTEGER | Cell padding |

### cell_paragraphs

Paragraphs within table cells.

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| cell_id | INTEGER | FK to table_cells |
| sequence | INTEGER | Order within cell |
| plain_text | TEXT | Paragraph text |
| alignment | TEXT | Text alignment |

### footnotes

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| footnote_number | INTEGER | Display number (unique) |
| footnote_text | TEXT | Footnote content |
| source_paragraph_id | INTEGER | FK to paragraph with reference |
| source_text_run_id | INTEGER | FK to text_run with reference |

### math_nodes

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| equation_text | TEXT | Original Hangul equation |
| latex_formula | TEXT | Converted LaTeX |
| mathml | TEXT | MathML output (optional) |
| math_format | TEXT | Format identifier |

### images

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| bin_item_id | TEXT | HWPX binary item ID |
| source_path | TEXT | Path in HWPX archive |
| original_filename | TEXT | Original filename |
| file_extension | TEXT | .png, .jpg, etc. |
| mime_type | TEXT | MIME type |
| original_width | INTEGER | Original width (pixels) |
| original_height | INTEGER | Original height (pixels) |
| width | INTEGER | Display width (HWP units) |
| height | INTEGER | Display height (HWP units) |
| page_number | INTEGER | Page where image appears |
| vert_offset | INTEGER | Vertical position (HWP units) |
| horz_offset | INTEGER | Horizontal position (HWP units) |
| vert_rel_to | TEXT | Vertical reference: 'PAPER', 'PARA', etc. |
| horz_rel_to | TEXT | Horizontal reference |
| vert_align | TEXT | Vertical alignment |
| horz_align | TEXT | Horizontal alignment |
| text_wrap | TEXT | Text wrapping: 'SQUARE', 'TOP_AND_BOTTOM', etc. |
| text_flow | TEXT | Text flow direction |
| z_order | INTEGER | Stacking order |
| extracted_path | TEXT | Path after extraction |
| image_data | BLOB | Binary data (if mode includes blob) |
| caption | TEXT | Image caption (from shapeComment) |
| alt_text | TEXT | Alt text |
| paragraph_id | INTEGER | FK to parent paragraph |

### bookmarks

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| name | TEXT | Bookmark name |
| paragraph_id | INTEGER | FK to paragraphs |
| text_position | INTEGER | Character offset |

### paragraph_styles

Named paragraph styles from the HWPX header.

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| style_id | TEXT | HWPX style ID (unique) |
| style_name | TEXT | Korean display name |
| english_name | TEXT | English display name |
| para_pr_id | INTEGER | Reference to paragraph properties |
| char_pr_id | INTEGER | Reference to character properties |
| next_style_id | INTEGER | Next style to apply |
| language_id | INTEGER | Language identifier |
| horizontal_align | TEXT | 'LEFT', 'CENTER', 'RIGHT', 'JUSTIFY' |
| vertical_align | TEXT | 'BASELINE', 'TOP', 'BOTTOM' |
| line_spacing_type | TEXT | 'PERCENT', 'FIXED', etc. |
| line_spacing_value | INTEGER | Line spacing value |
| margin_left | INTEGER | Left margin (HWP units) |
| margin_right | INTEGER | Right margin (HWP units) |
| margin_top | INTEGER | Space before (HWP units) |
| margin_bottom | INTEGER | Space after (HWP units) |
| indent_first_line | INTEGER | First line indent (HWP units) |
| tab_pr_id | INTEGER | Tab properties reference |
| heading_type | TEXT | 'NONE', 'OUTLINE', etc. |
| heading_level | INTEGER | Heading level (0-9) |
| line_spacing_percent | REAL | Calculated line spacing % |

### character_styles

Named character styles and raw character properties (charPr).

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| style_id | TEXT | Style ID or 'charPr_N' for raw properties |
| style_name | TEXT | Display name |
| english_name | TEXT | English name |
| char_pr_id | INTEGER | Character properties reference |
| height_hwp | INTEGER | Font height (HWP units, 1/10 point) |
| font_size_pt | REAL | Calculated font size in points |
| text_color | TEXT | Text color (hex, e.g., '#000000') |
| shade_color | TEXT | Background shading color |
| background_color | TEXT | Background color |
| font_hangul_id | INTEGER | Font ID for Korean text |
| font_latin_id | INTEGER | Font ID for Latin text |
| font_hanja_id | INTEGER | Font ID for Chinese characters |
| font_symbol_id | INTEGER | Font ID for symbols |
| is_bold | INTEGER | 0 or 1 |
| is_italic | INTEGER | 0 or 1 |
| is_underline | INTEGER | 0 or 1 |
| is_strikethrough | INTEGER | 0 or 1 |
| underline_type | TEXT | 'NONE', 'BOTTOM', 'CENTER', etc. |
| underline_shape | TEXT | 'SOLID', 'DASHED', 'DOTTED', etc. |
| underline_color | TEXT | Underline color (hex) |
| strikeout_shape | TEXT | 'NONE', 'SINGLE', 'DOUBLE' |
| strikeout_color | TEXT | Strikethrough color (hex) |
| use_kerning | INTEGER | 0 or 1 |
| outline_type | TEXT | Text outline type |
| shadow_type | TEXT | Text shadow type |

### font_definitions

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| language | TEXT | 'hangul', 'latin', 'hanja', 'symbol' |
| font_name | TEXT | Font name |
| font_type | TEXT | Font type |

### line_segments

Individual line positioning data for paragraphs (for multi-page content tracking).

| Column | Type | Description |
|--------|------|-------------|
| id | INTEGER | Primary key |
| paragraph_id | INTEGER | FK to paragraphs |
| sequence | INTEGER | Order within paragraph |
| page_number | INTEGER | Calculated page number (1-based) |
| text_pos | INTEGER | Text position within paragraph |
| vert_pos | INTEGER | Vertical position (HWP units) |
| horz_pos | INTEGER | Horizontal position (HWP units) |
| vert_size | INTEGER | Vertical size (HWP units) |
| horz_size | INTEGER | Horizontal size (HWP units) |
| baseline | INTEGER | Baseline position (HWP units) |
| text_height | INTEGER | Text height (HWP units) |
| spacing | INTEGER | Line spacing (HWP units) |
| flags | INTEGER | Line segment flags |

## Common Queries

### Get document content in order

```sql
SELECT ce.sequence, ce.element_type, ce.element_id,
       COALESCE(p.plain_text, t.markdown_text) as content
FROM content_elements ce
LEFT JOIN paragraphs p ON ce.element_type = 'paragraph' AND ce.element_id = p.id
LEFT JOIN tables t ON ce.element_type = 'table' AND ce.element_id = t.id
ORDER BY ce.sequence;
```

### Find paragraphs with footnotes

```sql
SELECT p.id, p.plain_text, f.footnote_number, f.footnote_text
FROM paragraphs p
JOIN footnotes f ON f.source_paragraph_id = p.id
WHERE p.has_footnotes = 1
ORDER BY p.id, f.footnote_number;
```

### Get table as rows and cells

```sql
SELECT t.id as table_id, tr.row_index, tc.column_index, tc.plain_text
FROM tables t
JOIN table_rows tr ON tr.table_id = t.id
JOIN table_cells tc ON tc.row_id = tr.id
WHERE t.id = 1
ORDER BY tr.row_index, tc.column_index;
```

### Full-text search

```sql
SELECT 'paragraph' as type, id, plain_text as content
FROM paragraphs WHERE plain_text LIKE '%keyword%'
UNION
SELECT 'cell' as type, id, plain_text as content
FROM table_cells WHERE plain_text LIKE '%keyword%'
UNION
SELECT 'footnote' as type, id, footnote_text as content
FROM footnotes WHERE footnote_text LIKE '%keyword%';
```

### Get images with paragraph context

```sql
SELECT i.*, p.plain_text as paragraph_context
FROM images i
JOIN text_runs tr ON tr.image_id = i.id
JOIN paragraphs p ON tr.paragraph_id = p.id;
```

### Get paragraphs on a specific page

```sql
SELECT id, plain_text, vert_pos, horz_pos
FROM paragraphs
WHERE page_number = 1
ORDER BY vert_pos;
```

### Get paragraph position and area

```sql
SELECT id, plain_text,
       page_number,
       vert_pos,
       horz_pos,
       vert_size,
       horz_size,
       -- Convert HWP units (1/7200 inch) to mm
       ROUND(vert_pos / 7200.0 * 25.4, 2) as vert_pos_mm,
       ROUND(horz_pos / 7200.0 * 25.4, 2) as horz_pos_mm
FROM paragraphs
WHERE id = 1;
```

### Count paragraphs per page

```sql
SELECT page_number, COUNT(*) as paragraph_count
FROM paragraphs
WHERE page_number IS NOT NULL
GROUP BY page_number
ORDER BY page_number;
```

### Get all line segments for a paragraph

```sql
SELECT * FROM line_segments
WHERE paragraph_id = 1
ORDER BY sequence;
```

### Find paragraphs that span multiple pages

```sql
SELECT p.id, p.plain_text, COUNT(DISTINCT ls.page_number) as page_span
FROM paragraphs p
JOIN line_segments ls ON ls.paragraph_id = p.id
WHERE ls.page_number IS NOT NULL
GROUP BY p.id
HAVING page_span > 1;
```

### Get bounding rectangle per page for multi-page content

```sql
SELECT
  paragraph_id,
  page_number,
  MIN(horz_pos) as x,
  MIN(vert_pos) as y,
  MAX(horz_pos + horz_size) - MIN(horz_pos) as width,
  MAX(vert_pos + vert_size) - MIN(vert_pos) as height
FROM line_segments
WHERE paragraph_id = 1
GROUP BY paragraph_id, page_number
ORDER BY page_number;
```

### Get images on a specific page

```sql
SELECT id, original_filename, page_number,
       horz_offset, vert_offset, width, height,
       text_wrap, caption
FROM images
WHERE page_number = 1
ORDER BY vert_offset, horz_offset;
```

### Get image position and size in millimeters

```sql
SELECT id, original_filename, page_number,
       ROUND(horz_offset / 7200.0 * 25.4, 2) as x_mm,
       ROUND(vert_offset / 7200.0 * 25.4, 2) as y_mm,
       ROUND(width / 7200.0 * 25.4, 2) as width_mm,
       ROUND(height / 7200.0 * 25.4, 2) as height_mm
FROM images
WHERE id = 1;
```

### Find all images with their parent paragraph

```sql
SELECT i.id, i.original_filename, i.page_number,
       p.plain_text as paragraph_text
FROM images i
LEFT JOIN paragraphs p ON i.paragraph_id = p.id
ORDER BY i.page_number, i.vert_offset;
```
