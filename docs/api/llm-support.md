# SQA::BI::LlmSupport

Shared plumbing for the classes that get numbers out of an LLM. Every method is
a `module_function`, so each is callable and testable in isolation.

```ruby
S = SQA::BI::LlmSupport
```

## Constants

| Constant | Value |
|---|---|
| `LMS_DEFAULT_BASE` | `http://localhost:1234/v1` |
| `APFEL_DEFAULT_BASE` | `http://127.0.0.1:11434/v1` |
| `CLOUD_DEFAULT_MODEL` | `claude-haiku-4-5` |

## Provider resolution

### `.resolve_provider` → `Symbol`

`:lms`, `:apfel`, or `:cloud`. Checks the environment override first, then
probes each local server in order. See [Providers](../llm/providers.md).

### `.server_alive?(base, timeout: 1)` → `Boolean`

`GET {base}/models`, true on a 2xx. Any exception is false.

### `.list_local_models(base)` → `Array<String>`

Model ids the server is serving right now. `[]` on any failure.

### `.choose_local_model(ids)` → `String, nil`

Rejects anything matching `/embed|ocr/i`, then prefers qwen, then gpt-oss, then
the first remaining id. `nil` when nothing is eligible.

### `.local_api_base(provider)` → `String, nil`

API base for `:lms` or `:apfel`; `nil` for `:cloud` or anything else.

### `.lms_api_base` / `.apfel_api_base` → `String`

Honor `LMS_API_BASE` / `APFEL_API_BASE`.

### `.env_value(*names)` → `String, nil`

First non-blank value among the named environment variables.

### `.env_model` → `String, nil`

`env_value('SQA_BI_LLM_MODEL', 'BI_LLM_MODEL')`.

## Visibility

### `.resolution_label(provider, model, base)` → `String`

Pure formatter. No I/O.

```ruby
S.resolution_label(:lms, "qwen/qwen3.8-27b", "http://localhost:1234/v1")
# => "lms — qwen/qwen3.8-27b at http://localhost:1234/v1"

S.resolution_label(:cloud, "claude-haiku-4-5", nil)
# => "cloud — claude-haiku-4-5"

S.resolution_label(:lms, nil, "http://localhost:1234/v1")
# => "lms — (no chat model available) at http://localhost:1234/v1"
```

### `.current_resolution(model = nil, provider: nil)` → `String`

Where the next chat would actually go. Probes the local servers, so it costs one
HTTP round trip. Pass `provider: :cloud` to skip the probe.

```ruby
S.current_resolution
# => "lms — qwen/qwen3.8-27b at http://localhost:1234/v1"
```

Use it to surface the [silent cloud fallback](../llm/providers.md#making-resolution-visible).

## Chat construction

### `.build_chat(model = nil, provider: nil)` → `RubyLLM::Chat`

Requires `ruby_llm` lazily, configures it, resolves the provider, and returns a
chat. **Raises `SQA::BI::Error`** if `ruby_llm` cannot be loaded, or if a local
provider has no eligible chat model.

### `.local_chat(provider, model, base)` → `RubyLLM::Chat`

### `.require_ruby_llm` → `void`

Requires `ruby_llm`, converting both `LoadError` and `Gem::ConflictError` (which
is itself a `LoadError`) into one actionable `SQA::BI::Error`.

### `.configure_ruby_llm` → `void`

Registers the local provider gems and wires whichever cloud API keys are
present. Runs once; safe to call repeatedly.

### `.require_local_providers` → `void`

Requires both provider gems, swallowing `LoadError`. A missing gem disables only
that provider.

## Response plumbing

### `.extract_json(content)` → `Hash`

Pulls a Hash out of an already-parsed Hash, a raw JSON string, or prose
containing a JSON object (including inside a ```json fence).

**Raises `SQA::BI::Error`** when no JSON object is found or it is malformed.

### `.rekey_to_outcomes(raw, outcomes)` → `Hash`

JSON keys are always strings; outcomes may be integers or symbols. Matches on
`to_s`. Missing outcomes get `0.0`.

```ruby
S.rekey_to_outcomes({ "1" => 70, "0" => 20 }, [-1, 0, 1])
# => {-1 => 0.0, 0 => 20.0, 1 => 70.0}
```

### `.normalize_distribution(weights, epsilon: 1e-6)` → `Hash`

Floors at zero, adds `epsilon`, normalizes to sum to 1. The epsilon is
[Cromwell's rule](../guide/prior.md#laplace-smoothing) — no outcome is ever
exactly zero.

### `.clamp_likelihood(value, floor: 0.001, ceiling: 0.999)` → `Float`

Keeps an overconfident `0.0` or `1.0` from zeroing out or saturating the
posterior in one update.
