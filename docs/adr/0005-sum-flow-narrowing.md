# Sum flow narrowing

For issue #22, flow narrowing applies to all sum types, including primitive sums and sums containing `unit`, rather than only `data` variants. Immutable bindings and function parameters are refined within branches tested by `is`, `== unit`, or `!= unit`. This makes checked optional and sum values usable without repeating an explicit cast.

The false branch excludes alternatives ruled out by the test. Subsequent `when` cases inherit exclusions from earlier cases, so narrowing accumulates along the false branches. Refinements are local to their branches; after the conditional, the binding retains its original type. Only alternatives that the test actually rules out may be excluded.

Refinement follows the distinctions available to runtime `is` checks. If a check cannot distinguish alternatives, the true branch retains every alternative that may pass and the false branch retains every alternative that may fail. In particular, `is array[int]` cannot distinguish `array[int]` from `array[string]`, so it does not narrow their sum to `array[int]`. The same rule applies to indistinguishable structural records, function signatures, and erased generic arguments. This keeps static refinements sound without expanding runtime type inspection in #22.

This does not add exhaustiveness checking, narrowing of mutable bindings or arbitrary expressions, narrowing after early exits, or analysis of compound boolean conditions. Strict sum checking in #46 remains independently implementable, as already agreed in that issue.

An `is` test may target a sum type: it succeeds when the value matches at least one of the target alternatives. Runtime emission must implement that disjunction rather than infer the result from the source and target both being sum types.

An impossible `is` branch remains accepted and its body is checked with the binding's type from before that test, without an additional refinement. The test does not match at runtime. This preserves existing acceptance of impossible type tests without introducing a bottom type or special rules for checking unreachable bodies.
