# LLM Elicitors

The two classes that turn language into numbers. Both accept an injectable
`chat:`, and both expose their prompt building and response parsing as public,
pure methods so they can be tested with no network.

---

## SQA::BI::LlmPriorElicitor

A [`Prior`](prior.md) from a natural-language description of a situation.
Narrative: [Prior Elicitation](../llm/prior-elicitation.md).

### `.new(outcomes:, outcome_descriptions: {}, chat: nil, model: nil, provider: nil)`

| Parameter | Type | Description |
|---|---|---|
| `outcomes:` | `Array` | the outcome set the prior ranges over |
| `outcome_descriptions:` | `Hash` | `{outcome => "human label"}` used in the prompt |
| `chat:` | `#ask, nil` | injectable chat; defaults to a lazily built `RubyLLM::Chat` |
| `model:` | `String, nil` | model id; `nil` resolves per provider |
| `provider:` | `Symbol, nil` | `:lms`, `:apfel`, `:cloud`; `nil` auto-detects |

### `#elicit(context)` → `Prior`

Asks the LLM for relative weights over the outcomes, given a prose description,
then floors, normalizes and validates them.

```ruby
prior = elicitor.elicit("The Fed unexpectedly cut rates by 50bp...")
```

### `#prior_from_response(content)` → `Prior`

Pure. `extract_json` → `rekey_to_outcomes` → `normalize_distribution` → `Prior`.

```ruby
elicitor.prior_from_response('{"-1": 10, "0": 20, "1": 70}')
```

### `#build_prompt(context)` → `String`

Pure. Public so the wording can be tested and iterated on.

### Attributes

`outcomes`, `outcome_descriptions`, `model`, `provider`

---

## SQA::BI::LlmLikelihoodEstimator

`P(evidence | hypothesis)` for textual evidence. Narrative:
[Likelihood Estimation](../llm/likelihood-estimation.md).

### `.new(hypotheses:, chat: nil, model: nil, provider: nil)`

| Parameter | Type | Description |
|---|---|---|
| `hypotheses:` | `Hash` | `{id => description}`; ids become the outcome keys |
| `chat:` | `#ask, nil` | injectable chat |
| `model:` | `String, nil` | model id |
| `provider:` | `Symbol, nil` | `:lms`, `:apfel`, `:cloud` |

### `#likelihoods(evidence)` → `Hash`

`{hypothesis_id => Float}`, each clamped to `(0, 1)`.

```ruby
estimator.likelihoods("Error rate spiked 2 minutes after deploy")
# => { bad_deploy: 0.9, database: 0.2, network: 0.15 }
```

!!! important "These need not sum to 1"
    Each is an independent judgment: *if this hypothesis were true, how
    surprising would this evidence be?*

### `#likelihoods_from_response(content)` → `Hash`

Pure. `extract_json` → `rekey_to_outcomes` → `clamp_likelihood` on every value.

```ruby
estimator.likelihoods_from_response('{"a": 1.0, "b": 0.0}')
# => { a: 0.999, b: 0.001 }
```

### `#build_prompt(evidence)` → `String`

Pure.

### Attributes

`hypotheses`, `model`, `provider`

---

## Testing both without a network

```ruby
class FakeChat
  Response = Struct.new(:content)
  attr_reader :last_prompt

  def initialize(content) = @content = content

  def ask(prompt)
    @last_prompt = prompt
    Response.new(@content)
  end
end

chat = FakeChat.new('{"-1": 10, "0": 20, "1": 70}')
elicitor = SQA::BI::LlmPriorElicitor.new(outcomes: [-1, 0, 1], chat: chat)

elicitor.elicit("bullish setup").probability(1)   # => 0.7
chat.last_prompt                                   # assert on prompt wording
```

This is what the gem's own suite does — no test may reach a real provider.
