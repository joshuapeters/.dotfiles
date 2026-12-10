# OpenCode

Use OpenCode V2. On a new device, run these commands from the root of your
dotfiles checkout:

```sh
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
shared_dir="$PWD/opencode"
mkdir -p "$config_dir/agents" "$config_dir/skills" "$config_dir/plugins"
ln -s "$shared_dir/opencode.json" "$shared_dir/cli.json" "$shared_dir/models.json" \
  "$shared_dir/INSTRUCTIONS.md" "$shared_dir/MEMORY.md" \
  "$shared_dir/NON_NEGOTIABLES.md" "$config_dir/"
ln -s "$shared_dir"/agents/*.md "$config_dir/agents/"
ln -s "$shared_dir"/skills/* "$config_dir/skills/"
ln -s "$shared_dir"/plugins/* "$config_dir/plugins/"
```

On an existing device, review and back up any matching files or directories
before replacing them with links. Don't replace the entire `plugins/` directory:
it can also contain machine-specific plugins. Move an existing `opencode.json`
to `opencode.jsonc` if that file doesn't exist. If both exist, merge the
settings you want to keep into `opencode.jsonc`.

OpenCode loads the shared `opencode.json` first, then applies the local
`opencode.jsonc`. Put machine-specific paths, permissions, and MCP servers in
`opencode.jsonc`. Sign in on each device and keep `service.json`, credentials,
machine-specific plugins, and generated files out of this repository.

The shared config loads the three instruction files from `~/.config/opencode`.
If you use a different `XDG_CONFIG_HOME`, add the three paths from that
directory to `instructions` in your local `opencode.jsonc`.

The code review skill reads its bundled `CODE_REVIEW_SOURCE.md`. It does not
need a separate checkout. The status plugin uses `workmux` when running in a
supported terminal multiplexer.

Edit `models.json` to change a tier or assign a different tier to an agent.
The model-routing plugin applies those choices, including the default model.
Skills keep selecting agents by name. Run `/reload` after changing the file and
use `opencode models` to check which model IDs your providers offer.

On a device that defines your private agents, add this entry to `plugins` in
`opencode.jsonc` to apply the `localRoles` assignments. Leave it out on devices
that do not define those agents. Remove the old top-level `model` and
`small_model` values and any `model` overrides for routed agents from your
local config and agent files so `models.json` controls those choices.

```json
{
  "package": "./plugins/model-routing",
  "options": { "localRoles": true }
}
```

Run `opencode debug config` to check which server config files OpenCode
loaded, or `opencode debug agents` to check the review agents.
