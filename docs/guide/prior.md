# The Prior

`SQA::BI::Prior` holds `P(outcome)` — what you believe before looking at the
current feature vector.

## Constructing one

### Uniform

```ruby
prior = SQA::BI::Prior.new([-2, -1, 0, 1, 2])
prior.probability(0)   # => 0.2
prior.entropy          # => 2.322  (maximum for 5 outcomes)
```

Every outcome gets `1 / n`. This is the honest starting point when you know
nothing, and it is what `TimeSeriesPredictor` uses by default.

### Custom

```ruby
prior = SQA::BI::Prior.new(
  [-2, -1, 0, 1, 2],
  { -2 => 0.10, -1 => 0.15, 0 => 0.50, 1 => 0.15, 2 => 0.10 }
)
```

Validation is strict and happens at construction:

| Condition | Result |
|---|---|
| An outcome has no probability | `ArgumentError: Missing probabilities for outcomes: [...]` |
| Probabilities don't sum to 1.0 (±1e-6) | `ArgumentError: Probabilities must sum to 1.0, got 0.97` |
| Any probability is negative | `ArgumentError: Probabilities must be non-negative` |

Outcomes are sorted on construction, so `to_s` and every downstream report read
in order regardless of the hash's insertion order.

## Learning from observations

```ruby
observations = { -2 => 5, -1 => 10, 0 => 20, 1 => 12, 2 => 3 }
updated = prior.update_from_observations(observations)
```

This returns a **new** `Prior` — the original is untouched. Every method on this
class is non-mutating, which makes priors safe to share and trivial to test.

### Laplace smoothing

The update is not a raw frequency count:

$$
P(\text{outcome}) = \frac{\text{count} + \alpha}{\text{total} + \alpha n}
$$

with `α = 1.0` by default, adjustable via `smoothing:`.

!!! quote "Why add-one smoothing is not optional"
    A raw frequency of zero produces a prior probability of zero — and a zero
    prior can **never recover**, no matter how much contradicting evidence
    arrives later. The posterior multiplies prior by likelihood, and anything
    times zero is zero.

    This is Cromwell's rule, and it is the same reason
    [LLM likelihoods are clamped](../llm/likelihood-estimation.md) away from 0
    and 1. Smoothing buys the model the ability to change its mind.

Raising `smoothing:` pulls the prior toward uniform, which is what you want when
counts are small and you don't trust them yet:

```ruby
prior.update_from_observations(observations, smoothing: 5.0)
```

## Combining priors

```ruby
market_view = SQA::BI::Prior.new(outcomes, { ... })
analyst_view = SQA::BI::Prior.new(outcomes, { ... })

blended = market_view.combine(analyst_view, weight: 0.7)
```

A weighted average: `weight` applies to the receiver, `1 - weight` to the
argument. Both priors must span the same outcomes or it raises
`ArgumentError: Cannot combine priors with different outcomes`.

This is the natural place to mix a data-driven prior with an
[LLM-elicited one](../llm/prior-elicitation.md) rather than choosing between
them.

## Entropy

```ruby
uniform = SQA::BI::Prior.new([-2, -1, 0, 1, 2])
uniform.entropy   # => 2.322  maximally uncertain

peaked = SQA::BI::Prior.new([-2, -1, 0, 1, 2],
                            { -2 => 0.0, -1 => 0.0, 0 => 1.0, 1 => 0.0, 2 => 0.0 })
peaked.entropy    # => 0.0    completely certain
```

Shannon entropy in bits. Useful as a sanity check on an elicited prior: if an
LLM hands back something with entropy near zero, it has claimed certainty it
cannot possibly have, and you should distrust it.

## Automatic updating inside the predictor

`TimeSeriesPredictor` updates its prior from observed frequencies as you train,
but only once there is enough data to be worth it:

```ruby
if @update_prior && @likelihood.size >= @outcomes.size
  @prior = @prior.update_from_observations(@likelihood.outcome_counts)
end
```

The `size >= outcomes.size` guard prevents the first two or three observations
from stamping a lopsided prior onto the model. Disable the behavior entirely
when you want a fixed prior — which is exactly what you want after eliciting
one:

```ruby
predictor = SQA::BI::TimeSeriesPredictor.new(
  outcomes: OUTCOMES,
  prior_probabilities: elicited.probabilities,
  update_prior: false
)
```

!!! note "The prior fades on its own"
    With `update_prior: true` and growing data, the learned prior converges on
    the empirical base rate. And regardless of the prior, as observations
    accumulate the likelihood term increasingly dominates the product. A prior
    matters most when data is scarce — which is precisely when you have the
    least to go on and need it most.

## API

See [`SQA::BI::Prior`](../api/prior.md) for the full method list.
