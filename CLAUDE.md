# CLAUDE.md

Guidance for Claude Code (claude.ai/code) working in this repository.
The workspace-level `sqa_project/CLAUDE.md` covers cross-repo structure,
bundle mode, and the shared quality gates; this file covers what is
specific to `sqa-bi`.

## What this gem is

`SQA::BI` does Bayesian inference over a small ordered set of discrete
outcomes (typically `[-2, -1, 0, 1, 2]`) given a numeric feature vector.
Prior × likelihood → posterior, where the likelihood is a Gaussian kernel
density estimate over historical observations. The posterior reports
entropy, confidence, KL divergence from the prior, MAP, and sampling.

**The core math is domain-agnostic — it knows nothing about markets.**
Keep it that way. Market-facing code belongs in `sqa`, or in the examples.

## Dependency position — this is a LEAF

```
sqa-tai  ─┐
sqa-bi   ─┴→  sqa  →  sqa-cli / sqa-advisor / sqa-rails / sqa-sinatra
```

`sqa-bi` has **no runtime dependencies at all** and deliberately does
**not** depend on `sqa` — it sits beside `sqa-tai` so that `sqa` can
depend on IT. Do not add a `sqa` dependency to the gemspec; that would
invert the graph and create a cycle the moment `sqa` picks this gem up.

`examples/03_stock_market_prediction_v2.rb` does need `sqa`, and gets it
from `Gemfile.local` (`gem "sqa", path: "../sqa"`) in dev bundle mode
only. Run it with `asgard dev` active at the workspace root.

### The ruby_llm resolution, since it looks like a conflict

`sqa` → `shared_tools` → `ruby_llm-mcp`, which pins `ruby_llm ~> 1.9`,
while `sqa` itself and the local provider gems want `ruby_llm >= 2.0`.
Bundler resolves this by backing `shared_tools` down to 0.2.3, which has
no `ruby_llm-mcp` dependency — the same resolution `sqa`'s own
`Gemfile.local.lock` lands on. Verified: `Gemfile.local` here resolves
`sqa 0.4.0` + `ruby_llm 2.0.0` + `shared_tools 0.2.3`, and example 03
runs end to end. If a future `shared_tools` release drops the
`ruby_llm-mcp` pin, this note becomes moot.

## The LLM design rule

> **The LLM judges. Ruby computes.**

Ask the LLM only for isolated, independent judgments — a relative weight,
a single conditional probability. Never ask it to accumulate, normalize,
or update beliefs; that is Bayes' job, done in Ruby. Every change to
`LlmPriorElicitor` or `LlmLikelihoodEstimator` must preserve this split.

Consequences already baked in, don't remove them:

- `ruby_llm` is required **lazily** inside `LlmSupport.build_chat`, so
  the core math library loads and the KDE path works without it. It is a
  development dependency only.
- Both LLM classes accept an injectable `chat:` object; `FakeChat` in
  `test/test_helper.rb` keeps the suite at zero network calls. Keep it
  that way — no test may hit a real provider.
- Likelihoods are clamped to `[0.001, 0.999]` (Cromwell's rule) so an
  overconfident model can never zero out a hypothesis in one step.
- `LlmSupport` methods are all `module_function` so each is testable in
  isolation.

Provider resolution is local-first: LM Studio → Apfel → cloud. Override
with `SQA_BI_LLM_PROVIDER` / `SQA_BI_LLM_MODEL`; the unprefixed
`BI_LLM_*` names from before the workspace move are honored as a
fallback (`LlmSupport.env_value`).

**The fallback to cloud is silent**, and that has already cost debugging
time once: LM Studio's desktop app running is not the same as its server
running (`lms status` → `lms server start`), and a server with only
embedding models loaded resolves to no chat model at all. Either way
resolution drops to cloud, hits `CLOUD_DEFAULT_MODEL`
(`claude-haiku-4-5`), and surfaces as an Anthropic 401 rather than
anything mentioning LM Studio. `LlmSupport.current_resolution` exists to
make that visible, and examples 04/05 print it before their first call —
keep that, and prefer it to adding warnings inside the library.

## Quality gates

Standard workspace setup — `asgard quality` runs tests+coverage, Flog,
Flay, and Reek. Notes specific to this repo:

- `.quality/reek_baseline.txt` grandfathers **11** smells across 5 files,
  all deliberate:
  - FeatureEnvy in the `reduce`-based `Prior#entropy`,
    `Posterior#entropy`, `#kl_divergence_from_prior`, and
    `Likelihood#euclidean_distance`.
  - TooManyStatements in `configure_ruby_llm` and `compute_posterior`.
  - ControlParameter in `LlmSupport.local_api_base` and
    `.resolution_label` — both are small lookup/format functions where
    branching on the argument *is* the function.
  - BooleanParameter / ControlParameter on `TimeSeriesPredictor`'s
    `update_prior:` and `reset!(keep_prior:)` — API shape, not accidents.

  Regenerate with `asgard reek_baseline` after a real improvement. Note
  the counting subtlety if you ever hand-edit the file: reek prints
  "1 warning:" (singular) for single-smell files, so grepping for
  "warnings:" silently drops them — derive counts from
  `Reek::Examiner`, the way `rake reek_check` does.
- `SQA::BI::Posterior#summary` sits at Flog 21.2 — above the warn
  threshold, below the fail threshold. It is a formatting heredoc.
- `.rubocop.yml` is generated from the workspace `.rubocop.yml.common`.
  Edit that and run `asgard sync_rubocop`; don't edit this repo's copy.

## History and open threads

Ported 2026-09-20 from the `bayesian_inference` prototype in
`~/sandbox/git_repos/madbomber/experiments/ai_misc/`. The running
investigation log is `decision_support_techniques.md` in this repo —
read it before proposing a different inference engine, since the
tree-ensemble (`eps`/LightGBM) and Laya typed-decision routes were each
evaluated there and set aside for recorded reasons.

Open, per that log:

- Multi-horizon prediction (k = 1…10), sharing strength across horizons
  rather than fitting each independently. `TimeSeriesPredictor` is
  single-horizon today.
- A Laya sidecar as an alternative likelihood backend behind
  `LlmSupport`'s provider dispatch, benchmarked on latency and ECE.
- `eps`/LightGBM kept as a **benchmark** to score the posterior against,
  not as a replacement engine.
- Research JEV properly before it influences any design decision.
