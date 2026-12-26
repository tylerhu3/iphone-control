# AGENTS.md — ictl-daemon

Exclusive device owner and central state machine. Read root [AGENTS.md](../../AGENTS.md) first.

## Key Modules
- `core.rs` + `core/{conn,locks,dispatch,persist,unlock}.rs`: `Daemon`, `Inner` (6 domain structs), witness-typed state transitions (`ConnectionState`), lock guards (`SelectLock`, `SelectInnerGuard`), request routing (`Daemon::route`), `state.json` persistence (atomic write + `.corrupt` backup on load error).
- `machine.rs` / `supervise.rs` + `supervise/{native,wda,resign,session}.rs`: `DeviceState` transitions, iOS 27+ native prep vs WDA background launch/adopt, 7-day resign, Apple ID session check.
- `switch.rs` / `claim.rs` / `lease.rs` / `admission.rs` / `registry.rs`: Multi-instance device claiming, `SwitchGuard` 8-step handoff, admission `Gate`, `Registry` (`FreshScan` vs `CachedScan`).
- `tools/` + `tools/native/`: Action execution, settle polling (`observe`, `feed_settle`), iOS 27+ AX/HID paths.
- `screen.rs` / `mjpeg.rs` / `bg.rs` / `watchdog.rs` / `eventlog.rs`: Media streaming (`RotationWatcher`, 30s write timeout), `BackgroundTasks` shutdown tiers, 600s OS watchdog thread, async ring-buffered log writer.

## Non-Obvious Invariants
- **Single-threaded `LocalSet`:** Main loop runs on a single-threaded `tokio::task::LocalSet`. Offload all blocking CPU/I/O (signing, image encode/scale, file reads, TLS/token load) to `spawn_blocking`.
- **Strict lock order:** Always acquire `select_latch` before `inner` via `SelectLock`/`SelectInnerGuard`. Release `select_latch` during handoff drain (`drain_for_handoff`) and re-check `generation` after.
- **Lane isolation (`core/dispatch.rs`):**
  - Lock-free: `status`, `devices` (`watch` snapshots), video/task streams.
  - Independent lock: Web Inspector (`iphone_web_*`); release admission `Pass` before interactive `check_scope` wait.
  - `Lane::Apart` (no device lock): app install/uninstall, crash reports.
  - Serial device lock: UI/HID actions (30s queue timeout, cancel on caller disconnect, `biased` shutdown).
- **Graceful shutdown vs abandon:** On daemon shutdown, `task_stream` exits without calling `task.abandon()` so restart marks tasks `interrupted`, not `abandoned`.
- **Tunnel precheck:** Always check `Tunnel::is_closed()` in `ensure_tunnel()` before reusing a cached tunnel.
- **Never hardcode screen dimensions:** Resolve from WDA/AX -> `state.json` per-UDID -> `SCREEN_W`/`SCREEN_H` -> error.

## Scaling Trigger
If `tools/native/` or `supervise/` gains independent protocols or this file exceeds ~150 lines, split into `tools/AGENTS.md` or `supervise/AGENTS.md`.
