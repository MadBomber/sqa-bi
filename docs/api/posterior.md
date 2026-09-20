# SQA::BI::Posterior

`P(outcome | features)` — the result of Bayes' theorem, plus the measures that
say how much to trust it.

Immutable; everything is computed at construction.

## Constructor

### `.new(prior, likelihoods)`

| Parameter | Type | Description |
|---|---|---|
| `prior` | `Prior` | the prior distribution |
| `likelihoods` | `Hash` | `{outcome => P(data \| outcome)}` |

```ruby
SQA::BI::Posterior.new(prior, { -1 => 0.1, 0 => 0.3, 1 => 0.6 })
```

Computes `likelihood × prior`, normalized. If the unnormalized total is `0.0`
it falls back to the prior rather than dividing by zero.

## Attributes

| Reader | Type | Description |
|---|---|---|
| `prior` | `Prior` | the prior it was built from |
| `likelihoods` | `Hash` | the likelihoods it was built from |
| `probabilities` | `Hash` | the normalized posterior |

## Reading the distribution

### `#probability(outcome)` → `Float`

**Alias:** `#[]`

### `#max_outcome` → outcome

The MAP estimate — highest posterior probability.

!!! tip "Read `confidence` alongside it"
    `1` at 74% and `1` at 26% are different situations that `max_outcome`
    reports identically.

### `#top_outcomes(n = 3)` → `Array<Array>`

`[[outcome, probability], ...]` sorted by probability **descending**.

```ruby
posterior.top_outcomes(3)   # => [[1, 0.74], [0, 0.15], [-1, 0.06]]
```

### `#to_a` → `Array<Array>`

`[[outcome, probability], ...]` sorted by **outcome** ascending — preserves the
ordinal scale, which is what you want for charting.

### `#to_h` → `Hash`

A copy of the probabilities.

## Uncertainty

### `#entropy` → `Float`

Shannon entropy in bits. `0.0` = certain; `log₂(n)` = uniform.

### `#confidence` → `Float`

`1 - entropy / log₂(n)`. Always in `[0, 1]`, so it is comparable across
different outcome-set sizes and is the right thing to threshold on.

### `#kl_divergence_from_prior` → `Float`

$$D_{KL} = \sum_i p_i \log_2 \frac{p_i}{q_i}$$

Bits of information this evidence added. Always ≥ 0; zero means the evidence
moved your belief not at all. See [Quantifying Uncertainty](../guide/uncertainty.md).

## Sampling

### `#sample(rng: Random.new)` → outcome

One draw by inverse-CDF sampling.

### `#samples(n, rng: Random.new)` → `Array`

```ruby
posterior.samples(10_000, rng: Random.new(42))
```

Pass `rng:` for reproducibility.

## Reporting

### `#to_s` → `String`

```
Posterior(-2: 0.010, -1: 0.060, 0: 0.150, 1: 0.740, 2: 0.040)
```

### `#summary` → `String`

Multi-line report: MAP outcome, confidence, entropy, KL divergence, and the full
distribution as both decimals and percentages.
