# Neovim Configuration

Personal Neovim configuration based on [LazyVim](https://www.lazyvim.org/).

## Layout

- `init.lua` bootstraps `lua/config/lazy.lua`.
- `lua/config/` contains LazyVim options, keymaps, autocmds, and lazy.nvim setup.
- `lua/plugins/` contains local plugin overrides and additions.
- `lua/plugins/java/` contains the Bazel-aware `nvim-jdtls` integration.
- `tests/` contains focused headless tests for custom helpers.

## Installation

Requirements beyond what a base OS/apt install usually provides:

- **Neovim ≥ 0.10 (0.12+ recommended)** — apt's packaged version is typically too old; `aerial.nvim` is pinned to its `master` branch specifically because the tagged release crashes on Neovim 0.12. Install the official release for your platform, e.g.:
  ```shell
  curl -LO https://github.com/neovim/neovim/releases/latest/download/nvim-linux-arm64.tar.gz
  tar -xzf nvim-linux-arm64.tar.gz -C ~/.local/
  ln -sf ~/.local/nvim-linux-arm64/bin/nvim ~/.local/bin/nvim
  ```
- **A recent `fzf` binary** (`vim.g.lazyvim_picker = "fzf"` in `lua/config/options.lua`). `fzf-lua`'s default keymaps use the `transform(...)` bind action, which older builds (e.g. Ubuntu's apt package, ~0.44) don't support and fail with `unknown action: transform(...)`. Install the latest release instead of relying on apt:
  ```shell
  curl -LO https://github.com/junegunn/fzf/releases/latest/download/fzf-<version>-linux_arm64.tar.gz
  tar -xzf fzf-<version>-linux_arm64.tar.gz -C ~/.local/bin/
  ```
- **`fd`** — apt's `fd-find` package installs the binary as `fdfind`; symlink it so tooling that expects `fd` finds it: `ln -sf "$(command -v fdfind)" ~/.local/bin/fd`.
- **Rust toolchain**, for `lazyvim.plugins.extras.lang.rust` / `rustaceanvim` (cargo project metadata, run-single keymaps). Install via [rustup](https://rustup.rs/), not apt.
  - `rust-analyzer` must be a real standalone binary on `PATH`, not Mason-managed and not the `rustup` proxy shim — `rustup`'s `rust-analyzer` component doesn't actually exist as a distributable component, so a `~/.cargo/bin/rust-analyzer` symlink to `rustup` will always fail to launch. Download the standalone binary instead and place it ahead of `~/.cargo/bin` on `PATH` (or overwrite the proxy symlink there):
    ```shell
    curl -L https://github.com/rust-lang/rust-analyzer/releases/latest/download/rust-analyzer-aarch64-unknown-linux-gnu.gz | gunzip -c > ~/.cargo/bin/rust-analyzer
    chmod +x ~/.cargo/bin/rust-analyzer
    ```
- **Java 25 via SDKMAN**, for the Bazel-aware `nvim-jdtls` setup (see `lua/plugins/java/README.md`). `lua/plugins/java/jdtls.lua` looks for `~/.sdkman/candidates/java/25*`, so SDKMAN must be installed user-locally at `~/.sdkman` (not a shared/global `$SDKMAN_DIR`):
  ```shell
  curl -s "https://get.sdkman.io" | SDKMAN_DIR="$HOME/.sdkman" bash
  # in a new shell:
  sdk install java 25-ms   # or any 25.x candidate from `sdk list java`
  ```

Once installed, launch `nvim` to let `lazy.nvim` bootstrap plugins and Mason-managed tools (`lua-language-server`, `stylua`, `google-java-format`, `debugpy`, `tree-sitter-cli`, plus LSPs pulled in by the `lazyvim.plugins.extras.lang.*` imports), then confirm with `:checkhealth`.

## Verification

```shell
nvim --headless +qa
nvim --headless -u NONE -l tests/jdtls_refresh_spec.lua
nvim --headless -u NONE -l tests/jdtls_spec.lua
nvim --headless -u NONE -l tests/rust_run_single_spec.lua
```
