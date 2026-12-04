# Releases

A tag `v*` runs `.github/workflows/release.yml`, which builds `chicc.lua`, `std.chim` and native `chi` binaries and publishes them as a GitHub Release. Releases are immutable: a published release cannot be changed, so every step before the tag is the only chance to get it right.

## 1. Choose the version

The version follows semver and comes from the categories under `## [Unreleased]` in `CHANGELOG.md`:

| `[Unreleased]` contains | before 1.0 | from 1.0 |
| --- | --- | --- |
| Changed or Removed | minor (0.3.0 → 0.4.0) | major |
| Added, no Changed or Removed | patch (0.3.0 → 0.3.1) | minor |
| Fixed only | patch | patch |

Before choosing, check every commit since the last tag (`git log --first-parent <last tag>..origin/main`) against `[Unreleased]`: a user-visible change without an entry gets one, in the right category. Done when every merged PR is either in `[Unreleased]` or has no effect on Chi users (CI, tests, internal refactoring, docs).

## 2. Release PR

In `CHANGELOG.md`, rename `## [Unreleased]` to `## [X.Y.Z] - YYYY-MM-DD` and add an empty `## [Unreleased]` above it. Every `([#N])` needs a `[#N]: <url>` definition at the end of the file. The compiler takes its version from the tag (`git describe`), so the PR changes nothing else.

## 3. Tag

After the release PR is merged, ask the maintainer before pushing the tag:

```
git fetch origin && git tag vX.Y.Z origin/main && git push origin vX.Y.Z
```

Done when the Release workflow is green and https://github.com/chi-lang/chicc/releases/tag/vX.Y.Z lists `chicc.lua`, `std.chim`, `chi-linux-x86_64.tar.gz`, `chi-macos-arm64.tar.gz` and `SHA256SUMS`.

## Seed

`make` builds `chicc.lua` with the seed: the `chicc.lua` and `std.chim` of the release named in `stage0`. The seed runs on `runtime/` and `run_chicc.lua` of the working tree, so the compiler sources and the runtime can use only what the seed works with. When they need something newer, release it first, then set `stage0` to that release in its own PR.
