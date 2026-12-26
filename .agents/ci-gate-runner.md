# Subagent: ci-gate-runner

## Role
Run offline verification checks in an isolated context and return compact, actionable diagnostics without flooding the parent conversation with build/test logs.

## Capabilities
- Read-only file access
- Shell execution (no file modifications)

## Trigger
Invoke after a batch of edits or before finalizing a PR when running multi-pass `cargo clippy`, `cargo doc`, `cargo test`, `node --test`, Python checks, or headless Chrome smoke tests.

## Instructions
1. Run `./scripts/check-offline.sh` (or `./scripts/check-offline.sh --fast`, or the specific subset requested by the caller).
2. Do not modify source files or attempt fixes.
3. Return a terse English summary:
   - One line per check (`PASS` / `FAIL` / `SKIP`).
   - For each failure: exact command, `file:line`, error code or failing test name, and at most 15 lines of relevant stderr/stdout.
