---@type LazySpec
return {
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      opts.ensure_installed = opts.ensure_installed or {}
      vim.list_extend(opts.ensure_installed, {
        "debugpy",
        "google-java-format",
        "lua-language-server",
        "stylua",
        "tree-sitter-cli",
      })
    end,
  },
}
