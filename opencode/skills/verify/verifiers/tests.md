# Tests

1. Find the project's test and lint commands in its instructions, package
   scripts, task runner or CI. Check the working directory and inspect what
   each command runs. Use the project's toolchain and isolated test data.
2. Run the smallest suite that exercises the expected behavior. Include tests
   for affected callers when a shared contract changes. Run applicable lint
   and format checks on changed files in check-only mode. Don't update
   snapshots, apply fixes, install packages or run CI-only jobs.
3. Confirm the intended tests actually ran. Report commands, working directory,
   exit codes, counts and relevant skips. Distinguish failed assertions from
   setup failures. For a failure, include the first actionable diagnostic and
   expected versus actual behavior.

No matching tests is not a passing suite. If behavior needs coverage but none
exists, identify the missing case and mark it `BLOCKED`. Report test and lint
results separately so a clean lint run cannot hide a gap.
