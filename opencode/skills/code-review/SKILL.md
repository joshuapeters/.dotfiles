---
name: code-review
description: Review a branch diff or GitHub PR with concurrent specialist lenses and per-finding adversarial verification. Use for "agent review", "deep review this branch", or "review this PR thoroughly". Not for whole-repository audits.
---

# Code Review

Execute this workflow yourself in the top-level session. Do not delegate orchestration
to a `code-review` agent: the specialist lens and verifier tasks must be direct children
of this session.

Read and follow the complete review workflow in:

`./CODE_REVIEW_SOURCE.md`

Apply these OpenCode translations while preserving the workflow's review criteria,
gates, prompts, ledger, read-only guarantees, and output rules:

1. Treat the text accompanying the invocation as the source workflow's `$1`. An empty
   invocation reviews the current branch against `origin/main`.
2. Replace each lens `Agent` dispatch with the `Task` tool using
   `subagent_type: code-review-lens`. Replace each adversarial verifier dispatch with
   `subagent_type: code-review-verifier`. Their configured models preserve the source
   workflow's independent review and verification stages.
3. Dispatch independent lens tasks concurrently in one message. Dispatch exactly one
   verifier task per finding in bounded batches. Never combine findings.
4. Store the manifest, progress, results, ledger, and any temporary PR comment body
   under `~/docs/code-reviews/`, never in the repository.
5. Use `AGENTS.md` as project conventions in addition to any `CLAUDE.md` files named by
   the source workflow. Follow the most specific applicable instructions.
6. Keep the review read-only. Do not edit the repository. Ask before posting a PR
   comment, exactly as required by the source workflow.
7. Treat checkpoint files as the source of truth. Resume an existing run for the same
   repository and head SHA instead of restarting completed lenses or verifiers.
8. If the step limit interrupts the run, persist the current phase and return a concise
   resumable status. Never keep working without a durable checkpoint.

If an OpenCode tool name differs from the source text, use the equivalent available tool
without weakening any safety or verification requirement.
