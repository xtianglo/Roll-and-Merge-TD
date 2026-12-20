--!strict
--#selene: allow(mixed_table)
-- Root Vide 0.4.1 Mobile Lobby HUD using mobile-safe corner/edge groups:
-- Top-Left (? Guide, Settings) inside TopbarSafeInsets beside Roblox Chat,
-- Top-Right (Spectate, leaving horizontal space on its left for future Wallet HUD),
-- Mid-Left (Units, Classes, Charms), Mid-Right (Clans, Shop, Pass),
-- Bottom-Center (2P / BREACH / 4P), plus centered overlay stack and modals.

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local Theme = require("@game/ReplicatedStorage/Shared/Devkit/Theme")
local HudViewportLayout = require("@game/ReplicatedStorage/Shared/Modules/HudViewportLayout")
local LobbyBuildKit = require("@game/ReplicatedStorage/Shared/Modules/Lobby/LobbyBuildKit")
local LobbyInteractionCatalog =
	require("@game/ReplicatedStorage/Shared/Modules/LobbyInteractionCatalog")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")
local FieldManualModal = require("./FieldManualModal")
local KeywordPopover = require("./KeywordPopover")
local LobbyIconButton = require("./LobbyIconButton")
local LobbyLaunchBanner = require("./LobbyLaunchBanner")
local LobbyPlayDock = require("./LobbyPlayDock")
local LobbyStationPanel = require("./LobbyStationPanel")
local LobbyTopUtilityBar = require("./LobbyTopUtilityBar")
local SettingsModal = require("./SettingsModal")

type LobbyInteractionView = LobbyInteractionCatalog.LobbyInteractionView
type PlayerSettingsData = PlayerSettings.PlayerSettingsData
type SettingsActionSink = PlayerSettings.SettingsActionSink

export type LobbyHudMountMode = "Full" | "HudOnly" | "TopbarOnly"

export type LobbyHudProps = {
	interactionState: () -> LobbyInteractionView,
	viewportScale: () -> number,
	settings: (() -> PlayerSettingsData)?,
	settingsOpen: (() -> boolean)?,
	settingsActions: SettingsActionSink?,
	manualOpen: (() -> boolean)?,
	onToggleManual: (() -> ())?,
	onCloseManual: (() -> ())?,
	mountMode: LobbyHudMountMode?,
	topLeftOffsetX: (() -> number)?,
	onTeleportStation: (string) -> (),
	onTeleportMode: (string) -> (),
	onCloseStation: () -> (),
	onDismissLaunchPad: () -> (),
	onStationAction: (string, string) -> (),
	onTriggerLaunch: (string) -> (),
}

type StationSlot = {
	stationId: string,
	fallbackLabel: string,
	fallbackGlyph: string,
}

local LOBBY = HudViewportLayout.LOBBY
local LOBBY_THEME = Theme.Lobby
local create = Vide.create
local DEFAULT_SETTINGS: PlayerSettingsData = table.freeze(PlayerSettings.createDefault())

local NOOP_SETTINGS_ACTIONS: SettingsActionSink = table.freeze({
	toggleOpen = function() end,
	close = function() end,
	updateSetting = function(_patch: { [string]: any }) end,
	applyPerformancePreset = function(_preset: PlayerSettings.PerformancePreset) end,
	resetTab = function(_tab: PlayerSettings.SettingsTab) end,
	resetAll = function() end,
})

local MID_LEFT_STATIONS: { StationSlot } = {
	{ stationId = "units", fallbackLabel = "Units", fallbackGlyph = "◆" },
	{ stationId = "classes", fallbackLabel = "Classes", fallbackGlyph = "◈" },
	{ stationId = "charms", fallbackLabel = "Charms", fallbackGlyph = "●" },
}

local MID_RIGHT_STATIONS: { StationSlot } = {
	{ stationId = "clan_hall", fallbackLabel = "Clans", fallbackGlyph = "■" },
	{ stationId = "shop", fallbackLabel = "Shop", fallbackGlyph = "$" },
	{ stationId = "battlepass", fallbackLabel = "Pass", fallbackGlyph = "★" },
}

local function resolveStationMeta(stationId: string, fallbackLabel: string): (string, Color3)
	local shortcut = LobbyInteractionCatalog.getShortcutByStationId(stationId)
	if shortcut ~= nil then
		return shortcut.label, LobbyBuildKit.hexColor3(shortcut.accentHex)
	end
	return fallbackLabel, Theme.Colors.Accent
end

local function resolvePadAccent(padId: string, fallback: Color3): Color3
	local pad = LobbyInteractionCatalog.getLaunchPad(padId)
	if pad ~= nil then
		return LobbyBuildKit.hexColor3(pad.accentHex)
	end
	return fallback
end

local function makeStationEdgeButton(
	layoutOrder: number,
	slot: StationSlot,
	activeStationId: () -> string?,
	safeSettings: () -> PlayerSettingsData,
	onTeleportStation: (string) -> ()
): TextButton
	local label, accentColor = resolveStationMeta(slot.stationId, slot.fallbackLabel)
	local stationId = slot.stationId

	return LobbyIconButton({
		name = "StationBtn_" .. stationId,
		layoutOrder = layoutOrder,
		label = label,
		glyph = slot.fallbackGlyph,
		accentColor = accentColor,
		width = LOBBY.SIDE_BUTTON_WIDTH,
		height = LOBBY.SCALED_MIN_TOUCH_PX,
		layout = "Vertical",
		selected = function()
			return activeStationId() == stationId
		end,
		settings = safeSettings,
		onActivated = function()
			onTeleportStation(stationId)
		end,
	})
end

local function LobbyHud(props: LobbyHudProps): Frame
	local localManualOpen = Vide.source(false)
	local localSettingsOpen = Vide.source(false)
	local inspectedKeywordId = Vide.source(nil :: string?)

	local mountMode: LobbyHudMountMode = props.mountMode or "Full"
	local settingsActions: SettingsActionSink = props.settingsActions or NOOP_SETTINGS_ACTIONS

	local function safeSettings(): PlayerSettingsData
		if props.settings ~= nil then
			return props.settings()
		end
		return DEFAULT_SETTINGS
	end

	local function isManualOpen(): boolean
		if props.manualOpen ~= nil then
			return props.manualOpen()
		end
		return localManualOpen()
	end

	local function isSettingsOpen(): boolean
		if props.settingsOpen ~= nil then
			return props.settingsOpen()
		end
		return localSettingsOpen()
	end

	local function closeManual(): ()
		if props.onCloseManual ~= nil then
			props.onCloseManual()
		else
			localManualOpen(false)
		end
	end

	local function closeSettings(): ()
		if props.settingsActions ~= nil then
			props.settingsActions.close()
		else
			localSettingsOpen(false)
		end
	end

	local function toggleManual(): ()
		local opening = not isManualOpen()
		if opening and isSettingsOpen() then
			closeSettings()
		end
		if props.onToggleManual ~= nil then
			props.onToggleManual()
		else
			localManualOpen(opening)
		end
	end

	local function toggleSettings(): ()
		local opening = not isSettingsOpen()
		if opening and isManualOpen() then
			closeManual()
		end
		if props.settingsActions ~= nil then
			props.settingsActions.toggleOpen()
		else
			localSettingsOpen(opening)
		end
	end

	if mountMode == "TopbarOnly" then
		return create("Frame")({
			Name = "LobbyTopbarRoot",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,

			LobbyTopUtilityBar({
				mode = "PillsOnly",
				buttonPx = LOBBY_THEME.TopbarHitPx,
				visualPx = LOBBY_THEME.TopbarVisualPx,
				topLeftAnchorPoint = Vector2.new(0, 1),
				topLeftPosition = UDim2.new(0, LOBBY_THEME.TopbarInsetOffsetX, 1, 0),
				zIndex = 10,
				guideOpen = isManualOpen,
				settingsOpen = isSettingsOpen,
				settings = safeSettings,
				onToggleGuide = toggleManual,
				onToggleSettings = toggleSettings,
			}),
		})
	end

	local activeStationId = Vide.derive(function(): string?
		return props.interactionState().activeStationId
	end)

	local activePadModuleId = Vide.derive(function(): string?
		local padId = props.interactionState().activePadId
		if padId == nil then
			return nil
		end
		local pad = LobbyInteractionCatalog.getLaunchPad(padId)
		return if pad ~= nil then pad.moduleId else nil
	end)

	local function safeScale(): number
		return HudViewportLayout.sanitizeScale(props.viewportScale())
	end

	local function compensatedSize(): UDim2
		local comp = HudViewportLayout.computeCompensatedSize(safeScale())
		return UDim2.fromScale(comp.scaleX, comp.scaleY)
	end

	local function resolvedTopLeftX(): number
		if props.topLeftOffsetX ~= nil then
			return props.topLeftOffsetX()
		end
		return LOBBY.MARGIN
	end

	local _, spectateAccent = resolveStationMeta("command_tablet", "Spectate")
	local accent2p = resolvePadAccent("coop_2p_pod_1", Theme.Colors.Coop2pAccent)
	local accentBreach = resolvePadAccent("mothership_breach_main", Theme.Colors.BreachPrimary)
	local accent4p = resolvePadAccent("coop_4p_squad_a", Theme.Colors.Coop4pAccent)

	return create("Frame")({
		Name = "LobbyHudRoot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,

		create("Frame")({
			Name = "ScaledContent",
			Size = compensatedSize,
			BackgroundTransparency = 1,

			create("UIScale")({
				Scale = safeScale,
			}),

			LobbyTopUtilityBar({
				mode = if mountMode == "Full" then "Full" else "SpectateOnly",
				buttonPx = LOBBY.SCALED_MIN_TOUCH_PX,
				visualPx = LOBBY.SCALED_MIN_TOUCH_PX,
				topLeftAnchorPoint = Vector2.new(0, 0),
				topLeftPosition = function()
					return UDim2.fromOffset(resolvedTopLeftX(), LOBBY.MARGIN)
				end,
				topRightAnchorPoint = Vector2.new(1, 0),
				topRightPosition = UDim2.new(1, -LOBBY.MARGIN, 0, LOBBY.MARGIN),
				zIndex = 10,
				guideOpen = isManualOpen,
				settingsOpen = isSettingsOpen,
				spectateSelected = function()
					return activeStationId() == "command_tablet"
				end,
				spectateAccent = spectateAccent,
				settings = safeSettings,
				onToggleGuide = toggleManual,
				onToggleSettings = toggleSettings,
				onSpectate = function()
					props.onTeleportStation("command_tablet")
				end,
			}),

			create("Frame")({
				Name = "MidLeftStationStack",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, LOBBY.MARGIN, LOBBY.SIDE_STACK_ANCHOR_Y, 0),
				Size = UDim2.fromOffset(LOBBY.SIDE_BUTTON_WIDTH, LOBBY.SIDE_STACK_HEIGHT),
				BackgroundTransparency = 1,
				ZIndex = 10,

				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Left,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, LOBBY.GAP),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),

				makeStationEdgeButton(
					1,
					MID_LEFT_STATIONS[1],
					activeStationId,
					safeSettings,
					props.onTeleportStation
				),
				makeStationEdgeButton(
					2,
					MID_LEFT_STATIONS[2],
					activeStationId,
					safeSettings,
					props.onTeleportStation
				),
				makeStationEdgeButton(
					3,
					MID_LEFT_STATIONS[3],
					activeStationId,
					safeSettings,
					props.onTeleportStation
				),
			}),

			create("Frame")({
				Name = "MidRightStationStack",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -LOBBY.MARGIN, LOBBY.SIDE_STACK_ANCHOR_Y, 0),
				Size = UDim2.fromOffset(LOBBY.SIDE_BUTTON_WIDTH, LOBBY.SIDE_STACK_HEIGHT),
				BackgroundTransparency = 1,
				ZIndex = 10,

				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Right,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, LOBBY.GAP),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),

				makeStationEdgeButton(
					1,
					MID_RIGHT_STATIONS[1],
					activeStationId,
					safeSettings,
					props.onTeleportStation
				),
				makeStationEdgeButton(
					2,
					MID_RIGHT_STATIONS[2],
					activeStationId,
					safeSettings,
					props.onTeleportStation
				),
				makeStationEdgeButton(
					3,
					MID_RIGHT_STATIONS[3],
					activeStationId,
					safeSettings,
					props.onTeleportStation
				),
			}),

			LobbyPlayDock({
				activeModeId = activePadModuleId,
				coop2pAccent = accent2p,
				breachAccent = accentBreach,
				coop4pAccent = accent4p,
				settings = safeSettings,
				anchorPoint = Vector2.new(0.5, 1),
				position = UDim2.new(0.5, 0, 1, -LOBBY.MARGIN),
				zIndex = 10,
				onSelectMode = props.onTeleportMode,
			}),

			create("Frame")({
				Name = "LobbyOverlayStack",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -LOBBY.OVERLAY_BOTTOM_OFFSET),
				Size = UDim2.new(1, -LOBBY.OVERLAY_SIDE_CLEARANCE, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,
				ZIndex = 15,

				create("UISizeConstraint")({
					MaxSize = Vector2.new(LOBBY.OVERLAY_MAX_WIDTH, LOBBY.OVERLAY_MAX_HEIGHT),
				}),

				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Bottom,
					Padding = UDim.new(0, LOBBY.GAP),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),

				LobbyStationPanel({
					interactionState = props.interactionState,
					onCloseStation = props.onCloseStation,
					onStationAction = props.onStationAction,
				}),

				LobbyLaunchBanner({
					interactionState = props.interactionState,
					onTriggerLaunch = props.onTriggerLaunch,
					onDismissLaunchPad = props.onDismissLaunchPad,
				}),
			}),

			Vide.show(isManualOpen, function()
				return FieldManualModal({
					isOpen = isManualOpen,
					settings = safeSettings,
					onClose = closeManual,
					onInspectKeyword = function(kwId: string)
						inspectedKeywordId(kwId)
					end,
				})
			end),

			Vide.show(isSettingsOpen, function()
				return SettingsModal({
					visible = isSettingsOpen,
					settings = safeSettings,
					onClose = closeSettings,
					onUpdateSetting = settingsActions.updateSetting,
					onApplyPreset = settingsActions.applyPerformancePreset,
					onResetTab = settingsActions.resetTab,
					onResetAll = settingsActions.resetAll,
				})
			end),

			Vide.show(function()
				return inspectedKeywordId() ~= nil
			end, function()
				return KeywordPopover({
					keywordId = inspectedKeywordId,
					settings = safeSettings,
					onClose = function()
						inspectedKeywordId(nil)
					end,
					onOpenManual = function()
						if isSettingsOpen() then
							closeSettings()
						end
						if props.onToggleManual ~= nil then
							if not isManualOpen() then
								props.onToggleManual()
							end
						else
							localManualOpen(true)
						end
					end,
				})
			end),
		}),
	})
end

return LobbyHud
