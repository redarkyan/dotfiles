# Lessons

- When suggesting a Neovim user command that restarts a language server, inspect
  whether the server is launched by `FileType`, `BufRead`, or explicit code.
  A command that reloads the buffer may not replay the right startup path and can
  race server shutdown.
- In Lazy/AstroNvim configs, do not put plain helper modules under an imported
  plugin-spec directory such as `lua/plugins/<group>/`. Lazy will load every Lua
  file there as a plugin spec and reject ordinary module tables.
- For generated Eclipse `.classpath` files, never include both a source root and
  its child source root. jdtls rejects nested source entries such as `src` plus
  `src/main/java`; source-root detection needs explicit parent/child filtering.
- Neovim warns on any nonzero language-server process exit, including jdtls
  exits caused by our own restart flow. If a restart intentionally stops a
  server that exits nonzero, suppress only the exact expected notification and
  only while the expected stop is pending.
- Prefer asking jdtls to reload project configuration after updating generated
  Eclipse metadata. Stopping and restarting jdtls during routine classpath
  generation can surface benign nonzero process exits as user-visible failures.
- For jdtls bootstrap failures, inspect Mason's jdtls `config/*.log` files in
  addition to Neovim's `lsp.log`. If Eclipse exits before workspace init, the
  workspace `.metadata/.log` will not update; OSGi bundle resolution errors live
  in the shared jdtls config log.
- When migrating `nvim-treesitter` to the `main` branch, update companion
  plugins such as `nvim-treesitter-textobjects` to their compatible `main`
  branch too. A clean `nvim --headless +qa` is not enough; force-load lazy
  plugins with `:Lazy load <plugin>` to catch source-time mismatches.
- Do not override Neovim LSP handlers with private helpers such as
  `vim.lsp.util._refresh`. Check the current runtime first; Neovim 0.12 already
  provides `vim.lsp.diagnostic.on_refresh` for
  `workspace/diagnostic/refresh`.
- When Mason fails to install npm-based packages such as `json-lsp` or `vtsls`,
  inspect `mason.log` for `npm` crashes and run `node --version`,
  `npm --version`, and `brew linkage node` before changing Neovim config. A
  broken Homebrew Node linkage can make Mason report language-server install
  failures even when the LazyVim config is correct.
