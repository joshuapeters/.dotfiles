# Pre-review

Review the supplied change in context. Read affected callers and tests, not
just added lines. If the project has a pre-review checklist, use its review
criteria here, not its orchestration, edits or test runs.

1. Trace the expected behavior from a public entry point to its visible result.
   Compare it with the previous behavior and check unchanged callers.
2. Check relevant failure paths, boundary values, permissions, state changes
   and compatibility. Look for complexity only where it creates concrete risk.
3. Check whether the tests would catch a regression through the public
   interface. Flag missing cases and mocks that bypass the behavior under test.

For each finding, verify the trigger against the code. Give `path:line`,
trigger, expected versus actual result, and impact, highest severity first.
Fail for confirmed defects or unmet requirements. Separate residual risks
from defects. If clear, name the paths examined and any coverage limits.
Static review is not proof that the application ran.
