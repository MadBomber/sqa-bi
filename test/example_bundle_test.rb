# frozen_string_literal: true

require_relative 'test_helper'
require_relative '../examples/example_bundle'
require 'tmpdir'
require 'fileutils'

class ExampleBundleTest < Minitest::Test
  def setup
    @root = Dir.mktmpdir
    File.write(File.join(@root, 'Gemfile'), '')
    File.write(File.join(@root, 'Gemfile.local'), '')
  end

  def teardown
    FileUtils.remove_entry(@root)
  end

  def test_blank_env_falls_back_to_the_repo_gemfile
    [nil, '', '   '].each do |blank|
      assert_equal File.join(@root, 'Gemfile'), ExampleBundle.gemfile_path(@root, blank)
    end
  end

  def test_relative_name_is_anchored_to_the_repo_root
    # The workspace direnv exports a bare "Gemfile.local"; resolved against
    # the demo's own directory it would not be found.
    assert_equal File.join(@root, 'Gemfile.local'),
                 ExampleBundle.gemfile_path(@root, 'Gemfile.local')
  end

  def test_absolute_path_is_used_as_given
    absolute = File.join(@root, 'Gemfile.local')

    assert_equal absolute, ExampleBundle.gemfile_path(@root, absolute)
  end

  def test_name_the_repo_does_not_have_falls_back_to_the_repo_gemfile
    assert_equal File.join(@root, 'Gemfile'),
                 ExampleBundle.gemfile_path(@root, 'Gemfile.nope')
  end

  def test_surrounding_whitespace_is_ignored
    assert_equal File.join(@root, 'Gemfile.local'),
                 ExampleBundle.gemfile_path(@root, "  Gemfile.local\n")
  end
end
