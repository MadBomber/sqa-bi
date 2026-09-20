# Installation

## Requirements

- **Ruby >= 3.2.0** — the workspace's active development Ruby is 4.0.x via rbenv
- **No runtime dependencies.** The core math is plain Ruby.

`ruby_llm` is needed only for the LLM-backed prior and likelihood paths, and it
is required *lazily* inside `LlmSupport.build_chat`. The library loads, and
kernel density estimation works, without it installed.

## As a gem

```bash
gem install sqa-bi
```

Or in a `Gemfile`:

```ruby
gem "sqa-bi"
```

Then:

```ruby
require "sqa/bi"
```

!!! note "The require path is `sqa/bi`, not `sqa-bi`"
    The gem is named `sqa-bi` with a hyphen, matching `sqa-tai`, but the entry
    point is `lib/sqa/bi.rb`. `require "sqa-bi"` raises `LoadError`.

## Optional — the LLM paths

To use [`LlmPriorElicitor`](../llm/prior-elicitation.md) or
[`LlmLikelihoodEstimator`](../llm/likelihood-estimation.md):

```ruby
gem "ruby_llm", ">= 2.0"

# Local providers, required lazily. Their absence disables only the
# corresponding provider; it never breaks the cloud path or the KDE path.
gem "ruby_llm-providers-lms",   require: false  # LM Studio
gem "ruby_llm-providers-apfel", require: false  # Apple Foundation Models
```

See [Providers and Local Models](../llm/providers.md) for the setup that makes
local inference actually engage — which takes more than installing these gems.

## Development in the SQA workspace

`sqa-bi` lives in the `sqa_project` workspace alongside `sqa`, `sqa-tai`,
`sqa-cli`, `sqa-advisor`, and the two demo apps.

```bash
cd ~/sandbox/git_repos/madbomber/projects/sqa_project/sqa-bi
bundle install
bundle exec rake test
```

### Bundle mode

The workspace root `.envrc` reads `.bundle_mode` and exports `BUNDLE_GEMFILE`
for every repo:

| Mode | Gemfile | Resolves |
|---|---|---|
| `dev` (default) | `Gemfile.local` | sibling checkouts via `path:` overrides |
| `prod` | `Gemfile` | released gems only |

Switch from the workspace root with `asgard dev` / `asgard prod`; direnv reloads
every shell at its next prompt.

`sqa-bi`'s `Gemfile.local` adds `sqa` and `sqa-tai` from sibling checkouts. It
does that **only** so the market-facing demo can run — the gem itself must never
gain a `sqa` dependency, or the dependency graph inverts.

??? info "The `ruby_llm` version conflict, and why it resolves"
    `sqa` depends on `shared_tools`, which depends on `ruby_llm-mcp`, which pins
    `ruby_llm ~> 1.9`. Meanwhile `sqa` itself and both local provider gems
    require `ruby_llm >= 2.0`. That looks unresolvable.

    Bundler handles it by backing `shared_tools` down to 0.2.3, which has no
    `ruby_llm-mcp` dependency at all — the same resolution `sqa`'s own
    `Gemfile.local.lock` lands on. Verified: `Gemfile.local` here resolves
    `sqa 0.4.0` + `ruby_llm 2.0.0` + `shared_tools 0.2.3`, and the stock demo
    runs end to end under `bundle exec`.

    If a future `shared_tools` release drops the pin, this note becomes moot.

### Quality gates

```bash
asgard test        # or: bundle exec rake test
asgard quality     # tests + coverage, Flog, Flay, Reek
asgard rubocop
```

See [Development](../development.md) for what each gate enforces and which
smells are deliberately grandfathered.

## Documentation

This site is built with MkDocs and the Material theme:

```bash
mkdocs serve        # live reload at http://127.0.0.1:8000
mkdocs build        # static site into site/
```

`site/` is gitignored.
