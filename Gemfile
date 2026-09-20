# frozen_string_literal: true

source "https://rubygems.org"

gemspec

# Local model providers for the LLM-backed prior/likelihood paths. Required
# lazily by LlmSupport; their absence only disables the corresponding
# provider, it never breaks the cloud path or the pure-KDE path.
gem "ruby_llm-providers-apfel", require: false  # Apple Foundation Models via apfel
gem "ruby_llm-providers-lms",   require: false  # LM Studio server
