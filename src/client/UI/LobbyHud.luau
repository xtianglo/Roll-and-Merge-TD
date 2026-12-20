--!strict
--#selene: allow(mixed_table)
-- Root Vide 0.4.1 Mobile Lobby HUD composing StationPanel, LaunchBanner, and ShortcutBar.

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local Theme = require("@game/ReplicatedStorage/Shared/Devkit/Theme")
local HudViewportLayout = require("@game/ReplicatedStorage/Shared/Modules/HudViewportLayout")
local LobbyInteractionCatalog =
	require("@game/ReplicatedStorage/Shared/Modules/LobbyInteractionCatalog")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")
local FieldManualModal = require("./FieldManualModal")
local KeywordPopover = require("./KeywordPopover")
local LobbyLaunchBanner = require("./LobbyLaunchBanner")
local LobbyShortcutBar = require("./LobbyShortcutBar")
local LobbyStationPanel = require("./LobbyStationPanel")

type LobbyInteractionView = LobbyInteractionCatalog.LobbyInteractionView
type PlayerSettingsData = PlayerSettings.PlayerSettingsData

export type LobbyHudProps = {
	interactionState: () -> LobbyInteractionView,
	viewportScale: () -> number,
	settings: (() -> PlayerSettingsData)?,
	onToggleStation: (string) -> (),
	onCloseStation: () -> (),
	onDismissLaunchPad: () -> (),
	onStationAction: (string, string) -> (),
	onTriggerLaunch: (string) -> (),
}

local create = Vide.create
local DEFAULT_SETTINGS = PlayerSettings.createDefault()

local function LobbyHud(props: LobbyHudProps): Frame
	local manualOpen = Vide.source(false)
	local inspectedKeywordId = Vide.source(nil :: string?)

	local function safeSettings(): PlayerSettingsData
		if props.settings ~= nil then
			return props.settings()
		end
		return DEFAULT_SETTINGS
	end

	local function activeStationId(): string?
		return props.interactionState().activeStationId
	end

	local function safeScale(): number
		return HudViewportLayout.sanitizeScale(props.viewportScale())
	end

	local function compensatedSize(): UDim2
		local comp = HudViewportLayout.computeCompensatedSize(safeScale())
		return UDim2.fromScale(comp.scaleX, comp.scaleY)
	end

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

			create("TextButton")({
				Name = "LobbyGuideButton",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -Theme.Spacing.Sm, 0, Theme.Spacing.Sm),
				Size = UDim2.fromOffset(92, Theme.Touch.MinTargetPx),
				BackgroundColor3 = Theme.Colors.Surface,
				BackgroundTransparency = 0.08,
				BorderSizePixel = 0,
				Active = true,
				AutoButtonColor = true,
				Font = Theme.Typography.HeadingFont,
				TextSize = Theme.Typography.BodySize,
				TextColor3 = Theme.Colors.Accent,
				Text = "GUIDE",
				Activated = function()
					manualOpen(not manualOpen())
				end,

				create("UICorner")({
					CornerRadius = Theme.Radii.Small,
				}),

				create("UIStroke")({
					Color = Theme.Colors.Accent,
					Thickness = 1,
				}),
			}),

			create("Frame")({
				Name = "BottomDock",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -Theme.Spacing.Sm),
				Size = UDim2.fromScale(0.96, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,

				create("UISizeConstraint")({
					MaxSize = Vector2.new(760, 460),
				}),

				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Bottom,
					Padding = UDim.new(0, Theme.Spacing.Sm),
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

				LobbyShortcutBar({
					activeStationId = activeStationId,
					onToggleStation = props.onToggleStation,
				}),
			}),

			Vide.show(manualOpen, function()
				return FieldManualModal({
					isOpen = manualOpen,
					settings = safeSettings,
					onClose = function()
						manualOpen(false)
					end,
					onInspectKeyword = function(kwId: string)
						inspectedKeywordId(kwId)
					end,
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
						manualOpen(true)
					end,
				})
			end),
		}),
	})
end

return LobbyHud
