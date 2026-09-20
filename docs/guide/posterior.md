# The Posterior

`SQA::BI::Posterior` is the result: `P(outcome | features)`, plus everything you
need to judge how much to trust it.

## Construction

```ruby
prior       = SQA::BI::Prior.new([-2, -1, 0, 1, 2])
likelihoods = { -2 => 0.05, -1 => 0.10, 0 => 0.15, 1 => 0.60, 2 => 0.10 }

posterior = SQA::BI::Posterior.new(prior, likelihoods)
```

The computation is Bayes' theorem, done once at construction:

```ruby
unnormalized[outcome] = likelihood[outcome] * prior.probability(outcome)
posterior = unnormalized / unnormalized.values.sum
```

`Posterior` is immutable — everything is computed up front and the object is a
value. Normally `TimeSeriesPredictor#predict` builds it for you.

!!! note "If everything multiplies out to zero"
    When the unnormalized total is `0.0` — which can only happen if every
    likelihood is zero for every outcome with nonzero prior — the posterior
    falls back to the prior rather than dividing by zero. You learned nothing,
    so your belief is unchanged. That is the right answer, not an error.

## Reading the distribution

```ruby
posterior.max_outcome        # => 1                 MAP estimate
posterior.probability(1)     # => 0.74
posterior[1]                 # => 0.74              alias
posterior.top_outcomes(3)    # => [[1, 0.74], [0, 0.15], [-1, 0.06]]
posterior.to_h               # => {-2 => 0.01, ...} keyed by outcome
posterior.to_a               # => [[-2, 0.01], ...] sorted by outcome
```

`top_outcomes` sorts by probability descending; `to_a` sorts by outcome
ascending. The distinction matters for ordered outcomes — `to_a` preserves the
scale, which is what you want when charting.

!!! tip "Don't reach for `max_outcome` first"
    It is the least informative thing the object knows. `1` at 74% and `1` at
    26% are entirely different situations that `max_outcome` reports
    identically. Read `confidence` alongside it, always.

## Uncertainty

```ruby
posterior.entropy                   # => 1.371  bits
posterior.confidence                # => 0.412
posterior.kl_divergence_from_prior  # => 0.943  bits
```

Covered in depth in [Quantifying Uncertainty](uncertainty.md).

## Sampling

```ruby
posterior.sample                       # => 1
posterior.samples(10_000).tally.sort.to_h
# => {-2 => 98, -1 => 602, 0 => 1_503, 1 => 7_401, 2 => 396}
```

Inverse-CDF sampling. Pass `rng:` for reproducibility:

```ruby
posterior.sample(rng: Random.new(42))
posterior.samples(1_000, rng: Random.new(42))
```

Sampling is how you carry uncertainty into a calculation that cannot accept a
distribution — Monte Carlo a P&L, propagate through a downstream simulation,
generate a spread of scenarios rather than one path.

## Reporting

```ruby
puts posterior.to_s
# Posterior(-2: 0.010, -1: 0.060, 0: 0.150, 1: 0.740, 2: 0.040)

puts posterior.summary
```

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

## Chaining updates across several pieces of evidence

A posterior can become the prior for the next update. This is how
[LLM likelihood estimation](../llm/likelihood-estimation.md) accumulates
evidence:

```ruby
posterior = nil
prior = SQA::BI::Prior.new(hypotheses.keys)

evidence_list.each do |evidence|
  likelihoods = estimator.likelihoods(evidence)
  posterior   = SQA::BI::Posterior.new(prior, likelihoods)
  prior       = SQA::BI::Prior.new(hypotheses.keys, posterior.to_h)
end
```

Each step's `kl_divergence_from_prior` then tells you **which evidence actually
mattered** — in the diagnosis demo the per-update information gain ranges from
0.025 to 0.959 bits, and the two large numbers are exactly the two facts that
reversed the conclusion.

!!! warning "Sequential updating assumes conditional independence"
    Chaining like this treats each piece of evidence as independent given the
    hypothesis. Two log lines that both restate the same underlying fact will
    get counted twice and will overstate your confidence. Deduplicate evidence
    before feeding it in — the arithmetic cannot do it for you.

## API

See [`SQA::BI::Posterior`](../api/posterior.md) for the full method list.
