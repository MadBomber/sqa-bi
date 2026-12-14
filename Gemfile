# frozen_string_literal: true

source "https://rubygems.org"

gemspec

# Local model providers for the LLM-backed prior/likelihood paths. Required
# lazily by LlmSupport; their absence only disables the corresponding
# provider, it never breaks the cloud path or the pure-KDE path.
gem "ruby_llm-providers-apfel", require: false  # Apple Foundation Models via apfel
gem "ruby_llm-providers-lms",   require: false  # LM Studio server

# examples/03_stock_market_prediction_v2.rb reads market data through sqa.
# A Gemfile-only dependency: the gemspec stays free of sqa, so sqa-bi
# remains a leaf that sqa itself can depend on.
group :examples do
  gem "sqa", ">= 0.0.39"
end
