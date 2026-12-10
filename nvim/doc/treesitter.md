# Tree-sitter maintenance

Neovim 0.12+ supplies parsing, highlighting, injections, and folding APIs.
`nvim-treesitter` supplies additional language parsers and matching queries.
Its frozen `master` branch is incompatible with Neovim 0.12; this configuration
uses `main` and records the tested revision in `lazy-lock.json`.

## Dependencies

- Neovim 0.12+ (use the latest supported stable release)
- `tree-sitter` CLI 0.26.1+, a C compiler, `curl`, and `tar`
- On macOS: `brew install tree-sitter-cli`

## Configuration

`lua/kickstart/treesitter.lua` declares the parser inventory, including TSX.
It preserves the supported languages installed before the migration. JSONC now
uses the JSON parser; tmux is no longer supported upstream and falls back to
Neovim's regular syntax. Add new languages to the list instead of installing
arbitrary parsers whenever a file is opened.
Startup installs missing entries but does not update existing ones.

Highlighting uses `vim.treesitter.start()`. Filetypes without parsers retain
Neovim's regular syntax and indentation. Errors from installed parsers or queries
are not silently swallowed.

The existing Tree-sitter indentation setting is retained where an indentation
query exists. Upstream still considers it experimental. Ruby keeps its regular
syntax and indentation.

## Safe updates

1. Update only the intended component with `:Lazy update nvim-treesitter`.
   The build hook runs `:TSUpdate` so parser revisions match the plugin's queries.
2. Restart Neovim. Do not hot-reload Tree-sitter: loaded native parsers and Lua
   query handlers can otherwise remain from the previous version.
3. Run `:checkhealth nvim-treesitter vim.treesitter`.
4. Run the regression test from `~/.config/nvim`:

   ```sh
   nvim --headless -u NONE -l tests/treesitter.lua
   ```

5. Open a TypeScript/TSX file and use `K` over a symbol to check the real hover.

Run these checks after Neovim upgrades too. Keep `lazy-lock.json`; restoring only
the plugin is not a complete rollback because compiled parsers also need to match.
After `:Lazy restore nvim-treesitter`, run `:TSUpdate` and restart again.

No setup can guarantee freedom from upstream bugs. This approach reduces custom
compatibility code and makes the previously failing path easy to verify.

## References

- [Neovim Tree-sitter documentation](https://neovim.io/doc/user/treesitter.html)
- [nvim-treesitter setup and support policy](https://github.com/nvim-treesitter/nvim-treesitter/blob/main/README.md)
