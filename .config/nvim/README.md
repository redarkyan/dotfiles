# Neovim Configuration

Personal Neovim configuration based on [LazyVim](https://www.lazyvim.org/).

## Layout

- `init.lua` bootstraps `lua/config/lazy.lua`.
- `lua/config/` contains LazyVim options, keymaps, autocmds, and lazy.nvim setup.
- `lua/plugins/` contains local plugin overrides and additions.
- `lua/plugins/java/` contains the Bazel-aware `nvim-jdtls` integration.
- `tests/` contains focused headless tests for custom helpers.

## Verification

```shell
nvim --headless +qa
nvim --headless -u NONE -l tests/jdtls_refresh_spec.lua
nvim --headless -u NONE -l tests/jdtls_spec.lua
nvim --headless -u NONE -l tests/rust_run_single_spec.lua
```
