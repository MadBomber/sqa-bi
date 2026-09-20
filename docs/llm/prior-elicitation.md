# Prior Elicitation

`SQA::BI::LlmPriorElicitor` turns a natural-language description of a situation
into a validated [`Prior`](../guide/prior.md).

## The problem it solves

Every Bayesian method runs into the same objection: *where does the prior come
from?* The usual answers are unsatisfying — uniform (throws away everything you
know), historical frequency (wrong exactly when the regime has changed), or
hand-tuned (arbitrary).

An LLM is a compressed, queryable archive of domain knowledge. That is precisely
what a prior is supposed to encode.

## Usage

```ruby
elicitor = SQA::BI::LlmPriorElicitor.new(
  outcomes: [-2, -1, 0, 1, 2],
  outcome_descriptions: {
    -2 => "strong downtrend",
    -1 => "mild downtrend",
     0 => "sideways",
     1 => "mild uptrend",
     2 => "strong uptrend"
  }
)

prior = elicitor.elicit(<<~CONTEXT)
  The Federal Reserve unexpectedly cut interest rates by 50 basis points
  yesterday. Tech-sector earnings this week broadly beat expectations.
  However, unemployment claims ticked up slightly and consumer sentiment
  is flat. Volatility (VIX) has dropped from 22 to 16 over five sessions.
CONTEXT

prior.probabilities
# => {-2 => 0.0, -1 => 0.02, 0 => 0.08, 1 => 0.35, 2 => 0.55}
```

Feed it into a predictor with `update_prior: false`, or training will overwrite
the knowledge you just injected:

```ruby
predictor = SQA::BI::TimeSeriesPredictor.new(
  outcomes: [-2, -1, 0, 1, 2],
  prior_probabilities: prior.probabilities,
  update_prior: false
)
```

!!! tip "`outcome_descriptions` is optional but not really"
    Without labels the prompt shows bare integers, and the model has to guess
    what `-2` means. The labels are how the semantic knowledge gets connected to
    your outcome scale — supply them.

## What actually happens

The LLM is asked for **relative weights between 0 and 100**, not probabilities.
It never normalizes, never does arithmetic. Ruby handles all of that:

```ruby
def prior_from_response(content)
  raw     = extract_json(content)                    # find the JSON object
  weights = rekey_to_outcomes(raw, @outcomes)        # "1" (string) → 1 (integer)
  Prior.new(@outcomes, normalize_distribution(weights))
end
```

| Step | Purpose |
|---|---|
| `extract_json` | pull a Hash out of a Hash, a raw JSON string, or prose containing a fenced JSON block |
| `rekey_to_outcomes` | JSON keys are always strings; outcomes may be integers or symbols. Matches on `to_s`. Missing outcomes get `0.0` |
| `normalize_distribution` | add an epsilon floor, then normalize to sum to 1 |
| `Prior.new` | full validation — sums to 1, non-negative, complete |

### The epsilon floor

`normalize_distribution` adds `1e-6` to every weight before normalizing, so no
outcome is ever assigned exactly zero.

!!! warning "Cromwell's rule"
    A zero prior can never recover, no matter how much evidence arrives — the
    posterior multiplies prior by likelihood, and zero times anything is zero.
    An LLM that confidently writes `"−2": 0` would otherwise permanently
    eliminate an outcome on the strength of one prose paragraph.

## Testing without a network

Both `build_prompt` and `prior_from_response` are public and pure:

```ruby
elicitor = SQA::BI::LlmPriorElicitor.new(outcomes: [-1, 0, 1])

prior = elicitor.prior_from_response('{"-1": 10, "0": 20, "1": 70}')
prior.probability(1)   # => 0.7
```

Or inject a fake chat to exercise the full path:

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

elicitor.elicit("bullish setup")
chat.last_prompt   # assert on the prompt wording
```

## Verified behavior

From the [exploration notes](../EXPLORATION.md), `examples/04_llm_elicited_prior.rb`:

With only 5 training observations, the data-only posterior was a dead tie:

```
Posterior(-2: 0.000, -1: 0.139, 0: 0.358, 1: 0.358, 2: 0.144)
MAP outcome: 1 (mild uptrend)
Confidence:  19.9%
```

The LLM read the bullish context and returned a prior peaked at +1/+2. The
informed posterior broke the tie:

```
Posterior(-2: 0.000, -1: 0.040, 0: 0.256, 1: 0.576, 2: 0.129)
MAP outcome: 1 (mild uptrend)
Confidence:  34.2%
```

**Model quality shows up as prior sharpness.** qwen3.8-27b via LM Studio gave a
bullish prior peaked at +1; Apple's 3B on-device model was more cautious and
peaked at 0. Neither is wrong — but the bigger model commits more, and that
commitment is visible in the entropy.

!!! note "The elicited prior correctly fades"
    As real observations accumulate the KDE likelihood increasingly dominates
    the product, and the informed and uniform-prior posteriors converge. The
    prior matters most in the small-data regime — exactly where KDE is weakest
    and you have least else to go on.

## When to use it

**Good fits**

- **Cold start.** You have a model and almost no observations.
- **Regime change.** The historical base rate is actively misleading.
- **Domain knowledge with no numeric form.** "The Fed just cut rates" is not a
  feature vector.

**Poor fits**

- **You have plenty of data.** The empirical base rate is better, and free.
- **The situation is genuinely unprecedented.** The model has nothing to compress
  and will produce a confident-sounding guess.
- **You need auditability.** An elicited prior is not reproducible across model
  versions. Record the exact model id and the context string alongside any
  result you intend to defend.

## API

See [LLM Elicitors](../api/llm-elicitors.md) for the full method list.
