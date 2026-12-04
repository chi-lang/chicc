---
id: 806b1ba5-1973-4d62-a784-eab5325117d1
title: Relative imports
type: product
version: 1
status: draft
created_at: "2026-12-04T21:06:44+01:00"
updated_at: "2026-12-04T21:06:44+01:00"
---
# Relative Imports

## Overview

A program can import a package from a `.chi` file in the same folder with
`import ./<package>`. Two script files placed in one folder can import each
other without declaring a package.

Absolute imports (`import module/package`) resolve only against the stdlib
and packages already loaded; they never search the disk. Relative imports are
the only way a compilation reads other source files.

## Syntax

```
import ./PACKAGE [as ALIAS] [{ ENTRIES }]
```

`.` stands for the module of the importing file. `PACKAGE`, the alias and the
entry list follow the same rules as in an absolute import; dots are allowed in
`PACKAGE`.

## Resolution

`import ./util` in a file of module `M`, located in folder `F`:

- loads the file `F/util.chi`; dots in the package name do not create
  subfolders (`./lang.array` loads `F/lang.array.chi`),
- names the package `M/util`.

A file without a `package` declaration belongs to `user/default`, so its
module is `user`.

The loaded file either declares exactly `M/util` or declares no package. In
the second case it is compiled as `M/util`. Any other declaration is a
compilation error.

Relative imports inside a loaded file resolve against that file's folder and
module. A package imported relatively by several files is compiled and loaded
once. The REPL and the `eval()` calls of one process share the packages they
import; a program and its `eval()` calls do not: they are separate sessions,
and a path from one cannot be matched to a path from the other (`..`,
symlinks, a different starting folder).

A file run directly (`chi util.chi`) keeps its own declaration, or
`user/default` when it has none. The name derived from an import applies only
to a file loaded through that import.

```
scripts/
  util.chi   # no package declaration; pub fn chars(...)
  main.chi   # no package declaration; import ./util { chars }
```

`chi scripts/main.chi` runs `main.chi` as `user/default` and loads `util.chi`
as `user/util`.

## Starting folder

| Entry point | Folder for `./` in the entry code | Module of the entry code |
|---|---|---|
| `chi FILE`, `chi compile FILE`, `chi build FILE` | folder of `FILE` | from `FILE`'s declaration, `user` without one |
| REPL | current working directory | `user` |
| `eval()` | current working directory | `user` |

## Output

`chi FILE` compiles every relatively imported package from source on each
run. There is no cache of compiled packages.

`chi compile` and `chi build` produce a single Lua program: the relatively
imported packages first, in dependency order, then the program itself. An
executable produced by `chi build` does not need the imported source files at
runtime.

## Errors

Each of these is a compilation error reported at the position of the import
that caused it:

- the file `F/PACKAGE.chi` does not exist or cannot be read,
- the file declares a package other than `M/PACKAGE`,
- relative imports form a cycle,
- one file is reached under two different package names (two importing files
  in the same folder belong to different modules).
- the package name is already taken: by a package that is being compiled and
  imports the file (the program itself included), or by a package loaded
  otherwise, such as the stdlib or a package the program imported when
  `eval()` imports from the working directory.

Compilation errors inside a loaded file are reported with that file's path.

## Non-Goals (v1)

- Searching the disk for absolute imports (`-I`, `CHI_PATH`).
- Packages split across several files; `std/lang.compileModules(files)` keeps
  covering that case with an explicit file list.
- Caching compiled packages between runs.
- Imports from a parent or child folder (`..`, nested modules).

See [Relative imports resolve by file location](../../../docs/adr/0004-relative-imports.md).
