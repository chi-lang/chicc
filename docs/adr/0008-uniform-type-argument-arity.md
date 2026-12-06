# Uniform type-argument arity

For issue #135, every type reference in Chi must pass the exact number of type arguments its target declares: a generic type with too few or too many arguments and a non-generic type with any type-argument brackets (`T[...]` or `T[]`) are compile errors. This rule is uniform across all type positions — annotations, type aliases, `data` fields, `as` casts, and `is` checks (`r is Ok[int]`, `r as Ok[int]`).

Every variant of a generic `data` declaration inherits the full type-parameter list of its parent `data`, even when a variant's own fields do not reference a parameter (`Err[int]` in `data Res[T] = Ok(v: T) | Err(msg: string)`, `Nil[int]` in `data List[T] = Cons(head: T, tail: List[T]) | Nil`). A variant's arity therefore never shifts when its fields change and stays aligned with multi-parameter `data` types (such as `Either[L, R]`) and phantom type parameters.

## Considered Options

- **Allow bare generic names in `is` (optionally or exclusively)**: avoids writing erased type arguments in `r is Ok`, and forbidding arguments after `is` would prevent misleading checks like `r is Ok[string]` under current runtime erasure (ADR 0005). Rejected: it creates an exception to the arity rule, and forbidding arguments after `is` would both reverse ADR 0005's acceptance of `is array[int]` and block the syntax needed if generic type arguments are preserved at runtime later (#180).
- **Infer missing type arguments in `as` from the casted expression's type**: lets `r as Ok` yield `Ok[int]` when `r: Res[int]`. Rejected: `as` is an unchecked cast that must work on `any` and sums like `Res[int] | Res[string]`, where no single argument list can be inferred.
- **Give each variant only the type parameters used by its own fields**: allows bare `Err` and `Nil`. Rejected: makes a variant's arity depend on its fields, diverges from its parent `data` for multi-parameter types (`Right[string]` vs `Either[int, string]`), and conflicts with phantom type parameters (#136).

## Consequences

- Existing `is` checks on generic variants must include type arguments (for example `r is Ok[int]`, `l is Cons[int]`, `l is Nil[int]`).
- Until runtime preservation of generic type arguments is implemented (#180), `is` still erases type arguments at runtime per ADR 0005; requiring full arguments now keeps the surface syntax forward-compatible if erasure is lifted later.
- The standard library's bare `Generator` return type in `std/lang.generator.chi` becomes a compile error when rebuilt with the new compiler and is fixed separately to `Generator[V]` in the stdlib repository (which also compiles on older compilers).
