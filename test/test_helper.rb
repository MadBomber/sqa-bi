# frozen_string_literal: true

$LOAD_PATH.unshift File.expand_path("../lib", __dir__)

require "simplecov"
SimpleCov.start do
  add_filter "/test/"
  add_group "Core", "lib/sqa/bi"
end

require "sqa/bi"
require "minitest/autorun"
require "minitest/reporters"

Minitest::Reporters.use! [Minitest::Reporters::SpecReporter.new]

# The library classes call debug_me; only the examples used to include it,
# which left the suite unable to run under `rake test`.
require "debug_me"
Object.include(DebugMe)

# Stands in for a RubyLLM chat: returns canned content, records prompts.
# Lets LLM-backed classes be tested with zero network calls.
class FakeChat
  Response = Struct.new(:content)

  attr_reader :last_prompt

  def initialize(content)
    @content = content
  end

  def ask(prompt)
    @last_prompt = prompt
    Response.new(@content)
  end
end
