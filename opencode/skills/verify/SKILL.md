---
name: verify
description: Verifies a change with independent tests, pre-review, and hands-on checks. Use when asked to verify a change, prove a feature works, or run @verify.
---

# Verify

`@verify` checks the current change. `@verify manual only: export a CSV`
limits the run to one verifier and one outcome.

1. **Scope.** Identify the
   expected behavior and affected paths from the request and local changes
   (including staged, unstaged and untracked files). Include branch changes
   against the known base. Ask if the target is still unclear.
2. **Delegate.** Start one fresh OpenCode `general` subagent per verifier below
   unless the user limits the selection. Pass the absolute verifier path to
   read, CWD, scope, expected outcomes and applicable project instructions.
   Include relevant notes from `<CWD>/.opencode/verify/` if present. Otherwise
   discover commands and workflows from the project. Never require setup notes.
   Run independent checks concurrently; serialize checks that share state.
   - [Tests](verifiers/tests.md) — focused suites and non-writing lint checks.
   - [Pre-review](verifiers/pre-review.md) — defects and coverage gaps.
   - [Manual](verifiers/manual.md) — exercise the real user workflow.

3. **Report.** Collect every selected result. Lead with `FAIL` for a confirmed
   failure, `BLOCKED` for missing proof or no applicable checks, otherwise
   `PASS`. Report each verdict, evidence and unverified scope.
   Give the smallest next step for any failure or blocker.

Include this contract in every prompt: verify only; do not edit the project,
publish, or delegate. Return `PASS`, `FAIL`, `BLOCKED`, or `N/A` with concise,
redacted evidence. Use `N/A` only when the check does not apply, with a reason.
Missing tools, data, permissions or results are `BLOCKED`, never a pass.
