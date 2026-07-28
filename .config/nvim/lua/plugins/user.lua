---@type LazySpec
return {
  {
    "saghen/blink.cmp",
    optional = true,
    opts = {
      keymap = {
        ["<Tab>"] = {
          "select_next",
          "snippet_forward",
          function(cmp)
            if vim.g.ai_accept then return vim.g.ai_accept() end
          end,
          "fallback",
        },
        ["<S-Tab>"] = {
          "select_prev",
          "snippet_backward",
          "fallback",
        },
      },
    },
  },

  { "j-hui/fidget.nvim", opts = {} },

  {
    "mfussenegger/nvim-dap",
    optional = true,
    config = function()
      local dap_vscode = require "dap.ext.vscode"
      local launchjs = vim.fn.getcwd() .. "/.vscode/launch.json"
      if vim.fn.filereadable(launchjs) == 1 then
        dap_vscode.load_launchjs(launchjs, { codelldb = { "rust", "c", "cpp" } })
      end
    end,
  },

  "andweeb/presence.nvim",

  {
    "ray-x/lsp_signature.nvim",
    event = "BufRead",
    config = function() require("lsp_signature").setup() end,
  },

  {
    "mrheinen/bazelbub.nvim",
    version = "v0.2",
  },

  { "max397574/better-escape.nvim", enabled = false },

  -- v2.7.0 tag crashes on Neovim 0.12 (iter_matches API change). master has the fix.
  { "stevearc/aerial.nvim", version = false, branch = "master" },

  {
    "L3MON4D3/LuaSnip",
    optional = true,
    config = function(_, opts)
      require("luasnip").setup(opts)
      require("luasnip").filetype_extend("javascript", { "javascriptreact" })
    end,
  },

  {
    "windwp/nvim-autopairs",
    config = function(_, opts)
      local npairs = require "nvim-autopairs"
      npairs.setup(opts)

      local Rule = require "nvim-autopairs.rule"
      local cond = require "nvim-autopairs.conds"
      npairs.add_rules {
        Rule("$", "$", { "tex", "latex" })
          :with_pair(cond.not_after_regex "%%")
          :with_pair(cond.not_before_regex("xxx", 3))
          :with_move(cond.none())
          :with_del(cond.not_after_regex "xx")
          :with_cr(cond.none()),
      }
    end,
  },
}
