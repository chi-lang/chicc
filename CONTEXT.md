# Chi Language

## Language

**Implicit unit**:
The `unit` result of a named Chi function whose return type annotation is omitted. It has the same semantics as an explicit `unit` result: return expressions are evaluated, their values are discarded, and the call returns `unit`.

**Relative import**:
An import whose module is `.`, the importing file's module; it names a package stored as `<package>.chi` in the importing file's folder.
_Avoid_: local import, sibling import, file import

**Character**:
One Unicode code point of a `string`, given to Chi code as a one-character `string`. Iteration, indexing, `len` and `substring` count characters, so `"zó"` has two. A multi-code-point grapheme such as `"👍🏽"` is two characters.
_Avoid_: byte, grapheme, char
