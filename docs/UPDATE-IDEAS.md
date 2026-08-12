# Blog Factory — Review & Update Ideas

Reviewed 2026-07-11. Goal: turn Blog Factory from "extracted dotfiles scripts" into a
standalone, exceptional AI-assisted blog/content CLI that other AI professionals would
actually install and use.

**The one-sentence diagnosis:** the tool's core promise (AI-assisted content workflow)
currently depends on binaries that live in a different repo (`dhp-content.sh`,
`dhp-copy`), is hardwired to one person's site (ryanleej.com, "My MS & AI Journey"),
and carries ~250 lines of unrelated dotfiles config. Fix portability first; polish
second; new features third.

---

## P0 — Make it work standalone (blockers for anyone else using it)

### 1. Bundle or replace the AI dispatcher
- **Problem:** `blog generate`, `refine`, `workflow`, and `social` all shell out to
  `dhp-content.sh` / `dhp-copy`, which are not in this repo
  (`scripts/lib/blog_gen.sh:228`, `blog_ops.sh` social path even hardcodes
  `$HOME/dotfiles/bin/dhp-copy`). A fresh clone has zero working AI commands.
- **Proposal:** add one small `scripts/lib/ai_backend.sh` with a single function
  `ai_complete "system prompt" < input` that dispatches on `BLOG_AI_BACKEND`:
  - `claude` → pipe to `claude -p` (Claude Code CLI, already on many AI pros' machines)
  - `openrouter` / `anthropic` / `openai` → one `curl` + `python3 -c` JSON parse each
  - `ollama` → `curl localhost:11434`
  - `custom` → any user command reading stdin, writing stdout (this alone preserves
    dhp-content.sh compatibility — dotfiles users just set
    `BLOG_AI_CMD="dhp-content.sh"`)
- **Effort:** ~100 lines. The `custom` passthrough is the key design move: the tool
  stops caring what LLM you use, which is exactly what AI professionals want.

### 2. De-personalize the prompts and output
- **Problem:** hardcoded throughout:
  - `blog_ops.sh:96` — `"📝 BLOG STATUS (ryanleej.com)"` and `:157` site URL
  - `blog_gen.sh:493-546` — workflow prompts say "My MS & AI Journey", "MS brain fog"
  - `blog_ops.sh:294` — "DigitalOcean will build on push"
  - `blog_common.sh:29-40` — exemplar map points at one specific site's files
- **Proposal:** three env vars with sane defaults: `BLOG_SITE_NAME`, `BLOG_SITE_URL`,
  `BLOG_AUDIENCE` (used in prompts). Move the workflow prompt templates to
  `templates/*.prompt.md` files that users can edit — prompt-as-file is a pattern AI
  professionals immediately understand and customize.
- **Effort:** small. Mostly find/replace plus a `cat` of the template file.

### 3. Slim `config.sh` to blog-only config
- **Problem:** `scripts/lib/config.sh` is 303 lines; roughly 250 of them are dotfiles
  concerns (todo files, spoon theory, coach thresholds, Google Drive creds, goodevening
  scan limits). `blog_lifecycle.sh` hard-fails if `DATA_DIR`/`JOURNAL_FILE` aren't set —
  concepts a standalone blog tool shouldn't know about.
- **Proposal:** delete everything not referenced by `scripts/`. Keep: env-file loading,
  `BLOG_*` block, `DATA_DIR` → rename to a single `BLOG_STATE_DIR`
  (`~/.local/state/blog-factory`). Make `ideas sync` journal integration optional
  (skip with a notice when `JOURNAL_FILE` unset) instead of a fatal load error.
- **Effort:** deletion-heavy; biggest bang-per-line in the repo.

### 4. Per-blog config file instead of env-var soup
- **Problem:** setup requires exporting 5+ env vars (README lines 20-39); section
  mappings and exemplars are only overridable via an awkward multi-line env var
  (`BLOG_SECTION_EXEMPLARS`).
- **Proposal:** read `$BLOG_DIR/.blog-factory.conf` (plain `KEY=value`, sourced) if
  present. One file in the blog repo defines site name, sections, exemplars, AI
  backend. `blog init` (new, tiny command) writes a commented starter file.
  Skip TOML/YAML config — sourced shell vars are zero-dependency and greppable.
- **Effort:** ~30 lines plus the starter template.

### 5. Fix the "usable without AI" path
- **Problem:** `blog.sh` dies at startup if `bin/dhp-utils.sh` is missing
  (`blog.sh:39-46`) even for `status`/`stubs`/`recent` which never use it. Also
  `mkdir -p` runs *before* path validation (`blog.sh:60-77`), so a bad `BLOG_DIR`
  gets directories created anyway.
- **Proposal:** source `dhp-utils.sh` lazily (only the AI commands need it), and move
  the `mkdir` calls after `validate_safe_path`.
- **Effort:** reorder ~20 lines.

---

## P1 — Make it excellent (the "exceptional tool" tier)

### 6. `refine` should produce a diff, not a dump
- **Problem:** `refine` streams AI output to the terminal and tells you to manually
  update the file (`blog_gen.sh:279-299`). That's a demo, not a workflow.
- **Proposal:** write AI output to `file.md.refined`, show `diff -u file.md
  file.md.refined | head`, then prompt `[a]ccept / [k]eep both / [d]iscard`. Accept =
  `mv`. Never overwrite in place without the diff step — trust-boundary rule for AI
  output touching real content.
- **Effort:** ~25 lines. Highest UX payoff of any single change.

### 7. First-class front matter handling (one implementation)
- **Problem:** front matter is parsed three different ways: regex in
  `blog_validate.py`, hand-rolled split in `blog_recent_content.sh`'s embedded Python,
  and a fragile title-injection heredoc in `blog_gen.sh:390-400` that interpolates
  `$title` straight into Python source (a title containing `"` breaks it; a title
  containing Python is executed).
- **Proposal:** one `scripts/lib/frontmatter.py` used by all three callers
  (`parse`, `get KEY`, `set KEY VALUE` subcommands; values passed via `sys.argv`,
  never interpolated). Stdlib only — the existing parsers already avoid PyYAML, keep
  that property.
- **Effort:** consolidation, net-negative lines. Also fixes the injection bug.

### 8. Validation as the flagship feature
- **Problem:** `blog_validate.py` is already genuinely good (front matter keys,
  alt text, heading jumps, internal links) but invisible — no README mention, no
  granular exit info, warnings and errors mixed into one blob.
- **Proposal:**
  - `blog validate --json` for CI / agent consumption (AI professionals will wire this
    into Claude Code hooks and CI — machine-readable output is what makes a linter a
    *tool*).
  - Add the checks bloggers actually get burned by: missing `description`
    (SEO/social cards), `draft: true` on files in `content/` older than N days,
    duplicate titles/slugs.
  - Ship a GitHub Action snippet in the README (`blog validate` on PR).
- **Effort:** JSON output ~20 lines; each new check ~10.

### 9. AI-generation guardrails
- **Problem:** generated drafts go straight into `content/<section>/` (publishable
  space) via `DHP_CONTENT_OUTPUT_DIR="$target_dir"` (`blog_gen.sh:233`), with no
  validation pass.
- **Proposal:** generate into `drafts/` always; auto-run `blog validate` on the new
  file and print its issues immediately. Promotion to `content/` becomes an explicit
  `blog promote <draft>` (move + re-validate + set `draft: false`). This gives the
  tool a clear, safe lifecycle: `generate → refine → validate → promote → publish`.
- **Effort:** small; `promote` is a `mv` plus two frontmatter.py calls.

### 10. Fix real bugs found in review
- `blog_metrics` word count: `find ... -print0 | xargs -0 wc -w | tail -n 1` is wrong
  when xargs splits into multiple batches (only last batch's total is read). Sum with
  awk instead: `... | awk '{s+=$1} END {print s}'` on per-file lines. Also `find` here
  doesn't exclude `_index.md` while `status` does — counts disagree.
- `blog_random_stub` uses `open` (macOS-only) as fallback (`blog_ops.sh:239`). Use
  `${EDITOR:-vi}` as the portable fallback.
- `blog stubs` / `random` only scan `$POSTS_DIR/*.md` (non-recursive, one section)
  while `status` scans all sections recursively — inconsistent stub counts between
  commands. Unify on the `status` scan.
- `run_workflow` title-casing `sed 's/.*/\u&/'` is GNU-only; on macOS/BSD sed it
  passes `\u` through literally.
- `blog_recent_content.sh:30-38` resolves `config.sh` via `DOTFILES_DIR` default that
  only works by accident (repo root happens to contain `scripts/lib/config.sh`). Point
  it at `$SCRIPT_DIR/lib/config.sh` directly.
- **Effort:** each is a one-to-five-line fix; do them in one pass.

### 11. CI + shellcheck (the credibility floor)
- **Problem:** no CI. A tool pitched at professionals with no green badge and no lint
  gate reads as abandoned.
- **Proposal:** one GitHub Actions workflow: `shellcheck scripts/**/*.sh bin/*.sh`,
  `bats tests/`, `python3 -m py_compile scripts/lib/*.py`. Both shellcheck and bats
  are already installed locally, so the gate can be verified before pushing.
  Add missing bats coverage only for the new surface (ai_backend dispatch, promote,
  validate --json) — don't chase 100%.
- **Effort:** one ~25-line workflow file.

---

## P2 — Differentiators (add after P0/P1, each independently skippable)

### 12. `blog agent` — expose the toolkit to coding agents
One markdown file (`AGENTS.md` / Claude Code skill) documenting the CLI surface with
examples, plus the `--json` outputs from #8. That's the entire integration — agents
drive CLIs fine when output is parseable. **Skip building an MCP server** unless users
ask; the CLI+JSON path is 90% of the value at 5% of the maintenance.

### 13. Content calendar / pipeline view
`blog pipeline`: one table built from data the tool already has — stubs (with the
existing staleness flags), drafts awaiting review, last-published date per section.
It's a reshuffle of `status` + `stubs` output, not new machinery.

### 14. Post-publish social pack
Extend `blog social` to emit all platforms at once into
`drafts/social/<slug>/` (twitter.md, linkedin.md, newsletter.md) using the template
files from #2. Pairs naturally with `promote`.

### 15. Cost/usage logging for AI calls
Append one line per AI call (`date, command, backend, model, in_chars, out_chars`) to
`$BLOG_STATE_DIR/usage.log`, shown by `blog metrics`. AI professionals track spend;
a flat log file is enough. Skip dashboards.

### 16. Multi-blog support
Only if actually needed: `blog -b <name>` reading `~/.config/blog-factory/<name>.conf`.
The per-blog config file (#4) already gets 90% of this since config lives in the blog
repo. Deferred — YAGNI until there are two blogs.

### Explicitly not recommended
- **TUI / interactive menus** — the CLI verbs are the product; a TUI doubles surface
  area for zero new capability.
- **Rewrite in Go/Rust/Python-package** — 3.5k lines of working bash with tests; a
  rewrite resets maturity to zero and the audience runs bash fine.
- **Plugin system** — the `custom` AI backend hook (#1) and prompt template files (#2)
  are the extension points. Nothing else needs to be pluggable yet.
- **Web dashboard, analytics ingestion, scheduled publishing** — Hugo hosts and cron
  already do this; integration docs beat features.

---

## Suggested sequencing

| Phase | Items | Outcome |
|-------|-------|---------|
| 1 | #1, #2, #3, #4, #5 | Anyone can clone, `blog init`, and use it with their own LLM |
| 2 | #6, #7, #9, #10 | Safe, coherent generate→refine→validate→promote lifecycle |
| 3 | #8, #11 | CI-grade validation; the "professional" signal |
| 4 | #12–#15 as demand appears | Differentiators |

Phases 1–2 are mostly deletion and consolidation — the repo should get *smaller*
before it gets bigger.
