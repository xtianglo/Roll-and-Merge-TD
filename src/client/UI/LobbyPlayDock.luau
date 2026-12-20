--!strict
--#selene: allow(mixed_table)
-- Hero bottom-center Sky-Carrier play dock featuring the oversized molten ember-red BREACH CTA
-- (emblem/mini-banner slot + strong glow accent) flanked by compact sky-blue 2P and amber 4P
-- squad buttons. Respects PlayerSettings High Contrast, Large Text, and Reduced Motion.

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local Theme = require("@game/ReplicatedStorage/Shared/Devkit/Theme")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")
local LobbyIconButton = require("./LobbyIconButton")

type PlayerSettingsData = PlayerSettings.PlayerSettingsData

export type LobbyPlayDockProps = {
	activeModeId: () -> string?,
	coop2pAccent: Color3?,
	breachAccent: Color3?,
	coop4pAccent: Color3?,
	coop2pIconImage: (string | (() -> string?))?,
	breachIconImage: (string | (() -> string?))?,
	coop4pIconImage: (string | (() -> string?))?,
	coop2pBadge: (() -> boolean)?,
	breachBadge: (() -> boolean)?,
	coop4pBadge: (() -> boolean)?,
	settings: (() -> PlayerSettingsData)?,
	anchorPoint: Vector2?,
	position: (UDim2 | (() -> UDim2))?,
	zIndex: number?,
	onSelectMode: (string) -> (),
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

local function buildBreachHeroButton(
	accentColor: Color3,
	isSelected: () -> boolean,
	iconImageProp: (string | (() -> string?))?,
	showBadgeProp: (() -> boolean)?,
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

	local gradientSequence = Vide.derive(function(): ColorSequence
		if isSelected() then
			return ColorSequence.new(Theme.Colors.BreachActiveTop, Theme.Colors.BreachActiveBottom)
		end
		if pressed() then
			return ColorSequence.new(Theme.Colors.BreachPressed, Theme.Colors.BreachBottom)
		end
		if hovered() then
			local hotTop =
				Theme.Colors.BreachTop:Lerp(Theme.Colors.BreachGlow, LOBBY_THEME.HoverBrightenMix)
			return ColorSequence.new(hotTop, accentColor)
		end
		return ColorSequence.new(Theme.Colors.BreachTop, Theme.Colors.BreachBottom)
	end)

	local function glowTransparency(): number
		local cfg = safeSettings()
		if cfg.highContrastText then
			return LOBBY_THEME.BreachGlowHighContrastTransparency
		end
		if isSelected() then
			return LOBBY_THEME.BreachGlowActiveTransparency
		end
		if hovered() then
			return LOBBY_THEME.BreachGlowHoverTransparency
		end
		return LOBBY_THEME.BreachGlowTransparency
	end

	local function textColor(): Color3
		if isSelected() then
			return Theme.Colors.BreachBottom
		end
		return Theme.Colors.TextPrimary
	end

	local function strokeColor(): Color3
		local cfg = safeSettings()
		if isSelected() or cfg.highContrastText then
			return Theme.Colors.TextPrimary
		end
		return if hovered() then Theme.Colors.Warning else Theme.Colors.BreachGlow
	end

	local function faceOffsetY(): number
		return if pressed() then LOBBY_THEME.BevelLipHeight else 0
	end

	return create("TextButton")({
		Name = "PlayMode_mothership_breach",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(LOBBY_THEME.PlayBreachWidth, LOBBY_THEME.PlayBreachHeight),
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
			Name = "VisualShell",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,

			create("UIScale")({
				Scale = effectiveScale,
			}),

			create("Frame")({
				Name = "GlowAccent",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, LOBBY_THEME.GlowPadPx * 2, 1, LOBBY_THEME.GlowPadPx * 2),
				BackgroundColor3 = Theme.Colors.BreachGlow,
				BackgroundTransparency = glowTransparency,
				BorderSizePixel = 0,

				create("UICorner")({
					CornerRadius = Theme.Radii.Medium,
				}),

				create("UIStroke")({
					Color = accentColor,
					Thickness = Theme.Strokes.Heavy,
					Transparency = LOBBY_THEME.GlowStrokeTransparency,
				}),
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
				BorderSizePixel = 0,

				create("UICorner")({
					CornerRadius = Theme.Radii.Small,
				}),

				create("UIGradient")({
					Color = gradientSequence,
					Rotation = LOBBY_THEME.GradientRotation,
				}),

				create("UIStroke")({
					Color = strokeColor,
					Thickness = function()
						return if safeSettings().highContrastText or isSelected()
							then Theme.Strokes.Heavy
							else Theme.Strokes.Thick
					end,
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
							return if safeSettings().highContrastText
								then LOBBY_THEME.InnerBevelHighContrastTransparency
								else LOBBY_THEME.InnerBevelActiveTransparency
						end,
					}),
				}),

				create("Frame")({
					Name = "Content",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,

					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, LOBBY_THEME.BreachContentGap),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),

					create("Frame")({
						Name = "EmblemSlot",
						LayoutOrder = 1,
						Size = UDim2.fromOffset(
							LOBBY_THEME.PlayBreachEmblemWidth,
							LOBBY_THEME.PlayBreachEmblemHeight
						),
						BackgroundTransparency = 1,

						create("ImageLabel")({
							Name = "EmblemImage",
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							Image = iconAssetId,
							ImageColor3 = textColor,
							ScaleType = Enum.ScaleType.Fit,
							Visible = function()
								return iconAssetId() ~= ""
							end,
						}),

						create("TextLabel")({
							Name = "EmblemGlyph",
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							Font = Theme.Typography.HeadingFont,
							TextSize = function()
								return LOBBY_THEME.BreachGlyphSize
									+ PlayerSettings.getTextSizeDelta(safeSettings())
							end,
							TextColor3 = textColor,
							Text = "▲",
							Visible = function()
								return iconAssetId() == ""
							end,
						}),
					}),

					create("TextLabel")({
						Name = "CtaLabel",
						LayoutOrder = 2,
						Size = UDim2.fromScale(0, 1),
						AutomaticSize = Enum.AutomaticSize.X,
						BackgroundTransparency = 1,
						Font = Theme.Typography.HeadingFont,
						TextSize = function()
							return LOBBY_THEME.PlayCtaSize
								+ PlayerSettings.getTextSizeDelta(safeSettings())
						end,
						TextColor3 = textColor,
						Text = "BREACH",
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
					BackgroundColor3 = Theme.Colors.Warning,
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

local function LobbyPlayDock(props: LobbyPlayDockProps): Frame
	local accent2p = props.coop2pAccent or Theme.Colors.Coop2pAccent
	local accentBreach = props.breachAccent or Theme.Colors.BreachPrimary
	local accent4p = props.coop4pAccent or Theme.Colors.Coop4pAccent

	local function safeSettings(): PlayerSettingsData
		if props.settings ~= nil then
			return props.settings()
		end
		return DEFAULT_SETTINGS
	end

	return create("Frame")({
		Name = "BottomCenterPlayCluster",
		AnchorPoint = props.anchorPoint or Vector2.new(0.5, 1),
		Position = props.position or UDim2.new(0.5, 0, 1, -Theme.Spacing.Sm),
		Size = UDim2.fromOffset(LOBBY_THEME.PlayDockWidth, LOBBY_THEME.PlayDockHeight),
		BackgroundColor3 = Theme.Colors.InnerBevel,
		BackgroundTransparency = function()
			return if safeSettings().highContrastText
				then LOBBY_THEME.PlateHighContrastTransparency
				else LOBBY_THEME.DockTransparency
		end,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = props.zIndex or 10,

		create("UICorner")({
			CornerRadius = Theme.Radii.Medium,
		}),

		create("UIGradient")({
			Color = ColorSequence.new(Theme.Colors.SurfaceTop, Theme.Colors.SurfaceDeep),
			Rotation = LOBBY_THEME.GradientRotation,
		}),

		create("UIStroke")({
			Color = function()
				return if safeSettings().highContrastText
					then Theme.Colors.TextPrimary
					else Theme.Colors.Border
			end,
			Thickness = function()
				return if safeSettings().highContrastText
					then Theme.Strokes.Thick
					else Theme.Strokes.Thin
			end,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),

		create("Frame")({
			Name = "DockInnerBevel",
			Position = UDim2.fromOffset(LOBBY_THEME.InnerFrameInset, LOBBY_THEME.InnerFrameInset),
			Size = UDim2.new(
				1,
				-LOBBY_THEME.InnerFrameInset * 2,
				1,
				-LOBBY_THEME.InnerFrameInset * 2
			),
			BackgroundTransparency = 1,

			create("UICorner")({
				CornerRadius = Theme.Radii.Small,
			}),

			create("UIStroke")({
				Color = Theme.Colors.InnerBevel,
				Thickness = Theme.Strokes.Thin,
				Transparency = LOBBY_THEME.InnerBevelTransparency,
			}),
		}),

		create("Frame")({
			Name = "DockRow",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 2,

			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Theme.Spacing.Sm),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),

			LobbyIconButton({
				name = "PlayMode_coop_2p",
				layoutOrder = 1,
				label = "2P",
				glyph = "◈",
				iconImage = props.coop2pIconImage,
				iconPx = LOBBY_THEME.CompactIconSlotPx,
				accentColor = accent2p,
				width = LOBBY_THEME.PlaySideWidth,
				height = LOBBY_THEME.PlaySideHeight,
				layout = "Vertical",
				selected = function()
					return props.activeModeId() == "coop_2p"
				end,
				showBadge = props.coop2pBadge,
				settings = safeSettings,
				onActivated = function()
					props.onSelectMode("coop_2p")
				end,
			}),

			buildBreachHeroButton(
				accentBreach,
				function()
					return props.activeModeId() == "mothership_breach"
				end,
				props.breachIconImage,
				props.breachBadge,
				safeSettings,
				function()
					props.onSelectMode("mothership_breach")
				end
			),

			LobbyIconButton({
				name = "PlayMode_coop_4p",
				layoutOrder = 3,
				label = "4P",
				glyph = "❖",
				iconImage = props.coop4pIconImage,
				iconPx = LOBBY_THEME.CompactIconSlotPx,
				accentColor = accent4p,
				width = LOBBY_THEME.PlaySideWidth,
				height = LOBBY_THEME.PlaySideHeight,
				layout = "Vertical",
				selected = function()
					return props.activeModeId() == "coop_4p"
				end,
				showBadge = props.coop4pBadge,
				settings = safeSettings,
				onActivated = function()
					props.onSelectMode("coop_4p")
				end,
			}),
		}),
	})
end

return LobbyPlayDock
