# Changelog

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
