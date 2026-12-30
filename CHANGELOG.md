# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- Inside a generic fn, its type parameters are rigid: a type parameter fits only itself and `any`, so a body that treats it as a concrete type is a `TYPE_MISMATCH`. `fn bad[T](x: T): int { (x: int) }`, `fn bad[T](x: T): Box[int] { Box(x) }` and `fn k[T](x: T): string { h(x) }` with `fn h[T](x: T): T` are rejected instead of compiling and failing or misbehaving at runtime. The rule holds in lambdas and nested fns of the body, and a type parameter's value does not escape its fn: storing it in a binding declared outside the fn (`holder.push(x)` with a package-level `var holder = []`) is a `TYPE_MISMATCH`. `is` does not narrow a binding of a type parameter, so `if x is int { x + 1 }` is rejected too; write `(x as int) + 1`. Calls are unaffected: each call still picks its own types ([#141]).
- Type arguments of a generic `data` declaration are part of the static identity of the `data` type and every one of its variants, checked with field-inferred variance: covariant when used only in covariant positions (`List[Circle]` fits `List[Shape]`, `Res[int]` fits `Res[int | string]`), contravariant when used only in contravariant positions (`Consumer[Shape]` fits `Consumer[Circle]`), and invariant when used in both positions or in no field at all (phantom parameters: `data Ph[T](n: int)` and `data P[T] = Q | R` reject `Ph[string]` as `Ph[int]` and `Ph[int]` as `Ph[int | string]` with `TYPE_MISMATCH`). Variants whose own fields omit a parameter (`Err[string]`, `Nil[string]`, `Left[int, string]`) check the parent `data`'s full type arguments, so a narrowed `Err[A]` is not directly assignable to `Res[B]` (reconstruct `Err(r.msg)` instead). Transparent `type` aliases that declare an unused type parameter (including one appearing only in a recursive self-reference, such as `type Tag[T] = int` or `type Rec[T] = { v: int, next: Rec[T] | unit }`) now report `UNUSED_TYPE_PARAMETER` ([#136]).
- Every type reference must pass the exact number of type arguments its target declares: a generic `data` type, variant, `type` alias or `array` with too few or too many arguments, and a non-generic type, primitive or type parameter with any type-argument brackets (`IBox[string]`, `IBox[]`, `int[]`, `T[int]`), are reported as `TYPE_ARITY_ERROR` at the type reference. The rule applies uniformly in annotations, `as` casts and `is` checks, and every variant inherits its parent `data`'s full type-parameter list: `val b: Box = Box(1)`, `r as Ok` and `r is Err` are rejected in favour of `Box[int]`, `r as Ok[int]` and `r is Err[int]` ([#135]).
- An `if` or `when` without `else` whose value does not fit the expected type because of the missing `else` reports `MISSING_ELSE` at the `if` or `when` keyword instead of a `TYPE_MISMATCH` elsewhere: `fn f(x: int): int { if x == 0 { 1 } }` reports `'if' may be missing an 'else' branch: expected 'int', found 'int | unit'`. Such an expression still has type `T | unit`, so it fits a type that admits `unit` ([#94]).
- A field read on a sum compiles only if every variant has the field, and its type is the sum of the variants' field types. An `any` variant has every field. A variant without it, including `unit`, is a `MEMBER_NOT_FOUND` error at the field instead of a runtime error or `unit`: `r.a` on `{ a: int } | unit` or on `{ a: int } | { b: int }` is rejected. Test `r != unit` first to read the field; `is` now also narrows a recursive `data` type, so `if l is Cons { l.head }` compiles for `data IList = Cons(head: int, tail: IList) | Nil`. Likewise indexing a sum, read or write, compiles only if every variant is an array: `a[1]` on `array[int] | float` or `array[int] | unit` is a `TYPE_NOT_INDEXABLE` error, `a[1]` on `array[int] | array[string]` still compiles ([#161]).
- A `data` variant type accepts only values built by its constructor: a plain record is a `TYPE_MISMATCH` (`data X(a: int)` then `val x: X = { a: 1 }`), and variants with the same name from different packages are different types, also for `is` at runtime. A variant is still accepted where a structural record type is expected. Code compiled by an earlier version must be recompiled for `is` to recognise its variants ([#140]).

### Added

- Relative imports: `import ./util { chars }` loads `util.chi` from the importing file's folder as package `<module>/util`, where `<module>` is the importing file's module (`user` for a file without a `package` declaration). The loaded file declares that package or none. `chi FILE`, `chi compile` and `chi build` resolve `./` against the input file's folder, the REPL and `eval()` against the current working directory. `chi compile` and `chi build` bundle the imported packages into their output, so it runs without the imported sources. A missing file, a different `package` declaration, a cycle, one file imported under two package names and a package name that is already taken (by an importing package, the stdlib, or the program when `eval()` imports the same name) are reported at the import as `RELATIVE_IMPORT_*` errors, and errors inside an imported file are prefixed with its path ([#100]).
- `for ch in s` iterates a string by character, one Unicode code point as a one-character `string` per step, and `for i, ch in s` adds the 1-based character position, so `s.substring(i, i) == ch`: `for ch in "zó"` yields `"z"` and `"ó"` ([#96]).
- `s[i]` reads the character at position `i` of a string, counted in code points from 1 like `len` and `substring`: `"zażółć"[3]` is `"ż"`. A negative `i` counts from the end (`"abc"[-1]` is `"c"`); any other index outside the string, including `0`, is a runtime error naming the index and the string's length. A loop that indexes one or two strings takes linear time. `s[i] = x` on a string, and indexing a value that is neither an array, a string nor `any`, report `TYPE_NOT_INDEXABLE` (`Type 'int' cannot be indexed`) instead of a reversed `TYPE_MISMATCH` ([#95]).

### Fixed

- `run_chicc.sh` reports a single error line when `std.chim` is a directory or loads without defining the standard library ([#123]).
- A program importing two packages whose names differ only by `.` and `_`, such as `./a.b` and `./a_b`, calls each package's own functions; before, both imports reached the same package ([#147]).
- Type arguments of a generic `type` alias or `data` type are substituted simultaneously, so a fn type parameter named like a parameter of that type is no longer rewritten: with `type Pair[A, B] = { first: A, second: B }`, `fn f[B](p: Pair[B, string]): B { p.first }` returns `int` for `f({ first: 1, second: "s" })` instead of failing with `TYPE_MISMATCH` ([#134]).
- `chi build -o PATH` makes the output executable for any path, including one with `'`, a space, `$`, `;` or a leading `-`, and never passes the path to a shell. When the output cannot be made executable, it prints `Error: cannot make PATH executable: <reason>` and exits with 1 instead of printing `Built:` ([#150]).
- A lambda or array literal gets its expected type wherever that type is known, not only in `val x: T = ...`: in a `return` value, an `if`/`when` branch, a call argument, a default value, an assignment, an array value or a record field, also through a sum with one array or fn branch and a generic alias. `fn g(): array[X | Y] { [X(1), Y(2, 3)] }` no longer fails with `Expected type is 'X' but got 'Y'`. A generic array alias takes its type argument (`val o: Arr[int] = ["s"]` is a `TYPE_MISMATCH`), and a mismatched `return` names both types instead of `'fn' but got 'fn'` ([#133]).
- Assigning another package's `pub var` works through a package alias, `import ./st as s` then `s.n = 7`, instead of failing with an internal error, and assigning a `pub val` or `pub fn` that way reports `CANNOT_CHANGE_IMMUTABLE` like the name-imported form. A file or REPL line whose only use of a package is an assignment to its variable (`n = 5`) no longer fails at runtime with `attempt to index global`. A top-level `val`, `var`, `fn`, `effect` or `data` constructor named like a package alias imported in the same file is a `DUPLICATE_NAME` error at the declaration, for example `var m = { pi: 0.0 }` after `import std/math as m`, where `m.pi = 1.0` used to write the variable and `m.pi` read the package. Locals and parameters still shadow an alias ([#148]).
- A runtime error in a function of an imported package reports that package's Chi source line instead of the generated Lua line, also when another package or a REPL line calls it and in `chi build` executables: `Runtime error: dep.chi:7: attempt to call local 'f' (a nil value)` instead of `dep.chi:4:` ([#149]).
- A fn nested in a generic fn can name the enclosing fn's type parameters in its signature and body: inside `fn g[T](x: T): array[T]`, `fn pair(y: T): array[T] { [y, x] }` compiles instead of failing with `UNKNOWN_TYPE`. They stay rigid there, and a type parameter that the nested fn declares itself shadows an enclosing one of the same name ([#188]).
- A generic fn declared in a lambda, a `when` case, a `handle` body or any other block of a value (`val f = { ... }`, a default value, a `~>`) can be called at two types, like one declared directly in a named fn's body: `val f = { fn id[T](x: T): T { x } "${id(1)}${id("a")}" }` no longer fails with `TYPE_MISMATCH` ([#189]).

## [0.3.0] - 2026-12-04

### Changed

- A brace expression without `->` in expression position is a zero-arg lambda: `val thunk = { "hello" }` binds a function and a bare `{ println("x") }` statement no longer runs. `{}` stays an empty record, and `{ name: value }` stays a record. Braces are a block only as the body of a named `fn`, `if`/`else`, `while`, `for`, `handle`, and a `when` or `handle` case that starts with `{`. A block case body ends at its closing brace, so `c -> { 1 } + 2` is a syntax error, and `c -> {}` is `unit` instead of an empty record ([#44]).
- Calls no longer take explicit type arguments: `x[...](...)` always indexes `x` and calls the element, so `fs[i](10)` calls the `i`-th function and `id[int](5)` is an `UNRECOGNIZED_NAME` error ([#28]).
- Unary minus applies to the whole postfix expression: `-xs[1]`, `-rec.a` and `-f(3)` negate the element, field or result, and `-3.toString()` means `-(3.toString())` ([#126]).
- A named function without a return type annotation returns `unit`: its final expression or `return value` is evaluated and its value discarded. `fn one() { 1 }` used to return `1`, so `val x: int = one()` is now a `TYPE_MISMATCH`, and `return value` in such a function no longer fails with `TYPE_MISMATCH` ([#85]).
- `unit` and sums no longer pass for other types: a `T | unit` or any sum is a `TYPE_MISMATCH` where only one of its alternatives is accepted, a function returning a value cannot be used where a `unit`-returning function is expected (a lambda with an expected `unit` result discards its value), `unit` or another non-function value where a function is expected reports `TYPE_MISMATCH` instead of `NOT_A_FUNCTION`, and assigning to a record field checks the value against the field type (`r.name = 1` is a `TYPE_MISMATCH`) ([#46]).
- A member read without a call (`r.len`) reads the field; only a called member access (`r.len()`) resolves through UFCS. On an `any` or `var` receiver the read is a dynamic field access, and on a concrete type without that field it is a `MEMBER_NOT_FOUND` error, e.g. `val f = "abc".len` ([#76]).
- A UFCS call that fits an outer local function shadowed by a non-fitting inner local of the same name is a `SHADOWED_NAME` error instead of calling a package function of that name ([#75]).
- `data` variants are compared by name: a variant of one `data` type is no longer accepted where a same-shaped variant of another is expected (`f(B(7))` for `fn f(a: A)`) ([#32]).

### Added

- Flow narrowing: inside `if` and `when` branches, an immutable binding tested with `is`, `== unit` or `!= unit` has the narrowed type, and `when` cases accumulate the exclusions of earlier cases ([#22]).
- Checked type annotation of an expression, `(e: T)`: `e` is checked against `T` like in `val x: T = e`, a lambda inside gets `T` as its expected type, and the expression has type `T`. `e as T` stays an unchecked cast ([#127]).
- Adjacent named `fn` declarations in one scope can call each other, at package level and inside blocks ([#74]).
- A `data` type can refer to itself in its constructor fields ([#23]).
- Generic `data` declarations, `data Box[T](value: T)` and `data List[T] = Cons(head: T, tail: List[T]) | Nil`. Constructors are instantiated at each use, and `Box[int]` in annotations checks its type arguments ([#32]).
- Parentheses group type expressions, so function and sum types can be nested inside other type expressions ([#15]).
- An expression can continue on the next line when that line starts with `.` ([#91]).
- Runtime errors in the compiled file report the Chi source line, when running a file and in standalone builds ([#1]).

### Fixed

- An argument containing a weave (`println(5 ~> inc(_))`) passes its value instead of a function ([#44]).
- An array literal in an annotated declaration is checked against the declared element type, so `val a: array[X | Y] = [X(1), Y(2)]` compiles ([#32]).
- A function parameter without a type annotation is reported once, at the parameter, instead of causing a cascade of parse errors ([#17]).
- An `else`-less `if` in a `when` branch no longer takes the `when`'s `else ->` case as its own `else` ([#70]).
- A user variable named `args` or starting with `chi_` no longer clashes with names used by the generated Lua ([#69]).
- A call reads its callee, and `a[i] = v` and `r.x = v` read their target, before the arguments or the value are evaluated ([#71]).
- Recursive type aliases of different periods unify in linear time instead of exponential ([#72]).
- A generic named `fn` declared inside a function can call itself at a different type ([#73]).
- Top-level names that are Lua builtins or keywords (`next`, `until`) are visible to importing packages and to later REPL lines ([#79]).
- A package-level `val xs = []` used at conflicting types in top-level code and in functions is a `TYPE_MISMATCH` instead of a runtime failure ([#80]).
- A UFCS call on a receiver of a recursive type finds the functions of the package that defines the type ([#81]).
- A `pub effect` can be imported from another module ([#82]).
- `run_chicc.sh` reports a missing or broken `std.chim` in one line instead of a Lua traceback ([#86]).
- A crash in the code generator is reported as `INTERNAL_ERROR` when running, compiling, in `eval` and in the REPL, and no longer ends the REPL session ([#87]).
- A lambda argument is typed after the arguments to its left, so its parameters get their concrete type, e.g. in `xs.map { it.toInt() }` ([#92]).
- User programs no longer see the compiler's entry points (`cliMain`, `compileToLua` and others) as globals ([#114]).
- A runtime error raised inside an effect handler reports the Chi location without a `chi_runtime.lua` prefix ([#117]).

## [0.2.0] - 2026-10-11

### Changed

- Identifiers must start with a letter: `_x` is no longer a valid name, a standalone `_` is only the weave placeholder and an error anywhere else, and `$_x` in a string is literal text ([#24]).
- `if`, `else`, `while` and `when` bodies open their own scope, so a `val` declared inside is not visible after the block ([#34]).
- Only a `val` initialized with a function, a variable or a literal is polymorphic; any other `val` and every `var` has a single type (value restriction) ([#49]).
- Function parameter types are checked contravariantly: a callback may expect a record with fewer fields than the caller passes, but not one with more ([#47]).
- Calling a value that is not a function reports `NOT_A_FUNCTION` instead of `TYPE_MISMATCH` ([#47]).
- An assignment can no longer be used as an argument, an array element or an operand (`f(r.a = 5)`, `[r.a = 5]`, `2 * r.a = 5`), and `=` or a compound assignment whose left side is not a variable, field or index is a syntax error ([#30]).
- Reassigning a function parameter or a `val` declared inside a function is a `CANNOT_CHANGE_IMMUTABLE` error ([#37]).
- Calling a function with fewer arguments than its parameters without defaults is a `FUNCTION_ARITY_ERROR`; the missing arguments used to be passed as `unit` ([#39]).
- An aliased type import (`import p { Option as Opt }`) makes only the alias visible, not the original type name ([#41]).
- An unknown type name in an annotation is an `UNKNOWN_TYPE` compile error instead of a printed warning that turned the type into `any` ([#42]).
- Mutually recursive `type` and `data` declarations are reported as `UNSUPPORTED_FEATURE` instead of compiling with the referenced type replaced by `any` ([#42]).
- An import of a missing package reports `PACKAGE_NOT_FOUND` once per import instead of `UNRECOGNIZED_NAME` for every imported name and each of its uses ([#65]).
- Float literals keep full double precision instead of being rounded to 14 significant digits, and a literal beyond the double range evaluates to infinity ([#43]).
- The REPL prints values in the specified format: named functions with parameter names, anonymous functions with their type, whole floats as `4.0`, record fields in source order and variants as `Ctor(field: value)` ([#64]).
- Compiler diagnostics and CLI errors go to stderr instead of stdout, and `chi compile` with more than one input file is an error ([#60]).
- `chi build` parses its arguments like `chi compile`: `-o`/`--output` is honored before or after the input, and a non-`.chi` input, a missing input or a missing option value is an error with exit code 1 ([#61]).
- The native `chi` runs on its embedded standard library and no longer reads `$CHI_HOME/lib/std.chim`; when the standard library must be loaded from `CHI_HOME` and is missing or broken, `compile`, `repl` and running a file exit with code 1 ([#62]).

### Added

- Newlines are allowed right after `${` and before the closing `}` of a string interpolation ([#25]).
- Compiler crashes are reported with the `INTERNAL_ERROR` code, so they can be told apart from errors in user code ([#31]).

### Fixed

- Weave templates can use the `_` placeholder, e.g. `"hello" ~> toUpper(_)` ([#24]).
- Comments inside `${...}` string interpolation are skipped instead of causing a syntax error ([#25]).
- A NUL byte no longer silently ends the source file, string literals with multibyte characters or `\0` followed by a digit keep their value, and error columns count characters instead of bytes ([#26]).
- A nested `if`, `when` or `while` inside a condition no longer makes the outer body parse as a trailing lambda, and a `when` `else ->` branch accepts a trailing lambda ([#27]).
- A line starting with `-`, `(`, `[` or `{` after an `if` without `else` is no longer joined to the `if` as an operator continuation ([#29]).
- Incomplete code at the end of a file reports a single "unexpected end of file" error instead of a parser crash ([#31]).
- The REPL prints a parse error once instead of twice ([#20]).
- Diagnostics name tokens and types as they are written in source instead of internal token kinds and type tags, and a type error in an array element points at that element ([#33]).
- A `val` declared in a top-level `for` body or an effect handler case is read back correctly and no longer overwrites a top-level `val` of the same name ([#35]).
- A package used only in a default argument value is loaded at runtime, and unknown names in default values and in `for` state and init expressions are reported with a position ([#36]).
- A function-local `var` can be reassigned even when a top-level `val` has the same name ([#37]).
- An early `return` inside a function-typed `val` initializer that is not a lambda returns from the enclosing function instead of failing with `TYPE_MISMATCH` ([#38]).
- Nested functions can use their own default arguments, a local lambda no longer takes the defaults of a same-named top-level function, and the string literal `"@"` is no longer dropped from call arguments ([#39]).
- User programs no longer see the compiler's own functions and packages, both under `run_chicc.sh` and under the native `chi` ([#40], [#68]).
- A field access on a local named like a package alias reads the local, and `handle ... with` cases find a top-level effect even when a local has the same name ([#41]).
- A `data` field or `type` alias that refers to a type declared later in the file, or a `type` alias that refers to a `data` type, is checked against that type instead of `any` ([#42]).
- Very large and very small float literals no longer produce invalid Lua ([#43]).
- Nullary `data` variants such as `None` are values of their data type instead of zero-argument functions ([#45]).
- Recursive generic types are compared with their type arguments, so `Box[string]` no longer passes for `Box[int]`, and structurally equal recursive aliases no longer hang the compiler ([#48]).
- A local declaration no longer generalizes type variables of the enclosing scope, so one value cannot be used at two incompatible types ([#49]).
- A UFCS call on a function-local lambda (`5.dbl()`) calls the local, also from a nested lambda ([#50]).
- An instantiated generic named record type (`Box[int]`) keeps its type arguments when imported from another package ([#52]).
- Field access on a sum of records is typed from every variant that declares the field, not only the first one ([#53]).
- `for` over a generator accepts a function annotated as `T | unit` ([#55]).
- Loops whose body uses `continue`, `break` or `return` compile to valid Lua, in files and in the REPL ([#56]).
- `&&` and `||` short-circuit, and operands are evaluated left to right ([#57]).
- Long functions no longer hit Lua's 200-locals limit, and compiler temporaries no longer overwrite user variables such as `tmp0` ([#58]).
- Record fields named like Lua builtins (`pairs`, `next`) are stored under their own name, so printing, iteration and Lua interop see the real field name ([#59]).
- An unreadable input file or an unwritable output path reports an error and exits with code 1 instead of a Lua traceback ([#60]).
- The REPL keeps `data` and `type` declarations and the `Option` type across lines, and a later definition shadows an earlier import ([#63]).
- A rejected `data` declaration no longer hides the other `data` declarations in the file or causes `UNRECOGNIZED_NAME` errors for its constructors ([#65]).
- A named `fn` declared inside a function or block can call itself ([#66]).
- A generic function called with UFCS from another function of the same package gets fresh type parameters, so they no longer leak into the caller's type ([#67]).

## [0.1.0]

Initial self-hosted release.

[#1]: https://github.com/chi-lang/chicc/issues/1
[#15]: https://github.com/chi-lang/chicc/issues/15
[#17]: https://github.com/chi-lang/chicc/issues/17
[#20]: https://github.com/chi-lang/chicc/issues/20
[#22]: https://github.com/chi-lang/chicc/issues/22
[#23]: https://github.com/chi-lang/chicc/issues/23
[#24]: https://github.com/chi-lang/chicc/issues/24
[#25]: https://github.com/chi-lang/chicc/issues/25
[#26]: https://github.com/chi-lang/chicc/issues/26
[#27]: https://github.com/chi-lang/chicc/issues/27
[#28]: https://github.com/chi-lang/chicc/issues/28
[#29]: https://github.com/chi-lang/chicc/issues/29
[#30]: https://github.com/chi-lang/chicc/issues/30
[#31]: https://github.com/chi-lang/chicc/issues/31
[#32]: https://github.com/chi-lang/chicc/issues/32
[#33]: https://github.com/chi-lang/chicc/issues/33
[#34]: https://github.com/chi-lang/chicc/issues/34
[#35]: https://github.com/chi-lang/chicc/issues/35
[#36]: https://github.com/chi-lang/chicc/issues/36
[#37]: https://github.com/chi-lang/chicc/issues/37
[#38]: https://github.com/chi-lang/chicc/issues/38
[#39]: https://github.com/chi-lang/chicc/issues/39
[#40]: https://github.com/chi-lang/chicc/issues/40
[#41]: https://github.com/chi-lang/chicc/issues/41
[#42]: https://github.com/chi-lang/chicc/issues/42
[#43]: https://github.com/chi-lang/chicc/issues/43
[#44]: https://github.com/chi-lang/chicc/issues/44
[#45]: https://github.com/chi-lang/chicc/issues/45
[#46]: https://github.com/chi-lang/chicc/issues/46
[#47]: https://github.com/chi-lang/chicc/issues/47
[#48]: https://github.com/chi-lang/chicc/issues/48
[#49]: https://github.com/chi-lang/chicc/issues/49
[#50]: https://github.com/chi-lang/chicc/issues/50
[#52]: https://github.com/chi-lang/chicc/issues/52
[#53]: https://github.com/chi-lang/chicc/issues/53
[#55]: https://github.com/chi-lang/chicc/issues/55
[#56]: https://github.com/chi-lang/chicc/issues/56
[#57]: https://github.com/chi-lang/chicc/issues/57
[#58]: https://github.com/chi-lang/chicc/issues/58
[#59]: https://github.com/chi-lang/chicc/issues/59
[#60]: https://github.com/chi-lang/chicc/issues/60
[#61]: https://github.com/chi-lang/chicc/issues/61
[#62]: https://github.com/chi-lang/chicc/issues/62
[#63]: https://github.com/chi-lang/chicc/issues/63
[#64]: https://github.com/chi-lang/chicc/issues/64
[#65]: https://github.com/chi-lang/chicc/issues/65
[#66]: https://github.com/chi-lang/chicc/issues/66
[#67]: https://github.com/chi-lang/chicc/issues/67
[#68]: https://github.com/chi-lang/chicc/issues/68
[#69]: https://github.com/chi-lang/chicc/issues/69
[#70]: https://github.com/chi-lang/chicc/issues/70
[#71]: https://github.com/chi-lang/chicc/issues/71
[#72]: https://github.com/chi-lang/chicc/issues/72
[#73]: https://github.com/chi-lang/chicc/issues/73
[#74]: https://github.com/chi-lang/chicc/issues/74
[#75]: https://github.com/chi-lang/chicc/issues/75
[#76]: https://github.com/chi-lang/chicc/issues/76
[#79]: https://github.com/chi-lang/chicc/issues/79
[#80]: https://github.com/chi-lang/chicc/issues/80
[#81]: https://github.com/chi-lang/chicc/issues/81
[#82]: https://github.com/chi-lang/chicc/issues/82
[#85]: https://github.com/chi-lang/chicc/issues/85
[#86]: https://github.com/chi-lang/chicc/issues/86
[#87]: https://github.com/chi-lang/chicc/issues/87
[#91]: https://github.com/chi-lang/chicc/issues/91
[#92]: https://github.com/chi-lang/chicc/issues/92
[#94]: https://github.com/chi-lang/chicc/issues/94
[#95]: https://github.com/chi-lang/chicc/issues/95
[#96]: https://github.com/chi-lang/chicc/issues/96
[#100]: https://github.com/chi-lang/chicc/issues/100
[#114]: https://github.com/chi-lang/chicc/pull/114
[#117]: https://github.com/chi-lang/chicc/issues/117
[#123]: https://github.com/chi-lang/chicc/issues/123
[#126]: https://github.com/chi-lang/chicc/issues/126
[#127]: https://github.com/chi-lang/chicc/issues/127
[#133]: https://github.com/chi-lang/chicc/issues/133
[#134]: https://github.com/chi-lang/chicc/issues/134
[#135]: https://github.com/chi-lang/chicc/issues/135
[#136]: https://github.com/chi-lang/chicc/issues/136
[#140]: https://github.com/chi-lang/chicc/issues/140
[#141]: https://github.com/chi-lang/chicc/issues/141
[#147]: https://github.com/chi-lang/chicc/issues/147
[#148]: https://github.com/chi-lang/chicc/issues/148
[#149]: https://github.com/chi-lang/chicc/issues/149
[#150]: https://github.com/chi-lang/chicc/issues/150
[#161]: https://github.com/chi-lang/chicc/issues/161
[#188]: https://github.com/chi-lang/chicc/issues/188
[#189]: https://github.com/chi-lang/chicc/issues/189
