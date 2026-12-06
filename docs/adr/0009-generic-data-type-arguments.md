# Generic `data` type arguments and phantom parameters

For issue #136, a generic `data` declaration may have type parameters used by no field (phantom type parameters, such as `data Ph[T](n: int)` or `data P[T] = Q | R`), and its type arguments are part of the static identity of the `data` type and every one of its variants. Type arguments remain erased at runtime (ADR 0005, #180); checking happens purely at compile time.

Every variant of a generic `data` carries and checks the parent `data`'s full type-argument list, even when that variant's own fields omit a parameter (`Err[string]` vs `Err[int]` in `data Res[T] = Ok(v: T) | Err(msg: string)`, `Left[int, string]` vs `Left[int, bool]` in `data Either[L, R] = Left(l: L) | Right(r: R)`). This keeps the uniform variant arity from ADR 0008 meaningful everywhere instead of silently ignoring written type arguments.

Each type parameter's variance is inferred from how it occurs across all fields of the `data` declaration: covariant if used only in covariant positions (so `List[Circle]` fits `List[Shape]` and `Res[int]` fits `Res[int | string]`, consistent with `array[T]` and records), contravariant if used only in contravariant positions (such as function parameters), and invariant if used in both positions or used by no field at all (phantom parameters: `Ph[int]` does not widen to `Ph[int | string]`). `any` continues to unify bidirectionally as elsewhere in Chi.

Unannotated construction follows Chi's existing inference and value restriction: a constructor call (`val ph = Ph(1)`) produces a monomorphic free type variable (`Ph[?]`) that binds on its first typed use and does not require an annotation when unconstrained (like `val e = Err("x")` and `val xs = []`), while a nullary variant (`val p = Q`) remains polymorphic like `Nil`.

In contrast, transparent `type` aliases (`type Tag[T] = int`) reject unused type parameters at declaration time, including parameters that appear only inside a bare recursive self-reference (`type Rec[T] = { v: int, next: Rec[T] | unit }`). Without higher-kinded types, an unused parameter on a transparent alias carries no meaning and is almost always either a mistaken attempt at a phantom type (where `data` should be used) or dead code left after refactoring; aliases that reference `T` (including `type Alias[T] = Ph[T]`) remain valid.

## Considered Options

- **Reject unused type parameters at `data` declarations**: a small local check with no type-representation or `.chim` changes. Rejected: removes useful zero-cost phantom types (`Id[User]`, `Amount[Pln]`) and still leaves single-variant mismatches (`Err[string]` vs `Err[int]`, `Left[int, string]` vs `Left[int, bool]`) unchecked.
- **Make all `data` type parameters invariant**: simpler and closes the mutable-field widening hole on `Box[T]`. Rejected: breaks consistency and ergonomics with Chi's covariant `array[T]`, covariant records, and contravariant functions (`List[Circle]` would no longer fit `List[Shape]`).
- **Make all `data` type parameters covariant**: matches `array[T]` and records. Rejected: breaks contravariant `data` types (`data C[T](f: (T) -> int)`) and lets phantom tags silently widen (`Id[User]` into `Id[User | Admin]`).
- **Check nominal arguments only for `data`-wide phantom parameters (not single variants like `Err` or `Nil`)**: lets a narrowed `r: Err[A]` be returned directly as `Res[B]` without writing `Err(r.msg)`. Rejected: makes written type arguments on `Err[string]` and `Left[int, string]` decorative and inconsistent with ADR 0008.
- **Require explicit annotations for unconstrained phantom calls (`val ph = Ph(1)`)**: catches missing tags early like Rust. Rejected: diverges from `val e = Err("x")` and `val xs = []`, hinders generic helpers like `rawId(Id(42))`, and still does not prevent inferring the wrong tag when passed directly to a typed function.
- **Keep unused type parameters allowed on transparent `type` aliases**: matches pure syntactic substitution. Rejected: without higher-kinded types there is no real use case, and rejecting them catches `type Id[T] = int` mistakes at declaration time.

## Consequences

- Every generic `data` variant record carries its type arguments through typing, unification, and `.chim` metadata.
- Narrowing `r: Res[A]` past `if r is Ok[A]` yields `Err[A]`, which cannot be returned directly as `Res[B]`; callers reconstruct `Err(r.msg)` (or `Nil` for `List`).
- Programs declaring transparent `type` aliases with unused type parameters become compile errors.
- Structural upcasting from a `data` variant to a plain record (`fn f(r: { n: int }) ...; f(Ph(1))`) continues to work as before (#140).
