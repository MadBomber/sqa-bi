# Quick Start

A working predictor, end to end, in one file.

## 1. Decide what you are predicting

Outcomes are a small, **ordered** set. Five levels is a good default — enough
resolution to be useful, few enough that each level collects observations:

```ruby
require "sqa/bi"

OUTCOMES = [-2, -1, 0, 1, 2]
LABELS   = {
  -2 => "strong downtrend",
  -1 => "mild downtrend",
   0 => "sideways",
   1 => "mild uptrend",
   2 => "strong uptrend"
}
```

The integers are just keys — any comparable object works — but signed integers
centered on zero make the ordering obvious and read well in output.

## 2. Build a predictor

```ruby
predictor = SQA::BI.predictor(outcomes: OUTCOMES, bandwidth: 1.0)
```

`bandwidth` controls how sharply the likelihood distinguishes nearby feature
vectors. Start at `1.0` and tune once you have data — see
[Tuning](../guide/tuning.md).

## 3. Train on history

Every observation is a numeric feature vector plus the outcome that followed it.

```ruby
predictor.train([0.8, 1.9, 3.1], outcome:  1)
predictor.train([1.0, 2.0, 3.0], outcome:  1)
predictor.train([1.1, 2.1, 2.9], outcome:  1)
predictor.train([0.2, 0.1, 0.0], outcome:  0)
predictor.train([-1.0, -2.0, 0.5], outcome: -2)
```

Or in bulk:

```ruby
observations = [
  { features: [0.8, 1.9, 3.1], outcome:  1 },
  { features: [1.0, 2.0, 3.0], outcome:  1 },
  { features: [-1.0, -2.0, 0.5], outcome: -2 }
]
predictor.train_batch(observations)
```

!!! warning "Feature vectors must all have the same dimension"
    The first `train` call fixes the dimension. Any later vector of a different
    length raises `ArgumentError`. `reset!` clears it.

## 4. Predict

```ruby
posterior = predictor.predict([1.05, 2.05, 3.0])
```

You now have a distribution, not an answer:

```ruby
posterior.max_outcome           # => 1
posterior.probability(1)        # => 0.74
posterior.top_outcomes(3)       # => [[1, 0.74], [0, 0.15], [-1, 0.06]]
posterior.to_h                  # => {-2 => 0.01, -1 => 0.06, 0 => 0.15, ...}
posterior.confidence            # => 0.41
posterior.entropy               # => 1.37
posterior.kl_divergence_from_prior  # => 0.94
```

`puts posterior.summary` prints all of it:

```
Posterior Distribution Summary:
================================
Most Likely: 1 (74.0%)
Confidence: 41.2%
Entropy: 1.371 bits
KL Divergence from Prior: 0.943 bits

Probabilities:
  -2: 0.010 (1.0%)
  -1: 0.060 (6.0%)
   0: 0.150 (15.0%)
   1: 0.740 (74.0%)
   2: 0.040 (4.0%)
```

## 5. Act on the uncertainty, not just the answer

This is the part that makes a posterior worth having:

```ruby
if posterior.confidence < 0.25
  # Near-uniform. The model does not know. Don't pretend otherwise.
  :abstain
else
  posterior.max_outcome
end
```

Or propagate the whole distribution downstream:

```ruby
outcomes = posterior.samples(10_000)
outcomes.tally.sort.to_h
# => {-2 => 98, -1 => 602, 0 => 1_503, 1 => 7_401, 2 => 396}
```

## The whole thing

```ruby
require "sqa/bi"

predictor = SQA::BI.predictor(outcomes: [-2, -1, 0, 1, 2], bandwidth: 1.0)

predictor.train_batch([
  { features: [0.8, 1.9, 3.1],  outcome:  1 },
  { features: [1.0, 2.0, 3.0],  outcome:  1 },
  { features: [1.1, 2.1, 2.9],  outcome:  1 },
  { features: [0.2, 0.1, 0.0],  outcome:  0 },
  { features: [-1.0, -2.0, 0.5], outcome: -2 }
])

posterior = predictor.predict([1.05, 2.05, 3.0])
puts posterior.summary
```

## Next

- [Core Concepts](core-concepts.md) — what the three pieces actually do
- [The Predictor](../guide/predictor.md) — the full training and prediction workflow
- [Examples](../examples/index.md) — five runnable demos, including real market data
