-- run_test.lua — runs one test file against a built chicc.lua.
-- Usage: luajit run_test.lua CHICC_LUA TEST_FILE
--
-- Loading CHICC_LUA registers every chicc/* package in package.loaded, so
-- tests/test_util.chi and the test file compile against those packages
-- without recompiling the compiler. Lua code in their embedLua/luaExpr
-- strings sees only Lua locals and globals, as in any program run by chi.
local chicc_path, test_path = arg[1], arg[2]
local root = arg[0]:match("(.+)/[^/]+$") or "."
local rt = root .. "/runtime/"

utf8 = dofile(rt .. "utf8.lua")
chistr = dofile(rt .. "chistr.lua")
dofile(rt .. "chi_runtime.lua")

local function read(path)
  local f = assert(io.open(path, "r"))
  local s = f:read("a"); f:close()
  return s
end

local chi_home = os.getenv("CHI_HOME") or (os.getenv("HOME") .. "/.chi")
assert(load(read(chi_home .. "/lib/std.chim"), "@std.chim"))()
_CHI_STDLIB_LOADED = true

-- chicc.lua runs cliMain when `arg` is set
local saved_arg = arg
arg = nil
assert(load(read(chicc_path), "@chicc.lua"))()
arg = saved_arg

local compiler = package.loaded['chicc/compiler']

local function messagesOf(result)
  local parts = {}
  for i, m in ipairs(result and result.messages or {}) do
    parts[i] = compiler.formatMessage(m)
  end
  return parts
end

-- std eval compiles through it.
chi_compile = function(source)
  local result = compiler.compileToLua(source, package.loaded['chicc/cli'].newEvalCompilationEnv())
  if result and result.luaCode then return result.luaCode end
  local parts = messagesOf(result)
  if #parts == 0 then return nil, "unknown compilation error" end
  return nil, table.concat(parts, "; ")
end

local function run(source, chunkname)
  local result = compiler.compileToLua(source, compiler.newLuaCompilationEnv())
  if not (result and result.luaCode) then
    io.stderr:write("Cannot compile " .. chunkname .. ":\n")
    for _, msg in ipairs(messagesOf(result)) do io.stderr:write("  ", msg, "\n") end
    os.exit(1)
  end
  assert(load(result.luaCode, "@" .. chunkname))()
end

run(read(root .. "/tests/test_util.chi"), "tests/test_util.chi")
-- Test files have no package line. In the chicc module they can import its
-- non-pub members.
run("package chicc/test_runner\n" .. read(test_path), test_path)
