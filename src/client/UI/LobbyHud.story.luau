--!strict

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local LobbyInteractionCatalog =
	require("@game/ReplicatedStorage/Shared/Modules/LobbyInteractionCatalog")
local HudHelpers = require("./HudHelpers")
local LobbyHud = require("./LobbyHud")

return {
	vide = Vide,
	controls = {
		activeStation = "command_tablet",
		activePad = "mothership_breach_main",
		viewportScale = 1,
	},
	story = function(props: { controls: { [string]: any } })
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

		return LobbyHud({
			interactionState = stateDerived,
			viewportScale = scaleDerived,
			settings = Vide.source(HudHelpers.createMockSettings()),
			onToggleStation = function() end,
			onCloseStation = function() end,
			onDismissLaunchPad = function() end,
			onStationAction = function() end,
			onTriggerLaunch = function() end,
		})
	end,
}
