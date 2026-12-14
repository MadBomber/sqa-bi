# Examples

Five runnable demos in [`examples/`](https://github.com/MadBomber/sqa-bi/tree/main/examples).
Each prints a narrated walkthrough rather than bare numbers.

```bash
ruby examples/01_coin_flip.rb
ruby examples/02_time_series_prediction.rb
ruby examples/03_stock_market_prediction_v2.rb
ruby examples/04_llm_elicited_prior.rb
ruby examples/05_llm_likelihood_diagnosis.rb
```

They also run directly by shebang (`./01_coin_flip.rb`) — `examples/common.rb`
activates the bundle first, which matters more than it sounds. See
[Running them](#running-them) below.

---

## 01 — Coin flip

**The mechanics, stripped to the minimum.** A one-dimensional feature (observed
heads-rate) mapped onto three outcomes: fair, leans heads, heavily heads.

Establishes the core loop — train, predict, read the distribution — with nothing
domain-specific in the way. Ends by sampling from the posterior to show what
residual uncertainty looks like as a tally:

```
    0    38   38.0%  ███████████████░░░░░░░░░  Fair coin
    1    60   60.0%  ████████████████████████  Leans heads
    2     2    2.0%  █░░░░░░░░░░░░░░░░░░░░░░░  Heavily heads
```

**Read it for:** the shape of the API, and why confidence rises away from
category boundaries.

---

## 02 — Time series prediction

**Synthetic trends with known ground truth.** Generates trending, sideways and
reversing series, extracts features, trains, and predicts on held-out data.

Because the true outcome is known by construction, this is the one place you can
see the predictor being *right* and *wrong* without arguing about the data.

**Read it for:** feature extraction from a sequence, and how entropy behaves as
a series becomes more or less ambiguous.

---

## 03 — Stock market prediction

**Real OHLCV data through the `sqa` gem.** Predicts the next day's close band
from five delta features — close change, volume change, and changes in SMA(20),
RSI(14) and EMA(12).

```
Loading T historical data...
Loaded 6761 days of T data
Date range: 1999-11-01 to 2026-09-18

Generated 6739 feature vectors
Training set: 5391 samples
Test set: 1348 samples
```

It prints a confusion matrix, and the matrix is the point:

```
Actual \ Predicted:     0   1   2   3   4
----------------------------------------
 0 (big_down   ):    0   2   5   3   0
 1 (small_down ):    0  27 343  69   0
 2 (sideways   ):    0  28 353  62   0
 3 (small_up   ):    0  51 327  70   0
 4 (big_up     ):    0   0   7   1   0
```

!!! warning "This demo is honest about failing"
    Columns 0 and 4 are empty — the extreme bands hold under 1% of training
    samples each, so the KDE has too few neighbours to ever favor them. The
    model collapses onto the middle three bands and mostly predicts "sideways".

    That is exactly what [Tuning](../guide/tuning.md) warns about, shown rather
    than described. Next-day equity direction from five TA deltas is close to
    unpredictable, and a method that reports its uncertainty honestly will tell
    you so instead of manufacturing a signal.

**Requires the `sqa` gem**, which the `sqa-bi` gemspec does not depend on.
Both bundle modes supply it: the prod `Gemfile` pulls the released gem in an
`:examples` group, and dev mode's `Gemfile.local` uses the sibling checkout.

**Read it for:** delta-based feature engineering, chronological train/test
splitting, and what class imbalance looks like from the inside.

---

## 04 — LLM-elicited prior

**Domain knowledge as a prior.** Five training observations — far too few for
KDE — plus a paragraph of market context handed to a language model.

```
LLM: lms — qwen/qwen3.8-27b at http://localhost:1234/v1

LLM-elicited prior: Prior(-2: 0.000, -1: 0.020, 0: 0.080, 1: 0.350, 2: 0.550)
Prior entropy: 1.409 bits (uniform would be 2.322)

With UNIFORM prior (data only)
Posterior(-2: 0.000, -1: 0.139, 0: 0.358, 1: 0.358, 2: 0.144)
Confidence:  19.9%

With LLM-ELICITED prior (knowledge + data)
Posterior(-2: 0.000, -1: 0.040, 0: 0.256, 1: 0.576, 2: 0.129)
Confidence:  34.2%
```

The data-only posterior is a dead tie between "sideways" and "mild uptrend".
The elicited prior breaks it.

**Read it for:** [prior elicitation](../llm/prior-elicitation.md) in practice,
and the side-by-side that shows what the prior actually bought.

---

## 05 — LLM likelihood diagnosis

**Sequential Bayesian updating over textual evidence.** A production outage,
three competing hypotheses, five pieces of evidence arriving in order.

```
LLM: lms — qwen/qwen3.8-27b at http://localhost:1234/v1

Initial belief:   bad_deploy 33.3%   database 33.3%   network 33.3%

Evidence 1: HTTP 500 error rate jumped from 0.1% to 8% at 14:04, two
            minutes after the deploy finished.
  P(e|H): bad_deploy=0.95  database=0.60  network=0.10
  gain: 0.351 bits    bad_deploy 57.6%  database 36.4%  network 6.1%

...

Final diagnosis: network at 99.7% confidence
```

Evidence 1 looks damning for the deploy. Because likelihoods are clamped away
from 0 and 1, Bayes never fully commits — and evidence 3–5 cleanly reverse the
belief.

**Read it for:** [likelihood estimation](../llm/likelihood-estimation.md),
[chained updates](../guide/posterior.md#chaining-updates-across-several-pieces-of-evidence),
and per-update information gain identifying which facts mattered.

---

## Supporting files

**`common.rb`** — activates the bundle, loads the library, includes the
`SQA::BI` namespace, and provides the `UI` module of terminal helpers (banners,
bars, distribution charts). Every `UI` method returns a String and prints
nothing, so each is testable in isolation.

**`example_bundle.rb`** — resolves which Gemfile to activate. Pure, and unit
tested.

**`pure_ruby_indicators.rb`** — dependency-free SMA / EMA / RSI so the demos
need no `sqa-tai` build. Production code should use `sqa-tai`, which wraps the
real TA-Lib and provides 136+ indicators.

## Running them

Prefer `bundle exec`, or run them directly — both work:

```bash
bundle exec ruby examples/04_llm_elicited_prior.rb
cd examples && ./04_llm_elicited_prior.rb
```

??? info "Why the shebang path needs `example_bundle.rb`"
    The workspace direnv exports `BUNDLE_GEMFILE` as a **bare relative name**
    (`Gemfile` or `Gemfile.local`, per `asgard dev` / `asgard prod`) so each
    repo picks up its own. Bundler resolves that against the current directory
    — which, for a demo launched by its shebang, is `examples/`, not the repo
    root. The lookup fails, the bundle is never activated, and RubyGems
    resolves against the entire rbenv gemset instead.

    That matters because `json 3.x` then wins, and `ruby_llm 2.0` requires
    `json < 3`. The LLM demos die at `require 'ruby_llm'` with an opaque
    `Gem::ConflictError` that says nothing about bundles.

    `ExampleBundle.gemfile_path` anchors the relative name to the repo root
    before `require 'bundler/setup'`, which fixes it.

The two LLM demos need a provider. With no local server running they fall
through to cloud silently — see
[Providers and Local Models](../llm/providers.md), and note that they print
their resolved provider on the first line for exactly this reason.
