This is a Chi language compiler written in Chi itself. 
Chi compiles to Lua internally and uses the native executable with LuaJIT as host runtime environment.
Load chi-language skill.

To compile the compiler:
- `make` or `make chicc.lua` — builds `chicc.lua` with the seed compiler: the release named in `stage0`, downloaded into `.stage0/`. `chicc.lua` is not in git. The compiler sources can use only what the seed compiles; see "Seed" in `docs/agents/release.md`.
- `make test` — run test suite
- `make native` — build native chi binary (requires CHI_HOME set)
- `make verify` — verify fixed-point compilation

The native version is a LuaJIT wrapper with embedded `chicc.lua`.

Rules:

- always use the chi-language skill when working with \*.chi files

To run the compiler after building:

- `./run_chicc.sh` — runs chicc.lua via LuaJIT
- `chi` — runs native binary (if installed with `make install`) 

Use `spec` program with markdown backend for specifications. Run `spec prime` in bash to learn using spec.
Specification is the 'WHAT' and 'WHY'. It also describes how the feature works. It does NOT describe how to build the feature.

After you finish change implementation run `make verify` to verify the self-hosted compiler fixed point before finishing.

A change visible to Chi users (language, diagnostics, CLI, runtime) adds one entry to `## [Unreleased]` in `CHANGELOG.md`, under Changed (existing programs or diagnostics behave differently), Added, Fixed or Removed. Write it like the entries of earlier releases: the behaviour, an example where it helps, the issue link `([#N])` with its `[#N]: <url>` definition at the end of the file. The version stays as it is; it is chosen at release.

## Agent skills

### Issue tracker

Issues are tracked in GitHub Issues (`chi-lang/chicc`) via the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Default canonical labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `docs/agents/triage-labels.md`.

### Releases

Cutting a release (choosing the version, the release PR, the tag): see `docs/agents/release.md`.

### Domain docs

Single-context: root `CONTEXT.md` + `docs/adr/`. See `docs/agents/domain.md`.
