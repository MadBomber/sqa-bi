# Development

## Setup

```bash
cd ~/sandbox/git_repos/madbomber/projects/sqa_project/sqa-bi
bundle install
bundle exec rake test
```

The workspace uses [asgard](https://github.com/MadBomber/asgard) `.loki` task
files. Run `asgard help` from any repo for the available commands rather than
memorizing raw `rake`/`bundle` invocations.

## Testing

```bash
asgard test                              # or: bundle exec rake test
ruby -Ilib:test test/llm_support_test.rb # a single file
```

Minitest, with SimpleCov. Current state: **77 tests, 148 assertions, 0
failures, ~86% line coverage.**

### Rules the suite enforces

**No test touches a real provider.** Both LLM classes accept an injectable
`chat:`, and `test/test_helper.rb` supplies a `FakeChat` that returns canned
content and records the prompt it was given. Any test that would make a network
call is a bug.

**Environment-dependent tests must be hermetic.** `LlmSupport.env_model` reads
`SQA_BI_LLM_MODEL` and `BI_LLM_MODEL`, so tests that exercise it use the
`without_env` helper to clear and restore them. A developer with either variable
exported must still get a green suite.

**Every method is testable in isolation.** `LlmSupport` is entirely
`module_function`. `build_prompt`, `prior_from_response` and
`likelihoods_from_response` are public and pure so prompt wording and parsing
can be tested directly. Even the examples follow this — `UI` methods return
Strings and print nothing; `ExampleBundle.gemfile_path` is pure and unit tested.

## Quality gates

```bash
asgard quality     # tests + coverage, Flog, Flay, Reek
asgard rubocop
asgard rubocop_fix
```

| Gate | Threshold |
|---|---|
| **Tests** | all pass, with SimpleCov coverage |
| **Flog** | warn ≥ 20, fail ≥ 50 (per method) |
| **Flay** | fail on structural duplication with mass ≥ 50 |
| **Reek** | fail only on files that are **new or worsened** vs the baseline |
| **RuboCop** | zero offenses |

### RuboCop is shared, don't edit it here

`.rubocop.yml` is generated from the workspace's `.rubocop.yml.common`. Edit
that file and run `asgard sync_rubocop`; a local edit is overwritten at the next
sync.

### Reek runs against a baseline

`.quality/reek_baseline.txt` grandfathers **11** smells across 5 files. All are
deliberate:

- **FeatureEnvy** in the `reduce`-based `Prior#entropy`, `Posterior#entropy`,
  `#kl_divergence_from_prior`, and `Likelihood#euclidean_distance` — these are
  numeric folds over a local, not misplaced methods.
- **TooManyStatements** in `LlmSupport.configure_ruby_llm` and
  `Posterior#compute_posterior`.
- **ControlParameter** in `LlmSupport.local_api_base` and `.resolution_label` —
  small lookup/format functions where branching on the argument *is* the
  function.
- **BooleanParameter / ControlParameter** on `TimeSeriesPredictor#initialize`
  (`update_prior:`) and `#reset!` (`keep_prior:`) — API shape, not accidents.

Regenerate with `asgard reek_baseline` after a genuine improvement. The gate is
baseline-aware by design: the point is to stop *regressions*, not to reach zero.

!!! warning "If you hand-edit the baseline"
    Reek prints `1 warning:` — **singular** — for single-smell files. Grepping
    for `warnings:` silently drops them and produces a baseline that fails the
    gate. Derive counts from `Reek::Examiner`, the way `rake reek_check` does.

`Posterior#summary` sits at Flog 21.2 — above the warn threshold, below the fail
threshold. It is a formatting heredoc.

## Architecture rules

**`sqa-bi` is a leaf.** No runtime dependencies, and deliberately no dependency
on `sqa`. It sits beside `sqa-tai` so that `sqa` can depend on *it*. Adding a
`sqa` dependency to the gemspec inverts the graph and creates a cycle the moment
`sqa` picks this gem up.

**The core math stays domain-agnostic.** It knows nothing about markets. Keep it
that way; market-facing code belongs in `sqa` or in the examples.

**`ruby_llm` stays lazily required** inside `LlmSupport.build_chat`, and stays a
development dependency. The library must load, and KDE must work, without it.

**The LLM judges, Ruby computes.** Any change to `LlmPriorElicitor` or
`LlmLikelihoodEstimator` must preserve the split: the model supplies isolated
judgments, Ruby does every piece of arithmetic.

## Documentation

```bash
mkdocs serve    # live reload at http://127.0.0.1:8000
mkdocs build    # static site into site/ (gitignored)
```

MkDocs with the Material theme, dark by default.

Diagrams are hand-authored SVG in `docs/assets/diagrams/`, following the
project convention: **dark theme, transparent background, colour used to
distinguish function** — purple for prior/belief, amber for likelihood/evidence,
green for posterior/result, cyan for flow and structure, red for failure paths.
`docs/assets/css/custom.css` puts a dark plate behind them in light mode.

## Bundle mode

The workspace root `.envrc` reads `.bundle_mode` and exports `BUNDLE_GEMFILE`:

| Mode | Gemfile | Resolves |
|---|---|---|
| `dev` (default) | `Gemfile.local` | sibling checkouts via `path:` |
| `prod` | `Gemfile` | released gems only |

Switch with `asgard dev` / `asgard prod` at the workspace root. A component's
`.envrc` must **not** re-export `BUNDLE_GEMFILE` — that would silently override
the workspace-wide mode.

!!! note "It is exported as a relative name"
    Which means `bundle exec` only resolves correctly from a repo root. Running
    from a subdirectory — `examples/`, say — fails to find the Gemfile and
    silently falls back to the global gemset. `examples/example_bundle.rb`
    works around it for the demos; be aware of it elsewhere.

## Commit conventions

[Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) — see
`COMMITS.md` in the repo.

## Open threads

Tracked in `decision_support_techniques.md` and
[Exploration Notes](EXPLORATION.md):

- **Multi-horizon prediction** (k = 1…10) sharing strength across horizons
  rather than fitting each independently. `TimeSeriesPredictor` is
  single-horizon today, and adjacent horizons are strongly correlated.
- **A Laya sidecar** as an alternative likelihood backend behind `LlmSupport`'s
  provider dispatch, benchmarked on latency and calibration (ECE).
- **`eps` / LightGBM as a benchmark** to score the posterior against — not as a
  replacement engine.
- **Research JEV properly** before it influences any design decision.

Read the log before proposing a different inference engine; the tree-ensemble
and typed-decision routes were each evaluated there and set aside for recorded
reasons.
