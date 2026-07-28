-- Headless test for the rust-analyzer.runSingle override.
-- Run with: nvim --headless -u NONE -l tests/rust_run_single_spec.lua

local pass, fail = 0, 0
local function ok(name, cond, msg)
  if cond then
    pass = pass + 1
    print("  PASS  " .. name)
  else
    fail = fail + 1
    print("  FAIL  " .. name .. (msg and ("  " .. msg) or ""))
  end
end

local calls = {}
local function reset()
  calls = {
    as_cargo = {},
    last_testable = {},
    last_runnable = {},
    run_command = {},
    notify = {},
  }
end

package.preload["rustaceanvim.runnables"] = function()
  return {
    as_cargo_runnable = function(runnable)
      table.insert(calls.as_cargo, runnable)
      return runnable and runnable.args and runnable.args.cargoArgs and runnable or nil
    end,
    run_command = function(choice, runnables)
      table.insert(calls.run_command, { choice = choice, runnables = runnables })
    end,
  }
end

package.preload["rustaceanvim.cached_commands"] = function()
  return {
    set_last_testable = function(choice, runnables)
      table.insert(calls.last_testable, { choice = choice, runnables = runnables })
    end,
    set_last_runnable = function(choice, runnables)
      table.insert(calls.last_runnable, { choice = choice, runnables = runnables })
    end,
  }
end

vim.notify = function(message, level) table.insert(calls.notify, { message = message, level = level }) end

reset()
dofile "after/ftplugin/rust.lua"
local run_single = vim.lsp.commands["rust-analyzer.runSingle"]

do
  reset()
  local runnable = { args = { cargoArgs = { "test" } } }
  local ra_runnables = { runnable }
  run_single { arguments = ra_runnables }

  ok("uses command.arguments[1]", calls.as_cargo[1] == runnable)
  ok("caches test runnable", #calls.last_testable == 1 and calls.last_testable[1].runnables == ra_runnables)
  ok("caches runnable", #calls.last_runnable == 1 and calls.last_runnable[1].runnables == ra_runnables)
  ok("runs selected runnable", #calls.run_command == 1 and calls.run_command[1].runnables == ra_runnables)
end

do
  reset()
  local runnable = { args = { program = "cargo", args = { "run" } } }
  local ra_runnables = { runnable }
  run_single { arguments = ra_runnables }

  ok("does not cache shell runnable as test", #calls.last_testable == 0)
  ok("runs shell runnable", #calls.run_command == 1 and calls.run_command[1].runnables == ra_runnables)
end

do
  reset()
  run_single { arguments = {} }

  ok("missing runnable does not run", #calls.run_command == 0)
  ok("missing runnable notifies", #calls.notify == 1)
end

print(string.format("\n%d passed, %d failed", pass, fail))
vim.cmd(fail > 0 and "cq" or "q")
