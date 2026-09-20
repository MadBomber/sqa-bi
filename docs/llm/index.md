# LLM Integration

## The core insight

LLMs and Bayes' theorem have exactly complementary failure modes.

| | Semantic judgment | Probability arithmetic |
|---|---|---|
| **LLM** | excellent — can assess "how surprising is this log line if the DB were down?" | poor — anchors, double-counts evidence, drifts toward its first conclusion |
| **This library** | none — KDE needs numeric feature vectors | exact — normalization, entropy, KL divergence, sequential updates |

Which yields one design rule, applied everywhere:

!!! quote "The LLM judges. Ruby computes."
    Ask the LLM only for isolated, independent judgments (a weight, a
    conditional probability). Never ask it to accumulate, normalize, or update
    beliefs — that is Bayes' job, done in Ruby.

![LLM–Bayes loop](../assets/diagrams/llm-bayes-loop.svg)

The practical consequence is that belief state lives in a `Posterior` object
rather than in a conversation. An LLM asked to track five facts in prose
typically anchors on whichever it saw first. Externalizing the state removes
that failure mode entirely — not mitigates it, removes it.

## Two patterns

### Prior elicitation

The standing objection to Bayesian methods is "where does the prior come from?"
An LLM is a queryable compression of domain knowledge — exactly the thing a
prior is meant to encode.

[**→ Prior Elicitation**](prior-elicitation.md)

```ruby
elicitor = SQA::BI::LlmPriorElicitor.new(outcomes: [-2, -1, 0, 1, 2])
prior = elicitor.elicit("The Fed unexpectedly cut rates by 50bp...")
```

### Likelihood estimation

KDE needs numbers and history. Much real evidence is text: a log line, a news
headline, a witness statement. An LLM can judge `P(evidence | hypothesis)` for
that kind of evidence; Ruby chains the updates.

[**→ Likelihood Estimation**](likelihood-estimation.md)

```ruby
estimator = SQA::BI::LlmLikelihoodEstimator.new(hypotheses: {...})
estimator.likelihoods("Error rate spiked 2 minutes after deploy")
```

## Engineering guarantees

These are structural, not stylistic. Preserve them in any extension.

**`ruby_llm` is required lazily**, inside `LlmSupport.build_chat`. The core math
library loads and the KDE path works without it installed. It is a development
dependency of this gem, never a runtime one.

**Both classes accept an injectable `chat:`.** The test suite passes a
`FakeChat` and makes zero network calls. No test may reach a real provider.

```ruby
elicitor = SQA::BI::LlmPriorElicitor.new(outcomes: outcomes, chat: FakeChat.new(canned))
```

**Likelihoods are clamped to `[0.001, 0.999]`.** An overconfident model
answering `0.0` would zero out a hypothesis permanently — no later evidence
could ever revive it. Cromwell's rule, enforced in code.

**Prompt building and response parsing are public and pure.** `build_prompt`,
`prior_from_response`, and `likelihoods_from_response` take input and return
output with no I/O, so prompt wording can be iterated on and tested directly.

**`LlmSupport` is all `module_function`.** Every helper — JSON extraction,
re-keying, normalization, clamping — is callable and testable in isolation.

## Local first

Provider resolution probes LM Studio, then Apfel, then falls back to cloud.
That fallback is **silent by design**, which means a stopped local server looks
exactly like a deliberate cloud run until a provider error surfaces.

[**→ Providers and Local Models**](providers.md) covers the setup, the two ways
it silently fails, and `LlmSupport.current_resolution` for making it visible.

## Verified results

Both patterns were validated before being documented; see
[Exploration Notes](../EXPLORATION.md) for the full record.

**Prior elicitation.** With only 5 training observations the data-only posterior
was a dead tie between "sideways" and "mild uptrend" (0.358 each). The LLM read
a bullish market context, produced a prior peaked at +1/+2, and the informed
posterior broke the tie: mild uptrend at 50.0%, confidence up from 19.9% to
30.1%.

**Likelihood estimation.** A production-outage diagnosis over three hypotheses.
After evidence 1–2, `bad_deploy` led at 78.8%. Evidence 3 ("rollback didn't
help") and 4 ("cross-AZ ping 1ms → 900ms") cleanly reversed the belief; the
final posterior put `network` at 99.96%. Information gain per update ranged
0.025–0.959 bits.

## Patterns not yet built

Recorded in the exploration notes as future work:

1. **Bayesian calibration of LLM outputs** — treat the LLM as a noisy sensor
   with a measured confusion matrix `P(LLM says j | truth is i)`, estimated from
   a labeled set. An LLM classification then becomes a likelihood column, and
   Bayes yields calibrated posteriors instead of the model's overconfident
   self-reported probabilities.
2. **Self-consistency as sampling** — query k times at temperature > 0, treat
   the answers as draws, update a Dirichlet posterior over the answer
   distribution. Gives error bars on LLM judgments and a principled stopping
   rule.
3. **Bandwidth and hyperparameter elicitation** — let the model read a dataset
   description and suggest bandwidth and outcome coding, closing the last manual
   knob.
4. **Posterior narration** — the inverse direction. Hand the LLM a posterior and
   its KL trail and have it write the report paragraph. Zero math risk, pure
   language work.
