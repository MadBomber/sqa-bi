# Core Concepts

Four ideas carry the whole library: **outcomes**, **features**, **Bayes'
theorem**, and **the posterior as the deliverable**.

## Outcomes are discrete and ordered

`SQA::BI` predicts over a finite set you choose up front:

```ruby
outcomes: [-2, -1, 0, 1, 2]
```

Two properties matter.

**Discrete.** Not a continuous value. You are not predicting "+2.7%", you are
predicting which *band* the move falls in. That is a deliberate reduction: bands
collect enough observations per class for density estimation to work, and they
map directly onto decisions ("act" / "wait" / "act the other way").

**Ordered.** `-2 < -1 < 0 < 1 < 2` means something. Being wrong by one level is
a smaller error than being wrong by four. The library does not *enforce* the
ordering, but the outcome set is sorted on construction and every report prints
in order, so the structure stays visible.

??? tip "How many levels?"
    Three is the minimum that says anything ("down / flat / up"). Five is the
    common default. Beyond about seven, each level starts starving for
    observations and the KDE estimate gets noisy — you gain resolution on paper
    and lose it in practice. If you need more granularity, get more data first.

## Features are a numeric vector

Every observation pairs a feature vector with the outcome that followed:

```ruby
{ features: [1.0, 2.0, 3.0], outcome: 1 }
```

The vector must be numeric and every vector must have the same length. Beyond
that the library is indifferent to what the numbers mean.

!!! important "Prefer deltas over levels"
    Feed *changes*, not absolute values. A close price of 187.40 tells the model
    nothing transferable; a close price change of +0.8% does. Absolute levels
    make the KDE memorize a price regime it will never see again — the stock
    demo therefore builds every feature as a delta from the previous day.

    The same logic applies outside markets: rate of change generalizes,
    raw level rarely does.

## Bayes' theorem, in three objects

![Prior × Likelihood → Posterior](../assets/diagrams/bayes-pipeline.svg)

$$
P(\text{outcome} \mid \text{data}) =
\frac{P(\text{data} \mid \text{outcome}) \times P(\text{outcome})}{P(\text{data})}
$$

Each term is a class:

**[`Prior`](../guide/prior.md) — `P(outcome)`**
: What you believed before seeing this feature vector. Uniform by default.
  Can be set explicitly, learned from observed frequencies with Laplace
  smoothing, or [elicited from an LLM](../llm/prior-elicitation.md).

**[`Likelihood`](../guide/likelihood.md) — `P(data | outcome)`**
: How typical these features are of each outcome, estimated by Gaussian kernel
  density over the observations you trained on. This is where the data enters.

**[`Posterior`](../guide/posterior.md) — `P(outcome | data)`**
: The product, normalized. Your updated belief.

`P(data)`, the evidence, is just the normalizing constant — the sum over all
outcomes. Ruby computes it exactly, every time.

## The posterior is the deliverable

Most classifiers hand back a label and discard everything else. Here the
distribution *is* the result, and it carries its own quality report:

| Measure | Range | Reading |
|---|---|---|
| `entropy` | 0 → log₂(n) | 0 = certain; log₂(5) ≈ 2.322 = a coin toss over 5 outcomes |
| `confidence` | 0 → 1 | `1 − entropy / max_entropy`; 0 = uniform, 1 = certain |
| `kl_divergence_from_prior` | ≥ 0 | bits of information this evidence added |

The third one answers a question a label never can: *did this observation
actually teach me anything?* A KL divergence near zero means the features moved
your belief hardly at all — the prediction is just your prior in a costume.

See [Quantifying Uncertainty](../guide/uncertainty.md) for how to use each.

## How the pieces connect

![SQA::BI architecture](../assets/diagrams/architecture.svg)

[`TimeSeriesPredictor`](../guide/predictor.md) is the facade. It owns the
outcome set and bandwidth, holds a `Prior` and a `Likelihood`, and builds a
fresh `Posterior` on every `predict`. You can use the three underlying classes
directly when you want finer control — they have no hidden coupling.

## What this is not

**Not a time series model.** Despite the name, `TimeSeriesPredictor` has no
notion of sequence, autocorrelation, or seasonality. It maps a feature vector to
a distribution. Any temporal structure you want must be *encoded into the
features* — a lag, a rolling mean, a momentum delta.

**Not multi-horizon.** One predictor answers one question at one horizon. For
k = 1…10 days you currently need ten predictors, and they will not share
strength across horizons even though adjacent horizons are strongly correlated.
That limitation is [a known open thread](../EXPLORATION.md).

**Not calibrated by construction.** A Bayesian posterior is coherent, which is
not the same as calibrated. If your priors are wrong or your features are
uninformative, the numbers will be confidently wrong in a mathematically
impeccable way. Backtest before believing.
