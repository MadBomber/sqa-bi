# The Likelihood

`SQA::BI::Likelihood` estimates `P(features | outcome)` — given that an outcome
occurred, how typical is this feature vector?

This is where your data enters the calculation.

## Kernel density estimation

![Gaussian kernel density estimation](../assets/diagrams/kde.svg)

There is no fitted model here — no coefficients, no training loop. The
observations *are* the model. To estimate the density for an outcome:

1. Take every stored observation whose outcome matches.
2. Measure the Euclidean distance from each to the query vector.
3. Convert each distance to a kernel value — near observations contribute a lot,
   distant ones almost nothing.
4. Average them.

$$
P(x \mid \text{outcome}) = \frac{1}{n} \sum_{i=1}^{n} K\!\left(\frac{\lVert x - x_i \rVert}{h}\right)
\qquad
K(u) = \frac{1}{\sqrt{2\pi}} e^{-u^2/2}
$$

Across all outcomes the results are normalized to sum to 1.

!!! info "This is *non-parametric*, and that cuts both ways"
    Nothing is assumed about the shape of each outcome's feature distribution —
    it can be multimodal, skewed, whatever the data says. The cost is that every
    prediction is O(observations), memory grows linearly with training, and
    sparse regions of feature space give unreliable estimates.

## Using it

```ruby
observations = [
  { features: [1.0, 2.0, 3.0], outcome:  1 },
  { features: [1.1, 2.1, 2.9], outcome:  1 },
  { features: [-1.0, -2.0, 0.5], outcome: -2 }
]

likelihood = SQA::BI::Likelihood.new(observations, bandwidth: 1.0)
likelihood.compute([1.0, 2.0, 3.0], [-2, -1, 0, 1, 2])
# => {-2 => 0.05, -1 => 0.10, 0 => 0.15, 1 => 0.60, 2 => 0.10}
```

Add as you go:

```ruby
likelihood.add_observation([0.9, 1.8, 3.2], 1)
likelihood.size            # => 4
likelihood.outcome_counts  # => {1 => 3, -2 => 1}
likelihood.empty?          # => false
```

`outcome_counts` is what feeds the predictor's
[automatic prior update](prior.md#automatic-updating-inside-the-predictor).

## Bandwidth

`bandwidth` (`h`) sets the width of every kernel and is the single most
consequential knob in the library.

| Bandwidth | Behavior | Failure mode |
|---|---|---|
| Small (0.1–0.3) | Sharp, local, sensitive to fine structure | Overfits; a query far from any observation gets near-zero density everywhere |
| Medium (0.5–1.0) | The usual working range | — |
| Large (2.0+) | Heavily smoothed, stable | Underfits; outcomes become indistinguishable and the posterior collapses toward the prior |

Changing it rebuilds the estimator from the existing observations — nothing is
lost:

```ruby
predictor.bandwidth = 0.5
```

The right value depends on the **scale of your features**. Percentage changes
around ±2 want a much smaller bandwidth than raw prices around 200. See
[Tuning](tuning.md) for how to search for it honestly.

## Edge cases, and what they do

### No observations at all

```ruby
SQA::BI::Likelihood.new([], bandwidth: 1.0)
           .compute([1.0, 2.0], [-1, 0, 1])
# => {-1 => 0.333, 0 => 0.333, 1 => 0.333}
```

Uniform. With no data, the likelihood contributes nothing and the posterior is
exactly the prior — which is the correct answer, and a useful thing to see in
output rather than an exception.

### An outcome with no observations

`estimate_density` returns `1e-10` rather than `0.0`. Same reasoning as
[Laplace smoothing on the prior](prior.md#laplace-smoothing): an exact zero is
unrecoverable. A never-yet-observed outcome should be *very* unlikely, not
*impossible*.

### Mismatched dimensions

```ruby
# ArgumentError: Feature vectors must have same dimension
```

Raised from `euclidean_distance`. `TimeSeriesPredictor` catches this earlier
with a clearer message, which is one reason to prefer the facade.

## Performance

Each `compute` is O(n · d) — every stored observation, every dimension. In
practice that is fine at the scale this library targets: the stock demo trains
on 5,391 observations and predicts across 1,348 test days in seconds.

If you push into hundreds of thousands of observations, the honest answer is
that plain KDE is the wrong tool and you want a tree ensemble. That comparison
is worked through in the [exploration notes](../EXPLORATION.md).

## When your evidence is text

KDE needs numbers. For evidence that has no numeric form — a headline, a log
line, an earnings call — see
[LLM Likelihood Estimation](../llm/likelihood-estimation.md), which produces the
same `{outcome => probability}` shape from a different mechanism.

## API

See [`SQA::BI::Likelihood`](../api/likelihood.md) for the full method list.
