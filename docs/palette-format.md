# Palette and format contracts

## Palettes

Everything runs Solarized Osaka except Herdr. `scripts/gen-themes.lua` generates
the themes from the Neovim plugin's palette; the rest are copied by hand. To
change a theme, rerun the script and walk the by-hand rows:

| Tool | How | Source |
| ---- | --- | ------ |
| nvim | `solarized-osaka.nvim`, transparent background (`<Leader>ob` toggles it); diff, CodeDiff and Octo review colours overridden in `on_highlights` | `home/dot_config/nvim/plugin/40_plugins.lua` |
| Ghostty, kitty, WezTerm, Windows Terminal, delta, bat, fzf, yazi, OpenCode | generated | `scripts/gen-themes.lua` |
| Rex | import the Ghostty theme file in Settings | `home/dot_config/rex/README.md` |
| TablePlus | generated, then imported in Settings | `README.md` |
| lazygit | by hand, from the block the script prints | `home/dot_config/lazygit/config.yml` |
| starship | by hand | `home/dot_config/starship.toml` |
| Zed, VS Code, Cursor | the editor's own Solarized Osaka extension | their `settings.json` |
| Herdr | built-in `one-dark` | `home/dot_config/herdr/config.toml` |

## Format chain: who formats what

| Scope | Formatter | Owner |
| ----- | --------- | ----- |
| js/ts/json/jsonc/toml/css/markdown in nvim; lua | `oxfmt`; `stylua`, all via conform.nvim (LSP fallback) | `home/dot_config/nvim/plugin/40_plugins.lua`; triggered by `10_options.lua` BufWritePre, guarded by `Config.conform_ready` |
| diagnostics in nvim | `oxlint --lsp` as language server | `plugin/40_plugins.lua` `vim.lsp.enable` |
| Zed | none: `format_on_save` is off, except Markdown, which saves with `"formatter": "none"` | `home/dot_config/zed/settings.json` |

Known divergence: Zed and nvim chose different TypeScript servers. Unify only
with evidence it matters; until then this table is the contract.
