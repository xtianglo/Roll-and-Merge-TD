--!strict

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local CombatTelemetry = require("@game/ReplicatedStorage/Shared/Modules/CombatTelemetry")
local MatchViewCodec = require("@game/ReplicatedStorage/Shared/Modules/MatchViewCodec")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")
local HudHelpers = require("./HudHelpers")
local MatchHud = require("./MatchHud")

return {
	vide = Vide,
	controls = {
		won = false,
		lost = false,
		settingsOpen = false,
		tooltipMode = "Tap",
		selectedTile = 1,
		viewportScale = 1,
	},
	story = function(props: { controls: { [string]: any } })
		local settingsSource = Vide.source(PlayerSettings.createDefault())
		local derivedSettings = Vide.derive(function()
			local current = PlayerSettings.clone(settingsSource())
			local mode = HudHelpers.readControl(props.controls.tooltipMode, "Tap")
			if mode == "Hold" or mode == "Off" or mode == "Tap" then
				current.keywordTooltips = mode
			end
			return current
		end)
		local localOpen = Vide.source(false)
		local telemetrySource = Vide.source(CombatTelemetry.createMockSnapshot("FullMatch", "Mine"))
		local stateDerived = Vide.derive(function()
			local mock = MatchViewCodec.createMockView()
			if HudHelpers.readControl(props.controls.won, false) then
				mock.status = "Won"
				mock.endReason = "VictoryWave50"
				mock.wave = 50
				mock.aliveMobs = 0
			elseif HudHelpers.readControl(props.controls.lost, false) then
				mock.status = "Lost"
				mock.endReason = "OverflowCountdown"
				mock.aliveMobs = mock.mobCap
			end
			return mock
		end)
		local selectedDerived = Vide.derive(function(): number?
			return HudHelpers.readControl(props.controls.selectedTile, 1)
		end)
		local settingsOpenDerived = Vide.derive(function(): boolean
			return HudHelpers.readControl(props.controls.settingsOpen, false) or localOpen()
		end)
		local scaleDerived = Vide.derive(function(): number
			local raw = HudHelpers.readControl(props.controls.viewportScale, 1)
			return if type(raw) == "number" then raw else 1
		end)
		local fpsSource = Vide.source("60 FPS | 32 ms")
		local avatarMoveModeSource = Vide.source(false)
		local matchActions: MatchViewCodec.MatchActionSink = {
			summon = function() end,
			mergeTile = function() end,
			peelRerollTile = function() end,
			sellTileUnit = function() end,
			purchaseUpgrade = function() end,
			selectDraftPick = function() end,
			triggerBounty = function() end,
			castAvatarSkill = function() end,
			toggleAvatarMoveMode = function()
				avatarMoveModeSource(not avatarMoveModeSource())
			end,
			restartMatch = function() end,
			returnToLobby = function() end,
			setTelemetrySubscription = function(_subscribed, windowId, scope)
				telemetrySource(CombatTelemetry.createMockSnapshot(windowId or "FullMatch", scope))
			end,
		}
		local settingsActions: PlayerSettings.SettingsActionSink = {
			toggleOpen = function()
				localOpen(not localOpen())
			end,
			close = function()
				localOpen(false)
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
		return MatchHud({
			matchState = stateDerived,
			telemetry = telemetrySource,
			selectedTile = selectedDerived,
			avatarMoveMode = avatarMoveModeSource,
			settings = derivedSettings,
			settingsOpen = settingsOpenDerived,
			viewportScale = scaleDerived,
			fpsPingText = fpsSource,
			matchActions = matchActions,
			settingsActions = settingsActions,
		})
	end,
}
