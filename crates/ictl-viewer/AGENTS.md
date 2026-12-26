# AGENTS.md — ictl-viewer

HTTP/1.1 control console (`hyper`), SSE `/api/events`, HTTP MCP `/mcp`, video streaming, and built-in AI task runner. Read root [AGENTS.md](../../AGENTS.md) first.

## Key Modules
- `build.rs` + `web/`: Zero-dependency bundler. Replaces `@include <path>` lines in `web/index.html` into `$OUT_DIR/viewer.html`. **Every included file must end with `\n` and cannot nest `@include`.** Scripts share one global scope in `index.html` order.
- `auth.rs` / `lan.rs` / `tls.rs`: Token auth (`v3` 30-day server-validated cookies only; no legacy `v1`/`v2`), `Host`/`Origin`/`Sec-Fetch-Site`/`Content-Type` checks, `--lan` HTTPS first-byte routing + private/Tailscale (`100.64/10`) allowlist.
- `agent.rs`: Spawns isolated Claude Code or Codex (>= 0.160.0) in its own process group (`ictl-fs::procgroup`) with `IPHONE_CONTROL_TASK_TOKEN` and user hooks/tools/memory disabled.
- `stream.rs` / `pipe.rs` / `web/js/video*.js`: Video fallback order: **device HEVC (`/video?src=device`) -> host H.264 (`/video`) -> MJPEG (`/stream`)**. Return `503 Retry-After: 1` (not 404) while encoder probe is running.

## Commands
- Unit tests (Node 22, zero npm deps): `node --test tests/viewer/*.test.mjs`
- Single JS test: `node --test tests/viewer/<file>.test.mjs`
- Headless Chrome CDP smoke test: `node tests/viewer/smoke.mjs --binary target/debug/iphone-control`

## Non-Obvious Conventions
- UI layout, typography, glassmorphism, and 44px touch-target rules live in [DESIGN.md](../../DESIGN.md).
- Keep `web/js/i18n.js` bilingual (CN/EN) and test narrow viewports (320px) + dark/light/reduced-transparency modes for UI changes.
- Actions from the page must carry the target device `UDID` to prevent cross-device misclicks.

## Scaling Trigger
If `web/` grows a build toolchain or this file exceeds ~150 lines, split frontend conventions into `crates/ictl-viewer/web/AGENTS.md`.
