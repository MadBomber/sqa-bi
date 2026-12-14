# Changelog

## [0.1.1] - 2026-12-14

### Added

- `SQA::BI::Measures`: entropy, KL divergence and Euclidean distance as
  standalone `module_function`s, each testable without building a
  distribution. `Prior`, `Posterior` and `Likelihood` now delegate to it.
- `LlmSupport.local_api_bases`, `.apply_cloud_keys` and
  `.apply_local_bases`: the pieces of `configure_ruby_llm`, split out
  so each can be tested on its own with an injected config and environment.

### Changed

- `Posterior#compute_posterior` is split into `unnormalized_posterior`
  and `prior_distribution`. The results are the same, including the
  fallback to the prior when every likelihood is zero.
- Reek now reports zero smells; `.quality/reek_baseline.txt` is gone.
- Development tasks run through `asgard`; the Rakefile and the `rake`
  development dependency are removed. `minitest` is now `~> 6.0`.
- Example 03 runs in either bundle mode: the prod `Gemfile` pulls the
  released `sqa` in an `:examples` group. The gemspec still has no
  runtime dependencies.

## [0.1.0] - 2026-09-20

Initial release. Ported from the `bayesian_inference` prototype in
`experiments/ai_misc/` into the SQA workspace under the `SQA::BI`
namespace.

### Added

- `SQA::BI::Prior` — prior distributions over discrete outcomes, with
  Laplace smoothing, weighted combination, and entropy.
- `SQA::BI::Likelihood` — Gaussian kernel density estimation of
  P(features | outcome) from historical observations.
- `SQA::BI::Posterior` — Bayes' theorem, plus entropy, confidence,
  KL divergence from the prior, MAP estimate, and sampling.
- `SQA::BI::TimeSeriesPredictor` — the main `train` / `predict` interface.
- `SQA::BI::LlmPriorElicitor` — an LLM supplies the prior from a
  natural-language description of the situation.
- `SQA::BI::LlmLikelihoodEstimator` — an LLM acts as a likelihood
  function over textual evidence; Ruby chains the updates.
- `SQA::BI::LlmSupport` — provider resolution (LM Studio, Apfel, cloud),
  JSON extraction, re-keying, normalization, and clamping.
- Examples `01`–`05`, including a market prediction demo that bridges
  `SQA::DataFrame`.

### Changed from the prototype

- Namespace `BayesianInference` → `SQA::BI`; entry point `require "sqa/bi"`.
- Environment overrides are now `SQA_BI_LLM_PROVIDER` / `SQA_BI_LLM_MODEL`.
  The unprefixed `BI_LLM_*` names are still honored as a fallback.
- Adopted the workspace quality gates (RuboCop, Flog, Flay, Reek,
  SimpleCov) and the `asgard` / direnv bundle-mode conventions.
