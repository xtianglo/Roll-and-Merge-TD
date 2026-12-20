--!strict
--#selene: allow(mixed_table)

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local Theme = require("@game/ReplicatedStorage/Shared/Devkit/Theme")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")
local HudHelpers = require("./HudHelpers")
local LobbyPlayDock = require("./LobbyPlayDock")

local create = Vide.create

return {
	vide = Vide,
	controls = {
		activeMode = "mothership_breach",
		highContrastText = false,
		largeText = false,
		reducedMotion = false,
	},
	story = function(props: { controls: { [string]: any } })
		local modeSource = Vide.source(
			HudHelpers.readControl(props.controls.activeMode, "mothership_breach") :: string?
		)
		Vide.effect(function()
			local ctrl = HudHelpers.readControl(props.controls.activeMode, "mothership_breach")
			if ctrl == "none" or ctrl == "" then
				modeSource(nil)
			else
				modeSource(ctrl)
			end
		end)

		local activeModeDerived = Vide.derive(function(): string?
			return modeSource()
		end)

		local settingsDerived = Vide.derive(function(): PlayerSettings.PlayerSettingsData
			local cfg = HudHelpers.createMockSettings()
			cfg.highContrastText = HudHelpers.readControl(props.controls.highContrastText, false)
			cfg.textSize = if HudHelpers.readControl(props.controls.largeText, false)
				then "Large"
				else "Normal"
			cfg.reducedMotion = HudHelpers.readControl(props.controls.reducedMotion, false)
			return cfg
		end)

		return create("Frame")({
			Name = "LobbyPlayDockStory",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Colors.Background,

			LobbyPlayDock({
				activeModeId = activeModeDerived,
				settings = settingsDerived,
				anchorPoint = Vector2.new(0.5, 0.5),
				position = UDim2.fromScale(0.5, 0.5),
				onSelectMode = function(modeId: string)
					modeSource(modeId)
				end,
			}),
		})
	end,
}
