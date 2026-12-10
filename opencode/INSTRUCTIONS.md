# Global Agent Instructions

## Git Worktrees

When creating, opening, renaming, rebasing, merging, or removing git worktrees, always use `workmux` instead of `git worktree` commands.

After creating a new worktree, copy these gitignored config files from the main worktree before running tests:

- `config/config.local.yml`
- `config/credentials/` (entire directory, use `cp -a`)
- `secrets.env`

Without these, RSpec will fail with `undefined method '[]' for nil` in `config.test.yml` because Rails credentials cannot decrypt.
