# frozen_string_literal: true

require "test_helper"
require "hwpx2md/markdown/escaper"

class EscaperTest < Minitest::Test
  E = Hwpx2md::Markdown::Escaper

  def test_backslash
    assert_equal '\\\\', E.escape_inline('\\')
  end

  def test_asterisk_underscore_backtick
    assert_equal "\\*\\_\\`", E.escape_inline("*_`")
  end

  def test_brackets_lt
    assert_equal "\\[\\]\\<", E.escape_inline("[]<")
  end

  def test_tilde
    assert_equal "\\~", E.escape_inline("~")
  end

  def test_hash_only_at_paragraph_start
    assert_equal "\\# Heading-like text", E.escape_paragraph_start("# Heading-like text")
    assert_equal "Inline # not escaped", E.escape_paragraph_start("Inline # not escaped")
  end

  def test_gt_at_paragraph_start
    assert_equal "\\> Quote-like", E.escape_paragraph_start("> Quote-like")
  end

  def test_pipe_in_table_cell
    assert_equal "a\\|b", E.escape_table_cell("a|b")
  end

  def test_no_double_escape_of_backslash_then_special
    # Backslash escapes itself; the asterisk that follows escapes itself.
    # Result: \\\* (4 chars: backslash, backslash, backslash, asterisk).
    assert_equal '\\\\\\*', E.escape_inline('\\*')
  end

  def test_plain_text_unchanged
    assert_equal "Hello, world!", E.escape_inline("Hello, world!")
  end
end
