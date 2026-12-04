# Relative imports resolve by file location

For issue #100, a program imports a package from a neighbouring file with `import ./<package>`: `.` is the importing file's module, and the package lives in `<importing folder>/<package>.chi`. The import names the file, so the compiler never searches the disk, needs no directory listing (which the stdlib lacks and would require Lua FFI), and no search-path configuration. A loaded file may omit its `package` declaration and take the name from the import, so plain scripts in one folder work without declaring packages. Absolute imports keep resolving only against loaded packages and the stdlib.

## Considered Options

- **Scan `package` declarations in a source tree** (the unimplemented 2026-04-02 plan). Supports any layout and multi-file packages, but needs directory listing through FFI and makes the result depend on every file in the tree.
- **Path convention for absolute imports** (`<root>/<module>/<package>.chi` with roots from the input folder, cwd, `-I` or `CHI_PATH`). Needs no listing, but adds search roots and precedence rules, and the issue's layout (two files in one folder) still fails.
- **Reuse `std/lang.compileModules`**. It takes an explicit file list, requires a `package` declaration in every file, finds imports with a regex and reports failures through Lua `error()` without source positions. It stays as the tool for explicit multi-file builds.

## Consequences

- The compiler owns the `./` syntax, the naming rule and the errors; reading and loading files is provided by the caller (CLI, REPL, `eval()`), so the compiler itself stays free of file I/O.
- `compile` and `build` bundle relatively imported packages into the single Lua output; `build` would otherwise produce an executable that fails at startup.
- No cache: dependencies are recompiled on every run, which avoids invalidating cached output across compiler versions and transitive signature changes.
