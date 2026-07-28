vim.api.nvim_create_autocmd("CursorHold", {
  callback = function() vim.diagnostic.open_float(nil, { focusable = false }) end,
})

vim.api.nvim_create_user_command("JdtlsRefreshClasspath", function() require("jdtls_refresh").refresh_classpath() end, {
  desc = "Reset jdtls Eclipse project files, workspace, and restart the server",
})

vim.api.nvim_create_user_command("JdtlsBuildLog", function()
  local log = vim.fn.expand "~/.cache/nvim/jdtls-bazel/build.log"
  vim.cmd("botright 15split " .. vim.fn.fnameescape(log))
  vim.cmd "setlocal autoread nobuflisted"
  vim.cmd "normal! G"
end, {
  desc = "Open jdtls Bazel build log",
})

vim.api.nvim_create_autocmd("FileType", {
  pattern = { "bzl", "starlark", "bazel" },
  callback = function(args)
    if vim.fn.executable "bzl" ~= 1 then return end

    vim.lsp.start {
      name = "Bazel/Starlark Language Server",
      cmd = { "bzl", "lsp", "serve" },
      root_dir = vim.fs.root(args.buf, { "MODULE.bazel", "WORKSPACE", "WORKSPACE.bazel", ".git" }),
    }
  end,
})
