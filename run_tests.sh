#!/bin/bash
# Run chicc unit tests.
# Usage: ./run_tests.sh [test_file.chi ...]
# If no arguments given, runs all tests/test_*.chi files.
#
# Parallel execution:
#   Set JOBS environment variable to run tests in parallel:
#     JOBS=4 ./run_tests.sh
#     make test JOBS=4
#
# How it works:
#   1. Builds chicc.lua from the working tree into a temporary directory,
#      so the modules under test match the sources, not the committed chicc.lua
#   2. Runs each test file in its own LuaJIT process via run_test.lua, which
#      loads that chicc.lua and compiles only test_util.chi and the test file
#
# Environment variables:
#   CHI_BOOTSTRAP  Compiler that builds chicc.lua (default: chi)
#   CHI_HOME       Chi installation dir containing lib/std.chim (default: ~/.chi)
#   JOBS           Number of parallel test jobs (default: CPU count)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

export CHI_HOME="${CHI_HOME:-$HOME/.chi}"
CHI_BOOTSTRAP="${CHI_BOOTSTRAP:-chi}"
# The build runs in another directory, so a relative path must be resolved now.
if [[ "$CHI_BOOTSTRAP" == */* ]]; then
    CHI_BOOTSTRAP="$(cd "$(dirname "$CHI_BOOTSTRAP")" && pwd)/$(basename "$CHI_BOOTSTRAP")"
fi
# Number of parallel jobs (default to CPU count, fallback to 1)
if [ -z "${JOBS+x}" ]; then
    if command -v nproc &> /dev/null; then
        JOBS=$(nproc)
    else
        JOBS=1
    fi
fi
JOBS="${JOBS:-1}"

# compile.chi writes chicc.lua to its working directory; building in a
# temporary one leaves the committed chicc.lua untouched.
BUILD_DIR=$(mktemp -d /tmp/chicc_test_build.XXXXXX)
trap 'rm -rf "$BUILD_DIR"' EXIT
ln -s "$SCRIPT_DIR/compile.chi" "$BUILD_DIR/compile.chi"
ln -s "$SCRIPT_DIR/chicc" "$BUILD_DIR/chicc"
echo "Building chicc.lua from the working tree..."
if ! (cd "$BUILD_DIR" && "$CHI_BOOTSTRAP" compile.chi) > "$BUILD_DIR/build.log" 2>&1; then
    cat "$BUILD_DIR/build.log"
    echo "Build failed"
    exit 1
fi
CHICC_LUA="$BUILD_DIR/chicc.lua"

# Determine which test files to run
if [ $# -gt 0 ]; then
    TEST_FILES=("$@")
else
    TEST_FILES=(tests/test_*.chi)
fi

# Run a single test, writing PASS/FAIL to results_dir/<basename>.result
# and captured output to results_dir/<basename>.output.
run_single_test() {
    local test_file="$1"
    local results_dir="$2"
    local base
    base=$(basename "$test_file" .chi)

    local TIMEOUT_CMD=""
    if command -v timeout &> /dev/null; then
        TIMEOUT_CMD="timeout 600"
    fi

    local result_file="$results_dir/$base.result"
    local output_file="$results_dir/$base.output"

    if $TIMEOUT_CMD luajit "$SCRIPT_DIR/run_test.lua" "$CHICC_LUA" "$test_file" > "$output_file" 2>&1; then
        echo "PASS" > "$result_file"
    else
        echo "FAIL" > "$result_file"
    fi
}

PASSED=0
FAILED=0
ERRORS=""

if [ "$JOBS" -le 1 ]; then
    # Sequential execution (original behaviour)
    for test_file in "${TEST_FILES[@]}"; do
        # Skip test_util.chi — it's a library, not a test
        if [[ "$(basename "$test_file")" == "test_util.chi" ]]; then
            continue
        fi

        printf "%-50s " "$test_file"

        results_dir=$(mktemp -d /tmp/chicc_test_results.XXXXXX)
        run_single_test "$test_file" "$results_dir"

        base=$(basename "$test_file" .chi)
        result_file="$results_dir/$base.result"
        output_file="$results_dir/$base.output"

        result=$(cat "$result_file")
        echo "$result"
        if [ "$result" = "PASS" ]; then
            PASSED=$((PASSED + 1))
        else
            FAILED=$((FAILED + 1))
            ERRORS="$ERRORS\n--- $test_file ---\n$(cat "$output_file")\n"
        fi

        rm -rf "$results_dir"
    done
else
    # Parallel execution
    RESULTS_DIR=$(mktemp -d /tmp/chicc_test_results.XXXXXX)

    pids=()

    for test_file in "${TEST_FILES[@]}"; do
        if [[ "$(basename "$test_file")" == "test_util.chi" ]]; then
            continue
        fi

        # Wait if we are at capacity
        while [ ${#pids[@]} -ge "$JOBS" ]; do
            wait -n
            new_pids=()
            for pid in "${pids[@]}"; do
                if kill -0 "$pid" 2>/dev/null; then
                    new_pids+=("$pid")
                fi
            done
            pids=("${new_pids[@]}")
        done

        run_single_test "$test_file" "$RESULTS_DIR" &
        pids+=($!)
    done

    # Wait for remaining jobs
    for pid in "${pids[@]}"; do
        wait "$pid" || true
    done

    # Collect results in original order
    for test_file in "${TEST_FILES[@]}"; do
        if [[ "$(basename "$test_file")" == "test_util.chi" ]]; then
            continue
        fi

        base=$(basename "$test_file" .chi)
        result_file="$RESULTS_DIR/$base.result"
        output_file="$RESULTS_DIR/$base.output"

        printf "%-50s " "$test_file"
        if [ -f "$result_file" ]; then
            result=$(cat "$result_file")
            echo "$result"
            if [ "$result" = "PASS" ]; then
                PASSED=$((PASSED + 1))
            else
                FAILED=$((FAILED + 1))
                ERRORS="$ERRORS\n--- $test_file ---\n$(cat "$output_file")\n"
            fi
        else
            echo "MISSING"
            FAILED=$((FAILED + 1))
        fi
    done

    rm -rf "$RESULTS_DIR"
fi

echo ""
echo "Results: $PASSED passed, $FAILED failed out of $((PASSED + FAILED)) tests"

if [ $FAILED -gt 0 ]; then
    echo ""
    echo "=== Failures ==="
    echo -e "$ERRORS"
    exit 1
fi
