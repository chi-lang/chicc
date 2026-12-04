---
id: a3c1f920-4e2a-4d8b-b1f7-6d8e3a2c5b01
title: Chi compiler CLI
type: product
version: 1
status: draft
created_at: "2026-04-04T12:00:00+02:00"
updated_at: "2026-12-04T21:06:44+01:00"
---
# Chi Compiler CLI

## Overview

The `chi` command is the user-facing interface to the Chi compiler. It compiles and runs Chi source files, produces Lua output, and builds standalone native executables.

All command dispatch and argument parsing is handled in Chi (`cli.chi`). The native C launcher is a thin wrapper that sets up the LuaJIT runtime and forwards arguments to `cliMain`.

## Usage

```
chi <command> [options] <file>
```

## Commands

### `compile [-o OUTPUT] FILE`

Compiles a `.chi` source file, together with the packages it imports relatively, to a single Lua file. The output defaults to the input filename with a `.lua` extension.

```
chi compile hello.chi              # produces hello.lua
chi compile -o out.lua hello.chi   # produces out.lua
chi compile --output out.lua hello.chi
```

The input file must have a `.chi` extension.

### `build [-o OUTPUT] FILE`

Compiles a `.chi` source file, together with the packages it imports relatively, to a standalone native executable. The output defaults to the input filename without the `.chi` extension.

```
chi build hello.chi                # produces hello
chi build -o myapp hello.chi       # produces myapp
```

The build process compiles Chi to Lua, converts to LuaJIT bytecode, then copies the `chi` binary and appends the bytecode as a payload. The resulting executable is self-contained — it needs no runtime installation.

This command is only available when running the native `chi` binary. Outside the native binary it reports an error:

```
Error: 'build' command requires native chi binary
```

### `repl`

Starts an interactive Read-Eval-Print Loop. Also the default when no arguments are given.

```
chi repl
chi          # equivalent
```

See child spec [REPL subcommand](../repl-subcommand/description.md) for full behavior.

### `FILE` (default)

When the argument is a `.chi` file and no command is given, the file and the packages it imports relatively are compiled and executed immediately.

```
chi hello.chi
```

This is the primary way to run Chi programs.

## Relative imports

`import ./PACKAGE` loads `PACKAGE.chi` from the folder of the importing file. `compile` and `build` include those packages in their output. See [Relative imports](../modules/relative-imports/description.md).

## Options

| Option | Description |
|---|---|
| `-o`, `--output FILE` | Output file path (for `compile` and `build`) |
| `-h`, `--help` | Show usage help |
| `--version` | Show version |

## Version

`--version` prints the compiler version:

- `chi 0.3.0 (native)` — when running the native binary
- `chi 0.3.0` — when running via LuaJIT directly

The version comes from the git tag of the built commit: a build of tag `v0.3.0` reports `0.3.0`. Any other build reports `git describe` output instead, e.g. `0.3.0-4-g1a2b3c4`, with `-dirty` when tracked files were modified, or the bare commit hash in a clone without tags. The native C launcher sets a `_CHI_NATIVE` global that controls the suffix.

## Architecture

### Native launcher (`chi_main.c`)

A thin C wrapper. Its responsibilities:

- Detect and run payload mode (executables produced by `chi build`)
- Initialize LuaJIT and load the runtime stack (utf8, chistr, chi_runtime, embedded stdlib)
- Load the compiler (`chicc.lua`)
- Load build support (`chi_build.lua`) and expose `_CHI_EXE_PATH`
- Set `_CHI_NATIVE = true`
- Set `_CHI_STDLIB_LOADED = true`, so `cli.chi` does not load the stdlib again
- Forward all arguments to `cliMain`

The launcher contains no command parsing or dispatch logic.

### Standard library

The native binary runs on the stdlib embedded at build time. `CHI_HOME` is needed only to build the binary; at runtime it is neither read nor required, so an installed `std.chim` of another version cannot change what `chi` compiles and runs against.

Without the native binary (`run_chicc.sh`), the launcher loads `$CHI_HOME/lib/std.chim` once per process. `cliMain` loads the stdlib itself only when no launcher did; if that load fails, `compile`, `repl` and running a file report the error and exit with code 1.

### `cli.chi`

Owns all command parsing, dispatch, help text, and version output. Exports `cliMain(args): int` as the single entry point.

## Error Handling

- No arguments: starts the REPL
- Unknown command: prints error and usage help, exits with code 1
- Non-`.chi` file: prints error, exits with code 1
- Missing required argument (e.g. `-o` without value): prints error, exits with code 1
- Compilation failure: prints compiler messages, exits with code 1
- Runtime error in executed program: prints error, exits with code 1
- Stdlib cannot be loaded (`CHI_HOME` unset, `std.chim` missing or failing to load): prints error, exits with code 1

## Non-Goals (v1)

- Argument forwarding to executed programs
- Rewriting `chi_build.lua` in Chi (existing Lua implementation is sufficient)
