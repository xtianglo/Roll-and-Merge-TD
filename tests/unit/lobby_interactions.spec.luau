--!strict
-- Offline Lune unit tests validating Ticket 09 LobbyInteractionCatalog data & state transitions.

local frktest = require("../vendor/frktest/frktest")
local LobbyLayoutConfig = require("../../src/shared/Modules/LobbyLayoutConfig")
local LobbyInteractionCatalog = require("../../src/shared/Modules/LobbyInteractionCatalog")

local test = frktest.test
local check = frktest.assert.check

local REQUIRED_PROMPT_STATIONS = {
	"command_tablet",
	"units",
	"classes",
	"charms",
	"afk_patrol",
	"shop",
	"battlepass",
	"clan_hall",
	"leaderboards",
	"server_buffs",
}

local EXPECTED_SHORTCUT_STATIONS = {
	"units",
	"classes",
	"charms",
	"shop",
	"battlepass",
	"clan_hall",
	"command_tablet",
}

test.suite("LobbyInteractionCatalog", function()
	test.case("defines all 7 launch pads referencing valid LobbyLayoutConfig modules", function()
		check.equal(#LobbyInteractionCatalog.LAUNCH_PADS, 7)

		local countsByModule: { [string]: number } = {}
		local seenPadIds: { [string]: boolean } = {}
		for _, pad in ipairs(LobbyInteractionCatalog.LAUNCH_PADS) do
			check.is_false(seenPadIds[pad.padId] == true, "Duplicate padId: " .. pad.padId)
			seenPadIds[pad.padId] = true

			check.not_nil(LobbyLayoutConfig.getModuleById(pad.moduleId))
			check.not_nil(LobbyInteractionCatalog.getLaunchPad(pad.padId))
			check.is_true(#pad.label > 0)
			check.is_true(#pad.modeHint > 0)
			check.is_true(pad.capacity >= 1 and pad.capacity <= 4)

			countsByModule[pad.moduleId] = (countsByModule[pad.moduleId] or 0) + 1
		end

		check.equal(countsByModule["mothership_breach"], 1)
		check.equal(countsByModule["coop_2p"], 2)
		check.equal(countsByModule["coop_4p"], 2)
		check.equal(countsByModule["pvp_arena"], 2)
	end)

	test.case("defines walk-up station prompts for all meta, social, and buff stations", function()
		for _, stationId in ipairs(REQUIRED_PROMPT_STATIONS) do
			check.not_nil(LobbyLayoutConfig.getModuleById(stationId))
			local prompt = LobbyInteractionCatalog.getStationPrompt(stationId)
			check.not_nil(prompt)
			assert(prompt ~= nil)
			check.equal(prompt.stationId, stationId)
			check.is_true(#prompt.actionText > 0)
			check.is_true(#prompt.objectText > 0)
			check.is_true(#prompt.panelTitle > 0)
			check.is_true(#prompt.panelSubtitle > 0)
			check.is_true(#prompt.stubActions >= 2 and #prompt.stubActions <= 3)
			check.is_true(prompt.maxActivationDistance > 0)
		end
	end)

	test.case("defines all 7 compact mobile HUD shortcuts mapping to valid stations", function()
		check.equal(#LobbyInteractionCatalog.HUD_SHORTCUTS, 7)

		for idx, expectedStationId in ipairs(EXPECTED_SHORTCUT_STATIONS) do
			local shortcut = LobbyInteractionCatalog.HUD_SHORTCUTS[idx]
			check.not_nil(shortcut)
			check.equal(shortcut.stationId, expectedStationId)
			check.is_true(#shortcut.label > 0)
			check.is_true(#shortcut.fullLabel > 0)
			check.not_nil(LobbyInteractionCatalog.getStationPrompt(shortcut.stationId))
			check.not_nil(LobbyInteractionCatalog.getShortcutByStationId(shortcut.stationId))
		end
	end)

	test.case("transitions station panel and launch pad ready states deterministically", function()
		local state = LobbyInteractionCatalog.createInitialView()
		check.equal(state.activeStationId, nil)
		check.equal(state.activePadId, nil)
		check.equal(state.padStatus, "Idle")

		-- Reject unknown station id
		local unchanged = LobbyInteractionCatalog.openStation(state, "nonexistent_station")
		check.equal(unchanged.activeStationId, nil)

		-- Open, toggle closed, and reopen valid station
		state = LobbyInteractionCatalog.openStation(state, "command_tablet")
		check.equal(state.activeStationId, "command_tablet")

		state = LobbyInteractionCatalog.toggleStation(state, "command_tablet")
		check.equal(state.activeStationId, nil)

		state = LobbyInteractionCatalog.toggleStation(state, "units")
		check.equal(state.activeStationId, "units")

		-- Trigger station stub action
		state = LobbyInteractionCatalog.triggerStationAction(state, "units", "Defenders Roster")
		check.not_nil(state.lastStubMessage)
		assert(state.lastStubMessage ~= nil)
		check.is_true(string.find(state.lastStubMessage, "Defenders Roster", 1, true) ~= nil)

		state = LobbyInteractionCatalog.closeStation(state)
		check.equal(state.activeStationId, nil)

		-- Enter launch pad -> Ready -> Trigger launch stub -> Queued
		state = LobbyInteractionCatalog.enterLaunchPad(state, "mothership_breach_main")
		check.equal(state.activePadId, "mothership_breach_main")
		check.equal(state.padStatus, "Ready")

		state = LobbyInteractionCatalog.triggerLaunchStub(state)
		check.equal(state.padStatus, "Queued")
		check.not_nil(state.lastStubMessage)

		-- Leaving a different pad ID does not clobber the active pad
		local stillOnPad = LobbyInteractionCatalog.leaveLaunchPad(state, "coop_2p_pod_1")
		check.equal(stillOnPad.activePadId, "mothership_breach_main")
		check.equal(stillOnPad.padStatus, "Queued")

		-- Leaving the active pad resets cleanly to Idle and clears pad stub message
		state = LobbyInteractionCatalog.leaveLaunchPad(state, "mothership_breach_main")
		check.equal(state.activePadId, nil)
		check.equal(state.padStatus, "Idle")
		check.equal(state.lastStubMessage, nil)

		-- Opening a station after stepping on a launch pad does not leak pad stub message
		state = LobbyInteractionCatalog.enterLaunchPad(state, "mothership_breach_main")
		check.not_nil(state.lastStubMessage)
		state = LobbyInteractionCatalog.openStation(state, "shop")
		check.equal(state.activeStationId, "shop")
		check.equal(state.lastStubMessage, nil)
	end)

	test.case("auto-opens station on proximity enter and auto-closes on walk-out", function()
		local state = LobbyInteractionCatalog.createInitialView()
		check.equal(state.dismissedPadId, nil)
		check.equal(state.dismissedStationId, nil)

		-- Unknown station ignored
		local unknown = LobbyInteractionCatalog.enterStation(state, "nonexistent_station")
		check.equal(unknown.activeStationId, nil)

		-- Valid station auto-opens
		state = LobbyInteractionCatalog.enterStation(state, "units")
		check.equal(state.activeStationId, "units")

		-- Leaving a different station does not close active station
		local otherLeave = LobbyInteractionCatalog.leaveStation(state, "shop")
		check.equal(otherLeave.activeStationId, "units")

		-- Walking out closes the active station
		state = LobbyInteractionCatalog.leaveStation(state, "units")
		check.equal(state.activeStationId, nil)
	end)

	test.case(
		"suppresses station auto-reopen after X dismiss until walk-out and re-entry",
		function()
			local state = LobbyInteractionCatalog.createInitialView()
			state = LobbyInteractionCatalog.enterStation(state, "units")
			check.equal(state.activeStationId, "units")

			-- Dismissing with X closes and suppresses auto-reopen while inside circle
			state = LobbyInteractionCatalog.dismissStation(state)
			check.equal(state.activeStationId, nil)
			check.equal(state.dismissedStationId, "units")

			-- Re-polling enterStation stays suppressed
			local suppressed = LobbyInteractionCatalog.enterStation(state, "units")
			check.equal(suppressed.activeStationId, nil)
			check.equal(suppressed.dismissedStationId, "units")

			-- Walking out while activeStationId is nil clears the dismissal
			state = LobbyInteractionCatalog.leaveStation(state, "units")
			check.equal(state.activeStationId, nil)
			check.equal(state.dismissedStationId, nil)

			-- Re-entering reopens automatically
			state = LobbyInteractionCatalog.enterStation(state, "units")
			check.equal(state.activeStationId, "units")

			-- Explicit openStation (e.g., ProximityPrompt trigger) clears dismissal and opens
			state = LobbyInteractionCatalog.dismissStation(state)
			check.equal(state.activeStationId, nil)
			check.equal(state.dismissedStationId, "units")
			state = LobbyInteractionCatalog.openStation(state, "units")
			check.equal(state.activeStationId, "units")
			check.equal(state.dismissedStationId, nil)
		end
	)

	test.case(
		"suppresses launch pad auto-reopen after X dismiss until walk-out and re-entry",
		function()
			local state = LobbyInteractionCatalog.createInitialView()
			state = LobbyInteractionCatalog.enterLaunchPad(state, "mothership_breach_main")
			check.equal(state.activePadId, "mothership_breach_main")
			check.equal(state.padStatus, "Ready")

			-- Idempotent re-enter preserves Queued status
			local queued = LobbyInteractionCatalog.triggerLaunchStub(state)
			check.equal(queued.padStatus, "Queued")
			local stillQueued =
				LobbyInteractionCatalog.enterLaunchPad(queued, "mothership_breach_main")
			check.equal(stillQueued.padStatus, "Queued")

			-- Dismissing with X closes pad banner and suppresses auto-reopen
			state = LobbyInteractionCatalog.dismissLaunchPad(state)
			check.equal(state.activePadId, nil)
			check.equal(state.padStatus, "Idle")
			check.equal(state.dismissedPadId, "mothership_breach_main")
			check.equal(state.lastStubMessage, nil)

			-- Re-entering while dismissed stays suppressed
			local suppressed =
				LobbyInteractionCatalog.enterLaunchPad(state, "mothership_breach_main")
			check.equal(suppressed.activePadId, nil)
			check.equal(suppressed.padStatus, "Idle")
			check.equal(suppressed.dismissedPadId, "mothership_breach_main")

			-- Leaving a different pad does not clear the dismissal
			local otherLeave = LobbyInteractionCatalog.leaveLaunchPad(state, "coop_2p_pod_1")
			check.equal(otherLeave.dismissedPadId, "mothership_breach_main")

			-- Leaving the dismissed pad clears the dismissal even though activePadId is nil
			state = LobbyInteractionCatalog.leaveLaunchPad(state, "mothership_breach_main")
			check.equal(state.activePadId, nil)
			check.equal(state.dismissedPadId, nil)

			-- Re-entering reopens cleanly
			state = LobbyInteractionCatalog.enterLaunchPad(state, "mothership_breach_main")
			check.equal(state.activePadId, "mothership_breach_main")
			check.equal(state.padStatus, "Ready")
		end
	)

	test.case("clears matching dismissal for HUD re-teleport and resolves mode pods", function()
		-- Station re-teleport clears only matching dismissal
		local st = LobbyInteractionCatalog.createInitialView()
		st = LobbyInteractionCatalog.enterStation(st, "units")
		st = LobbyInteractionCatalog.dismissStation(st)
		local untouched = LobbyInteractionCatalog.clearDismissalForTeleport(st, "Station", "shop")
		check.equal(untouched.dismissedStationId, "units")
		st = LobbyInteractionCatalog.clearDismissalForTeleport(st, "Station", "units")
		check.equal(st.dismissedStationId, nil)
		st = LobbyInteractionCatalog.enterStation(st, "units")
		check.equal(st.activeStationId, "units")

		-- Pad re-teleport clears matching pad dismissal
		local pd = LobbyInteractionCatalog.createInitialView()
		pd = LobbyInteractionCatalog.enterLaunchPad(pd, "mothership_breach_main")
		pd = LobbyInteractionCatalog.dismissLaunchPad(pd)
		pd = LobbyInteractionCatalog.clearDismissalForTeleport(pd, "Pad", "mothership_breach_main")
		check.equal(pd.dismissedPadId, nil)
		pd = LobbyInteractionCatalog.enterLaunchPad(pd, "mothership_breach_main")
		check.equal(pd.activePadId, "mothership_breach_main")

		-- Mode re-teleport clears dismissal for pods belonging to that mode (including aliases)
		local m2 = LobbyInteractionCatalog.createInitialView()
		m2 = LobbyInteractionCatalog.enterLaunchPad(m2, "coop_2p_pod_2")
		m2 = LobbyInteractionCatalog.dismissLaunchPad(m2)
		local stillDismissed =
			LobbyInteractionCatalog.clearDismissalForTeleport(m2, "Mode", "mothership_breach")
		check.equal(stillDismissed.dismissedPadId, "coop_2p_pod_2")
		m2 = LobbyInteractionCatalog.clearDismissalForTeleport(m2, "Mode", "2P")
		check.equal(m2.dismissedPadId, nil)

		local m4 = LobbyInteractionCatalog.createInitialView()
		m4 = LobbyInteractionCatalog.enterLaunchPad(m4, "coop_4p_squad_b")
		m4 = LobbyInteractionCatalog.dismissLaunchPad(m4)
		m4 = LobbyInteractionCatalog.clearDismissalForTeleport(m4, "Mode", "4P")
		check.equal(m4.dismissedPadId, nil)

		local mb = LobbyInteractionCatalog.createInitialView()
		mb = LobbyInteractionCatalog.enterLaunchPad(mb, "mothership_breach_main")
		mb = LobbyInteractionCatalog.dismissLaunchPad(mb)
		mb = LobbyInteractionCatalog.clearDismissalForTeleport(mb, "Mode", "BREACH")
		check.equal(mb.dismissedPadId, nil)

		-- Mode pod selection prefers non-full pod with waiting players, else empty, else least crowded
		check.equal(LobbyInteractionCatalog.resolveModePadId("coop_2p"), "coop_2p_pod_1")
		check.equal(LobbyInteractionCatalog.resolveModePadId("2P"), "coop_2p_pod_1")
		check.equal(
			LobbyInteractionCatalog.resolveModePadId("coop_2p", {
				coop_2p_pod_1 = 0,
				coop_2p_pod_2 = 1,
			}),
			"coop_2p_pod_2"
		)
		check.equal(
			LobbyInteractionCatalog.resolveModePadId("coop_2p", {
				coop_2p_pod_1 = 2,
				coop_2p_pod_2 = 0,
			}),
			"coop_2p_pod_2"
		)
		check.equal(
			LobbyInteractionCatalog.resolveModePadId("4P", {
				coop_4p_squad_a = 1,
				coop_4p_squad_b = 3,
			}),
			"coop_4p_squad_b"
		)
		check.equal(
			LobbyInteractionCatalog.resolveModePadId("coop_2p", {
				coop_2p_pod_1 = 3,
				coop_2p_pod_2 = 2,
			}),
			"coop_2p_pod_2"
		)
		check.equal(LobbyInteractionCatalog.resolveModePadId("BREACH"), "mothership_breach_main")
		check.equal(LobbyInteractionCatalog.resolveModePadId("unknown_mode"), nil)

		-- Teleport target validation
		check.is_true(LobbyInteractionCatalog.isValidTeleportTarget("Station", "units"))
		check.is_false(LobbyInteractionCatalog.isValidTeleportTarget("Station", "nope"))
		check.is_true(LobbyInteractionCatalog.isValidTeleportTarget("Pad", "coop_2p_pod_1"))
		check.is_false(LobbyInteractionCatalog.isValidTeleportTarget("Pad", "nope"))
		check.is_true(LobbyInteractionCatalog.isValidTeleportTarget("Mode", "2P"))
		check.is_true(LobbyInteractionCatalog.isValidTeleportTarget("Mode", "coop_4p"))
		check.is_false(LobbyInteractionCatalog.isValidTeleportTarget("Mode", "nope"))
	end)
end)
