# 03: Mobile-Safe Corner/Edge Lobby HUD Layout, Top-Left Utility Bar & Spectate Button

**What to build:** Reorganize `src/client/UI/LobbyHud.luau` and `src/client/Controllers/LobbyHudController.luau` into the mobile-safe corner/edge layout, replacing the single 7-button bottom `LobbyShortcutBar.luau`.

**Blocked by:** `01`, `02`

**Status:** done

- [x] **Top-Left Utility Bar:** Align `?` Guide (`FieldManualModal`) and `⚙` Settings (`SettingsModal`, wired via `SettingsController` in `LobbyHudController.luau`) cleanly beside the Roblox Chat button using `GuiService:GetGuiInset()` / `TopbarSafeInsets` safe offset; both toggle in-place with no teleport.
- [x] **Top-Right Anchor:** Add a `👁` Spectate button that teleports to `command_tablet`, positioned to leave clean horizontal room to its left for the future Wallet/Currencies bar.
- [x] **Mid-Left Vertical Stack:** Anchor `Units`, `Classes`, `Charms` vertically centered on the left edge (well above the mobile bottom-left thumbstick safe zone), each calling `LobbyTeleport`.
- [x] **Mid-Right Vertical Stack:** Anchor `Clans`, `Shop`, `Pass` vertically centered on the right edge (well above the mobile bottom-right Jump button safe zone), each calling `LobbyTeleport`.
- [x] **Bottom-Center Play Cluster:** Place `[2P]` (smaller left) · `[BREACH]` (larger center CTA) · `[4P]` (smaller right) in the mobile bottom-center safe lane (`>= 48px` hit targets, compact scaled width so thumbstick and Jump never overlap).
- [x] Position `LobbyStationPanel` and `LobbyLaunchBanner` cleanly above the Bottom-Center Play Cluster (or centered modal) with zero sibling overlap under `ZIndexBehavior.Sibling` on phone viewports.
- [x] Update `src/client/UI/LobbyHud.story.luau` and verify framing on mobile (`667×375`, `844×390`) and desktop (`1280×720`, `1920×1080`); `powershell -ExecutionPolicy Bypass -File scripts/verify.ps1` passes.
