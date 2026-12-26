# AGENTS.md — iphone-control

Daemon-centric Rust workspace for controlling real iOS devices (native iOS 27+ AX/HID or WDA on iOS 17–26) via CLI, MCP (stdio/HTTP), and a web console.

## Architecture & Directory Map
- `apps/iphone-control/`: Single CLI binary (`daemon`, `mcp`, `viewer`, `task`, `service`, `setup`, `doctor`, `instance`, optional `debug-cmds`).
- `crates/` (18 workspace crates, layered bottom-up):
  - **Primitives (no internal deps):** `ictl-types`, `ictl-fs`, `ictl-l10n`, `ictl-webinspector`
  - **Domain logic:** `ictl-ui` (AX/WDA element tree), `ictl-imaging` (PNG/JPEG/thumb), `ictl-protocol` (IPC, paths, env registry, multi-instance), `ictl-tasks` (AI task lease/scope/JSONL), `ictl-ax` (iOS 27+ DTX AX), `ictl-sign` (Apple ID/codesign), `ictl-unlock` (passcode state machine)
  - **Device & media:** `ictl-device` (usbmuxd, Bonjour, CoreDevice tunnel, HID, HEVC media), `ictl-wda` (WDA runner/HTTP), `ictl-video` (HEVC/MJPEG/VideoToolbox/ffmpeg)
  - **Control planes:** `ictl-daemon` (exclusive device owner), `ictl-mcp` (MCP stdio + HTTP), `ictl-viewer` (HTTP/1.1 + SSE + embedded web UI), `ictl-update` (Ed25519 self-update + fleet)
- `tests/`: Offline Python/Node checks, PTY tests (`terminal.py`), viewer tests (`tests/viewer/`), real-device harnesses (`tests/device/`).
- `packaging/` & `deploy/`: `.deb`, Homebrew formula, `install.sh`, `env.example`, license allowlist (`packaging/licenses/about.toml`).
- `website/`: VitePress user docs (CN root, EN under `en/`).
- `vendor/`: Vendored Impactor crates (`apple-codesign`, `omnisette`, `plume_core`, `plume_store`). Excluded from workspace lint/test/fmt.
- `docs/`: Deep technical design docs (`architecture.md`, `decisions.md`, `task-control.md`, `dev/regression-cases.md`).

### Scoped Nested Guides & Subagent Specs
- Daemon concurrency, lock ordering, supervision: [crates/ictl-daemon/AGENTS.md](crates/ictl-daemon/AGENTS.md)
- Web console bundler, UI rules, security, tests: [crates/ictl-viewer/AGENTS.md](crates/ictl-viewer/AGENTS.md)
- Device transport, lockdown reuse, HID/tunnel: [crates/ictl-device/AGENTS.md](crates/ictl-device/AGENTS.md)
- Context-isolated subagent specs: [.agents/ci-gate-runner.md](.agents/ci-gate-runner.md), [.agents/regression-auditor.md](.agents/regression-auditor.md)

## Commands (Verified Against `.github/workflows/ci.yml`)
- **All offline CI checks:** `./scripts/check-offline.sh` (`--fast` skips rustdoc & CDP smoke test)
- **Build CLI:** `cargo build --locked -p iphone-control` (add `--features debug-cmds` for `debug` subcommands)
- **Typecheck (MSRV 1.89):** `cargo check --workspace --all-features --locked`
- **All Rust tests (offline):** `ICTL_TEST_REQUIRE_FFMPEG=1 cargo test --workspace --all-features --locked`
- **Single Rust test:** `cargo test --workspace --all-features --locked -- <test_name>`
  - *Gotcha:* Avoid `cargo test -p <crate>`; feature unification can break `plume_store` compilation. Always pass `--workspace`.
- **Ignored video tests (manual):** `cargo test --workspace --all-features --locked -- --ignored --nocapture <name>` (`slow_page_stays_close_to_live`, `measure_recording`)
- **Clippy (all 3 CI passes):**
  - `cargo clippy --workspace --all-targets --all-features --locked -- -D warnings`
  - `cargo clippy --workspace --all-targets --locked -- -D warnings`
  - `cargo clippy --workspace --lib --bins --locked -- -D warnings`
- **Rustdoc (both CI passes):**
  - `RUSTDOCFLAGS="-D warnings" cargo doc --workspace --no-deps --all-features --locked`
  - `RUSTDOCFLAGS="-D warnings" cargo doc --workspace --no-deps --all-features --locked --document-private-items`
- **Format check (workspace crates only, skips `vendor/`):**
  `for p in ictl-types ictl-imaging ictl-ax ictl-fs ictl-ui ictl-l10n ictl-webinspector ictl-device ictl-wda ictl-sign ictl-unlock ictl-daemon ictl-mcp ictl-protocol ictl-tasks ictl-video ictl-update ictl-viewer iphone-control; do cargo fmt -p $p -- --check; done`
- **Viewer unit & CDP smoke tests (Node 22):**
  - `node --test tests/viewer/*.test.mjs`
  - `node tests/viewer/smoke.mjs --binary target/debug/iphone-control`
- **Python offline & PTY checks:**
  - `python3 tests/check_regression_cases.py && python3 tests/check_cargo_lock.py`
  - `python3 -m unittest discover -s tests/device -p 'test_*.py' && python3 packaging/test_release.py`
  - `python3 tests/terminal.py --binary target/debug/iphone-control --test-dir target/debug/deps`
- **Docs site (only when editing `website/` or `Cargo.toml`):**
  `cd website && pnpm install --frozen-lockfile && pnpm run docs:build`
- **Real-device verification (requires connected phone + matching daemon):**
  `.venv/bin/python tests/device/run.py` / `tests/device/scenarios.py` / `tests/device/tasks.py` *(unverified offline; required before merging bug fixes or features)*

## Non-Obvious Conventions
- **Internal language:** Write all new internal code comments, doc comments, dev docs, and commit/PR notes in terse English. Keep user-facing bilingual text strictly inside `ictl-l10n` (`tr!`, `trf!`, `log_tr!`, `log_trf!`, `text!`, `textf!`) and `crates/ictl-viewer/web/js/i18n.js`.
- **Exact dep pinning:** Pin workspace deps with `=x.y.z` in root `Cargo.toml` and keep `Cargo.lock` committed. Do not reintroduce pruned vulnerable deps checked by `tests/check_cargo_lock.py`.
- **Environment variables:** Register every `IPHONE_CONTROL_*` var in `crates/ictl-protocol/src/env.rs` and read via its constant. Update `packaging/env.example` and both `website/guide/configuration.md` + `website/en/guide/configuration.md` (unit-tested). Never rename existing vars.
- **MCP compatibility:** Never break existing MCP tool names, params, or default outputs; add optional fields only. Put machine-readable signals in structured fields (`Outcome`, `Data`, `retry_as_gesture`), not error message wording.
- **Regression catalog:** If you rename a test cited in `docs/dev/regression-cases.md`, update the doc or `check_regression_cases.py` fails. Never delete or `#[ignore]` existing tests to make a change pass.
- **Error types:** Daemon uses `ictl_daemon::error::Result`; CLI uses `anyhow`.
- **TLS crypto provider:** Workspace uses `rustls` with `ring` only (`rustls-no-provider` on `reqwest`); never pull in `aws-lc-rs`.

## Do Not Touch / Boundaries
- **`vendor/`:** Upstream Impactor/apple-codesign code. Do not reformat or refactor; any required patch must preserve original licenses (MPL-2.0/MIT) and be documented in `THIRD_PARTY.md`.
- **Secrets & Apple binaries:** Never commit `data/`, `secrets/`, `*.p12`, `*.mobileprovision`, `*.pem`, `*.ipa`, `.env`, pairing records, or Apple DDIs/frameworks.
- **Release version sync:** Changing `[workspace.package].version` in `Cargo.toml` also requires syncing `server.json`, `.claude-plugin/plugin.json`, `Cargo.lock`, and both `CHANGELOG.md` + `CHANGELOG.zh-CN.md`.
- **No concurrent device owners:** Never run two daemons or `iphone-control debug` against the same phone simultaneously.

## Maintenance & Scaling Rule
Whenever changes affect architecture, commands, or boundaries, propose updates to the relevant `AGENTS.md` and wait for user approval. If any `AGENTS.md` exceeds ~150–200 lines—or a module/domain grows distinct—split it into a scoped `<dir>/AGENTS.md` and link it from its parent.
