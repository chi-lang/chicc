-- run_chicc.lua — LuaJIT bootstrap for chicc.lua (no native chi needed).
-- Mirrors the native launcher (native/chi_main.c): loads the runtime and
-- stdlib, suppresses chicc.lua's auto-entry, sets up chi_compile, then
-- forwards CLI args to cliMain. Invoked via run_chicc.sh.
local CHICC_DIR = arg[0]:match("(.+)/[^/]+$") or "."
local rt = CHICC_DIR .. "/runtime/"

utf8 = dofile(rt .. "utf8.lua")
chistr = dofile(rt .. "chistr.lua")
dofile(rt .. "chi_runtime.lua")

local chi_home = os.getenv("CHI_HOME") or (os.getenv("HOME") .. "/.chi")
-- chicc.lua cannot load without the stdlib, so a broken std.chim is reported
-- here, worded like the CLI's loadStdlib().
local std_path = chi_home .. "/lib/std.chim"
local function stdlib_error(msg)
  io.stderr:write(msg, "\n")
  os.exit(1)
end
local sf = io.open(std_path, "r")
if not sf then stdlib_error("Error: cannot read " .. std_path) end
local stdlib = sf:read("a"); sf:close()
if not stdlib then stdlib_error("Error: cannot read " .. std_path) end
local chunk, load_err = load(stdlib, "@std.chim")
if not chunk then stdlib_error("Error loading " .. std_path .. ": " .. tostring(load_err)) end
local ok, run_err = pcall(chunk)
if not ok then stdlib_error("Error loading " .. std_path .. ": " .. tostring(run_err)) end
-- chicc.lua requires std/lang.array during bootstrap.
if not package.loaded["std/lang.array"] then
  stdlib_error("Error loading " .. std_path .. ": it does not define the standard library")
end
-- Tells cliMain's loadStdlib() not to load std.chim a second time.
_CHI_STDLIB_LOADED = true

-- Load chicc.lua with its entry point suppressed (it fires on `arg`)
local saved_arg = arg
arg = nil
local f = assert(io.open(os.getenv("CHICC_LUA") or (CHICC_DIR .. "/chicc.lua"), "r"))
local code = f:read("a"); f:close()
assert(load(code, "@chicc.lua"))()
arg = saved_arg

-- chicc.lua defines no globals; its entry points live in the packages.
local _CLI = package.loaded['chicc/cli']
local _COMPILER = package.loaded['chicc/compiler']

-- chi_compile(source) -> luaCode on success, nil + formatted messages on failure
chi_compile = function(source)
  -- The seed compiler that builds chicc has no newEvalCompilationEnv.
  local ns = (_CLI.newEvalCompilationEnv or _COMPILER.newLuaCompilationEnv)()
  local result = _COMPILER.compileToLua(source, ns)
  if result and result.luaCode then return result.luaCode end
  local parts = {}
  for i, m in ipairs(result and result.messages or {}) do
    parts[i] = _COMPILER.formatMessage(m)
  end
  if #parts == 0 then return nil, "unknown compilation error" end
  return nil, table.concat(parts, "; ")
end

local args = {}
for i = 1, #arg do args[i] = arg[i] end
local exitCode = _CLI.cliMain(args)
if exitCode and exitCode ~= 0 then os.exit(exitCode) end
