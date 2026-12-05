# Strings iterate and index by code point

For issue #96, `for ch in s` iterates a `string` directly, one character per step, where a character is one Unicode code point given as a one-character `string`. `for i, ch in s` adds `i: int`, the character's position counted from 1, so `s.substring(i, i) == ch`. This matches `len` and `substring`, which already count code points, and matches `for i, x in arr`, whose index also starts at 1. `s.codePoints()` stays for iterating the numeric code point values.

For issue #95, `s[i]` reads the character at position `i` by the same count, so inside the string it equals `s.substring(i, i)`. A negative `i` counts from the end, so `s[-1]` is the last character. An index outside the string, including `0`, is a runtime error, while `substring` returns `""` there: an empty string is not a character. #156 gives arrays the same index rules. `s[i] = x` is a compile error, because strings are immutable. Finding a code point position needs a scan of the UTF-8 bytes, so the runtime keeps the byte offsets of recently indexed strings; a loop over `s[i]` must stay linear, not quadratic. `for ch in s` remains the cheapest way to visit every character.

## Considered Options

- **Bytes.** Matches Lua's native string model and costs nothing, but splits `"ó"` into two invalid one-byte strings, and a byte offset as `i` would not fit `substring`.
- **Grapheme clusters.** Matches what a reader sees as one character (`"👍🏽"` is one), but needs UAX #29 segmentation with Unicode property tables that neither LuaJIT nor the stdlib has, and those tables must follow new Unicode versions. A separate `s.graphemes()` was considered and dropped for now.
- **A `s.chars()` generator instead of direct iteration.** Rejected so that there is one public form of character iteration.
- **No string indexing.** `s[i]` as a compile error pointing to `substring(i, i)`. Rejected: its only advantage was avoiding the quadratic cost of a per-index scan, and the offset cache removes that cost.
- **`unit` or `""` for an out-of-range index.** `unit` is what arrays give today, with a type that claims `string`; `""` is what `substring` gives. Both move the failure away from the index that caused it.
