# 04: Dedicated Reusable `LobbyIconButton`, `LobbyPlayDock` & `LobbyTopUtilityBar` Components

**What to build:** Replace plain box+text buttons with dedicated, stylized Vide 0.4.1 tactical HUD button components and companion `*.story.luau` previews.

**Blocked by:** `03`

**Status:** done

- [x] Build `src/client/UI/LobbyIconButton.luau` (+ `LobbyIconButton.story.luau`): beveled/layered tactical frame, `UIGradient`, station-accent `UIStroke`, dedicated `ImageLabel` icon slot (with clean glyph fallback before Ticket `05` assets land), compact 1-word label, hover/press scale/color feedback (respecting `PlayerSettings.reducedMotion`), and optional notification dot badge.
- [x] Build `src/client/UI/LobbyPlayDock.luau` (+ `LobbyPlayDock.story.luau`): hero bottom-center play bar featuring the oversized ember-red `BREACH` CTA (emblem/mini-banner slot + strong glow accent) flanked by compact sky-blue `2P` and amber `4P` squad buttons.
- [x] Build `src/client/UI/LobbyTopUtilityBar.luau` (+ `LobbyTopUtilityBar.story.luau`): native-feeling circular/pill `?` Guide and `⚙` Settings controls + Top-Right `👁` Spectate control.
- [x] Add any new design tokens to `src/shared/Devkit/Theme.luau` (zero magic numbers) and wire `PlayerSettings` High Contrast, Large Text, and Reduced Motion support; `powershell -ExecutionPolicy Bypass -File scripts/verify.ps1` passes.
