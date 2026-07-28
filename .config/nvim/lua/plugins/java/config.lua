---@type LazySpec
return {
  {
    "nvimtools/none-ls.nvim",
    opts = function(_, opts)
      local null_ls = require "null-ls"
      opts.sources = opts.sources or {}

      local google_java_format = null_ls.builtins.formatting.google_java_format.with {
        extra_args = { "--skip-reflowing-long-strings" },
      }

      for _, source in ipairs(opts.sources) do
        if source.name == google_java_format.name and source.method == google_java_format.method then return end
      end

      table.insert(opts.sources, google_java_format)
    end,
  },

  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      opts.sections = opts.sections or {}
      opts.sections.lualine_x = opts.sections.lualine_x or {}
      table.insert(opts.sections.lualine_x, 1, {
        function() return _G.jdtls_bazel_status or "" end,
        cond = function() return _G.jdtls_bazel_status ~= nil end,
        color = { fg = "#f59e0b", gui = "bold" },
      })
    end,
  },
}
