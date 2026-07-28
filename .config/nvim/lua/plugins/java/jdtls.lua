-- Bazel-aware jdtls configuration layered on top of LazyVim's Java extra.
--
-- On first attach to a Bazel Java file:
--   1. Writes stub Eclipse .project/.classpath to the package root so jdtls
--      starts in project mode immediately (both files are gitignored upstream).
--   2. Finds the java_library target in the nearest BUILD.bazel package.
--   3. Runs bazel-jdtls-classpath.sh to build the target and extract transitive JARs.
--   4. Overwrites .classpath with real JARs, asks jdtls to reload project config.
-- On subsequent attaches .classpath already has JARs, so no rebuild is needed.
-- Use :JdtlsRefreshClasspath to force regeneration after dependency changes.

local script = vim.fn.expand "~/.config/nvim/scripts/bazel-jdtls-classpath.sh"
local log_file = vim.fn.expand "~/.cache/nvim/jdtls-bazel/build.log"
local _build_timers = {}

local function jdtls_java_home()
  local homes = vim.fn.glob(vim.fn.expand "~/.sdkman/candidates/java/25*", false, true)
  table.sort(homes, function(a, b) return a > b end)
  table.insert(homes, vim.fn.expand "~/.sdkman/candidates/java/current")

  for _, home in ipairs(homes) do
    if vim.fn.executable(home .. "/bin/java") == 1 then return home end
  end

  return vim.fn.expand "~/.sdkman/candidates/java/current"
end

local function java_runtime_name(java_home)
  local real_home = vim.uv.fs_realpath(java_home) or java_home
  local major = vim.fn.fnamemodify(real_home, ":t"):match "^(%d+)"
  return "JavaSE-" .. (major or "25")
end

local function bazel_workspace(dir) return vim.fs.root(dir, "WORKSPACE") or vim.fs.root(dir, "WORKSPACE.bazel") end

local function is_bazel_package(root_dir)
  local workspace_root = root_dir and bazel_workspace(root_dir)
  return workspace_root and root_dir ~= workspace_root
end

local function classpath_is_generated(root_dir)
  local classpath_file = root_dir .. "/.classpath"
  if vim.fn.filereadable(classpath_file) == 0 then return false end
  return table.concat(vim.fn.readfile(classpath_file), "\n"):find("jdtls:v2", 1, true) ~= nil
end

local function source_roots(root_dir)
  local roots = {}
  for _, rel in ipairs { "src/main/java", "src/test/java", "java", "src" } do
    if vim.fn.isdirectory(root_dir .. "/" .. rel) == 1 then
      local has_child = false
      for _, existing in ipairs(roots) do
        if vim.startswith(existing, rel .. "/") then
          has_child = true
          break
        end
      end
      if not has_child then table.insert(roots, rel) end
    end
  end
  return roots
end

local function write_eclipse_project(root_dir, jars, is_stub)
  local project_name = vim.fn.fnamemodify(root_dir, ":t")

  vim.fn.writefile({
    '<?xml version="1.0" encoding="UTF-8"?>',
    "<projectDescription>",
    "  <name>" .. project_name .. "</name>",
    "  <buildSpec><buildCommand>",
    "    <name>org.eclipse.jdt.core.javabuilder</name>",
    "  </buildCommand></buildSpec>",
    "  <natures><nature>org.eclipse.jdt.core.javanature</nature></natures>",
    "</projectDescription>",
  }, root_dir .. "/.project")

  local header = is_stub and { '<?xml version="1.0" encoding="UTF-8"?>', "<classpath>" }
    or { '<?xml version="1.0" encoding="UTF-8"?>', "<!-- jdtls:v2 -->", "<classpath>" }
  local cp = header
  for _, rel in ipairs(source_roots(root_dir)) do
    table.insert(cp, '  <classpathentry kind="src" path="' .. rel .. '"/>')
  end
  table.insert(cp, '  <classpathentry kind="con" path="org.eclipse.jdt.launching.JRE_CONTAINER"/>')
  for _, e in ipairs(jars) do
    if e.src and e.src ~= "" then
      table.insert(cp, '  <classpathentry kind="lib" path="' .. e.jar .. '" sourcepath="' .. e.src .. '"/>')
    else
      table.insert(cp, '  <classpathentry kind="lib" path="' .. e.jar .. '"/>')
    end
  end
  table.insert(cp, '  <classpathentry kind="output" path=".nvim/.jdtls-bin"/>')
  table.insert(cp, "</classpath>")
  vim.fn.writefile(cp, root_dir .. "/.classpath")
end

local function find_bazel_target(package_dir, workspace_root, cb)
  local rel = package_dir:sub(#workspace_root + 2)
  local query = "//" .. rel .. ":all"
  vim.system({ "bazel", "query", query, "--output=label_kind" }, { cwd = workspace_root, text = true }, function(result)
    if result.code ~= 0 then
      vim.schedule(
        function()
          vim.notify("[jdtls] bazel query failed for " .. query .. ":\n" .. (result.stderr or ""), vim.log.levels.WARN)
        end
      )
      cb(nil)
      return
    end

    local stdout = result.stdout or ""
    for line in stdout:gmatch "[^\n]+" do
      local kind, label = line:match "^(%S+)%s+rule%s+(%S+)$"
      if kind and not kind:match "^_" and kind:match "java_library$" then
        cb(label)
        return
      end
    end
    for line in stdout:gmatch "[^\n]+" do
      local kind, label = line:match "^(%S+)%s+rule%s+(%S+)$"
      if kind and not kind:match "^_" and kind:match "java" then
        cb(label)
        return
      end
    end
    vim.schedule(
      function()
        vim.notify("[jdtls] no java target found in " .. query .. ".\nOutput:\n" .. stdout, vim.log.levels.WARN)
      end
    )
    cb(nil)
  end)
end

local function refresh_classpath(client, bufnr, root_dir)
  local workspace_root = bazel_workspace(root_dir)
  if not workspace_root then return end
  if root_dir == workspace_root then return end

  local classpath_file = root_dir .. "/.classpath"
  if vim.fn.filereadable(classpath_file) == 1 and classpath_is_generated(root_dir) then return end

  _G.jdtls_bazel_status = "querying..."
  vim.cmd "redrawstatus"

  find_bazel_target(root_dir, workspace_root, function(target)
    if not target then
      vim.schedule(function()
        _G.jdtls_bazel_status = nil
        vim.cmd "redrawstatus"
      end)
      return
    end

    local timer = vim.uv.new_timer()
    vim.schedule(function()
      _G.jdtls_bazel_status = "0/?"
      vim.cmd "redrawstatus"
    end)
    timer:start(
      300,
      300,
      vim.schedule_wrap(function()
        local f = io.open(log_file, "r")
        if not f then return end
        local content = f:read "*a"
        f:close()
        local built, total
        for b, t in content:gmatch "%[(%d+) / (%d+)%]" do
          built, total = b, t
        end
        if built then
          _G.jdtls_bazel_status = string.format("%s/%s", built, total)
          vim.cmd "redrawstatus"
        end
      end)
    )

    vim.system({ script, workspace_root, target }, { text = true }, function(result)
      timer:stop()
      timer:close()
      local stdout, stderr, code = result.stdout, result.stderr, result.code
      vim.schedule(function()
        _G.jdtls_bazel_status = nil
        vim.cmd "redrawstatus"
        if code ~= 0 then
          vim.notify("[jdtls] Classpath build failed:\n" .. (stderr or ""), vim.log.levels.WARN)
          return
        end

        local raw = vim.fn.readfile(vim.trim(stdout or ""))
        local jars = {}
        for _, line in ipairs(raw) do
          local jar, src = line:match "^(.-)\t(.*)$"
          if not jar then
            jar, src = line, ""
          end
          if vim.fn.filereadable(jar) == 1 then
            if src ~= "" and vim.fn.filereadable(src) == 0 then src = "" end
            table.insert(jars, { jar = jar, src = src })
          end
        end
        if #jars == 0 then return end

        write_eclipse_project(root_dir, jars)
        vim.notify(
          "[jdtls] Eclipse project files written (" .. #jars .. " JARs); reloading project config...",
          vim.log.levels.INFO
        )
        require("jdtls_refresh").reload_project_config(client, bufnr, root_dir)
      end)
    end)
  end)
end

local function mason_jdtls_executable()
  local exepath = vim.fn.exepath "jdtls"
  if exepath ~= "" then return exepath end

  local mason_jdtls = vim.fn.stdpath "data" .. "/mason/bin/jdtls"
  if vim.fn.executable(mason_jdtls) == 1 then return mason_jdtls end

  return "jdtls"
end

local function pin_jdtls_java(cmd, java_home)
  cmd = vim.deepcopy(cmd or {})
  if #cmd == 0 or cmd[1] == "" then cmd = { mason_jdtls_executable() } end

  for i = #cmd, 2, -1 do
    if cmd[i]:match "^%-%-java%-executable=" or cmd[i]:find("lombok.jar", 1, true) then table.remove(cmd, i) end
  end

  if cmd[1]:match "/java$" then
    cmd[1] = java_home .. "/bin/java"
    return cmd
  end

  table.insert(cmd, 2, "--java-executable=" .. java_home .. "/bin/java")
  local lombok_jar = vim.fn.stdpath "data" .. "/mason/packages/jdtls/lombok.jar"
  if vim.fn.filereadable(lombok_jar) == 1 then table.insert(cmd, 3, "--jvm-arg=-javaagent:" .. lombok_jar) end
  return cmd
end

---@type LazySpec
return {
  {
    "mfussenegger/nvim-jdtls",
    opts = function(_, opts)
      local java_home = jdtls_java_home()
      opts.cmd = pin_jdtls_java(opts.cmd, java_home)
      opts.settings = vim.tbl_deep_extend("force", opts.settings or {}, {
        java = {
          configuration = {
            runtimes = {
              { name = java_runtime_name(java_home), path = java_home, default = true },
            },
          },
          format = { enabled = false },
        },
      })

      local base_root_dir = opts.root_dir
      opts.root_dir = function(path)
        local bazel_pkg = vim.fs.root(path, "BUILD.bazel")
        if is_bazel_package(bazel_pkg) then
          if not classpath_is_generated(bazel_pkg) then write_eclipse_project(bazel_pkg, {}, true) end
          return bazel_pkg
        end
        if type(base_root_dir) == "function" then return base_root_dir(path) end
        return vim.fs.root(path, { ".git", "mvnw", "gradlew", "pom.xml", "build.gradle", "settings.gradle" })
      end

      local base_project_name = opts.project_name
      opts.project_name = function(root_dir)
        if is_bazel_package(root_dir) then
          local workspace_root = bazel_workspace(root_dir)
          local rel = root_dir:sub(#workspace_root + 2):gsub("/", "_")
          if rel ~= "" then return rel end
        end
        if type(base_project_name) == "function" then return base_project_name(root_dir) end
        return root_dir and vim.fs.basename(root_dir)
      end

      opts.jdtls_workspace_dir = function(project_name)
        return vim.fn.stdpath "data" .. "/site/java/workspace-root/" .. project_name
      end

      opts.jdtls = vim.tbl_deep_extend("force", opts.jdtls or {}, {
        handlers = {
          ["window/showMessage"] = function(_, result)
            local msg = result and result.message or ""
            if msg:find("non project file", 1, true) then return end
            if msg:match "^%d+%%" then return end
            if msg:match "^Init" then return end
            if msg == "WARNING" then return end
            local levels = { vim.log.levels.ERROR, vim.log.levels.WARN, vim.log.levels.INFO, vim.log.levels.DEBUG }
            vim.notify(msg, levels[result and result.type] or vim.log.levels.INFO)
          end,
        },
      })

      local base_on_attach = opts.on_attach
      opts.on_attach = function(args)
        if base_on_attach then base_on_attach(args) end

        local client = vim.lsp.get_client_by_id(args.data.client_id)
        local bufnr = args.buf
        local root_dir = vim.fs.root(bufnr, "BUILD.bazel")
        if not client or not root_dir or not bazel_workspace(root_dir) then return end

        if _build_timers[root_dir] then
          _build_timers[root_dir]:stop()
          _build_timers[root_dir]:close()
          _build_timers[root_dir] = nil
        end

        local timer = vim.uv.new_timer()
        _build_timers[root_dir] = timer
        timer:start(
          2000,
          0,
          vim.schedule_wrap(function()
            timer:stop()
            timer:close()
            _build_timers[root_dir] = nil
            if vim.api.nvim_buf_is_valid(bufnr) and vim.api.nvim_get_current_buf() == bufnr then
              refresh_classpath(client, bufnr, root_dir)
            end
          end)
        )
      end

      return opts
    end,
  },
}
