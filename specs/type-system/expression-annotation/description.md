---
id: 0c34adc7-981b-4e6d-8bca-e5d608dd5168
title: Expression type annotation
type: product
version: 1
status: draft
created_at: "2026-12-04T16:06:52+01:00"
updated_at: "2026-12-04T16:06:52+01:00"
---
# Expression Type Annotation

## Overview

`(e: T)` states the type of an expression inline. The compiler checks `e`
against `T`, and the whole expression has the type `T`. It is the inline form
of `val x: T = e`.

```chi
effect read[T](): T

handle { (read(): array[int]).size() } with { read() -> resume([1, 2]) }  // 2
([1, 2]: array[string])   // TYPE_MISMATCH
(5: int | unit)           // OK
```

## Behavior

**Syntax.** Only the parenthesized form exists: `(`, an expression, `:`, a
type reference, `)`. The expression is a full expression, so `(a + b: int)`
annotates `a + b`. The type is any type reference allowed after `val x:`,
including function types: `(f: (int) -> int)`. Grouped expressions, record
literals `{ a: 1 }`, typed lambdas `{ x: int -> ... }` and immediately invoked
lambdas parse as before, also when an annotation appears inside them:
`{ a: (read(): array[int]) }` is a record and `{ x: int -> (x: int) }` is a
lambda.

**Checking.** `(e: T)` checks `e` against `T` exactly as `val x: T = e` does:
`T` is the expected type and the type of `e` the actual one. So a value of a
narrower type is accepted (`(5: int | unit)`), and a mismatch is reported as
the same `TYPE_MISMATCH`, at `e`.

**Result type.** The type of `(e: T)` is `T`. Member and method resolution on
the result see `T`, which makes `.size()` above resolve to `std/lang.array`
instead of failing with `AMBIGUOUS_METHOD`.

**Lambdas.** When `e` is a lambda and `T` a function type, the lambda is
typed with `T` as its expected type, as in a `val` with a declared function
type. Its parameters get their types from `T`:
`({ x -> x.size() }: (array[int]) -> int)` compiles.

**Let-generalization.** An annotation is a syntactic value exactly when the
annotated expression is one, so `val f = (e: T)` generalizes like
`val f = e`.

**Effects and code.** The annotation does not change the effects of `e` and
emits no code: the generated Lua is that of `e`.

## Difference from `as`

`e as T` is an unchecked cast: the result has the type `T`, but `e` is not
checked against it. `[1, 2] as array[string]` compiles and fails, if at all,
at run time. Use `(e: T)` to fix a type the compiler can verify, and `as`
only to tell the compiler something it cannot verify, such as the variant of
a sum value after an `is` check.

## Why

A generic call whose type parameter occurs only in its result has no context
to infer it from in the middle of a call chain. Before this feature the only
inline way to fix the type was `as`, which hides type errors, and the only
checked way was an intermediate `val`. Explicit type arguments at call sites
are not supported (see
[No explicit type arguments in calls](../../../docs/adr/0002-no-explicit-type-arguments-in-calls.md));
the expression annotation is the inline replacement.
