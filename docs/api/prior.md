# SQA::BI::Prior

Prior probability distribution over discrete outcomes.

Immutable — every method that changes something returns a new instance.

## Constructor

### `.new(outcomes, probabilities = nil)`

| Parameter | Type | Description |
|---|---|---|
| `outcomes` | `Array` | discrete outcomes; sorted on construction |
| `probabilities` | `Hash, nil` | `{outcome => Float}`; `nil` gives a uniform prior |

```ruby
SQA::BI::Prior.new([-2, -1, 0, 1, 2])
SQA::BI::Prior.new([-1, 0, 1], { -1 => 0.2, 0 => 0.5, 1 => 0.3 })
```

**Raises `ArgumentError`** when probabilities are supplied and: an outcome is
missing, the values don't sum to 1.0 (tolerance 1e-6), or any value is negative.

## Attributes

| Reader | Type | Description |
|---|---|---|
| `outcomes` | `Array` | the sorted outcome set |
| `probabilities` | `Hash` | `{outcome => Float}` |

## Instance methods

### `#probability(outcome)` → `Float`

Probability of one outcome; `0.0` for an unknown one.

**Alias:** `#[]`

```ruby
prior.probability(0)   # => 0.2
prior[0]               # => 0.2
```

### `#update_from_observations(observations, smoothing: 1.0)` → `Prior`

New prior from observed frequencies, with Laplace smoothing:

$$P(\text{outcome}) = \frac{\text{count} + \alpha}{\text{total} + \alpha n}$$

| Parameter | Type | Description |
|---|---|---|
| `observations` | `Hash` | `{outcome => Integer count}` |
| `smoothing:` | `Float` | α; default `1.0`. Higher pulls toward uniform |

```ruby
prior.update_from_observations({ -1 => 5, 0 => 20, 1 => 12 })
prior.update_from_observations(counts, smoothing: 5.0)
```

Smoothing guarantees no outcome gets probability zero — see
[Cromwell's rule](../guide/prior.md#laplace-smoothing).

### `#combine(other_prior, weight: 0.5)` → `Prior`

Weighted average. `weight` applies to the receiver, `1 - weight` to the argument.

```ruby
data_prior.combine(elicited_prior, weight: 0.7)
```

**Raises `ArgumentError`** if the two priors span different outcomes.

### `#entropy` → `Float`

Shannon entropy in bits. `0.0` when certain; `log₂(n)` when uniform.

### `#to_s` → `String`

```
Prior(-2: 0.100, -1: 0.150, 0: 0.500, 1: 0.150, 2: 0.100)
```
