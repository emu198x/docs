# ZIP 9 compatibility

PR: https://github.com/emu198x/emu198x/pull/2097

Lane: engineering-frontier maintenance.

The dependency update makes ZIP member name decoding fallible. The shared
asset loader still treats `ZipFile::name()` as a string, causing compilation
to fail across native and browser targets.

1. Reproduce with `cargo check --locked -p emu198x-shell` on the PR branch.
2. In `crates/emu198x-shell/src/asset.rs`, map filename decoding failures to
   the existing `AssetLoadError::InvalidZip` and retain owned member names.
   Preserve sorting, root selection and fragment selection.
3. Apply the same API migration to the other workspace callers in
   `crates/emu198x-amiga/src/mcp/tools.rs`,
   `crates/emu198x-dragon/src/script.rs` and
   `crates/format-snk-neo-geo-romset/src/lib.rs`, preserving their existing
   error types. Verify workspace Clippy, affected tests and the browser build.
   Add UTF-8 and CP437 filename coverage and confirm the CP437 test can fail.
   ZIP 9.1.2's decoder currently accepts every byte sequence through UTF-8 or
   CP437, so a filename-decoding error fixture cannot exercise its Result.
4. Commit and push to the existing PR branch; inspect CI results. Restore
   the original main checkout when finished. No temporary worktrees needed.

## Verification

- Reproduced the original six compiler errors before changing the loader.
- All 297 shared shell unit tests passed, including UTF-8 and CP437 names.
- The CP437 regression test rejected a temporary lossy UTF-8 decoder, then
  passed with the ZIP decoder restored.
- Neo Geo ROM-set tests and the Dragon ZIP ROM-loading test passed.
- Workspace Clippy with all targets and warnings denied passed.
- The shared shell and browser crates passed the WebAssembly target check.
- Workspace formatting passed. Code commit: `6839202c8` on PR #2097.
