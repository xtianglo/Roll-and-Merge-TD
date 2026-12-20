--!strict
--#selene: allow(mixed_table)

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local Theme = require("@game/ReplicatedStorage/Shared/Devkit/Theme")
local HudViewportLayout = require("@game/ReplicatedStorage/Shared/Modules/HudViewportLayout")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")
local HudHelpers = require("./HudHelpers")
local LobbyTopUtilityBar = require("./LobbyTopUtilityBar")

local create = Vide.create

return {
	vide = Vide,
	controls = {
		mode = "Full",
		guideOpen = false,
		settingsOpen = false,
		spectateSelected = false,
		simulateTopbarInset = false,
		showBadge = false,
		highContrastText = false,
		largeText = false,
		reducedMotion = false,
	},
	story = function(props: { controls: { [string]: any } })
		local localGuide = Vide.source(false)
		local localSettings = Vide.source(false)
		local localSpectate = Vide.source(false)

		local settingsDerived = Vide.derive(function(): PlayerSettings.PlayerSettingsData
			local cfg = HudHelpers.createMockSettings()
			cfg.highContrastText = HudHelpers.readControl(props.controls.highContrastText, false)
			cfg.textSize = if HudHelpers.readControl(props.controls.largeText, false)
				then "Large"
				else "Normal"
			cfg.reducedMotion = HudHelpers.readControl(props.controls.reducedMotion, false)
			return cfg
		end)

		local topLeftPositionDerived = Vide.derive(function(): UDim2
			local simulated = HudHelpers.readControl(props.controls.simulateTopbarInset, false)
			local x = if simulated
				then HudViewportLayout.LOBBY.SIMULATED_CHAT_OFFSET_X
				else Theme.Spacing.Sm
			return UDim2.fromOffset(x, Theme.Spacing.Sm)
		end)

		local modeValue = HudHelpers.readControl(props.controls.mode, "Full")
		local resolvedMode: LobbyTopUtilityBar.LobbyTopUtilityBarMode = if modeValue == "PillsOnly"
				or modeValue == "SpectateOnly"
			then modeValue
			else "Full"

		return create("Frame")({
			Name = "LobbyTopUtilityBarStory",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Colors.Background,

			LobbyTopUtilityBar({
				mode = resolvedMode,
				buttonPx = if resolvedMode == "PillsOnly"
					then Theme.Lobby.TopbarHitPx
					else Theme.Lobby.IconButtonHeight,
				visualPx = if resolvedMode == "PillsOnly"
					then Theme.Lobby.TopbarVisualPx
					else Theme.Lobby.IconButtonHeight,
				topLeftPosition = topLeftPositionDerived,
				guideOpen = function()
					return HudHelpers.readControl(props.controls.guideOpen, false) or localGuide()
				end,
				settingsOpen = function()
					return HudHelpers.readControl(props.controls.settingsOpen, false)
						or localSettings()
				end,
				spectateSelected = function()
					return HudHelpers.readControl(props.controls.spectateSelected, false)
						or localSpectate()
				end,
				guideBadge = function()
					return HudHelpers.readControl(props.controls.showBadge, false)
				end,
				spectateBadge = function()
					return HudHelpers.readControl(props.controls.showBadge, false)
				end,
				settings = settingsDerived,
				onToggleGuide = function()
					localGuide(not localGuide())
				end,
				onToggleSettings = function()
					localSettings(not localSettings())
				end,
				onSpectate = function()
					localSpectate(not localSpectate())
				end,
			}),
		})
	end,
}
