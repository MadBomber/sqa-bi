# frozen_string_literal: true

require_relative "lib/sqa/bi/version"

Gem::Specification.new do |spec|
  spec.name     = "sqa-bi"
  spec.version  = SQA::BI::VERSION
  spec.authors  = ["Dewayne VanHoozer"]
  spec.email    = ["dvanhoozer@gmail.com"]

  spec.summary  = "Bayesian inference over discrete outcomes from time series data"
  spec.description = <<~DESC
    SQA::BI predicts a probability distribution over a small ordered set of
    outcomes (for example strong downtrend through strong uptrend) from a
    numeric feature vector. Priors with Laplace smoothing, Gaussian kernel
    density likelihoods, and a posterior that reports entropy, confidence
    and KL divergence from the prior. An LLM can optionally supply the
    prior, or act as a likelihood function over textual evidence — the LLM
    only ever judges, Ruby does all the probability arithmetic.
  DESC

  spec.homepage = "https://github.com/MadBomber/sqa-bi"
  spec.license  = "MIT"
  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["homepage_uri"]    = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"]   = "#{spec.homepage}/blob/main/CHANGELOG.md"
  spec.metadata["documentation_uri"] = "https://madbomber.github.io/sqa-bi"
  spec.metadata["rubygems_mfa_required"] = "true"

  gemspec = File.basename(__FILE__)
  spec.files = IO.popen(%w[git ls-files -z], chdir: __dir__, err: IO::NULL) do |ls|
    ls.readlines("\x0", chomp: true).reject do |f|
      (f == gemspec) ||
        f.start_with?(*%w[bin/ examples/ test/ Gemfile .gitignore .envrc .loki])
    end
  end
  spec.bindir      = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  # No runtime dependencies. The core math is plain Ruby, and ruby_llm is
  # required lazily inside LlmSupport.build_chat so the library still loads
  # (and the KDE path still works) without it.
  #
  # NOTE: sqa is deliberately NOT a dependency. sqa-bi sits beside sqa-tai
  # at the leaf of the dependency chain so that sqa can depend on IT. The
  # market-facing example resolves sqa through Gemfile.local instead.

  spec.add_development_dependency "debug_me"
  spec.add_development_dependency "flay"
  spec.add_development_dependency "flog"
  spec.add_development_dependency "logger"  # no longer a default gem in Ruby 4; ruby_llm requires it
  spec.add_development_dependency "minitest", "~> 6.0" # 6.x ships the `minitest` executable asgard test runs
  spec.add_development_dependency "minitest-reporters"
  spec.add_development_dependency "racc"  # flog/flay transitively need this on Ruby 4+
  spec.add_development_dependency "reek"  # code smell gate (asgard reek_check)
  spec.add_development_dependency "rubocop"
  spec.add_development_dependency "ruby_llm", ">= 2.0"
  spec.add_development_dependency "simplecov"
end
