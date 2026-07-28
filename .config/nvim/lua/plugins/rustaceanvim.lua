-- Local patch: guard nil cargoArgs in debuggables (upstream fix pending).
-- patches/rustaceanvim-nil-cargoargs.patch is re-applied after every :Lazy update.

---@type LazySpec
return {
  {
    "mrcjkb/rustaceanvim",
    build = function(plugin)
      local patch = vim.fn.stdpath "config" .. "/patches/rustaceanvim-nil-cargoargs.patch"
      local function git_apply(args)
        return vim.system(vim.list_extend({ "git", "apply" }, args), { cwd = plugin.dir, text = true }):wait()
      end

      if git_apply({ "--check", patch }).code == 0 then
        local result = git_apply { patch }
        if result.code ~= 0 then error("Failed to patch rustaceanvim:\n" .. (result.stderr or result.stdout)) end
        return
      end

      local already_applied = git_apply { "--reverse", "--check", patch }
      if already_applied.code ~= 0 then
        error("rustaceanvim nil-cargoArgs patch is stale:\n" .. (already_applied.stderr or already_applied.stdout))
      end
    end,
    opts = function(_, opts)
      opts.server = opts.server or {}

      opts.server.default_settings = vim.tbl_deep_extend("force", opts.server.default_settings or {}, {
        ["rust-analyzer"] = {
          cargo = {
            extraEnv = { CARGO_PROFILE_RUST_ANALYZER_INHERITS = "dev" },
            extraArgs = { "--profile", "rust-analyzer" },
          },
          check = {
            command = "clippy",
            extraArgs = { "--tests" },
          },
          checkOnSave = true,
        },
      })

      return opts
    end,
  },
}
