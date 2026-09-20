# SQA::BI

**Bayesian inference over discrete outcomes from time series data.**

`SQA::BI` answers one question:

> Given this feature vector, what is the probability distribution over outcomes?

…where *outcomes* is a small, ordered set such as `[-2, -1, 0, 1, 2]` — read as
<span class="outcome-down">strong downtrend</span> through
<span class="outcome-flat">sideways</span> through
<span class="outcome-up">strong uptrend</span>.

It returns a **full posterior**, not a point estimate. Entropy, confidence and
information gain fall out of the math rather than being bolted on afterward.

!!! danger "This is a learning tool, not production software"
    DO NOT use this library when real money is at stake. The probability
    distributions it produces should not be taken seriously. If you lose your
    shirt playing in the stock market, don't come crying to me. Playing in the
    market is like playing in the street — you're going to get run over.

## The shape of it

![Prior × Likelihood → Posterior](assets/diagrams/bayes-pipeline.svg)

```ruby
require "sqa/bi"

predictor = SQA::BI.predictor(outcomes: [-2, -1, 0, 1, 2], bandwidth: 1.0)

predictor.train([1.0, 2.0, 3.0],   outcome:  1)
predictor.train([1.1, 2.1, 2.9],   outcome:  1)
predictor.train([-1.0, -2.0, 0.5], outcome: -2)

posterior = predictor.predict([1.05, 2.05, 3.0])

posterior.max_outcome    # => 1     the MAP estimate
posterior.confidence     # => 0.41  1 − entropy / max entropy
posterior.entropy        # => 1.37  bits
```

## Why a posterior rather than a number

A classifier that says "up" tells you nothing about how close the call was. A
posterior does:

| Question | Method |
|---|---|
| What is most likely? | `max_outcome` |
| How likely is each outcome? | `to_h`, `to_a`, `top_outcomes(n)` |
| How uncertain am I? | `entropy`, `confidence` |
| How much did this evidence teach me? | `kl_divergence_from_prior` |
| What does the uncertainty look like downstream? | `sample`, `samples(n)` |

That last row matters more than it looks. Because the belief state lives in a
distribution rather than in prose, you can propagate it — Monte Carlo a
portfolio, gate an action on `confidence`, or refuse to act when `entropy` is
near its maximum.

## Two ways to get a likelihood

**From numbers.** [`Likelihood`](guide/likelihood.md) runs Gaussian kernel
density estimation over the observations you have trained on. This is the
default path and needs nothing but Ruby.

**From text.** [`LlmLikelihoodEstimator`](llm/likelihood-estimation.md) asks a
language model one narrow question per hypothesis — *assuming H is true, how
probable is this evidence?* — and Ruby chains the updates. This is for evidence
that has no numeric form: a news headline, a log line, a filing.

The rule that governs the second path, everywhere:

!!! quote "The LLM judges. Ruby computes."
    Ask the LLM only for isolated, independent judgments — a weight, a single
    conditional probability. Never ask it to accumulate, normalize, or update
    beliefs. That is Bayes' job, done in Ruby.

See [LLM Integration](llm/index.md) for why those two failure modes are exactly
complementary, and [Exploration Notes](EXPLORATION.md) for the verified results.

## Where it sits

```
sqa-tai  ─┐
sqa-bi   ─┴→  sqa  →  sqa-cli / sqa-advisor / sqa-rails / sqa-sinatra
```

`sqa-bi` is a **leaf** gem with no runtime dependencies. The inference math is
domain-agnostic — it knows nothing about markets — so `sqa` can depend on it the
same way it depends on `sqa-tai`.

The market-facing demo reaches the other direction and needs `sqa`, which is why
it resolves through `Gemfile.local` in development only. See
[Installation](getting-started/installation.md).

## Start here

<div class="grid cards" markdown>

- **[Installation](getting-started/installation.md)** — add the gem, pick a bundle mode
- **[Quick Start](getting-started/quick-start.md)** — a working predictor in twenty lines
- **[Core Concepts](getting-started/core-concepts.md)** — outcomes, features, and what Bayes is doing
- **[API Reference](api/index.md)** — every public method, with contracts

</div>

## License

MIT. See [LICENSE.txt](https://github.com/MadBomber/sqa-bi/blob/main/LICENSE.txt).
