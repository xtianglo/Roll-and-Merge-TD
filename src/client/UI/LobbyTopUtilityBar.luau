--!strict
--#selene: allow(mixed_table)
-- Native-feeling circular/pill Top-Left utility controls (? Guide and Settings gear) aligned to
-- Roblox Unibar chrome, plus the Top-Right Spectate tactical icon button (leaving horizontal room
-- on its left for the future Wallet/Currencies bar). Supports Ticket 05 ImageLabel icons with crisp
-- fallbacks and PlayerSettings High Contrast, Large Text, and Reduced Motion.

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local Theme = require("@game/ReplicatedStorage/Shared/Devkit/Theme")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")
local LobbyIconButton = require("./LobbyIconButton")

type PlayerSettingsData = PlayerSettings.PlayerSettingsData

export type LobbyTopUtilityBarMode = "Full" | "PillsOnly" | "SpectateOnly"

export type LobbyTopUtilityBarProps = {
	mode: LobbyTopUtilityBarMode?,
	buttonPx: number?,
	visualPx: number?,
	topLeftAnchorPoint: Vector2?,
	topLeftPosition: (UDim2 | (() -> UDim2))?,
	topRightAnchorPoint: Vector2?,
	topRightPosition: (UDim2 | (() -> UDim2))?,
	zIndex: number?,
	guideOpen: (() -> boolean)?,
	settingsOpen: (() -> boolean)?,
	spectateSelected: (() -> boolean)?,
	spectateAccent: Color3?,
	guideIconImage: (string | (() -> string?))?,
	settingsIconImage: (string | (() -> string?))?,
	spectateIconImage: (string | (() -> string?))?,
	guideBadge: (() -> boolean)?,
	settingsBadge: (() -> boolean)?,
	spectateBadge: (() -> boolean)?,
	settings: (() -> PlayerSettingsData)?,
	onToggleGuide: (() -> ())?,
	onToggleSettings: (() -> ())?,
	onSpectate: (() -> ())?,
}

local create = Vide.create
local DEFAULT_SETTINGS: PlayerSettingsData = table.freeze(PlayerSettings.createDefault())
local LOBBY_THEME = Theme.Lobby

local function noop(): () end

local function resolveIconImage(iconImage: (string | (() -> string?))?): string
	if iconImage == nil then
		return ""
	end
	if type(iconImage) == "function" then
		local value = iconImage()
		return if type(value) == "string" then value else ""
	end
	return iconImage
end

local function buildGearIcon(iconColor: () -> Color3): Frame
	local children: { any } = {
		Name = "GearIcon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(LOBBY_THEME.TopbarIconPx, LOBBY_THEME.TopbarIconPx),
		BackgroundTransparency = 1,

		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(LOBBY_THEME.GearRingPx, LOBBY_THEME.GearRingPx),
			BackgroundTransparency = 1,

			create("UICorner")({
				CornerRadius = Theme.Radii.Pill,
			}),

			create("UIStroke")({
				Color = iconColor,
				Thickness = Theme.Strokes.GearRing,
			}),
		}),
	}

	local toothCount = LOBBY_THEME.GearToothCount
	local toothRadius = LOBBY_THEME.GearToothRadius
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
				Size = UDim2.fromOffset(LOBBY_THEME.GearToothWidth, LOBBY_THEME.GearToothHeight),
				Rotation = angleDeg,
				BackgroundColor3 = iconColor,
				BorderSizePixel = 0,

				create("UICorner")({
					CornerRadius = Theme.Radii.Micro,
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
	iconImageProp: (string | (() -> string?))?,
	showBadgeProp: (() -> boolean)?,
	isActive: () -> boolean,
	safeSettings: () -> PlayerSettingsData,
	onActivated: () -> ()
): TextButton
	local hovered = Vide.source(false)
	local pressed = Vide.source(false)

	local iconAssetId = Vide.derive(function(): string
		return resolveIconImage(iconImageProp)
	end)

	local function hasBadge(): boolean
		return if showBadgeProp ~= nil then showBadgeProp() else false
	end

	local targetScale = Vide.derive(function(): number
		if pressed() then
			return Theme.Motion.PressScale
		elseif hovered() then
			return Theme.Motion.HoverScale
		end
		return Theme.Motion.RestScale
	end)

	local springScale =
		Vide.spring(targetScale, Theme.Motion.SpringPeriod, Theme.Motion.SpringDamping)

	local function effectiveScale(): number
		if safeSettings().reducedMotion then
			return Theme.Motion.RestScale
		end
		return springScale()
	end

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
			pressed(false)
		end,
		MouseButton1Down = function()
			pressed(true)
		end,
		MouseButton1Up = function()
			pressed(false)
		end,
		InputEnded = function(input: InputObject)
			if
				input.UserInputState == Enum.UserInputState.End
				or input.UserInputState == Enum.UserInputState.Cancel
			then
				pressed(false)
			end
		end,

		create("UISizeConstraint")({
			MinSize = Vector2.new(Theme.Touch.MinTargetPx, Theme.Touch.MinTargetPx),
		}),

		create("Frame")({
			Name = "Pill",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(visualPx, visualPx),
			BackgroundColor3 = function()
				if isActive() then
					return Theme.Colors.Accent
				end
				return if hovered() or pressed()
					then Theme.Colors.TopbarPillHover
					else Theme.Colors.TopbarPill
			end,
			BackgroundTransparency = function()
				if safeSettings().highContrastText then
					return LOBBY_THEME.PlateHighContrastTransparency
				end
				return if isActive()
					then LOBBY_THEME.UtilityPillActiveTransparency
					else LOBBY_THEME.UtilityPillTransparency
			end,
			BorderSizePixel = 0,

			create("UIScale")({
				Scale = effectiveScale,
			}),

			create("UICorner")({
				CornerRadius = Theme.Radii.Pill,
			}),

			create("UIStroke")({
				Color = Theme.Colors.TextPrimary,
				Thickness = function()
					return if isActive() or safeSettings().highContrastText
						then Theme.Strokes.Thick
						else Theme.Strokes.None
				end,
				Transparency = function()
					return if isActive() or safeSettings().highContrastText then 0 else 1
				end,
			}),

			create("ImageLabel")({
				Name = "IconImage",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(LOBBY_THEME.TopbarIconPx, LOBBY_THEME.TopbarIconPx),
				BackgroundTransparency = 1,
				Image = iconAssetId,
				ImageColor3 = iconColor,
				ScaleType = Enum.ScaleType.Fit,
				Visible = function()
					return iconAssetId() ~= ""
				end,
			}),

			create("Frame")({
				Name = "FallbackIcon",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Visible = function()
					return iconAssetId() == ""
				end,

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

			Vide.show(hasBadge, function()
				return create("Frame")({
					Name = "NotificationBadge",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(
						1,
						LOBBY_THEME.BadgeOffsetPx,
						0,
						-LOBBY_THEME.BadgeOffsetPx
					),
					Size = UDim2.fromOffset(LOBBY_THEME.BadgeDotPx, LOBBY_THEME.BadgeDotPx),
					BackgroundColor3 = Theme.Colors.BadgeNotification,
					BorderSizePixel = 0,
					ZIndex = 2,

					create("UICorner")({
						CornerRadius = Theme.Radii.Pill,
					}),

					create("UIStroke")({
						Color = Theme.Colors.SurfaceDeep,
						Thickness = LOBBY_THEME.BadgeStrokePx,
					}),
				})
			end),
		}),
	})
end

local function LobbyTopUtilityBar(props: LobbyTopUtilityBarProps): Frame
	local mode: LobbyTopUtilityBarMode = props.mode or "Full"
	local buttonPx = props.buttonPx or LOBBY_THEME.IconButtonHeight
	local visualPx = props.visualPx or buttonPx
	local invisibleInset = math.max(0, buttonPx - visualPx)
	local listGap = math.max(0, LOBBY_THEME.UtilityPillGap - invisibleInset)
	local zIndex = props.zIndex or 10
	local spectateAccent = props.spectateAccent or Theme.Colors.SpectateAccent

	local function safeSettings(): PlayerSettingsData
		if props.settings ~= nil then
			return props.settings()
		end
		return DEFAULT_SETTINGS
	end

	local function isGuideOpen(): boolean
		return if props.guideOpen ~= nil then props.guideOpen() else false
	end

	local function isSettingsOpen(): boolean
		return if props.settingsOpen ~= nil then props.settingsOpen() else false
	end

	local function isSpectateSelected(): boolean
		return if props.spectateSelected ~= nil then props.spectateSelected() else false
	end

	local onToggleGuide = props.onToggleGuide or noop
	local onToggleSettings = props.onToggleSettings or noop
	local onSpectate = props.onSpectate or noop

	local function buildPillsFrame(): Frame
		return create("Frame")({
			Name = "TopLeftUtilityBar",
			AnchorPoint = props.topLeftAnchorPoint or Vector2.new(0, 0),
			Position = props.topLeftPosition
				or UDim2.fromOffset(Theme.Spacing.Sm, Theme.Spacing.Sm),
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
				props.guideIconImage,
				props.guideBadge,
				isGuideOpen,
				safeSettings,
				onToggleGuide
			),

			makeUtilityPillButton(
				"LobbySettingsButton",
				2,
				"settings",
				buttonPx,
				visualPx,
				props.settingsIconImage,
				props.settingsBadge,
				isSettingsOpen,
				safeSettings,
				onToggleSettings
			),
		})
	end

	local function buildSpectateFrame(): Frame
		return create("Frame")({
			Name = "TopRightAnchor",
			AnchorPoint = props.topRightAnchorPoint or Vector2.new(1, 0),
			Position = props.topRightPosition
				or UDim2.new(1, -Theme.Spacing.Sm, 0, Theme.Spacing.Sm),
			Size = UDim2.fromOffset(LOBBY_THEME.SpectateWidth, LOBBY_THEME.IconButtonHeight),
			BackgroundTransparency = 1,
			ZIndex = zIndex,

			LobbyIconButton({
				name = "LobbySpectateButton",
				layoutOrder = 1,
				label = "SPECTATE",
				glyph = "👁",
				iconImage = props.spectateIconImage,
				iconPx = LOBBY_THEME.CompactIconSlotPx,
				accentColor = spectateAccent,
				width = LOBBY_THEME.SpectateWidth,
				height = LOBBY_THEME.IconButtonHeight,
				layout = "Horizontal",
				selected = isSpectateSelected,
				showBadge = props.spectateBadge,
				settings = safeSettings,
				onActivated = onSpectate,
			}),
		})
	end

	if mode == "PillsOnly" then
		return buildPillsFrame()
	elseif mode == "SpectateOnly" then
		return buildSpectateFrame()
	end

	return create("Frame")({
		Name = "LobbyTopUtilityBarRoot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = zIndex,

		buildPillsFrame(),
		buildSpectateFrame(),
	})
end

return LobbyTopUtilityBar
