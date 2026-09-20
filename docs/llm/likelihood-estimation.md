# Likelihood Estimation

`SQA::BI::LlmLikelihoodEstimator` uses a language model as a likelihood function
over evidence that is text rather than numbers.

## The problem it solves

[`Likelihood`](../guide/likelihood.md) needs numeric feature vectors and
history. But much real-world evidence is prose: a log line, an incident report,
a news headline, a witness statement. There is no sensible way to embed *"the
rollback didn't help"* as a float.

An LLM can judge `P(evidence | hypothesis)` for that kind of evidence. It is
notably bad at combining several such judgments coherently — so it doesn't.
Ruby does that part.

## Usage

```ruby
estimator = SQA::BI::LlmLikelihoodEstimator.new(
  hypotheses: {
    bad_deploy: "The 14:02 deploy introduced a bug",
    database:   "The primary database is degraded",
    network:    "There is a network partition between AZs"
  }
)

estimator.likelihoods("Error rate spiked 2 minutes after deploy")
# => { bad_deploy: 0.9, database: 0.2, network: 0.15 }
```

!!! important "These are not probabilities of the hypotheses"
    They need not sum to 1, and normally won't. Each answers an independent
    question: *if this hypothesis were true, how surprising would this evidence
    be?* Turning them into beliefs about the hypotheses is what
    [`Posterior`](../guide/posterior.md) is for.

## Chaining evidence

The full pattern — each posterior becomes the next prior:

```ruby
HYPOTHESES = {
  bad_deploy: "The 14:02 deploy introduced a bug",
  database:   "The primary database is degraded",
  network:    "There is a network partition between AZs"
}

estimator = SQA::BI::LlmLikelihoodEstimator.new(hypotheses: HYPOTHESES)
prior     = SQA::BI::Prior.new(HYPOTHESES.keys)

EVIDENCE.each do |evidence|
  likelihoods = estimator.likelihoods(evidence)
  posterior   = SQA::BI::Posterior.new(prior, likelihoods)

  puts "#{evidence}"
  puts "  information gain: #{posterior.kl_divergence_from_prior.round(3)} bits"
  posterior.to_a.each { |id, p| puts "    #{id}: #{(p * 100).round(1)}%" }

  prior = SQA::BI::Prior.new(HYPOTHESES.keys, posterior.to_h)
end
```

`posterior_n ∝ P(evidence_n | H) × posterior_{n-1}`, computed exactly, with no
double-counting and no anchoring drift.

!!! warning "Conditional independence is assumed"
    Chaining treats each piece of evidence as independent given the hypothesis.
    Two log lines restating the same underlying fact get counted twice and will
    overstate confidence. Deduplicate before feeding in — the arithmetic cannot
    detect it.

## The clamp

```ruby
def likelihoods_from_response(content)
  raw = extract_json(content)
  rekey_to_outcomes(raw, @hypotheses.keys)
    .transform_values { |v| clamp_likelihood(v) }   # [0.001, 0.999]
end
```

This is load-bearing. Without it, a model answering `0.0` for a hypothesis
eliminates it permanently — the posterior multiplies through, and no subsequent
evidence can revive a zero.

The prompt also asks for values between 0.01 and 0.99 and says explicitly that
evidence is rarely impossible or certain. The clamp enforces what the prompt
requests, because prompts are not contracts.

## Verified behavior

From `examples/05_llm_likelihood_diagnosis.rb` — a production outage, five
pieces of evidence arriving in order:

```
Initial belief:            bad_deploy 33.3%   database 33.3%   network 33.3%

Evidence 1: HTTP 500 error rate jumped from 0.1% to 8% at 14:04, two minutes
            after the deploy finished.
  P(e|H): bad_deploy=0.95  database=0.60  network=0.10
  gain: 0.351 bits         bad_deploy 57.6%   database 36.4%   network  6.1%
...
Evidence 5: The cloud provider posted a networking incident for our region.
  P(e|H): bad_deploy=0.05  database=0.05  network=0.90
  gain: 0.054 bits         bad_deploy  0.1%   database  0.1%   network 99.7%

Final diagnosis: network at 99.7% confidence
```

Note the arc. Evidence 1 looks damning for the deploy — a 500 spike two minutes
after a release is about as incriminating as observational evidence gets. But
because likelihoods are clamped away from 0 and 1, Bayes never fully commits,
and evidence 3–5 cleanly reverse the belief.

!!! quote "This is the whole argument"
    A single LLM asked to track the same five facts in prose typically anchors
    on the deploy story and stays there. The belief state is not in the
    conversation — it is in a `Posterior` object, recomputed from scratch each
    step. There is nothing to anchor *to*.

And the KL divergence tells you **which evidence mattered**: per-update
information gain ranged 0.025–0.959 bits across the run, and the large values
land exactly on the two facts that flipped the conclusion.

## Testing without a network

`build_prompt` and `likelihoods_from_response` are public and pure:

```ruby
estimator = SQA::BI::LlmLikelihoodEstimator.new(
  hypotheses: { a: "A happened", b: "B happened" }
)

estimator.likelihoods_from_response('{"a": 0.9, "b": 0.1}')
# => { a: 0.9, b: 0.1 }

# Clamping is observable:
estimator.likelihoods_from_response('{"a": 1.0, "b": 0.0}')
# => { a: 0.999, b: 0.001 }
```

## Beyond diagnosis

The shape generalizes past incident triage. Anywhere you have competing
explanations and a stream of textual evidence:

- **Market regime classification** — headlines and filings as evidence for
  "risk-on" / "risk-off" / "rotation"
- **Sentiment with a memory** — each article updates a belief instead of
  producing an isolated score
- **Root-cause analysis** outside software entirely

The one requirement: hypotheses must be **mutually exclusive and collectively
exhaustive**. If the real answer is "both the deploy *and* the network", a
posterior over three single-cause hypotheses cannot represent it, and will
confidently pick whichever one the evidence favors slightly.

## API

See [LLM Elicitors](../api/llm-elicitors.md) for the full method list.
