# OpenCode

Use OpenCode V2. Run these commands from the root of your dotfiles checkout:

```sh
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
mkdir -p "$config_dir"
ln -s "$PWD/opencode/opencode.json" "$config_dir/opencode.json"
ln -s "$PWD/opencode/cli.json" "$config_dir/cli.json"
```

If either destination already exists, don't force the link. Move an existing
`opencode.json` to `opencode.jsonc` if that file doesn't exist. If both exist,
merge the settings you want to keep into `opencode.jsonc`. Back up an existing
`cli.json` before replacing it with the link.

OpenCode loads the shared `opencode.json` first, then applies the local
`opencode.jsonc`. Put machine-specific paths, permissions, and MCP servers in
`opencode.jsonc`. Sign in on each device and keep `service.json`, credentials,
and generated files out of this repository.

Run `opencode debug config` to check which server config files OpenCode loaded.
