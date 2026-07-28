---@type LazySpec
return {
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      install_dir = vim.fn.stdpath "data" .. "/site",
      ensure_installed = { "starlark" },
    },
  },
}
