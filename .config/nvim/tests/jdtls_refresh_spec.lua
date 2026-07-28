-- Headless tests for jdtls refresh helpers.
-- Run with: nvim --headless -u NONE -l tests/jdtls_refresh_spec.lua

local pass, fail = 0, 0
local function ok(name, cond, msg)
  if cond then
    pass = pass + 1
    print("  PASS  " .. name)
  else
    fail = fail + 1
    print("  FAIL  " .. name .. (msg and ("  ->  " .. msg) or ""))
  end
end

local refresh = require "jdtls_refresh"

print "\n-- jdtls refresh helpers --"

do
  local workspace = "/repo"
  local root = "/repo/services/catalog"
  ok(
    "workspace_dir: package-relative key",
    refresh.workspace_dir(root, workspace):match "site/java/workspace%-root/services_catalog$" ~= nil
  )
end

do
  local root = "/repo/foo"
  ok("workspace_dir: basename fallback", refresh.workspace_dir(root, nil):match "site/java/workspace%-root/foo$" ~= nil)
end

do
  local hit = false
  local current
  local group = vim.api.nvim_create_augroup("JdtlsRefreshSpec", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "java",
    callback = function()
      hit = true
      current = vim.api.nvim_get_current_buf()
    end,
  })

  local bufnr = vim.api.nvim_create_buf(false, true)
  local other = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_set_current_buf(other)
  vim.bo[bufnr].filetype = "java"
  ok("restart_java_buffer: valid java buffer", refresh.restart_java_buffer(bufnr))
  ok("restart_java_buffer: replays FileType", hit)
  ok("restart_java_buffer: callback sees target buffer", current == bufnr)
end

do
  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.bo[bufnr].filetype = "lua"
  ok("restart_java_buffer: refuses non-java buffer", not refresh.restart_java_buffer(bufnr))
end

do
  local seen = {}
  local old_notify = vim.notify
  vim.notify = function(msg) table.insert(seen, msg) end

  refresh.expect_jdtls_exit_warning(1, 1000)
  vim.notify "Client jdtls quit with exit code 13 and signal 0. Check log for errors: /tmp/lsp.log"
  vim.notify "real warning"

  ok("notify filter: suppresses expected jdtls exit once", #seen == 1 and seen[1] == "real warning")
  vim.notify = old_notify
end

do
  local seen = {}
  local old_notify = vim.notify

  vim.notify = function(msg) table.insert(seen, "first:" .. msg) end

  refresh.expect_jdtls_exit_warning(1, 1000)
  vim.notify = function(msg) table.insert(seen, "second:" .. msg) end
  refresh.install_notify_filter()

  vim.notify "Client jdtls quit with exit code 13 and signal 0. Check log for errors: /tmp/lsp.log"
  vim.notify "real warning"

  ok("notify filter: can rewrap replaced vim.notify", #seen == 1 and seen[1] == "second:real warning")
  vim.notify = old_notify
end

do
  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(bufnr, "/tmp/Foo.java")

  local calls = {}
  local client = {
    is_stopped = function() return false end,
    notify = function(_, method, params) calls.notify = { method = method, params = params } end,
    request = function(_, method, params, callback, request_bufnr)
      calls.request = { method = method, params = params, bufnr = request_bufnr }
      callback(nil)
    end,
  }

  ok("reload_project_config: succeeds with active client", refresh.reload_project_config(client, bufnr, "/repo/pkg"))
  ok(
    "reload_project_config: notifies watched files",
    calls.notify
      and calls.notify.method == "workspace/didChangeWatchedFiles"
      and calls.notify.params.changes[1].uri == vim.uri_from_fname "/repo/pkg/.project"
      and calls.notify.params.changes[1].type == 2
      and calls.notify.params.changes[2].uri == vim.uri_from_fname "/repo/pkg/.classpath"
      and calls.notify.params.changes[2].type == 2
  )
  ok(
    "reload_project_config: requests java/projectConfigurationUpdate",
    calls.request
      and calls.request.method == "java/projectConfigurationUpdate"
      and calls.request.params.uri == vim.uri_from_bufnr(bufnr)
      and calls.request.bufnr == bufnr
  )
end

do
  local bufnr = vim.api.nvim_create_buf(false, true)
  local called = false
  local client = {
    is_stopped = function() return true end,
    notify = function() called = true end,
    request = function() called = true end,
  }

  ok("reload_project_config: skips stopped client", not refresh.reload_project_config(client, bufnr, "/repo/pkg"))
  ok("reload_project_config: does not send requests for stopped client", not called)
end

print(string.format("\n%d passed, %d failed", pass, fail))
vim.cmd(fail > 0 and "cq" or "q")
