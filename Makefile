# Makefile for Chi self-hosting compiler (chicc)
#
# Main targets:
#   make              Build chicc.lua (default)
#   make test         Run all tests
#   make test JOBS=4  Run all tests in parallel
#   make test-<file>  Run specific test file (e.g. make test-lexer)
#   make native       Build native chi binary (requires CHI_HOME set)
#   make verify       Verify fixed-point compilation
#   make clean        Remove generated files
#   make distclean    Full clean + remove .cache and native build
#   make install      Install native binary to CHI_HOME/bin
#
# chicc.lua is built by the seed compiler: the chicc.lua and std.chim of the
# GitHub release named in stage0, downloaded into .stage0/.
#
# Environment variables:
#   CHI_HOME         Installation directory (required for native builds)

.PHONY: all build test test-% native verify clean distclean install help

# Default target
all: chicc.lua

SHELL := /bin/bash

SEED_VERSION := $(shell sed -n 's/^version=//p' stage0)
SEED_DIR     := $(CURDIR)/.stage0/$(SEED_VERSION)
SEED_URL     := https://github.com/chi-lang/chicc/releases/download/$(SEED_VERSION)
# The seed runs on the stdlib of its own release.
SEED         := CHI_HOME=$(SEED_DIR) CHICC_LUA=$(SEED_DIR)/chicc.lua ./run_chicc.sh

CHI_VERSION := $(shell git describe --tags --match 'v*' --always --dirty 2>/dev/null | sed 's/^v//')
ifeq ($(CHI_VERSION),)
CHI_VERSION := unknown
endif

# ============================================================================
# Build chicc.lua
# ============================================================================

chicc.lua: compile.chi $(wildcard chicc/*.chi) chicc/version.chi stage0 $(SEED_DIR)/chicc.lua
	@echo "Building chicc.lua with seed $(SEED_VERSION)..."
	$(SEED) compile.chi
	@echo "✓ chicc.lua built successfully"

$(SEED_DIR)/chicc.lua:
	@echo "Downloading seed compiler $(SEED_VERSION)..."
	mkdir -p $(SEED_DIR)/lib
	curl -fsSL $(SEED_URL)/std.chim -o $(SEED_DIR)/lib/std.chim
	curl -fsSL $(SEED_URL)/chicc.lua -o $@.tmp
	mv $@.tmp $@

# Rewritten only when the version changes, so chicc.lua is not rebuilt for nothing.
.PHONY: FORCE
chicc/version.chi: FORCE
	@printf 'package chicc/version\n\npub val chiVersion = "%s"\n' '$(CHI_VERSION)' > $@.tmp
	@if cmp -s $@.tmp $@; then rm $@.tmp; else mv $@.tmp $@; fi

.PHONY: build
build: chicc.lua

# ============================================================================
# Testing
# ============================================================================

.PHONY: test
test: chicc.lua
	@echo "Running test suite..."
	@./run_tests.sh

# Run a specific test file by name (e.g., make test-lexer → runs tests/test_lexer.chi)
.PHONY: test-%
test-%: chicc.lua
	@echo "Running tests/$*.chi..."
	@./run_tests.sh tests/test_$*.chi

# ============================================================================
# Native Compiler
# ============================================================================

.PHONY: native
native: chicc.lua
	@echo "Building native chi binary..."
	@if [ -z "$(CHI_HOME)" ]; then \
		echo "Error: CHI_HOME not set. Please set CHI_HOME to your Chi installation directory."; \
		exit 1; \
	fi
	$(MAKE) -C native clean
	$(MAKE) -C native

.PHONY: install
install: native
	$(MAKE) -C native install

# ============================================================================
# Verification & Quality
# ============================================================================

.PHONY: verify
verify: chicc.lua
	@echo "Verifying fixed-point compilation..."
	@bash fixed_point_verification.sh

# ============================================================================
# Cleaning
# ============================================================================

.PHONY: clean
clean:
	@echo "Cleaning generated files..."
	rm -f chicc.lua
	$(MAKE) -C native clean 2>/dev/null || true

.PHONY: distclean
distclean: clean
	@echo "Full clean (including cache and native builds)..."
	rm -rf .cache .stage0 chicc/version.chi
	$(MAKE) -C native distclean 2>/dev/null || true
	@echo "✓ Project cleaned"

# ============================================================================
# Help
# ============================================================================

.PHONY: help
help:
	@echo "Chi Compiler (chicc) — Build System"
	@echo ""
	@echo "Main targets:"
	@echo "  make              Build chicc.lua (default)"
	@echo "  make test         Run all tests"
	@echo "  make test JOBS=4  Run tests in parallel"
	@echo "  make test-<file>  Run specific test (e.g., make test-lexer)"
	@echo "  make native       Build native chi binary"
	@echo "  make install      Install native binary"
	@echo "  make verify       Verify fixed-point compilation"
	@echo "  make clean        Remove generated files"
	@echo "  make distclean    Full clean including cache"
	@echo ""
	@echo "Example usage:"
	@echo "  make                    # Build chicc.lua"
	@echo "  CHI_HOME=~/.chi make    # Set CHI_HOME for native builds"
	@echo "  make native install     # Build and install native compiler"
	@echo ""
