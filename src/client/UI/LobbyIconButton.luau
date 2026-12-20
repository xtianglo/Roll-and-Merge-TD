--!strict
--#selene: allow(mixed_table)
-- Reusable beveled tactical Sky-Carrier HUD icon button with UIGradient, station-accent UIStroke,
-- dedicated ImageLabel icon slot (with glyph fallback until Ticket 05 PNG assets land), compact
-- 1-word label, hover/press spring feedback (respecting PlayerSettings.reducedMotion), and optional
-- notification dot badge.

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local Theme = require("@game/ReplicatedStorage/Shared/Devkit/Theme")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")

type PlayerSettingsData = PlayerSettings.PlayerSettingsData

export type LobbyIconButtonLayout = "Vertical" | "Horizontal"

export type LobbyIconButtonProps = {
	name: string?,
	layoutOrder: number?,
	label: string,
	glyph: string?,
	iconImage: (string | (() -> string?))?,
	iconPx: number?,
	accentColor: Color3,
	width: number?,
	height: number?,
	layout: LobbyIconButtonLayout?,
	selected: (() -> boolean)?,
	showBadge: (() -> boolean)?,
	badgeColor: Color3?,
	settings: (() -> PlayerSettingsData)?,
	onActivated: () -> (),
}

local create = Vide.create
local DEFAULT_SETTINGS: PlayerSettingsData = table.freeze(PlayerSettings.createDefault())
local LOBBY_THEME = Theme.Lobby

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

local function LobbyIconButton(props: LobbyIconButtonProps): TextButton
	local hovered = Vide.source(false)
	local pressed = Vide.source(false)

	local layoutMode: LobbyIconButtonLayout = props.layout or "Vertical"
	local isHorizontal = layoutMode == "Horizontal"
	local width = props.width or LOBBY_THEME.IconButtonWidth
	local height = props.height or LOBBY_THEME.IconButtonHeight
	local iconPx = props.iconPx
		or (if isHorizontal then LOBBY_THEME.CompactIconSlotPx else LOBBY_THEME.IconSlotPx)
	local accentColor = props.accentColor
	local fallbackGlyph = props.glyph or string.sub(props.label, 1, 1)

	local function safeSettings(): PlayerSettingsData
		if props.settings ~= nil then
			return props.settings()
		end
		return DEFAULT_SETTINGS
	end

	local function isSelected(): boolean
		return if props.selected ~= nil then props.selected() else false
	end

	local function hasBadge(): boolean
		return if props.showBadge ~= nil then props.showBadge() else false
	end

	local iconAssetId = Vide.derive(function(): string
		return resolveIconImage(props.iconImage)
	end)

	local targetScale = Vide.derive(function(): number
		if pressed() then
			return Theme.Motion.PressScale
		elseif hovered() then
			return Theme.Motion.HoverScale
		elseif isSelected() then
			return Theme.Motion.ActiveScale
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

	local faceGradientColor = Vide.derive(function(): ColorSequence
		local cfg = safeSettings()
		if pressed() then
			local pressTop = Theme.Colors.SurfacePressed:Lerp(accentColor, LOBBY_THEME.AccentTopMix)
			return ColorSequence.new(pressTop, Theme.Colors.SurfaceDeep)
		end
		if isSelected() then
			local selTop =
				Theme.Colors.SurfaceActiveTop:Lerp(accentColor, LOBBY_THEME.AccentSelectedBgMix)
			local selBottom = Theme.Colors.SurfaceBottom:Lerp(accentColor, LOBBY_THEME.AccentTopMix)
			return ColorSequence.new(selTop, selBottom)
		end
		if hovered() then
			local hovTop = Theme.Colors.SurfaceTop:Lerp(accentColor, LOBBY_THEME.HoverBrightenMix)
			return ColorSequence.new(hovTop, Theme.Colors.Surface)
		end
		local baseTop = if cfg.highContrastText
			then Theme.Colors.SurfaceDeep
			else Theme.Colors.SurfaceTop
		local baseBottom = if cfg.highContrastText
			then Theme.Colors.SurfaceDeep
			else Theme.Colors.SurfaceBottom
		return ColorSequence.new(baseTop, baseBottom)
	end)

	local function strokeColor(): Color3
		local cfg = safeSettings()
		if isSelected() or hovered() then
			return accentColor
		end
		if cfg.highContrastText then
			return Theme.Colors.TextPrimary
		end
		return accentColor:Lerp(Theme.Colors.Border, LOBBY_THEME.BorderDimTransparency)
	end

	local function strokeThickness(): number
		local cfg = safeSettings()
		if isSelected() or cfg.highContrastText then
			return Theme.Strokes.Thick
		end
		if hovered() then
			return Theme.Strokes.Medium
		end
		return Theme.Strokes.Thin
	end

	local function iconTintColor(): Color3
		local cfg = safeSettings()
		if cfg.highContrastText then
			return if isSelected() then accentColor else Theme.Colors.TextPrimary
		end
		if isSelected() or hovered() then
			return accentColor
		end
		return Theme.Colors.TextPrimary
	end

	local function labelColor(): Color3
		local cfg = safeSettings()
		if cfg.highContrastText then
			return Theme.Colors.TextPrimary
		end
		if isSelected() then
			return accentColor
		end
		return Theme.Colors.TextPrimary
	end

	local function faceOffsetY(): number
		return if pressed() then LOBBY_THEME.BevelLipHeight else 0
	end

	local contentPaddingX = if isHorizontal then LOBBY_THEME.HorizontalContentPadding else 0
	local contentPaddingY = if isHorizontal then 0 else LOBBY_THEME.IconContentPaddingY
	local contentGap = if isHorizontal
		then LOBBY_THEME.HorizontalContentGap
		else LOBBY_THEME.IconContentGap

	local labelSize = if isHorizontal
		then UDim2.fromScale(0, 1)
		else UDim2.new(1, -Theme.Spacing.Xs * 2, 0, LOBBY_THEME.LabelHeight)

	return create("TextButton")({
		Name = props.name or ("LobbyIconBtn_" .. props.label),
		LayoutOrder = props.layoutOrder or 1,
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		AutoButtonColor = false,
		Text = "",
		Activated = props.onActivated,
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
			Name = "VisualShell",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,

			create("UIScale")({
				Scale = effectiveScale,
			}),

			create("Frame")({
				Name = "ShadowLip",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 1, -LOBBY_THEME.BevelLipHeight),
				BackgroundColor3 = Theme.Colors.SurfaceDeep,
				BackgroundTransparency = LOBBY_THEME.ShadowLipTransparency,
				BorderSizePixel = 0,

				create("UICorner")({
					CornerRadius = Theme.Radii.Small,
				}),
			}),

			create("Frame")({
				Name = "FacePlate",
				Position = function()
					return UDim2.fromOffset(0, faceOffsetY())
				end,
				Size = UDim2.new(1, 0, 1, -LOBBY_THEME.BevelLipHeight),
				BackgroundColor3 = Theme.Colors.InnerBevel,
				BackgroundTransparency = function()
					return if safeSettings().highContrastText
						then LOBBY_THEME.PlateHighContrastTransparency
						else LOBBY_THEME.PlateTransparency
				end,
				BorderSizePixel = 0,

				create("UICorner")({
					CornerRadius = Theme.Radii.Small,
				}),

				create("UIGradient")({
					Color = faceGradientColor,
					Rotation = LOBBY_THEME.GradientRotation,
				}),

				create("UIStroke")({
					Color = strokeColor,
					Thickness = strokeThickness,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				}),

				create("Frame")({
					Name = "InnerBevel",
					Position = UDim2.fromOffset(
						LOBBY_THEME.InnerFrameInset,
						LOBBY_THEME.InnerFrameInset
					),
					Size = UDim2.new(
						1,
						-LOBBY_THEME.InnerFrameInset * 2,
						1,
						-LOBBY_THEME.InnerFrameInset * 2
					),
					BackgroundTransparency = 1,

					create("UICorner")({
						CornerRadius = Theme.Radii.Tiny,
					}),

					create("UIStroke")({
						Color = Theme.Colors.InnerBevel,
						Thickness = Theme.Strokes.Thin,
						Transparency = function()
							if safeSettings().highContrastText then
								return LOBBY_THEME.InnerBevelHighContrastTransparency
							end
							return if isSelected() or hovered()
								then LOBBY_THEME.InnerBevelActiveTransparency
								else LOBBY_THEME.InnerBevelTransparency
						end,
					}),
				}),

				create("Frame")({
					Name = "AccentStrip",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, LOBBY_THEME.InnerFrameInset),
					Size = UDim2.new(
						1,
						-LOBBY_THEME.InnerFrameInset * 2 - Theme.Spacing.Xs,
						0,
						LOBBY_THEME.AccentStripHeight
					),
					BackgroundColor3 = accentColor,
					BorderSizePixel = 0,

					create("UICorner")({
						CornerRadius = Theme.Radii.Micro,
					}),
				}),

				create("Frame")({
					Name = "Content",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,

					create("UIPadding")({
						PaddingLeft = UDim.new(0, contentPaddingX),
						PaddingRight = UDim.new(0, contentPaddingX),
						PaddingTop = UDim.new(0, contentPaddingY + LOBBY_THEME.AccentStripHeight),
						PaddingBottom = UDim.new(0, contentPaddingY),
					}),

					create("UIListLayout")({
						FillDirection = if isHorizontal
							then Enum.FillDirection.Horizontal
							else Enum.FillDirection.Vertical,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, contentGap),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),

					create("Frame")({
						Name = "IconSlot",
						LayoutOrder = 1,
						Size = UDim2.fromOffset(iconPx, iconPx),
						BackgroundTransparency = 1,

						create("ImageLabel")({
							Name = "IconImage",
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							Image = iconAssetId,
							ImageColor3 = iconTintColor,
							ScaleType = Enum.ScaleType.Fit,
							Visible = function()
								return iconAssetId() ~= ""
							end,
						}),

						create("TextLabel")({
							Name = "IconGlyph",
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							Font = Theme.Typography.HeadingFont,
							TextSize = function()
								return LOBBY_THEME.IconGlyphSize
									+ PlayerSettings.getTextSizeDelta(safeSettings())
							end,
							TextColor3 = iconTintColor,
							Text = fallbackGlyph,
							Visible = function()
								return iconAssetId() == ""
							end,
						}),
					}),

					create("TextLabel")({
						Name = "ButtonLabel",
						LayoutOrder = 2,
						Size = labelSize,
						AutomaticSize = if isHorizontal
							then Enum.AutomaticSize.X
							else Enum.AutomaticSize.None,
						BackgroundTransparency = 1,
						Font = Theme.Typography.HeadingFont,
						TextSize = function()
							return LOBBY_THEME.CompactLabelSize
								+ PlayerSettings.getTextSizeDelta(safeSettings())
						end,
						TextColor3 = labelColor,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Text = props.label,
					}),
				}),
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
					BackgroundColor3 = props.badgeColor or Theme.Colors.BadgeNotification,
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

return LobbyIconButton
