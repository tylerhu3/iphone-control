#!/usr/bin/env bash
# Offline CI gate mirroring .github/workflows/ci.yml (rust job).
# Usage: ./scripts/check-offline.sh [--fast]
set -euo pipefail

FAST=0
if [[ "${1:-}" == "--fast" ]]; then
  FAST=1
fi

PACKAGES=(
  ictl-types ictl-imaging ictl-ax ictl-fs ictl-ui ictl-l10n ictl-webinspector
  ictl-device ictl-wda ictl-sign ictl-unlock ictl-daemon ictl-mcp ictl-protocol
  ictl-tasks ictl-video ictl-update ictl-viewer iphone-control
)

run_step() {
  echo "==> $1"
  shift
  "$@"
}

run_step "viewer JS unit tests" node --test tests/viewer/*.test.mjs
run_step "regression case catalog" python3 tests/check_regression_cases.py
run_step "Cargo.lock pruned deps" python3 tests/check_cargo_lock.py
run_step "device helper unit tests" python3 -m unittest discover -s tests/device -p 'test_*.py'
run_step "release helper unit tests" python3 packaging/test_release.py

run_step "cargo fmt (workspace crates)" bash -c '
  for p in "$@"; do
    cargo fmt -p "$p" -- --check
  done
' _ "${PACKAGES[@]}"

run_step "clippy (--all-targets --all-features)" cargo clippy --workspace --all-targets --all-features --locked -- -D warnings
run_step "clippy (--all-targets default features)" cargo clippy --workspace --all-targets --locked -- -D warnings
run_step "clippy (--lib --bins default features)" cargo clippy --workspace --lib --bins --locked -- -D warnings

if [[ "$FAST" -eq 0 ]]; then
  run_step "rustdoc (public)" env RUSTDOCFLAGS="-D warnings" cargo doc --workspace --no-deps --all-features --locked
  run_step "rustdoc (private)" env RUSTDOCFLAGS="-D warnings" cargo doc --workspace --no-deps --all-features --locked --document-private-items
fi

run_step "cargo test (--workspace --all-features)" cargo test --workspace --all-features --locked
run_step "terminal PTY tests" python3 tests/terminal.py --binary target/debug/iphone-control --test-dir target/debug/deps

if [[ "$FAST" -eq 0 ]]; then
  run_step "viewer headless Chrome smoke test" node tests/viewer/smoke.mjs --binary target/debug/iphone-control
fi

echo "All offline checks passed."
