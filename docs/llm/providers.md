# Providers and Local Models

`SQA::BI::LlmSupport` decides where a chat request goes. The policy is
**local first** — and the part that costs people time is that the fallback to
cloud is silent.

## Resolution order

![Provider resolution — local first](../assets/diagrams/provider-resolution.svg)

1. `SQA_BI_LLM_PROVIDER` if set — `lms`, `apfel`, or `cloud`
2. **LM Studio** at `http://localhost:1234/v1` via `ruby_llm-providers-lms`
3. **Apfel** (Apple Foundation Models) at `http://127.0.0.1:11434/v1` via
   `ruby_llm-providers-apfel`
4. **Cloud** through the plain `ruby_llm` registry

Steps 2 and 3 are real HTTP probes against `/v1/models` with a one-second
timeout. Any failure falls through.

## Environment variables

| Variable | Effect |
|---|---|
| `SQA_BI_LLM_PROVIDER` | force `lms`, `apfel`, or `cloud` |
| `SQA_BI_LLM_MODEL` | force a model id |
| `LMS_API_BASE` | override the LM Studio base URL |
| `APFEL_API_BASE` | override the Apfel base URL |

The unprefixed `BI_LLM_PROVIDER` / `BI_LLM_MODEL` names this library used before
it moved into the SQA workspace are still honored as a fallback, via
`LlmSupport.env_value`. The namespaced names win when both are set.

## Setting up LM Studio

Installing the provider gem is not enough. Two further things must be true, and
neither happens just because the desktop app is open.

### 1. The server must be running

```bash
lms status
# Server:  OFF
#
# (i) To start the server, run the following command:
#     lms server start

lms server start
# Success! Server is now running on port 1234
```

### 2. A chat model must be loaded

```bash
lms ps
# No models are currently loaded.

lms ls          # what you have downloaded
lms load qwen/qwen3.8-27b
# Model loaded successfully in 29.67s. (16.52 GiB)
```

!!! danger "Embedding models don't count"
    `choose_local_model` rejects any id matching `/embed|ocr/i`. A server
    offering only `text-embedding-nomic-embed-text-v1.5` resolves to **no chat
    model at all** — `local_chat` then raises:

    ```
    SQA::BI::Error: No chat model available from lms server at http://localhost:1234/v1
    ```

### Model preference

```ruby
def choose_local_model(ids)
  chat_ids = ids.reject { |id| id.match?(/embed|ocr/i) }
  chat_ids.find { |id| id.match?(/qwen/i) } ||
    chat_ids.find { |id| id.match?(/gpt-oss/i) } ||
    chat_ids.first
end
```

Qwen first — it honors JSON and structured prompts most reliably in LM Studio,
which matters when every response must parse as a JSON object. Then gpt-oss,
then whatever is left.

## Making resolution visible

This is the important part.

```ruby
SQA::BI::LlmSupport.current_resolution
# => "lms — qwen/qwen3.8-27b at http://localhost:1234/v1"
# => "cloud — claude-haiku-4-5"
# => "lms — (no chat model available) at http://localhost:1234/v1"
```

Examples 04 and 05 print this before their first call:

```
LLM: lms — qwen/qwen3.8-27b at http://localhost:1234/v1
```

!!! warning "Why this exists"
    With the server off, resolution drops to cloud and hits
    `CLOUD_DEFAULT_MODEL` (`claude-haiku-4-5`). If that key is missing or stale,
    the error you get is an Anthropic `401 — API key is invalid`, with a stack
    trace through `RubyLLM::Protocols::Anthropic` and **no mention of LM Studio
    anywhere**. Nothing in that error suggests the actual cause is a local
    server that never started.

    The silence is deliberate for a library — it should not print warnings — but
    it means any application using local-first resolution should surface the
    resolved provider itself.

### Probing directly

```ruby
S = SQA::BI::LlmSupport

S.resolve_provider                        # => :lms
S.server_alive?(S.lms_api_base)           # => true
S.list_local_models(S.lms_api_base)       # => ["qwen/qwen3.8-27b", ...]
S.choose_local_model(S.list_local_models(S.lms_api_base))
                                          # => "qwen/qwen3.8-27b"
S.local_api_base(:cloud)                  # => nil
```

## Cloud providers

`configure_ruby_llm` wires up whichever keys are present:

```ruby
config.anthropic_api_key = ENV['ANTHROPIC_API_KEY'] if ENV['ANTHROPIC_API_KEY']
config.openai_api_key    = ENV['OPENAI_API_KEY']    if ENV['OPENAI_API_KEY']
config.gemini_api_key    = ENV['GEMINI_API_KEY']    if ENV['GEMINI_API_KEY']
```

It runs once and is safe to call repeatedly. `CLOUD_DEFAULT_MODEL` is
`claude-haiku-4-5`; override per-run:

```bash
SQA_BI_LLM_PROVIDER=cloud SQA_BI_LLM_MODEL=gemini-2.5-flash ruby examples/04_llm_elicited_prior.rb
```

!!! note "Free tiers will stop you mid-run"
    Example 05 makes one call per piece of evidence. On the Gemini free tier
    (20 requests/model) a few runs is enough to exhaust the quota and get
    `RubyLLM::RateLimitError` partway through. Another argument for local.

## Optional dependencies

```ruby
def require_local_providers
  %w[ruby_llm/providers/lms ruby_llm/providers/apfel].each do |path|
    require path
  rescue LoadError
    nil
  end
end
```

A missing provider gem disables only that provider. It never breaks the cloud
path, and it certainly never breaks the KDE path — which needs no LLM at all.

Similarly, `ruby_llm` itself is required lazily inside `build_chat`. If it
cannot be loaded, `require_ruby_llm` raises a `SQA::BI::Error` explaining both
likely causes — the gem is genuinely absent, or the process is running outside
the bundle and RubyGems activated a conflicting dependency:

```
Could not load ruby_llm (Gem::ConflictError: Unable to activate ruby_llm-2.0.0,
because json-3.0.2 conflicts with json (< 3)).

ruby_llm is an optional dependency of sqa-bi — only the LLM-backed
prior and likelihood paths need it; the KDE path does not.

If it is installed, this usually means the process is running
outside the bundle. Run it with `bundle exec`, or let direnv set
BUNDLE_GEMFILE (`asgard dev` / `asgard prod` at the workspace root).
```

## API

See [`SQA::BI::LlmSupport`](../api/llm-support.md) for the full method list.
