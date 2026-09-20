# SQA::BI::Likelihood

`P(features | outcome)` by Gaussian kernel density estimation over stored
observations.

Unlike `Prior` and `Posterior`, this class **is** mutable — `add_observation`
appends in place.

## Constructor

### `.new(observations = [], bandwidth: 1.0)`

| Parameter | Type | Description |
|---|---|---|
| `observations` | `Array<Hash>` | each `{ features: [...], outcome: ... }` |
| `bandwidth:` | `Float` | kernel width `h`; default `1.0` |

```ruby
SQA::BI::Likelihood.new(
  [{ features: [1.0, 2.0], outcome: 1 }],
  bandwidth: 0.5
)
```

## Attributes

| Reader | Type | Description |
|---|---|---|
| `observations` | `Array<Hash>` | the stored observations |
| `bandwidth` | `Float` | current kernel width |

## Instance methods

### `#add_observation(features, outcome)` → `void`

Appends an observation and regroups by outcome.

```ruby
likelihood.add_observation([1.1, 2.1], 1)
```

### `#compute(features, outcomes)` → `Hash`

Likelihood for every outcome, normalized to sum to 1.

```ruby
likelihood.compute([1.0, 2.0], [-1, 0, 1])
# => {-1 => 0.05, 0 => 0.15, 1 => 0.80}
```

With no observations at all, returns a uniform distribution — the posterior then
equals the prior, which is correct.

### `#estimate_density(features, outcome)` → `Float`

Unnormalized kernel density for a single outcome.

$$\frac{1}{n}\sum_{i=1}^{n} K\!\left(\frac{\lVert x - x_i\rVert}{h}\right), \quad K(u) = \frac{1}{\sqrt{2\pi}}e^{-u^2/2}$$

Returns `1e-10` — never `0.0` — for an outcome with no observations.

**Raises `ArgumentError`** when a stored vector's dimension differs from the
query's.

### `#size` → `Integer`

Number of stored observations.

### `#empty?` → `Boolean`

### `#outcome_counts` → `Hash`

`{outcome => Integer}`. Feeds
[the predictor's prior update](../guide/prior.md#automatic-updating-inside-the-predictor).

```ruby
likelihood.outcome_counts   # => {1 => 3, -2 => 1}
```
