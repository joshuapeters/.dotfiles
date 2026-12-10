---
name: agent-review
description: Use when reviewing a branch diff or GitHub PR with multi-lens specialist review and per-finding adversarial verification. Invoke for "agent review", "deep review this branch", "review this PR thoroughly". Not for whole-repo audits.
allowed-tools:
  - Read
  - Write
  - Glob
  - Grep
  - Agent
  - Bash(git rev-parse:*)
  - Bash(git merge-base:*)
  - Bash(git diff:*)
  - Bash(git branch:*)
  - Bash(git remote:*)
  - Bash(git status:*)
  - Bash(gh pr view:*)
  - Bash(gh pr diff:*)
  - Bash(gh auth status)
---

# agent-review

Diff-scoped multi-lens code review with per-finding adversarial verification.

Argument `$1` — a base ref (`main`, `HEAD~3`), a PR number (`1234`), or empty
(review the current branch against its merge-base with `origin/main`).

The invocation may also include `status` or `continue` with a target. `status` reads
the deterministic run's `progress.md` and returns it without dispatching agents.
`continue` resumes the same target from its manifest. A normal repeated invocation for
the same target behaves like `continue`; completed work is never restarted.

## Phase 0 — Scope

Run these in Bash. Do not dispatch an agent for this phase.

**Branch mode** (argument is empty or a ref):

```bash
git rev-parse --is-inside-work-tree
BASE_REF="${1:-origin/main}"
git merge-base HEAD "$BASE_REF"
git diff --name-status "$BASE_REF"...HEAD
git diff --stat "$BASE_REF"...HEAD
git diff "$BASE_REF"...HEAD
git remote get-url origin 2>/dev/null
git rev-parse --show-toplevel
git status --porcelain
```

`origin/main` is the base whenever no argument is given. Do not derive it from
`origin/HEAD`, and do not fall back to `master` — no repository this skill runs against
uses `master` as its base, and a `master` ref that still exists is typically a stale
pointer to an unrelated tree, which silently turns the review into a whole-repo audit of
tens of thousands of lines. If `origin/main` does not resolve, stop per the table below
and let the operator name the ref; never guess a different one.

**PR mode** (argument is all digits):

```bash
gh pr view "$1" --json title,body,baseRefName,headRefName,headRefOid,baseRefOid
gh pr diff "$1"
```

Bind the results to these names for later phases:

- `BASE_REF` — the ref being compared against. Use this in all `git diff` commands;
  the `A...B` syntax resolves the merge-base itself.
- `BASE` — the merge-base commit SHA. Reported to the user for transparency; not used
  in diff commands.
- `CHANGED_FILES` — the `--name-status` list.
- `DIFF_PATH` — the full unified diff persisted outside the repository. Agents read
  from this file instead of receiving the entire diff in every prompt.
- `CONVENTIONS` — contents of the root `CLAUDE.md` plus any `CLAUDE.md` in a directory
  containing a changed file. If none exist, the literal string `none found`.
- `CONVENTIONS_PATH` — `CONVENTIONS` persisted at `<RUN_DIR>/conventions.md`.
- `REPO` — the repository name, used to build `RUN_DIR`.
  Take it from the origin URL's repo name; fall back to the basename of the toplevel
  path when there is no remote.
- `TREE_BEFORE` — the `git status --porcelain` output, including untracked files.
  This is the pre-dispatch snapshot of the working tree. Phase 5 compares against it.
- `HEAD_SHA` — `git rev-parse HEAD` in branch mode, or `headRefOid` in PR mode.
- `BASE_SHA` — `git rev-parse <BASE_REF>` in branch mode, or `baseRefOid` in PR mode.
- `TARGET_KEY` — `pr-<number>` in PR mode, or `branch-<BASE_SHA>` in branch mode.
- `RUN_DIR` —
  `~/docs/code-reviews/<repo>-<HEAD_SHA>-<TARGET_KEY>/`.
  This deterministic directory makes an interrupted review resumable.
- `MANIFEST_PATH` — `<RUN_DIR>/manifest.json`.
- `PROGRESS_PATH` — `<RUN_DIR>/progress.md`, a concise human-readable status file.

In PR mode, run `git status --porcelain` for `TREE_BEFORE` as well — the review does not
touch the tree in either mode, so the check applies to both.

Create `RUN_DIR`, `<RUN_DIR>/lenses`, and `<RUN_DIR>/verifiers` before selecting lenses.
Persist the diff, conventions, changed files, and `TREE_BEFORE` there, then create
`manifest.json` with the target, base, head SHA, current phase, selected lenses, and
per-task statuses. Write `progress.md` with the current phase and completed/remaining
work. Update both files after every phase and after every verifier batch.

If `MANIFEST_PATH` already exists and its target, base, and head SHA match, resume it:

1. Read the manifest and progress file.
2. Validate existing result JSON before trusting it.
3. Skip completed lenses and verifiers.
4. Continue from the first incomplete phase.

Never delete an interrupted run. A new head SHA naturally creates a new run directory.

**Stop immediately, reporting the reason, if:**

| Condition                          | Message                                                                                               |
| ---------------------------------- | ----------------------------------------------------------------------------------------------------- |
| `git rev-parse` fails              | Not a git repository. Nothing to review.                                                              |
| persisted diff is empty            | No changes between `BASE_REF` and HEAD. Nothing to review.                                            |
| `git merge-base` fails             | Base ref `<ref>` not found. Then run `git branch -a --format='%(refname:short)'` and list candidates. |
| PR mode and `gh auth status` fails | `gh` is not authenticated. Offer branch mode instead.                                                 |

**Confirm before continuing** if `--stat` reports more than 100 changed files or more
than 5000 changed lines. Report the actual size and ask whether to proceed. Cost
scales with diff size.

## Phase 1 — Lens selection

Select lenses from this catalog based on what `CHANGED_FILES` and the persisted diff actually
contain. A lens with nothing to look at does not run.

| Lens           | Brief                                                                                                             | Runs when the diff…                                                                 |
| -------------- | ----------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| `security`     | injection, authz/authn, secrets, unsafe deserialization/eval, path traversal, untrusted input at trust boundaries | touches authn/authz, input handling, secrets, deserialization, or path construction |
| `correctness`  | logic bugs, wrong state transitions, races, floating promises, swallowed errors, edge cases                       | always                                                                              |
| `architecture` | layering and module-boundary violations, leaky abstractions, feature isolation breaks                             | crosses module boundaries or changes imports/layering                               |
| `quality`      | type-safety holes, unsafe casts, non-exhaustive branching, risky duplication                                      | always                                                                              |
| `performance`  | unbounded buffering, sync IO on hot paths, accidental O(n^2), redundant recompute, leaks                          | touches loops, queries, IO, or hot paths                                            |
| `tests`        | tests coupled to implementation, untested critical paths, tests asserting mocks                                   | touches test files, or changes behavior under test                                  |
| `docs`         | README/spec/agent-instruction drift, stale commands, undocumented claims                                          | touches docs, or changes documented commands or flags                               |

Persist the selection and the reason for each inclusion and exclusion in the manifest
and progress file before continuing. Select at most seven lenses; when more qualify,
prefer correctness, quality, tests, and the most relevant risk-specific lenses.

## Phase 2 — Review

Dispatch one `Agent` per incomplete selected lens. **Put every call in a single
message** so they run concurrently. Use the configured `code-review-lens` agent.

Assign each lens only the changed files relevant to that lens. Bind those paths to
`SCOPED_FILES`. Each agent reads the persisted context and filters the persisted diff;
do not serialize the full diff into the task prompt.

Each lens writes to `<RUN_DIR>/lenses/<LENS>.json`. If that file already contains valid
result JSON, skip the lens. Each agent's prompt is exactly this, with substitutions:

```
You are the {LENS} REVIEWER for a diff-scoped code review.

YOUR LENS: {LENS_BRIEF}

PROJECT CONVENTIONS (honor these; do not invent):
Read {CONVENTIONS_PATH}.

CHANGED FILES:
{SCOPED_FILES}

DIFF SOURCE:
Read {DIFF_PATH} and inspect only hunks for CHANGED FILES.

RESULT PATH:
{RESULT_PATH}

TOOLS — this review is read-only.

Read the changed files for context before judging; Read, Glob, and Grep are your only
inspection tools. Do not run shell commands, tests, lint, builds, or typechecks;
validation is handled separately and those commands make completion unpredictable.

You MUST NOT create, modify, move, or delete any repository file, and MUST NOT run any
command that alters the working tree — including `rm`, `mv`, `git checkout`,
`git restore`, `git stash`, or `git clean`. The only permitted write is RESULT_PATH.
If a repository file looks like debris, say so in your summary and leave it exactly
where it is.

Leave the tree byte-for-byte as you found it. It is diffed against a snapshot after you
finish, and any change you make is attributed to you.

SCOPE — this is a diff review:
  Only flag what this change introduces or touches. A real defect on a line this
  diff did not modify is OUT OF SCOPE. Do not report it.

SEVERITY:
  critical   = a real bug that will cause incorrect behavior, data loss, a crash,
               or a security hole.
  warning    = a concrete, measurable regression/risk or a genuine correctness smell.
  suggestion = a worthwhile improvement.

WHAT NOT TO FLAG (bias hard for signal — noise gets you ignored):
  - Theoretical risks needing unlikely preconditions.
  - Defense-in-depth piling when the primary handling is already adequate.
  - Style/naming nitpicks with no behavioral impact.
  - "Consider library X" suggestions.
  - Anything you have not confirmed by actually reading the relevant code.
Every finding must name a concrete file:line and explain the actual consequence.

Return ONLY a JSON object, no prose around it:
{"summary": "...", "findings": [{"file": "...", "line": "...",
 "severity": "critical|warning|suggestion", "title": "...", "detail": "...",
 "suggestion": "..."}]}

Return at most three findings, ordered by severity and confidence. An empty findings
array is a good answer if the change is clean. Before returning, write the exact JSON
object to RESULT_PATH. Writing that one scratch file is required and does not violate
the repository read-only rule.
```

After dispatch, load result files first and task responses second. A valid result file
survives parent cancellation and is authoritative. If neither contains parseable JSON,
re-dispatch that lens once; if it fails again, record that lens as FAILED and carry it
to the stats line in Phase 5. **Never drop a failed lens silently.**

Update the manifest and progress file with every completed or failed lens before
starting verification. If the parent reaches its step limit, return the progress path
and tell the caller to invoke the same review again to resume.

Assign ids `<PREFIX>-<n>`, counter per lens starting at 1:

| Lens         | Prefix | Lens        | Prefix |
| ------------ | ------ | ----------- | ------ |
| security     | `SEC`  | performance | `PER`  |
| correctness  | `COR`  | tests       | `TST`  |
| architecture | `ARC`  | docs        | `DOC`  |
| quality      | `QUA`  |             |        |

Deduplicate only exact `file:line:title` collisions. Real dedup happens in Phase 4.

Bind the result to `FINDINGS`, a list of
`{id, lens, file, line, severity, title, detail, suggestion}`.

## Phase 3 — Refute

### 3a. Write the ledger first

Before dispatching **any** verifier, write this table to
`<RUN_DIR>/ledger.md`, one row per finding in `FINDINGS`, every status
`pending`. Bind the path to `LEDGER_PATH`.

```markdown
| id    | file:line          | sev      | status  | evidence |
| ----- | ------------------ | -------- | ------- | -------- |
| SEC-1 | auth/token.ts:88   | critical | pending |          |
| COR-1 | api/handler.ts:210 | warning  | pending |          |
```

Committing the row count before dispatch is what makes the next step auditable.
The ledger goes in the review run directory. **Never write it into the repository under
review.** Deduplicate exact `file:line:title` collisions before creating rows so duplicate
findings do not create duplicate verifier work.

### 3b. One verifier per row

Dispatch one configured `code-review-verifier` agent per incomplete ledger row. Run at
most six verifiers concurrently; finish and checkpoint one batch before dispatching the
next. Keep **one finding per agent** — never put two findings in one prompt.

> This is the rule the whole skill exists to enforce. If you are tempted to combine
> findings to save tokens, do not. A batched verification defeats the isolation that
> makes this review trustworthy, and the ledger will show it.

Each verifier's prompt is exactly this:

```
You are an ADVERSARIAL VERIFIER running on an independent model.

TOOLS — this verification is read-only.

Use Read, Glob, and Grep to open the cited code and persisted diff. Do not run shell
commands, tests, lint, builds, or typechecks.

You MUST NOT create, modify, move, or delete any repository file, and MUST NOT run any
command that alters the working tree — including `rm`, `mv`, `git checkout`,
`git restore`, `git stash`, or `git clean`. The only permitted write is RESULT_PATH.
If a repository file looks like debris, ignore it.

Leave the tree byte-for-byte as you found it. It is diffed against a snapshot after you
finish, and any change you make is attributed to you.

Your default stance is that the finding below is WRONG. Open the cited file at the
cited location and try to REFUTE it.

Set confirmed=false (adjustedSeverity="dropped") if it is a false positive, depends
on unlikely preconditions, is contradicted by surrounding code, is pure style, or you
cannot reproduce it from the source. Downgrade severity if the real consequence is
milder than claimed. Keep it ONLY if the source genuinely proves it.

SCOPE CHECK — do this first. This is a diff review. Confirm the cited line appears as
an addition or modification using DIFF SOURCE. If the finding is about a line this
diff did not change, set confirmed=false with reason "out of scope: unmodified line",
however real the issue is.

DIFF SOURCE:
Read {DIFF_PATH} and inspect only hunks for {FINDING_FILE}.

RESULT PATH:
{RESULT_PATH}

You see exactly one finding. Judge it on its own merits.

FINDING:
{FINDING_JSON}

Return ONLY this JSON, no prose:
{"confirmed": bool, "adjustedSeverity": "critical|warning|suggestion|dropped",
 "evidence": "the specific code at the cited location that proves keep or drop"}

Before returning, write the exact JSON object to RESULT_PATH. Writing that one scratch
file is required and does not violate the repository read-only rule.
```

Set `RESULT_PATH` to `<RUN_DIR>/verifiers/<FINDING_ID>.json`. Skip a verifier whose
result path already contains valid verdict JSON.

### 3c. Record verdicts

Map each verdict to a row status:

| Verifier returned                                                           | Row status                                       |
| --------------------------------------------------------------------------- | ------------------------------------------------ |
| `confirmed: false`, or `adjustedSeverity: "dropped"`                        | `dropped`                                        |
| `confirmed: true` and `adjustedSeverity` differs from the original severity | `downgraded` (and update the finding's severity) |
| `confirmed: true` and severity unchanged                                    | `confirmed`                                      |

`evidence` gets the verifier's evidence string, truncated to one line.

**Every finding is verified regardless of severity.** There is no suggestion
exemption.

After every batch, load result files first and task responses second, then update the
ledger, manifest, and progress file. This preserves every completed verdict if the
parent is interrupted.

**Fail closed.** If neither source contains parseable JSON, re-dispatch that one finding
once. If it fails again, set the row to `unverified` and treat it as dropped. An
unconfirmable finding must never reach the review as confirmed, and never appears in
the review at all. The ledger is the only record of it.

**Self-audit before continuing.** Re-read `LEDGER_PATH` and confirm:

- no row reads `pending`
- no two rows share an identical evidence string

An identical evidence string across rows means one agent judged several findings.
If that happened, re-run those rows individually before proceeding.

### 3d. Gate

Do not begin Phase 4 while any row reads `pending`.

Bind confirmed and downgraded rows to `VERIFIED`. Dropped and unverified rows are
finished — they live in the ledger and go no further. Do not carry counts of them
into Phase 4 or Phase 5.

## Phase 4 — Coordinate

Do this yourself in the main context. Do not dispatch an agent — you already hold
`VERIFIED`, and re-serializing it into a subagent prompt buys nothing.

1. **Deduplicate.** The same issue found by two lenses becomes one finding, filed
   under the best-fit lens.
2. **Re-categorize.** Move misfiled findings to the right lens and severity.
3. **Reasonableness filter.** Drop anything still speculative or contradicted by the
   diff. If unsure, read the source.
4. **Decide the verdict:**

| Verdict                  | When                            |
| ------------------------ | ------------------------------- |
| `approved`               | nothing confirmed               |
| `approved_with_comments` | suggestions only                |
| `minor_issues`           | warnings forming a risk pattern |
| `significant_concerns`   | any critical                    |

Persist coordinated findings and the verdict to the manifest before rendering output.

## Phase 5 — Output

### Tree integrity check — do this before rendering anything

Every agent dispatched in Phases 2 and 3 was told the review is read-only. Verify it
rather than trusting it. Re-run:

```bash
git status --porcelain
```

Compare against `TREE_BEFORE`. If the two differ, a review agent wrote to or deleted
from the working tree.

**Report that above the review, before any finding.** Name the exact paths that
appeared or vanished, and say plainly that a review agent caused it. A deleted
untracked file is unrecoverable from git — say so, and tell the operator to check
their editor's local history immediately. Do not bury it in the review body, do not
soften it, and do not proceed silently on the theory that the review matters more.

The review still gets rendered afterward. The two are separate reports.

### The review

Render to the terminal:

```markdown
**<verdict>** — <one-line rationale>

### Critical

- `file:line` — **title**
  <consequence>
  _Fix:_ <suggestion>

### Warnings

...

### Suggestions

...
```

Omit empty sections. The review contains confirmed findings ONLY.

### The review must contain no refuted content

Never mention refuted, dropped, or unverified claims — not as findings, not as counts,
not as a summary line, not as a parenthetical, not as an aside anywhere in the output.
A claim that did not survive verification does not exist as far as the review is
concerned.

This is the whole point of the refute phase. Its value is that what remains is pure
signal; reporting what it discarded puts the noise back. Specifically forbidden:

- "N findings were dropped during verification"
- "X raised → Y confirmed"
- "(2 additional issues were refuted)"
- Any section listing what was considered and rejected

If the review has no confirmed findings, say so in one line and stop. Do not explain
what was examined and dismissed.

### The one permitted caveat

If a lens FAILED (crashed or returned unparseable output twice), name it in a single
line after the review body:

```
Note: the tests lens failed and did not run — this review does not cover it.
```

This is a coverage gap, not a discarded claim. Without it a crashed security lens
reads as "no security issues," which is the opposite of true. It is the only
non-finding content permitted in the review.

### Operator-only output

Print the ledger path to the terminal so verification can be audited. It is **not**
part of the review body and is never included in a posted comment:

```
ledger: <LEDGER_PATH>
```

If every finding was dropped as `unverified` rather than genuinely refuted, the
verification stage malfunctioned — tell the operator plainly in the terminal rather
than rendering an empty review that reads as a clean branch.

Write the final terminal review to `<RUN_DIR>/final.md`, mark the manifest phase
`complete`, and update `progress.md` before returning. A completed repeated invocation
returns `final.md` immediately.

**Posting.** Only in PR mode. Render the exact comment body you would post, then ask
whether to post it. Only on explicit approval run:

```bash
gh pr comment "$1" --body-file <RUN_DIR>/comment.md
```

Never post without approval in the same turn. In branch mode, do not offer.
