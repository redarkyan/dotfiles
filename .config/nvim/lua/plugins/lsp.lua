---@type LazySpec
return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        ast_grep = { enabled = false },
      },
    },
  },
}
