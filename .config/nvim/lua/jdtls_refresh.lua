local M = {}
local notify_filter = {
  original = nil,
  wrapped = nil,
  expected_exit_count = 0,
  expected_until = 0,
}

local function is_expected_jdtls_exit_warning(msg)
  return type(msg) == "string"
    and msg:find("Client jdtls quit with exit code 13 and signal 0", 1, true) ~= nil
end

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO)
end

function M.install_notify_filter()
  if vim.notify == notify_filter.wrapped then return end

  notify_filter.original = vim.notify
  notify_filter.wrapped = function(msg, level, opts)
    if
      notify_filter.expected_exit_count > 0
      and vim.uv.now() <= notify_filter.expected_until
      and is_expected_jdtls_exit_warning(msg)
    then
      notify_filter.expected_exit_count = notify_filter.expected_exit_count - 1
      return
    end

    return notify_filter.original(msg, level, opts)
  end
  vim.notify = notify_filter.wrapped
end

function M.expect_jdtls_exit_warning(count, ttl_ms)
  M.install_notify_filter()
  vim.schedule(M.install_notify_filter)
  vim.defer_fn(M.install_notify_filter, 50)
  notify_filter.expected_exit_count = notify_filter.expected_exit_count + (count or 1)
  notify_filter.expected_until = math.max(notify_filter.expected_until, vim.uv.now() + (ttl_ms or 60000))
end

function M.reload_project_config(client, bufnr, root_dir)
  if not client then
    notify("[jdtls] No active jdtls client for project configuration reload", vim.log.levels.WARN)
    return false
  end

  if type(client.is_stopped) == "function" and client:is_stopped() then
    notify("[jdtls] jdtls is stopping; project configuration reload skipped", vim.log.levels.WARN)
    return false
  end

  if not vim.api.nvim_buf_is_valid(bufnr) then
    notify("[jdtls] Buffer disappeared before project configuration reload", vim.log.levels.WARN)
    return false
  end

  client:notify("workspace/didChangeWatchedFiles", {
    changes = {
      { uri = vim.uri_from_fname(root_dir .. "/.project"), type = 2 },
      { uri = vim.uri_from_fname(root_dir .. "/.classpath"), type = 2 },
    },
  })

  client:request("java/projectConfigurationUpdate", { uri = vim.uri_from_bufnr(bufnr) }, function(err)
    if err then
      vim.schedule(function()
        notify("[jdtls] Project configuration reload failed: " .. err.message, vim.log.levels.WARN)
      end)
    end
  end, bufnr)

  return true
end

local function workspace_root(bufnr)
  return vim.fs.root(bufnr, "WORKSPACE") or vim.fs.root(bufnr, "WORKSPACE.bazel")
end

function M.workspace_dir(package_root, workspace)
  local rel = workspace and package_root:sub(#workspace + 2):gsub("/", "_")
    or vim.fn.fnamemodify(package_root, ":t")
  return vim.fn.stdpath "data" .. "/site/java/workspace-root/" .. rel
end

function M.restart_java_buffer(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) then
    notify("[jdtls] Buffer disappeared before restart", vim.log.levels.WARN)
    return false
  end

  if vim.bo[bufnr].filetype ~= "java" then
    notify("[jdtls] Buffer is no longer a Java buffer; not restarting", vim.log.levels.WARN)
    return false
  end

  vim.api.nvim_buf_call(bufnr, function()
    vim.api.nvim_exec_autocmds("FileType", { buffer = bufnr, modeline = false })
  end)
  return true
end

function M.wait_for_jdtls_shutdown(callback, opts)
  opts = opts or {}
  local interval = opts.interval_ms or 250
  local timeout = opts.timeout_ms or 30000
  local grace = opts.grace_ms or 750
  local started = vim.uv.now()

  local function finish()
    vim.defer_fn(callback, grace)
  end

  if #vim.lsp.get_clients { name = "jdtls" } == 0 then
    finish()
    return
  end

  local timer = vim.uv.new_timer()
  timer:start(interval, interval, vim.schedule_wrap(function()
    if #vim.lsp.get_clients { name = "jdtls" } == 0 then
      timer:stop()
      timer:close()
      finish()
      return
    end

    if vim.uv.now() - started >= timeout then
      timer:stop()
      timer:close()
      notify("[jdtls] Timed out waiting for jdtls to stop; workspace was not deleted", vim.log.levels.WARN)
    end
  end))
end

function M.refresh_classpath(opts)
  opts = opts or {}
  local bufnr = opts.bufnr or vim.api.nvim_get_current_buf()
  local root = vim.fs.root(bufnr, "BUILD.bazel")
  if not root then
    notify("[jdtls] No BUILD.bazel found", vim.log.levels.WARN)
    return false
  end

  vim.fn.delete(root .. "/.classpath")
  vim.fn.delete(root .. "/.project")
  local clients = vim.lsp.get_clients { name = "jdtls" }
  if #clients > 0 then M.expect_jdtls_exit_warning(#clients) end
  for _, client in ipairs(clients) do
    client.stop(false)
  end

  local workspace = M.workspace_dir(root, workspace_root(bufnr))
  M.wait_for_jdtls_shutdown(function()
    vim.fn.delete(workspace, "rf")
    vim.fn.delete(vim.fn.expand "~/.cache/nvim/jdtls-bazel", "rf")
    notify("[jdtls] Classpath + workspace reset; restarting...")
    vim.defer_fn(function() M.restart_java_buffer(bufnr) end, opts.restart_delay_ms or 500)
  end, opts)

  return true
end

return M
