# No explicit type arguments in calls

For issue #28, function calls do not take explicit type arguments: `x[...](...)` always means index `x`, then call the element. Type parameters stay in declarations (`fn f[T](x: T)`, `type Pair[A, B]`, `effect read[T](): T`) and type references (`array[int]`, `Map[K, V]`); at call sites type arguments come from inference or from a type annotation on the binding (`val m: Map[string, int] = emptyMap()`). The `f[T](x)` form was ambiguous with index-then-call (`fs[i](x)` and `id[T](x)` are the same token sequence, and which one it is depends on name resolution the parser does not have), and the compiler discarded the type arguments without checking them, so it only looked like it constrained the call.

## Considered Options

- **Resolve the ambiguity with the symbol table** (as Go does): the parser keeps an ambiguous node and AST conversion decides by whether the name is a value or a type. Rejected: it needs a node that is both an expression and a type and a rule for a name that is both, to keep a syntax that had no effect.
- **Lexical rule** (bracket contents are types only if builtin or capitalized): rejected because it turns a naming convention into grammar, and capitalized values such as `TK_INT` constants would read as types in `handlers[TK_INT](x)`.
- **Distinct syntax for type arguments** (`f::[T](x)`, `f@[T](x)`): rejected for now; nothing needs explicit type arguments today. It remains the way back if they are ever needed, since reusing `f[T](x)` would bring the ambiguity back.

## Consequences

Without context from the surrounding call, a generic call whose type parameter occurs only in the result (e.g. `read().size()`) needs an intermediate annotated `val`; `as` is an unchecked cast and not a substitute. An inline expression annotation `(e: T)` is proposed in #127.
