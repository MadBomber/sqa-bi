# API Reference

Every public method, with its contract. For narrative explanation see the
[Guide](../guide/prior.md).

## Namespace

```ruby
require "sqa/bi"   # NOT "sqa-bi"
```

Everything lives under `SQA::BI`. The module can be included for brevity:

```ruby
include SQA::BI

predictor = TimeSeriesPredictor.new(outcomes: [-1, 0, 1])
```

## Module methods

### `SQA::BI.predictor(outcomes:, bandwidth: 1.0, **options)`

Convenience constructor. Forwards everything to
[`TimeSeriesPredictor.new`](time-series-predictor.md).

```ruby
SQA::BI.predictor(outcomes: [-2, -1, 0, 1, 2], bandwidth: 0.5)
```

### `SQA::BI::VERSION`

The gem version string.

### `SQA::BI::Error`

`StandardError` subclass. Raised for malformed LLM responses, an unavailable
local chat model, and a failed `ruby_llm` load.

## Classes

| Class | Responsibility |
|---|---|
| [`Prior`](prior.md) | `P(outcome)` — belief before evidence |
| [`Likelihood`](likelihood.md) | `P(features \| outcome)` — Gaussian KDE |
| [`Posterior`](posterior.md) | `P(outcome \| features)` — Bayes plus uncertainty measures |
| [`TimeSeriesPredictor`](time-series-predictor.md) | the `train` / `predict` facade |
| [`LlmPriorElicitor`](llm-elicitors.md#sqabillmpriorelicitor) | a prior from prose |
| [`LlmLikelihoodEstimator`](llm-elicitors.md#sqabillmlikelihoodestimator) | likelihoods from text evidence |
| [`LlmSupport`](llm-support.md) | provider resolution and LLM-response plumbing |

## Conventions

**Immutability.** `Prior` and `Posterior` never mutate. `Prior#update_from_observations`
and `#combine` return new instances.

**Keyword arguments** for anything optional or non-obvious — `outcome:`,
`bandwidth:`, `smoothing:`, `weight:`, `rng:`.

**`ArgumentError` for contract violations** — bad dimensions, unknown outcomes,
probabilities that don't sum to 1. `SQA::BI::Error` for LLM and provider
failures.

**Hash keys are your outcome objects**, not strings. Integers, symbols, and
strings all work; `rekey_to_outcomes` maps JSON's string keys back onto
whatever you used.
