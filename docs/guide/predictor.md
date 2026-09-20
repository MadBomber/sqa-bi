# The Predictor

`SQA::BI::TimeSeriesPredictor` is the facade over
[`Prior`](prior.md), [`Likelihood`](likelihood.md) and
[`Posterior`](posterior.md). Most code should use it rather than the three
directly.

## Construction

```ruby
predictor = SQA::BI::TimeSeriesPredictor.new(
  outcomes:            [-2, -1, 0, 1, 2],
  bandwidth:           1.0,
  prior_probabilities: nil,    # nil = uniform
  update_prior:        true
)
```

Or the shorthand, which takes the same keywords:

```ruby
predictor = SQA::BI.predictor(outcomes: [-2, -1, 0, 1, 2], bandwidth: 1.0)
```

| Parameter | Default | Effect |
|---|---|---|
| `outcomes:` | required | the discrete set; sorted on construction |
| `bandwidth:` | `1.0` | KDE kernel width — see [Tuning](tuning.md) |
| `prior_probabilities:` | `nil` | explicit prior; `nil` means uniform |
| `update_prior:` | `true` | relearn the prior from observed frequencies as you train |

## Training

```ruby
predictor.train([1.0, 2.0, 3.0], outcome: 1)
```

Returns `self`, so it chains:

```ruby
predictor
  .train([1.0, 2.0, 3.0], outcome:  1)
  .train([1.1, 2.1, 2.9], outcome:  1)
  .train([-1.0, -2.0, 0.5], outcome: -2)
```

In bulk:

```ruby
predictor.train_batch([
  { features: [1.0, 2.0, 3.0], outcome: 1 },
  { features: [1.1, 2.1, 2.9], outcome: 1 }
])
```

### Validation

Two checks run on every `train`:

**Features** must be an `Array` of `Numeric`, and must match the dimension
established by the first call:

```
ArgumentError: Features must be array of numbers
ArgumentError: Feature dimension mismatch: expected 3, got 4
```

**Outcome** must be in the declared set:

```
ArgumentError: Invalid outcome: 7. Must be one of [-2, -1, 0, 1, 2]
```

That second check is worth more than it looks — a typo'd outcome would
otherwise create a silent phantom class that the model can never predict and you
would never notice.

## Predicting

```ruby
posterior = predictor.predict([1.05, 2.05, 3.0])   # => Posterior
outcome   = predictor.predict_outcome([1.05, 2.05, 3.0])  # => 1  (MAP only)
probs     = predictor.predict_proba([1.05, 2.05, 3.0])    # => Hash
```

`predict` is the one to reach for. The other two throw away the uncertainty,
which is the main thing this library exists to give you.

## Inspecting state

```ruby
predictor.trained?              # => true
predictor.training_size         # => 5391
predictor.training_distribution # => {-2 => 47, -1 => 1_305, 0 => 1_297, ...}
predictor.outcomes              # => [-2, -1, 0, 1, 2]
predictor.feature_dimension     # => 5
puts predictor.summary
```

```
TimeSeriesPredictor Summary:
=============================
Outcomes: [-2, -1, 0, 1, 2]
Feature Dimension: 5
Training Samples: 5391
Bandwidth: 0.5
Update Prior: true

Prior Distribution:
Prior(-2: 0.009, -1: 0.242, 0: 0.241, 1: 0.245, 2: 0.007)
Prior Entropy: 1.893 bits

Training Distribution:
  -2: 47
  -1: 1305
  ...
```

!!! tip "Read `training_distribution` before trusting anything"
    Badly imbalanced classes are the most common reason a model looks broken.
    In the stock demo the extreme bands (`-2`, `+2`) hold under 1% of samples
    each — the KDE simply has too few neighbours there to estimate a density,
    and those outcomes are effectively never predicted. That is visible
    immediately in this hash, and invisible in an accuracy score.

## Resetting and retuning

```ruby
predictor.reset!                    # clears observations AND prior
predictor.reset!(keep_prior: true)  # clears observations, keeps the prior
predictor.bandwidth = 0.5           # rebuilds the KDE, keeps observations
```

`bandwidth=` is what makes a bandwidth sweep cheap — the observations survive,
only the estimator is rebuilt. See [Tuning](tuning.md).

## A realistic workflow

```ruby
require "sqa/bi"

BANDS = [
  [-Float::INFINITY, -0.05, -2],
  [-0.05,            -0.005, -1],
  [-0.005,            0.005,  0],
  [ 0.005,            0.05,   1],
  [ 0.05,   Float::INFINITY,  2]
]

def categorize(change)
  BANDS.find { |low, high, _| change > low && change <= high }.last
end

predictor = SQA::BI.predictor(outcomes: [-2, -1, 0, 1, 2], bandwidth: 0.5)

# Features are deltas; the target is the NEXT period's move.
rows.each_cons(2) do |today, tomorrow|
  predictor.train(
    [today[:close_delta], today[:volume_delta], today[:rsi_delta]],
    outcome: categorize(tomorrow[:close_change])
  )
end

posterior = predictor.predict([latest[:close_delta],
                               latest[:volume_delta],
                               latest[:rsi_delta]])

if posterior.confidence > 0.3
  puts "Signal: #{posterior.max_outcome} at #{(posterior.probability(posterior.max_outcome) * 100).round(1)}%"
else
  puts "No signal — posterior is near uniform"
end
```

!!! danger "Train on the past, test on the future"
    Split chronologically, never randomly. A random split lets tomorrow's
    observations inform today's prediction, and the resulting accuracy is
    fiction. The stock demo splits 80/20 by date for exactly this reason.

## Known limitation — one horizon per predictor

A predictor answers one question at one horizon. Predicting k = 1…10 days ahead
means ten predictors, and they will not share strength even though `P(up at day
3)` and `P(up at day 4)` are strongly correlated. Extending
`TimeSeriesPredictor` to handle multiple horizons jointly is
[an open thread](../EXPLORATION.md).

## API

See [`SQA::BI::TimeSeriesPredictor`](../api/time-series-predictor.md) for the
full method list.
