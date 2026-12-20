--!strict

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local LobbyInteractionCatalog =
	require("@game/ReplicatedStorage/Shared/Modules/LobbyInteractionCatalog")
local HudHelpers = require("./HudHelpers")
local LobbyLaunchBanner = require("./LobbyLaunchBanner")

return {
	vide = Vide,
	controls = {
		activePad = "mothership_breach_main",
		queued = false,
	},
	story = function(props: { controls: { [string]: any } })
		local stateDerived = Vide.derive(function(): LobbyInteractionCatalog.LobbyInteractionView
			local view = LobbyInteractionCatalog.createInitialView()
			local pad = HudHelpers.readControl(props.controls.activePad, "mothership_breach_main")
			if type(pad) == "string" and pad ~= "" and pad ~= "none" then
				view = LobbyInteractionCatalog.enterLaunchPad(view, pad)
				if HudHelpers.readControl(props.controls.queued, false) then
					view = LobbyInteractionCatalog.triggerLaunchStub(view)
				end
			end
			return view
		end)

		return LobbyLaunchBanner({
			interactionState = stateDerived,
			onTriggerLaunch = function() end,
			onDismissLaunchPad = function() end,
		})
	end,
}
