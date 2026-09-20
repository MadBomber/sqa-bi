# SQA::BI::TimeSeriesPredictor

The facade over [`Prior`](prior.md), [`Likelihood`](likelihood.md) and
[`Posterior`](posterior.md).

## Constructor

### `.new(outcomes:, bandwidth: 1.0, prior_probabilities: nil, update_prior: true)`

| Parameter | Type | Default | Description |
|---|---|---|---|
| `outcomes:` | `Array` | required | discrete outcome set; sorted |
| `bandwidth:` | `Float` | `1.0` | KDE kernel width |
| `prior_probabilities:` | `Hash, nil` | `nil` | explicit prior; `nil` is uniform |
| `update_prior:` | `Boolean` | `true` | relearn the prior from frequencies while training |

```ruby
SQA::BI::TimeSeriesPredictor.new(
  outcomes: [-2, -1, 0, 1, 2],
  bandwidth: 0.5,
  prior_probabilities: elicited.probabilities,
  update_prior: false
)
```

`SQA::BI.predictor(...)` is a shorthand for the same thing.

## Attributes

| Reader | Type | Description |
|---|---|---|
| `outcomes` | `Array` | the sorted outcome set |
| `prior` | `Prior` | current prior |
| `likelihood` | `Likelihood` | the KDE estimator |
| `feature_dimension` | `Integer, nil` | fixed by the first `train`; `nil` before |
| `bandwidth` | `Float` | current kernel width |

## Training

### `#train(features, outcome:)` → `self`

```ruby
predictor.train([1.0, 2.0, 3.0], outcome: 1)
```

**Raises `ArgumentError`** when features are not an array of numbers, the
dimension differs from the established one, or the outcome is not in the set.

With `update_prior: true`, the prior is relearned once
`likelihood.size >= outcomes.size` — the guard stops the first few observations
stamping a lopsided prior onto the model.

### `#train_batch(observations)` → `self`

```ruby
predictor.train_batch([{ features: [...], outcome: 1 }, ...])
```

## Prediction

### `#predict(features)` → `Posterior`

The full distribution. Prefer this.

### `#predict_outcome(features)` → outcome

`predict(features).max_outcome` — discards the uncertainty.

### `#predict_proba(features)` → `Hash`

`predict(features).to_h`.

## State

| Method | Returns | Description |
|---|---|---|
| `#trained?` | `Boolean` | any observations yet? |
| `#training_size` | `Integer` | observation count |
| `#training_distribution` | `Hash` | `{outcome => count}` — check this for class imbalance |
| `#summary` | `String` | outcomes, dimension, sample count, bandwidth, prior, distribution |

## Mutation

### `#reset!(keep_prior: false)` → `self`

Clears observations and the feature dimension. Also resets the prior to uniform
unless `keep_prior: true`.

### `#bandwidth=(new_bandwidth)` → `self`

Rebuilds the KDE from the existing observations — nothing is lost, which makes a
[bandwidth sweep](../guide/tuning.md#sweeping-it) cheap.

```ruby
predictor.bandwidth = 0.5
```
