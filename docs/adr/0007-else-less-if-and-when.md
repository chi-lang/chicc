# Else-less if and when

For issue #94, an `if` or `when` without `else` stays an expression of type `T | unit`: a missing `else` means "no value" and fits any expected type that admits `unit`, like `Option[T]`. Where the expected type does not admit `unit` and the branches fit it, the error is `MISSING_ELSE` at the `if` or `when` keyword, for example `'when' may be missing an 'else' branch: expected 'int', found 'int | unit'`. This keeps existing programs compiling and fixes the misleading `TYPE_MISMATCH` that pointed at the enclosing function or a case condition.

The diagnostic follows the value only until it is bound with `val` or `var`: `val r = when { ... }` gives `r` the type `int | unit`, and using `r` as `int` is a `TYPE_MISMATCH` at that use. A branch that does not fit the expected type is a `TYPE_MISMATCH` too, because adding an `else` would not fix it.

## Considered Options

- An else-less `if` or `when` in a value position whose expected type is not `unit` is an error by itself, so absence needs an explicit `else -> unit`. Rejected: it breaks programs that use the missing `else` as absence and compile today.
- Keep `TYPE_MISMATCH` with a new text. Rejected: tools and tests match on codes and could not tell a missing `else` from other mismatches.
