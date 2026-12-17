# Manual testing

Prove the requested behavior through the interface the user actually uses.
An existing automated test passing is not a substitute for this check.

1. **Find the path.** Read relevant project notes, quickstarts and existing
   harnesses. Identify entry points, prerequisites, actions, expected results
   and side effects. Cover each affected documented entry point. If a
   prerequisite is missing, report it; don't substitute an easier scenario.
2. **Isolate and launch.** Prefer the project's local harness. Use disposable
   data, profiles and ports. Never drive a shared session or production data.
   If safe isolation is impossible, stop with `BLOCKED`. Record what you start.
3. **Check readiness.** Make a read-only probe that confirms the intended
   build, instance and usable starting state, including auth or seed data.
   A listening port alone is not enough.
4. **Drive and observe.** Use stable public actions rather than internal
   setters or test-only endpoints. Pick the applicable interface:
   - Web: use Playwright or DevTools with roles and accessible names.
   - CLI/TUI: run the real command or use an isolated PTY for interactive input.
   - Neovim: use a fresh headless instance with the target config loaded.
     Exercise the command or mapping on a scratch buffer; inspect the result.
   - API/library: issue a local request or call the public API as a consumer.

   Record the action, expected and observed result, and relevant side effects.
   For a dry run, check what remained unchanged. Don't assume the flag prevents
   external writes. Include a safe failure case when error handling changed.

5. **Clean up even on failure.** Stop only processes you started and remove
   only your scratch state. Keep redacted proof in the report. If files are
   needed, save them separately from scratch in the approved evidence location,
   confirm they survived cleanup and return their paths.

State any difference between the tested environment and the requested target.
If a human must complete a step, report `BLOCKED` with the exact action and
observable result needed to finish.

Output any screenshots/videos taken to ~/docs/verify/<project-branch>, and provide
links to them in your report for human review.
