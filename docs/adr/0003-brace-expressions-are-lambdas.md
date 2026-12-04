# Brace expressions are lambdas

For issue #44, a brace expression without `->` in expression position is a zero-arg lambda: `val thunk = { "hello" }` binds a function, and so do `{ ... }` in a `val` or `var` initializer, after `return`, as an `if` or `when` result, as a call argument or trailing lambda, before `()` and as a bare statement. Braces delimit a block only as the body of a construct: a named fn, `if`/`else`, `while`, `for`, `handle`, and a `when` or `handle` case body that starts with `{`. A thunk in such a slot needs one more pair of braces (`if c { {1} }`, `c -> {{1}}`) or an explicit arrow (`c -> { -> 1 }`). Empty `{}` in expression position stays an empty record and is an empty block as a case body; `{ name: value }` stays a record, also as a case body.

This is the rule of the bootstrap compiler's grammar and of the language guide ("blocks are lambdas with no arguments"). Before, chicc parsed every brace expression as a block and turned it into a lambda only as a call argument or as the literal last expression of a fn whose declared return type is a function, so `if c { {1} }`, `return {7}` and `val f: () -> int = { 5 }` failed to type-check and `val thunk = { "hello" }` ran immediately.

## Considered Options

- **Type-directed conversion**: keep blocks and turn one into a lambda wherever an expected `() -> T` is known (annotated `val`, declared return type through `if`/`when` branches and `return`). Rejected: the runtime meaning of `{ 1 }` would depend on inference, and `val f = { 1 }` and `val f: () -> int = { 1 }` would behave differently.

## Consequences

A bare `{ ... }` statement is a lambda that is never called, so its body does not run; chicc reports no diagnostic for it.

A block case body ends at its closing brace: `c -> { 1 }()` and `c -> { 1 } + 2` are syntax errors, because what follows `}` starts the next case. The value belongs inside the block (`c -> 1 + 2`, or `x * 10 + 2` as its last line); a record or lambda case body (`c -> { a: 1 }.a`, `c -> { x -> x }(2)`) is an ordinary expression and keeps its operators.
