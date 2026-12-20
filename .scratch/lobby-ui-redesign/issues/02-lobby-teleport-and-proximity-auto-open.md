# 02: Universal Lobby Teleport & Proximity Auto-Open / `X`-Dismiss Flow

**What to build:** Add server-validated Lobby HUD-to-3D-location teleportation and a unified proximity circle interaction contract (auto-open on enter, free walk-out auto-close, `X` dismiss suppressed until re-entry) across all Launch Pads/Pods and Lobby Stations.

**Blocked by:** None (can start immediately)

**Status:** done

- [x] Add a `LobbyTeleport` client->server reliable event in `blink.blink` (and regenerate `src/shared/Generated/Net/`) carrying a target kind (`Pad` | `Mode` | `Station`) and target id, validated on the server in `src/server/Services/LobbyService.luau` (only allowed while `isPlayerInLobby(player)` with a short anti-spam cooldown).
- [x] Resolve safe teleport `CFrame` dynamically from validated live Studio anchors (`anchors.pads[padId]` and `anchors.prompts[stationId]` parent part + stand-in front offset) so Studio Edit moves/rotations stay synced with zero hardcoded coordinates. For `2P` and `4P` mode shortcuts, pick the best available pod (`coop_2p_pod_1`/`2`, `coop_4p_squad_a`/`b`).
- [x] Extend `src/shared/Modules/LobbyInteractionCatalog.luau` pure-Luau state reducer with `dismissedPadId` and `dismissedStationId` (plus `dismissLaunchPad` / `dismissStation` actions): entering any pod or station proximity circle auto-opens its UI; walking out auto-closes it and clears the dismissal; clicking `X` closes the UI and suppresses auto-reopen while remaining inside the circle until leaving and re-entering (or tapping its HUD teleport button again).
- [x] Update `src/client/Controllers/LobbyInteractionController.luau` to support station proximity auto-open + walk-out auto-close using bound Studio prompt positions/radii at the existing 10 Hz poll rate (`PAD_POLL_INTERVAL_SEC`), never lock character movement while UI is open, and add an `X` dismiss button to `src/client/UI/LobbyLaunchBanner.luau` (matching `src/client/UI/LobbyStationPanel.luau`).
- [x] Add deterministic Lune unit tests in `tests/unit/` covering auto-open, walk-out close, `X` dismiss staying suppressed inside the circle, re-entry reopening, and HUD re-teleport reopening; verify `powershell -ExecutionPolicy Bypass -File scripts/verify.ps1` passes and run a Studio playtest (`0` console errors).
