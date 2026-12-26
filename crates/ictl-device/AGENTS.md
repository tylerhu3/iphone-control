# AGENTS.md — ictl-device

Direct iOS communication layer (usbmuxd, Linux Bonjour Wi-Fi, CoreDeviceProxy tunnel, lockdown, DDI, HID, HEVC media). Read root [AGENTS.md](../../AGENTS.md) first.

## Key Modules
- `kept.rs`: Shared 120s hot `Kept::lockdown` and `Kept::springboard` sessions (`KEPT_TRY = 400ms`, `KEPT_SERVICE_TRY = 1s`).
- `discovery.rs` / `watch.rs`: `usbmuxd` `Listen` hotplug stream + Linux Bonjour mDNS Wi-Fi discovery (RFC 8305 Happy Eyeballs, 1.2s stagger, max 4 concurrent, waits for Marco/Polo heartbeat).
- `media.rs`: Single-layer frame-level HEVC `VideoPipeline + Assembler` (RFC 7798), Annex-B + VPS/SPS/PPS injection, RTCP feedback.
- `hid.rs` / `ax.rs` / `ddi.rs` / `apps.rs` / `pasteboard.rs`: HID touch/keys, AX session bridge, DDI mounting, app install, clipboard.

## Non-Obvious Invariants
- **Lockdown 3-way error classification (`kept.rs`):**
  - `KeepAndFail` (locked/dev-mode/invalid-service): keep hot session, fail immediately.
  - `DropAndFail` (identity/pairing/disconnect): drop hot slot, fail immediately.
  - `DropAndRetry` (EOF/SessionInactive/timeout): drop, reconnect once, retry.
  - Never put USB `info` (must work unpaired), `pair`, `set_wifi_connections`, `heartbeat`, `install`, or legacy `ImageMounter` into the hot slot.
- **HID teardown order:** Always stop the media stream before closing the tunnel; otherwise iOS leaves the "being viewed" Dynamic Island indicator stuck and blocks auto-lock.
- **HID orientation safety:** Verify orientation via hot SpringBoard query (~7ms) before normalizing portrait coords (`0..65535`); refuse blind taps if orientation cannot be verified within 30s.
- **Upstream forks:** `idevice` and `jktcp` are pinned to `Derrors/*` forks in root `Cargo.toml`.

## Scaling Trigger
If `media.rs` or `discovery.rs` protocols expand significantly or this file exceeds ~150 lines, split into module-scoped docs.
