# OpenCode

Use OpenCode V2. On a new device, run these commands from the root of your
dotfiles checkout:

```sh
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
shared_dir="$PWD/opencode"
mkdir -p "$config_dir/agents" "$config_dir/skills" "$config_dir/plugins"
ln -s "$shared_dir/opencode.json" "$shared_dir/cli.json" "$shared_dir/models" \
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

## Models

Edit `models/large.txt`, `models/medium.txt`, or `models/small.txt` once to
change the model for every role that uses that tier. OpenCode reads those files
through `{file:...}` references in `opencode.json`; no plugin is needed.
Skills still select agents by name. Run `/reload` after changing a tier.

On an existing installation, link the `models/` directory into your OpenCode
config directory as shown above. Remove old local `model` or `small_model`
settings and model overrides for shared agents if you want the shared choices
to apply.

For agents defined in your local `opencode.jsonc`, set each existing agent's
`model` to the appropriate file reference. For example:

```jsonc
{
  "agents": {
    "escalation": { "model": "{file:models/large.txt}" },
    "planning": { "model": "{file:models/medium.txt}" },
    "testing": { "model": "{file:models/small.txt}" },
    "watch-and-report": { "model": "{file:models/small.txt}" },
  },
}
```

Run `opencode models` to check available IDs and `opencode debug agents` to
check the resolved assignments.
