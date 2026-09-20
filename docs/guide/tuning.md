# Tuning and Modeling Choices

Four decisions determine whether this works: **bandwidth**, **outcome bands**,
**feature design**, and **how you evaluate**. Only the first is a parameter; the
other three are modeling, and they matter more.

## Bandwidth

The kernel width `h`. It is scale-dependent, so there is no universally good
value — only a value appropriate to *your* features.

### Sweeping it

Because `bandwidth=` rebuilds the estimator from existing observations, a sweep
is cheap:

```ruby
predictor = SQA::BI.predictor(outcomes: OUTCOMES, bandwidth: 1.0)
predictor.train_batch(training_set)

[0.1, 0.25, 0.5, 1.0, 2.0, 4.0].each do |h|
  predictor.bandwidth = h

  correct = test_set.count do |row|
    predictor.predict_outcome(row[:features]) == row[:outcome]
  end

  mean_confidence = test_set.sum { predictor.predict(_1[:features]).confidence } / test_set.size

  puts format("h=%-5s accuracy=%.3f  mean confidence=%.3f",
              h, correct.to_f / test_set.size, mean_confidence)
end
```

Watch both columns. Accuracy alone will happily pick a bandwidth that is
confidently wrong.

### Reading the failure modes

| Symptom | Likely cause |
|---|---|
| Every posterior is near-uniform | `h` too large — outcomes have smeared together |
| Confidence is high but accuracy is at chance | `h` too small — memorizing training points |
| One outcome dominates every prediction | class imbalance, not bandwidth |
| Predictions barely move from the prior | features carry no signal — check `kl_divergence_from_prior` |

That last row is worth checking before touching `h` at all. If mean KL
divergence across your test set is near zero, no bandwidth will save you; the
features are the problem.

### A starting heuristic

Scale `h` to the typical spread of your features. If each feature is a
percentage change mostly within ±2, start near `0.5`. If they are raw prices in
the hundreds, either normalize them — strongly preferred — or start `h` in the
tens.

!!! tip "Normalize instead of compensating"
    A single bandwidth applies to a Euclidean distance across *all* dimensions
    at once. If one feature ranges over ±200 and another over ±0.5, the first
    completely dominates the distance and the second may as well not exist.
    Standardize features to comparable scales and the bandwidth becomes a single
    meaningful knob instead of a compromise.

## Outcome bands

Where you cut the continuous target into discrete bands decides what the model
can learn.

```ruby
BANDS = [
  [-Float::INFINITY, -0.05,  -2],   # big down
  [-0.05,            -0.005, -1],   # small down
  [-0.005,            0.005,  0],   # sideways
  [ 0.005,            0.05,   1],   # small up
  [ 0.05,   Float::INFINITY,  2]    # big up
]
```

Two competing pressures:

**Wide bands** collect plenty of observations per class, so density estimation
is stable — but the prediction says little ("it went up somewhat").

**Narrow bands** carry more information per prediction — but starve. In the
stock demo the extreme bands hold under 1% of samples each, and the model
essentially never predicts them. Check `training_distribution` and treat any
class under ~5% as decorative.

!!! note "Asymmetric bands are legitimate"
    Nothing requires symmetry. If a 2% drop costs you more than a 2% gain earns,
    cut the downside more finely. The bands should encode the decisions you
    actually face, not statistical tidiness.

## Feature design

This is where the leverage is.

**Use deltas, not levels.** A price of 187.40 is not transferable; a change of
+0.8% is. Absolute levels make the KDE memorize a regime that will not recur.

**Keep the dimension modest.** Every added dimension dilutes Euclidean distance
— the curse of dimensionality bites KDE hard. Three to six informative features
beat twenty mediocre ones.

**Drop redundant features.** Two features that move together add distance
without adding information, and effectively double-weight whatever they both
measure.

**Check that each feature moves the posterior.** Add one, measure mean KL
divergence over a held-out set, keep it only if the number rises.

```ruby
def mean_information_gain(predictor, test_set)
  test_set.sum { predictor.predict(_1[:features]).kl_divergence_from_prior } / test_set.size
end
```

## Evaluation

**Split chronologically.** Always. A random split leaks the future into the
past and produces accuracy that does not survive contact with reality.

**Compare against the base rate, not zero.** If 40% of days are "small up",
40% accuracy is worthless. The honest baseline is always-predict-the-majority.

**Look at the confusion matrix.** Accuracy hides the shape of the errors. The
stock demo prints one, and it shows the model collapsing onto the middle three
bands — visible instantly in the matrix, invisible in a single number.

**Check calibration.** Bucket predictions by confidence and measure accuracy per
bucket. If they do not rise together, the confidence number is noise.

!!! danger "The failure mode this library makes easy"
    A Bayesian posterior is internally coherent by construction. That coherence
    is seductive: the numbers look principled, the entropy is precise, the
    summary reads like a real report. None of it establishes that the model
    predicts anything. Backtest first, believe second.

## Prior selection

With `update_prior: true` (the default) the prior converges on the empirical
base rate as data accumulates, and you can mostly leave it alone.

Set an explicit prior when:

- **You are cold-starting.** Few observations, but you know something about the
  domain. Consider [LLM elicitation](../llm/prior-elicitation.md).
- **The regime just changed.** The historical base rate is actively misleading —
  learning the prior from pre-change data will fight you.
- **You are testing prior sensitivity.** Run the same features under several
  priors; if the posterior swings wildly, your evidence is weak and you should
  say so rather than picking the prior you like.

When you supply an elicited prior, set `update_prior: false` — otherwise
training will quietly overwrite the knowledge you just injected.
