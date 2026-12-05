# Strings iterate by code point

For issue #96, `for ch in s` iterates a `string` directly, one character per step, where a character is one Unicode code point given as a one-character `string`. `for i, ch in s` adds `i: int`, the character's position counted from 1, so `s.substring(i, i) == ch`. This matches `len` and `substring`, which already count code points, and matches `for i, x in arr`, whose index also starts at 1. `s.codePoints()` stays for iterating the numeric code point values.

## Considered Options

- **Bytes.** Matches Lua's native string model and costs nothing, but splits `"ó"` into two invalid one-byte strings, and a byte offset as `i` would not fit `substring`.
- **Grapheme clusters.** Matches what a reader sees as one character (`"👍🏽"` is one), but needs UAX #29 segmentation with Unicode property tables that neither LuaJIT nor the stdlib has, and those tables must follow new Unicode versions. A separate `s.graphemes()` was considered and dropped for now.
- **A `s.chars()` generator instead of direct iteration.** Rejected so that there is one public form of character iteration.
