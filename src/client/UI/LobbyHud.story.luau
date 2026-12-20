--!strict

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local HudViewportLayout = require("@game/ReplicatedStorage/Shared/Modules/HudViewportLayout")
local LobbyInteractionCatalog =
	require("@game/ReplicatedStorage/Shared/Modules/LobbyInteractionCatalog")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")
local HudHelpers = require("./HudHelpers")
local LobbyHud = require("./LobbyHud")

local LOBBY = HudViewportLayout.LOBBY

return {
	vide = Vide,
	controls = {
		activeStation = "command_tablet",
		activePad = "mothership_breach_main",
		viewportScale = 1,
		settingsOpen = false,
		manualOpen = false,
		simulateTopbarInset = false,
	},
	story = function(props: { controls: { [string]: any } })
		local settingsSource = Vide.source(HudHelpers.createMockSettings())
		local localSettingsOpen = Vide.source(false)
		local localManualOpen = Vide.source(false)

		local stateDerived = Vide.derive(function(): LobbyInteractionCatalog.LobbyInteractionView
			local view = LobbyInteractionCatalog.createInitialView()
			local station = HudHelpers.readControl(props.controls.activeStation, "command_tablet")
			if type(station) == "string" and station ~= "" and station ~= "none" then
				view = LobbyInteractionCatalog.openStation(view, station)
			end
			local pad = HudHelpers.readControl(props.controls.activePad, "mothership_breach_main")
			if type(pad) == "string" and pad ~= "" and pad ~= "none" then
				view = LobbyInteractionCatalog.enterLaunchPad(view, pad)
			end
			return view
		end)

		local scaleDerived = Vide.derive(function(): number
			local raw = HudHelpers.readControl(props.controls.viewportScale, 1)
			return if type(raw) == "number" then raw else 1
		end)

		local settingsOpenDerived = Vide.derive(function(): boolean
			return HudHelpers.readControl(props.controls.settingsOpen, false) or localSettingsOpen()
		end)

		local manualOpenDerived = Vide.derive(function(): boolean
			return HudHelpers.readControl(props.controls.manualOpen, false) or localManualOpen()
		end)

		local topLeftOffsetXDerived = Vide.derive(function(): number
			local simulated = HudHelpers.readControl(props.controls.simulateTopbarInset, false)
			return if simulated then LOBBY.SIMULATED_CHAT_OFFSET_X else LOBBY.MARGIN
		end)

		local settingsActions: PlayerSettings.SettingsActionSink = {
			toggleOpen = function()
				localSettingsOpen(not localSettingsOpen())
			end,
			close = function()
				localSettingsOpen(false)
			end,
			updateSetting = function(patch: { [string]: any })
				local merged = PlayerSettings.clone(settingsSource()) :: { [string]: any }
				for k, v in pairs(patch) do
					merged[k] = v
				end
				settingsSource(PlayerSettings.sanitize(merged))
			end,
			applyPerformancePreset = function(preset)
				settingsSource(PlayerSettings.applyPerformancePreset(settingsSource(), preset))
			end,
			resetTab = function(tab)
				settingsSource(PlayerSettings.resetTab(settingsSource(), tab))
			end,
			resetAll = function()
				settingsSource(PlayerSettings.createDefault())
			end,
		}

		return LobbyHud({
			interactionState = stateDerived,
			viewportScale = scaleDerived,
			settings = settingsSource,
			settingsOpen = settingsOpenDerived,
			settingsActions = settingsActions,
			manualOpen = manualOpenDerived,
			onToggleManual = function()
				localManualOpen(not localManualOpen())
			end,
			onCloseManual = function()
				localManualOpen(false)
			end,
			mountMode = "Full",
			topLeftOffsetX = topLeftOffsetXDerived,
			onTeleportStation = function() end,
			onTeleportMode = function() end,
			onCloseStation = function() end,
			onDismissLaunchPad = function() end,
			onStationAction = function() end,
			onTriggerLaunch = function() end,
		})
	end,
}
