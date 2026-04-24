#!/usr/bin/env ruby
# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)
require "hwpx2md"
require "fileutils"

require "minitest/autorun"
require_relative "support/golden_helpers"
