#!/bin/bash
# fixed_point_verification.sh — Verify the self-hosting compiler reached fixed point.
# Run through `make verify`, which first builds chicc.lua (generation 1) with the
# seed compiler. Generation 1 may differ from later ones when code generation
# changed since the seed, so the check compares generations 2 and 3.

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

echo "🔄 Fixed Point Verification"
echo "=========================================="

cp chicc.lua chicc-gen1.lua

cleanup() {
  local exit_code=$?
  if [ $exit_code -ne 0 ] && [ -f chicc-gen1.lua ]; then
    echo ""
    echo "  ⚠️  Restoring generation 1 as chicc.lua"
    cp chicc-gen1.lua chicc.lua
  fi
  rm -f chicc-gen1.lua chicc-gen2.lua chicc-gen3.lua
  exit $exit_code
}
trap cleanup EXIT

# Validate that generated chicc.lua can be loaded by LuaJIT
validate_lua() {
  local file=$1
  local err
  if ! err=$(luajit -e "
    local f=io.open('$file','r')
    local c=f:read('a'); f:close()
    local fn, e = load(c)
    if e then io.stderr:write(e .. '\n'); os.exit(1) end
  " 2>&1); then
    echo "  ❌ Generated $file has Lua syntax errors:"
    echo "  $err"
    return 1
  fi
  return 0
}

# Compile the sources with the current chicc.lua, which the output replaces
compile_generation() {
  local gen=$1
  echo ""
  echo "Generation $gen:"

  if ! ./run_chicc.sh compile.chi; then
    echo "  ❌ Compilation failed for generation $gen"
    exit 1
  fi

  if ! validate_lua chicc.lua; then
    echo "  ❌ Generation $gen produced invalid Lua"
    exit 1
  fi

  cp chicc.lua "chicc-gen$gen.lua"
  echo "  ✓ Compiled to chicc-gen$gen.lua"
}

compile_generation 2
compile_generation 3

echo ""
echo "Comparing generations:"
if cmp -s chicc-gen2.lua chicc-gen3.lua; then
  echo "  ✅ FIXED POINT REACHED"
  echo ""
  echo "Generations 2 and 3 are identical. Compiler is self-hosting stable."
else
  echo "  ❌ FIXED POINT NOT REACHED"
  echo ""
  echo "Differences found between gen2 and gen3:"
  diff chicc-gen2.lua chicc-gen3.lua | head -20
  exit 1
fi
