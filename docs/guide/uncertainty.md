# Quantifying Uncertainty

The reason to compute a posterior instead of a label is that the posterior knows
how sure it is. Three measures, each answering a different question.

## Entropy — how spread out is the belief?

```ruby
posterior.entropy   # => 1.371 bits
```

$$
H = -\sum_{i} p_i \log_2 p_i
$$

| Distribution over 5 outcomes | Entropy |
|---|---|
| Certain — `{1 => 1.0}` | 0.000 |
| Confident — `{1 => 0.74, ...}` | ≈ 1.37 |
| Uniform — all `0.2` | 2.322 |

The maximum is `log₂(n)`: **2.322** for five outcomes, **1.585** for three.
Entropy is absolute, in bits, and comparable only across distributions with the
same number of outcomes.

## Confidence — the normalized version

```ruby
posterior.confidence   # => 0.412
```

$$
\text{confidence} = 1 - \frac{H}{\log_2 n}
$$

Always in `[0, 1]`, regardless of how many outcomes you have, which makes it the
right thing to threshold on:

```ruby
if posterior.confidence < 0.25
  :abstain
else
  posterior.max_outcome
end
```

!!! warning "Confidence is not accuracy"
    A confidence of 0.9 means the distribution is *sharp*, not that it is
    *right*. A model with a badly wrong prior, or features that encode a
    spurious correlation, will be sharply and consistently wrong. Confidence
    measures internal coherence; only a backtest measures correctness.

??? tip "Calibrating a threshold"
    Don't pick 0.25 because it appears above. Bucket your backtest predictions
    by confidence and measure accuracy per bucket:

    ```ruby
    results.group_by { |r| (r[:confidence] * 10).floor / 10.0 }
           .transform_values { |rs| rs.count { _1[:correct] } / rs.size.to_f }
    ```

    If accuracy doesn't rise with confidence, the confidence number is not
    carrying information and thresholding on it will not help.

## KL divergence — how much did this evidence teach me?

```ruby
posterior.kl_divergence_from_prior   # => 0.943 bits
```

$$
D_{KL}(\text{posterior} \parallel \text{prior}) =
\sum_i p_i \log_2 \frac{p_i}{q_i}
$$

Always ≥ 0. Zero means the posterior equals the prior — the features moved your
belief not at all.

This is the measure with no equivalent in a plain classifier, and it answers a
genuinely different question. A prediction can be *confident* while teaching you
*nothing*, if the prior was already confident:

| Confidence | KL divergence | Reading |
|---|---|---|
| High | High | Sharp belief, driven by the evidence — the good case |
| High | Low | Sharp, but it is just your prior talking |
| Low | High | Evidence moved you a lot, toward uncertainty — informative! |
| Low | Low | Nothing happened |

That third row is the underrated one. Evidence that *destroys* a confident prior
is highly informative even though the result is uncertain.

### Finding which evidence mattered

When [chaining updates](posterior.md#chaining-updates-across-several-pieces-of-evidence),
record the KL divergence at each step:

```ruby
evidence_list.each do |evidence|
  likelihoods = estimator.likelihoods(evidence)
  posterior   = SQA::BI::Posterior.new(prior, likelihoods)

  puts "#{evidence}: #{posterior.kl_divergence_from_prior.round(3)} bits"

  prior = SQA::BI::Prior.new(hypotheses.keys, posterior.to_h)
end
```

In the [diagnosis demo](../llm/likelihood-estimation.md) this prints per-update
gains from 0.025 to 0.959 bits — and the large values land precisely on the two
facts that reversed the conclusion. The engine tells you not just what it
believes but *why*.

## Sampling — carrying uncertainty downstream

```ruby
posterior.samples(10_000, rng: Random.new(42))
```

Use this when the next stage of your pipeline cannot accept a distribution.
Instead of collapsing to `max_outcome` and pretending, sample repeatedly and
look at the spread of results:

```ruby
returns = posterior.samples(10_000).map { |outcome| simulate_pnl(outcome) }
returns.sum / returns.size              # expected value
returns.sort[(returns.size * 0.05).to_i] # 5th percentile — the downside
```

The point estimate would have given you the first number and hidden the second.

## Reading all of it at once

```ruby
puts posterior.summary
```

```
Most Likely: 1 (74.0%)
Confidence: 41.2%
Entropy: 1.371 bits
KL Divergence from Prior: 0.943 bits
```

A confidence of 41% next to a 74% top outcome is not a contradiction — 74% of
the mass is on one outcome, but the remaining 26% is spread widely enough to
keep overall entropy substantial. Both numbers are telling the truth about
different aspects of the same distribution.
