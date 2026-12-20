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
local LobbyLaunchBanner = require("./LobbyLaunchBanner")
local LobbyStationPanel = require("./LobbyStationPanel")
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
}

local LOBBY = HudViewportLayout.LOBBY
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
	{ stationId = "units", fallbackLabel = "Units" },
	{ stationId = "classes", fallbackLabel = "Classes" },
	{ stationId = "charms", fallbackLabel = "Charms" },
}

local MID_RIGHT_STATIONS: { StationSlot } = {
	{ stationId = "clan_hall", fallbackLabel = "Clans" },
	{ stationId = "shop", fallbackLabel = "Shop" },
	{ stationId = "battlepass", fallbackLabel = "Pass" },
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

local TOPBAR_VISUAL_PX = 44

local function buildGearIcon(iconColor: () -> Color3): Frame
	local children: { any } = {
		Name = "GearIcon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(20, 20),
		BackgroundTransparency = 1,

		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(11, 11),
			BackgroundTransparency = 1,

			create("UICorner")({
				CornerRadius = UDim.new(0.5, 0),
			}),

			create("UIStroke")({
				Color = iconColor,
				Thickness = 2.2,
			}),
		}),
	}

	local toothCount = 8
	local toothRadius = 7.6
	for i = 0, toothCount - 1 do
		local angleDeg = i * (360 / toothCount)
		local angleRad = math.rad(angleDeg)
		local tx = math.cos(angleRad) * toothRadius
		local ty = math.sin(angleRad) * toothRadius
		table.insert(
			children,
			create("Frame")({
				Name = "Tooth_" .. tostring(i + 1),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, tx, 0.5, ty),
				Size = UDim2.fromOffset(4.5, 2.8),
				Rotation = angleDeg,
				BackgroundColor3 = iconColor,
				BorderSizePixel = 0,

				create("UICorner")({
					CornerRadius = UDim.new(0, 1),
				}),
			})
		)
	end

	return create("Frame")(children)
end

local function makeUtilityPillButton(
	name: string,
	layoutOrder: number,
	iconKind: "guide" | "settings",
	buttonPx: number,
	visualPx: number,
	isActive: () -> boolean,
	safeSettings: () -> PlayerSettingsData,
	onActivated: () -> ()
): TextButton
	local hovered = Vide.source(false)

	local function iconColor(): Color3
		return if isActive() then Theme.Colors.Background else Theme.Colors.TopbarIcon
	end

	return create("TextButton")({
		Name = name,
		LayoutOrder = layoutOrder,
		Size = UDim2.fromOffset(buttonPx, buttonPx),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		AutoButtonColor = false,
		Text = "",
		Activated = onActivated,
		MouseEnter = function()
			hovered(true)
		end,
		MouseLeave = function()
			hovered(false)
		end,

		create("Frame")({
			Name = "Pill",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(visualPx, visualPx),
			BackgroundColor3 = function()
				if isActive() then
					return Theme.Colors.Accent
				end
				return if hovered() then Theme.Colors.TopbarPillHover else Theme.Colors.TopbarPill
			end,
			BackgroundTransparency = function()
				return if isActive() then 0.06 else 0.08
			end,
			BorderSizePixel = 0,

			create("UICorner")({
				CornerRadius = UDim.new(0.5, 0),
			}),

			create("UIStroke")({
				Color = Theme.Colors.TextPrimary,
				Thickness = function()
					return if isActive() or safeSettings().highContrastText then 2 else 0
				end,
				Transparency = function()
					return if isActive() or safeSettings().highContrastText then 0 else 1
				end,
			}),

			if iconKind == "guide"
				then create("TextLabel")({
					Name = "GuideGlyph",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Font = Theme.Typography.HeadingFont,
					TextSize = function()
						return Theme.Typography.TitleSize
							+ PlayerSettings.getTextSizeDelta(safeSettings())
					end,
					TextColor3 = iconColor,
					Text = "?",
				})
				else buildGearIcon(iconColor),
		}),
	})
end

local function buildTopLeftUtilityBar(
	buttonPx: number,
	isManualOpen: () -> boolean,
	isSettingsOpen: () -> boolean,
	onToggleManual: () -> (),
	onToggleSettings: () -> (),
	safeSettings: () -> PlayerSettingsData,
	anchorPoint: Vector2,
	position: UDim2 | (() -> UDim2),
	zIndex: number,
	visualPxOverride: number?
): Frame
	local visualPx = if visualPxOverride ~= nil then visualPxOverride else buttonPx
	local invisibleInset = math.max(0, buttonPx - visualPx)
	local listGap = math.max(0, LOBBY.GAP - invisibleInset)
	return create("Frame")({
		Name = "TopLeftUtilityBar",
		AnchorPoint = anchorPoint,
		Position = position,
		Size = UDim2.fromOffset(buttonPx * 2 + listGap, buttonPx),
		BackgroundTransparency = 1,
		ZIndex = zIndex,

		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, listGap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),

		makeUtilityPillButton(
			"LobbyGuideButton",
			1,
			"guide",
			buttonPx,
			visualPx,
			isManualOpen,
			safeSettings,
			onToggleManual
		),

		makeUtilityPillButton(
			"LobbySettingsButton",
			2,
			"settings",
			buttonPx,
			visualPx,
			isSettingsOpen,
			safeSettings,
			onToggleSettings
		),
	})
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

	local function isSelected(): boolean
		return activeStationId() == stationId
	end

	return create("TextButton")({
		Name = "StationBtn_" .. stationId,
		LayoutOrder = layoutOrder,
		Size = UDim2.fromOffset(LOBBY.SIDE_BUTTON_WIDTH, LOBBY.SCALED_MIN_TOUCH_PX),
		BackgroundColor3 = function()
			return if isSelected() then Theme.Colors.SurfaceHover else Theme.Colors.Surface
		end,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Active = true,
		AutoButtonColor = true,
		Font = Theme.Typography.HeadingFont,
		TextSize = function()
			return Theme.Typography.CaptionSize + PlayerSettings.getTextSizeDelta(safeSettings())
		end,
		TextColor3 = function()
			return if isSelected() then accentColor else Theme.Colors.TextPrimary
		end,
		Text = label,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Activated = function()
			onTeleportStation(stationId)
		end,

		create("UICorner")({
			CornerRadius = Theme.Radii.Small,
		}),

		create("UIStroke")({
			Color = function()
				if isSelected() then
					return accentColor
				end
				return if safeSettings().highContrastText
					then Theme.Colors.TextPrimary
					else Theme.Colors.Border
			end,
			Thickness = function()
				return if isSelected() or safeSettings().highContrastText then 2 else 1
			end,
		}),

		create("Frame")({
			Name = "AccentBar",
			Size = UDim2.new(1, 0, 0, 3),
			Position = UDim2.fromOffset(0, 0),
			BackgroundColor3 = accentColor,
			BorderSizePixel = 0,
		}),
	})
end

local function makePlayModeButton(
	layoutOrder: number,
	modeId: string,
	label: string,
	width: number,
	height: number,
	accentColor: Color3,
	isPrimary: boolean,
	activePadModuleId: () -> string?,
	safeSettings: () -> PlayerSettingsData,
	onTeleportMode: (string) -> ()
): TextButton
	local function isSelected(): boolean
		return activePadModuleId() == modeId
	end

	return create("TextButton")({
		Name = "PlayMode_" .. modeId,
		LayoutOrder = layoutOrder,
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = function()
			if isPrimary then
				return if isSelected() then Theme.Colors.TextPrimary else accentColor
			end
			return if isSelected() then Theme.Colors.SurfaceHover else Theme.Colors.Background
		end,
		BackgroundTransparency = if isPrimary then 0.04 else 0.08,
		BorderSizePixel = 0,
		Active = true,
		AutoButtonColor = true,
		Font = Theme.Typography.HeadingFont,
		TextSize = function()
			local base = if isPrimary then Theme.Typography.TitleSize else Theme.Typography.BodySize
			return base + PlayerSettings.getTextSizeDelta(safeSettings())
		end,
		TextColor3 = function()
			if isPrimary then
				return if isSelected() then accentColor else Theme.Colors.TextPrimary
			end
			return if isSelected() then accentColor else Theme.Colors.TextPrimary
		end,
		Text = label,
		Activated = function()
			onTeleportMode(modeId)
		end,

		create("UICorner")({
			CornerRadius = Theme.Radii.Small,
		}),

		create("UIStroke")({
			Color = function()
				if isSelected() then
					return Theme.Colors.TextPrimary
				end
				return if isPrimary or safeSettings().highContrastText
					then (if isPrimary then Theme.Colors.Warning else Theme.Colors.TextPrimary)
					else accentColor
			end,
			Thickness = function()
				return if isPrimary
						or isSelected()
						or safeSettings().highContrastText
					then 2
					else 1.5
			end,
		}),

		if isPrimary
			then nil
			else create("Frame")({
				Name = "AccentBar",
				Size = UDim2.new(1, 0, 0, 3),
				Position = UDim2.fromOffset(0, 0),
				BackgroundColor3 = accentColor,
				BorderSizePixel = 0,
			}),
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

			buildTopLeftUtilityBar(
				LOBBY.TOPBAR_BUTTON_PX,
				isManualOpen,
				isSettingsOpen,
				toggleManual,
				toggleSettings,
				safeSettings,
				Vector2.new(0, 1),
				UDim2.new(0, 4, 1, 0),
				10,
				TOPBAR_VISUAL_PX
			),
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
	local accent2p = resolvePadAccent("coop_2p_pod_1", Theme.Colors.Accent)
	local accentBreach = resolvePadAccent("mothership_breach_main", Theme.Colors.Danger)
	local accent4p = resolvePadAccent("coop_4p_squad_a", Theme.Colors.Warning)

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

			if mountMode == "Full"
				then buildTopLeftUtilityBar(
					LOBBY.SCALED_MIN_TOUCH_PX,
					isManualOpen,
					isSettingsOpen,
					toggleManual,
					toggleSettings,
					safeSettings,
					Vector2.new(0, 0),
					function()
						return UDim2.fromOffset(resolvedTopLeftX(), LOBBY.MARGIN)
					end,
					10
				)
				else nil,

			create("Frame")({
				Name = "TopRightAnchor",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -LOBBY.MARGIN, 0, LOBBY.MARGIN),
				Size = UDim2.fromOffset(LOBBY.SPECTATE_WIDTH, LOBBY.SCALED_MIN_TOUCH_PX),
				BackgroundTransparency = 1,
				ZIndex = 10,

				create("TextButton")({
					Name = "LobbySpectateButton",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = function()
						return if activeStationId() == "command_tablet"
							then Theme.Colors.SurfaceHover
							else Theme.Colors.Surface
					end,
					BackgroundTransparency = 0.08,
					BorderSizePixel = 0,
					Active = true,
					AutoButtonColor = true,
					Font = Theme.Typography.HeadingFont,
					TextSize = function()
						return Theme.Typography.CaptionSize
							+ PlayerSettings.getTextSizeDelta(safeSettings())
					end,
					TextColor3 = function()
						return if activeStationId() == "command_tablet"
							then spectateAccent
							else Theme.Colors.TextPrimary
					end,
					Text = "👁 SPECTATE",
					TextTruncate = Enum.TextTruncate.AtEnd,
					Activated = function()
						props.onTeleportStation("command_tablet")
					end,

					create("UICorner")({
						CornerRadius = Theme.Radii.Small,
					}),

					create("UIStroke")({
						Color = function()
							if activeStationId() == "command_tablet" then
								return spectateAccent
							end
							return if safeSettings().highContrastText
								then Theme.Colors.TextPrimary
								else spectateAccent
						end,
						Thickness = function()
							return if activeStationId() == "command_tablet"
									or safeSettings().highContrastText
								then 2
								else 1
						end,
					}),

					create("Frame")({
						Name = "AccentBar",
						Size = UDim2.new(1, 0, 0, 3),
						Position = UDim2.fromOffset(0, 0),
						BackgroundColor3 = spectateAccent,
						BorderSizePixel = 0,
					}),
				}),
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

			create("Frame")({
				Name = "BottomCenterPlayCluster",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -LOBBY.MARGIN),
				Size = UDim2.fromOffset(LOBBY.PLAY_CLUSTER_WIDTH, LOBBY.PLAY_CLUSTER_HEIGHT),
				BackgroundColor3 = Theme.Colors.Surface,
				BackgroundTransparency = 0.14,
				BorderSizePixel = 0,
				Active = true,
				ZIndex = 10,

				create("UICorner")({
					CornerRadius = Theme.Radii.Medium,
				}),

				create("UIStroke")({
					Color = Theme.Colors.Border,
					Thickness = 1,
				}),

				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, LOBBY.GAP),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),

				makePlayModeButton(
					1,
					"coop_2p",
					"2P",
					LOBBY.PLAY_SIDE_WIDTH,
					LOBBY.SCALED_MIN_TOUCH_PX,
					accent2p,
					false,
					activePadModuleId,
					safeSettings,
					props.onTeleportMode
				),

				makePlayModeButton(
					2,
					"mothership_breach",
					"BREACH",
					LOBBY.PLAY_BREACH_WIDTH,
					LOBBY.PLAY_BREACH_HEIGHT,
					accentBreach,
					true,
					activePadModuleId,
					safeSettings,
					props.onTeleportMode
				),

				makePlayModeButton(
					3,
					"coop_4p",
					"4P",
					LOBBY.PLAY_SIDE_WIDTH,
					LOBBY.SCALED_MIN_TOUCH_PX,
					accent4p,
					false,
					activePadModuleId,
					safeSettings,
					props.onTeleportMode
				),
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
