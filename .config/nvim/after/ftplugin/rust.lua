local bufnr = vim.api.nvim_get_current_buf()

vim.lsp.commands["rust-analyzer.runSingle"] = function(command)
  local runnables = require "rustaceanvim.runnables"
  local cached_commands = require "rustaceanvim.cached_commands"
  local ra_runnables = command.arguments or {}
  local runnable = ra_runnables[1]
  if not runnable then
    vim.notify("No Rust runnable target found.", vim.log.levels.ERROR)
    return
  end

  local cargo_runnable = runnables.as_cargo_runnable(runnable)
  if cargo_runnable then
    local cargo_args = cargo_runnable.args.cargoArgs or {}
    if #cargo_args > 0 and vim.startswith(cargo_args[1], "test") then
      cached_commands.set_last_testable(1, ra_runnables)
    end
  end
  cached_commands.set_last_runnable(1, ra_runnables)
  runnables.run_command(1, ra_runnables)
end

vim.keymap.set("n", "<leader>a", function()
  vim.cmd.RustLsp "codeAction" -- supports rust-analyzer's grouping
  -- or vim.lsp.buf.codeAction() if you don't want grouping.
end, { silent = true, buffer = bufnr })
vim.keymap.set(
  "n",
  "K", -- Override Neovim's built-in hover keymap with rustaceanvim's hover actions
  function() vim.cmd.RustLsp { "hover", "actions" } end,
  { silent = true, buffer = bufnr }
)
