--!strict
-- Pure-Luau Ticket 09 interaction catalog & deterministic state reducer for Sky-Carrier Lobby.
-- Zero Roblox runtime dependencies so offline Lune unit tests validate every contract directly.

export type LaunchPadSpec = {
	padId: string,
	moduleId: string,
	label: string,
	capacity: number,
	accentHex: string,
	modeHint: string,
}

export type StationPromptSpec = {
	stationId: string,
	actionText: string,
	objectText: string,
	panelTitle: string,
	panelSubtitle: string,
	stubActions: { string },
	accentHex: string,
	maxActivationDistance: number,
}

export type HudShortcutSpec = {
	id: string,
	stationId: string,
	label: string,
	fullLabel: string,
	accentHex: string,
}

export type PadReadyStatus = "Idle" | "Ready" | "Queued"
export type LobbyTeleportKind = "Pad" | "Mode" | "Station"

export type LobbyInteractionView = {
	activeStationId: string?,
	activePadId: string?,
	padStatus: PadReadyStatus,
	lastStubMessage: string?,
	dismissedPadId: string?,
	dismissedStationId: string?,
}

local function makeLaunchPad(
	padId: string,
	moduleId: string,
	label: string,
	capacity: number,
	accentHex: string,
	modeHint: string
): LaunchPadSpec
	return table.freeze({
		padId = padId,
		moduleId = moduleId,
		label = label,
		capacity = capacity,
		accentHex = accentHex,
		modeHint = modeHint,
	})
end

local function makeStationPrompt(
	stationId: string,
	actionText: string,
	objectText: string,
	panelTitle: string,
	panelSubtitle: string,
	stubActions: { string },
	accentHex: string,
	maxActivationDistance: number
): StationPromptSpec
	return table.freeze({
		stationId = stationId,
		actionText = actionText,
		objectText = objectText,
		panelTitle = panelTitle,
		panelSubtitle = panelSubtitle,
		stubActions = table.freeze(stubActions),
		accentHex = accentHex,
		maxActivationDistance = maxActivationDistance,
	})
end

local function makeShortcut(
	id: string,
	stationId: string,
	label: string,
	fullLabel: string,
	accentHex: string
): HudShortcutSpec
	return table.freeze({
		id = id,
		stationId = stationId,
		label = label,
		fullLabel = fullLabel,
		accentHex = accentHex,
	})
end

local LobbyInteractionCatalog = {}

LobbyInteractionCatalog.TAG_LAUNCH_PAD = "LobbyLaunchPad"
LobbyInteractionCatalog.TAG_LAUNCH_PAD_VISUAL = "LobbyLaunchPadVisual"
LobbyInteractionCatalog.TAG_STATION_PROMPT = "LobbyStationPrompt"
LobbyInteractionCatalog.TAG_BINDING = "LobbyInteractionBinding"
LobbyInteractionCatalog.BINDINGS_FOLDER_NAME = "LobbyBindings"
LobbyInteractionCatalog.READY_HIGHLIGHT_HEX = "#F0FDFA"

local launchPadsList: { LaunchPadSpec } = {
	makeLaunchPad(
		"mothership_breach_main",
		"mothership_breach",
		"MOTHERSHIP BREACH",
		1,
		"#FF453A",
		"Solo Raid Launch"
	),
	makeLaunchPad(
		"coop_2p_pod_1",
		"coop_2p",
		"2P CO-OP · POD 1",
		2,
		"#38BDF8",
		"2-Player Drop Pod"
	),
	makeLaunchPad(
		"coop_2p_pod_2",
		"coop_2p",
		"2P CO-OP · POD 2",
		2,
		"#38BDF8",
		"2-Player Drop Pod"
	),
	makeLaunchPad(
		"coop_4p_squad_a",
		"coop_4p",
		"4P CO-OP · SQUAD A",
		4,
		"#FB923C",
		"4-Player Squad Pod"
	),
	makeLaunchPad(
		"coop_4p_squad_b",
		"coop_4p",
		"4P CO-OP · SQUAD B",
		4,
		"#FB923C",
		"4-Player Squad Pod"
	),
	makeLaunchPad(
		"pvp_duel_1",
		"pvp_arena",
		"PVP ARENA · DUEL PAD 1",
		1,
		"#38BDF8",
		"1v1 Holo Duel Challenger"
	),
	makeLaunchPad(
		"pvp_duel_2",
		"pvp_arena",
		"PVP ARENA · DUEL PAD 2",
		1,
		"#F43F5E",
		"1v1 Holo Duel Opponent"
	),
}
LobbyInteractionCatalog.LAUNCH_PADS = table.freeze(launchPadsList)

local launchPadById: { [string]: LaunchPadSpec } = {}
for _, pad in ipairs(launchPadsList) do
	launchPadById[pad.padId] = pad
end

local stationPromptsMap: { [string]: StationPromptSpec } = {
	command_tablet = makeStationPrompt(
		"command_tablet",
		"Open Tablet",
		"Command Tablet",
		"COMMAND TABLET",
		"Spectate live matches or create and join custom lobbies.",
		{ "Browse Live Matches", "Create Custom Lobby", "Join by Code" },
		"#00E5FF",
		14
	),
	units = makeStationPrompt(
		"units",
		"Manage Units",
		"Units Bay",
		"UNITS",
		"Upgrade Defenders and Champions with Lobby Gold and Scrolls.",
		{ "Defenders Roster", "Champions Recipes", "Auto-Upgrade" },
		"#3B82F6",
		14
	),
	classes = makeStationPrompt(
		"classes",
		"Select Class",
		"Avatar Classes",
		"CLASSES",
		"Equip Tactician, Breaker, or Broker avatar loadout.",
		{ "Tactician", "Breaker", "Broker" },
		"#2DD4BF",
		14
	),
	charms = makeStationPrompt(
		"charms",
		"Open Charms",
		"Charm Vault",
		"CHARMS",
		"Roll Utility, Core, and Champion Charm sheets.",
		{ "Utility Charms", "Core Charms", "Champion Charms" },
		"#22C55E",
		14
	),
	afk_patrol = makeStationPrompt(
		"afk_patrol",
		"Claim Vault",
		"AFK Patrol",
		"AFK PATROL",
		"Collect passive Lobby Gold from cloud-edge patrol Units.",
		{ "Claim Gold Vault", "Assign Patrol Units" },
		"#FACC15",
		14
	),
	shop = makeStationPrompt(
		"shop",
		"Open Shop",
		"Syndicate Shop",
		"SHOP",
		"Daily supply crates, bundles, and featured offers.",
		{ "Daily Crates", "Featured Bundles" },
		"#EC4899",
		14
	),
	battlepass = makeStationPrompt(
		"battlepass",
		"View Pass",
		"Battlepass",
		"BATTLEPASS",
		"Track season milestones up to the Tier 50 Champion reward.",
		{ "Claim Milestones", "Season Quests" },
		"#F59E0B",
		14
	),
	clan_hall = makeStationPrompt(
		"clan_hall",
		"Open Clan",
		"Clan Hall",
		"CLAN HALL",
		"Coordinate guild expeditions and browse the Clan Shop.",
		{ "Guild Expeditions", "Clan Shop", "Roster" },
		"#8B5CF6",
		14
	),
	leaderboards = makeStationPrompt(
		"leaderboards",
		"View Ranks",
		"Leaderboards",
		"LEADERBOARDS",
		"Top commanders across Mothership Breach, PvP Arena, and Clans.",
		{ "Mothership Breach", "PvP Arena", "Clans" },
		"#FDE047",
		14
	),
	server_buffs = makeStationPrompt(
		"server_buffs",
		"Inspect Buffs",
		"Server Buffs",
		"SERVER BUFFS",
		"Community Mothership Breach milestones active for this server.",
		{ "+10% Gold Active", "+15% XP (82%)", "+5% Boss DMG" },
		"#34D399",
		14
	),
}
LobbyInteractionCatalog.STATION_PROMPTS = table.freeze(stationPromptsMap)

local shortcutsList: { HudShortcutSpec } = {
	makeShortcut("units", "units", "Units", "Units", "#3B82F6"),
	makeShortcut("classes", "classes", "Classes", "Classes", "#2DD4BF"),
	makeShortcut("charms", "charms", "Charms", "Charms", "#22C55E"),
	makeShortcut("shop", "shop", "Shop", "Shop", "#EC4899"),
	makeShortcut("battlepass", "battlepass", "Pass", "Battlepass", "#F59E0B"),
	makeShortcut("clan_hall", "clan_hall", "Clans", "Clan Hall", "#8B5CF6"),
	makeShortcut("command_tablet", "command_tablet", "Tablet", "Command Tablet", "#00E5FF"),
}
LobbyInteractionCatalog.HUD_SHORTCUTS = table.freeze(shortcutsList)

local shortcutByStationId: { [string]: HudShortcutSpec } = {}
for _, shortcut in ipairs(shortcutsList) do
	shortcutByStationId[shortcut.stationId] = shortcut
end

function LobbyInteractionCatalog.containsPoint(
	frame: CFrame,
	size: Vector3,
	position: Vector3
): boolean
	local rel = frame:PointToObjectSpace(position)
	local half = size * 0.5
	return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z
end

function LobbyInteractionCatalog.getLaunchPad(padId: string): LaunchPadSpec?
	return launchPadById[padId]
end

function LobbyInteractionCatalog.getStationPrompt(stationId: string): StationPromptSpec?
	return stationPromptsMap[stationId]
end

local MODE_ALIASES: { [string]: string } = table.freeze({
	mothership_breach = "mothership_breach",
	breach = "mothership_breach",
	coop_2p = "coop_2p",
	["2p"] = "coop_2p",
	coop_4p = "coop_4p",
	["4p"] = "coop_4p",
	pvp_arena = "pvp_arena",
	pvp = "pvp_arena",
})

local function normalizeModeId(modeId: string): string?
	return MODE_ALIASES[string.lower(modeId)]
end

function LobbyInteractionCatalog.resolveModePadId(
	modeId: string,
	padOccupancy: { [string]: number }?
): string?
	local canonical = normalizeModeId(modeId)
	if canonical == nil then
		return nil
	end

	local bestWaitingPod: string? = nil
	local bestWaitingCount = -1
	local firstEmptyPod: string? = nil
	local leastCrowdedPod: string? = nil
	local leastCrowdedCount = math.huge

	for _, pad in ipairs(launchPadsList) do
		if pad.moduleId == canonical then
			local count = if padOccupancy ~= nil then (padOccupancy[pad.padId] or 0) else 0
			if count < pad.capacity then
				if count > 0 then
					if count > bestWaitingCount then
						bestWaitingCount = count
						bestWaitingPod = pad.padId
					end
				elseif firstEmptyPod == nil then
					firstEmptyPod = pad.padId
				end
			end
			if count < leastCrowdedCount then
				leastCrowdedCount = count
				leastCrowdedPod = pad.padId
			end
		end
	end

	return bestWaitingPod or firstEmptyPod or leastCrowdedPod
end

function LobbyInteractionCatalog.isValidTeleportTarget(
	kind: LobbyTeleportKind,
	targetId: string
): boolean
	if kind == "Pad" then
		return launchPadById[targetId] ~= nil
	elseif kind == "Mode" then
		return LobbyInteractionCatalog.resolveModePadId(targetId) ~= nil
	elseif kind == "Station" then
		return stationPromptsMap[targetId] ~= nil
	end
	return false
end

function LobbyInteractionCatalog.clearDismissalForTeleport(
	view: LobbyInteractionView,
	kind: LobbyTeleportKind,
	targetId: string
): LobbyInteractionView
	if kind == "Station" then
		if view.dismissedStationId ~= targetId then
			return view
		end
		return table.freeze({
			activeStationId = view.activeStationId,
			activePadId = view.activePadId,
			padStatus = view.padStatus,
			lastStubMessage = view.lastStubMessage,
			dismissedPadId = view.dismissedPadId,
			dismissedStationId = nil,
		})
	elseif kind == "Pad" then
		if view.dismissedPadId ~= targetId then
			return view
		end
		return table.freeze({
			activeStationId = view.activeStationId,
			activePadId = view.activePadId,
			padStatus = view.padStatus,
			lastStubMessage = view.lastStubMessage,
			dismissedPadId = nil,
			dismissedStationId = view.dismissedStationId,
		})
	elseif kind == "Mode" then
		local canonical = normalizeModeId(targetId)
		local dismissedPad = if view.dismissedPadId ~= nil
			then launchPadById[view.dismissedPadId]
			else nil
		if canonical == nil or dismissedPad == nil or dismissedPad.moduleId ~= canonical then
			return view
		end
		return table.freeze({
			activeStationId = view.activeStationId,
			activePadId = view.activePadId,
			padStatus = view.padStatus,
			lastStubMessage = view.lastStubMessage,
			dismissedPadId = nil,
			dismissedStationId = view.dismissedStationId,
		})
	end
	return view
end

function LobbyInteractionCatalog.getShortcutByStationId(stationId: string): HudShortcutSpec?
	return shortcutByStationId[stationId]
end

function LobbyInteractionCatalog.createInitialView(): LobbyInteractionView
	return table.freeze({
		activeStationId = nil,
		activePadId = nil,
		padStatus = "Idle" :: PadReadyStatus,
		lastStubMessage = nil,
		dismissedPadId = nil,
		dismissedStationId = nil,
	})
end

function LobbyInteractionCatalog.openStation(
	view: LobbyInteractionView,
	stationId: string
): LobbyInteractionView
	if stationPromptsMap[stationId] == nil then
		return view
	end
	if view.activeStationId == stationId and view.dismissedStationId ~= stationId then
		return view
	end
	return table.freeze({
		activeStationId = stationId,
		activePadId = view.activePadId,
		padStatus = view.padStatus,
		lastStubMessage = nil,
		dismissedPadId = view.dismissedPadId,
		dismissedStationId = if view.dismissedStationId == stationId
			then nil
			else view.dismissedStationId,
	})
end

function LobbyInteractionCatalog.toggleStation(
	view: LobbyInteractionView,
	stationId: string
): LobbyInteractionView
	if view.activeStationId == stationId then
		return LobbyInteractionCatalog.closeStation(view)
	end
	return LobbyInteractionCatalog.openStation(view, stationId)
end

function LobbyInteractionCatalog.closeStation(view: LobbyInteractionView): LobbyInteractionView
	if view.activeStationId == nil then
		return view
	end
	return table.freeze({
		activeStationId = nil,
		activePadId = view.activePadId,
		padStatus = view.padStatus,
		lastStubMessage = nil,
		dismissedPadId = view.dismissedPadId,
		dismissedStationId = view.dismissedStationId,
	})
end

function LobbyInteractionCatalog.dismissStation(view: LobbyInteractionView): LobbyInteractionView
	if view.activeStationId == nil then
		return view
	end
	return table.freeze({
		activeStationId = nil,
		activePadId = view.activePadId,
		padStatus = view.padStatus,
		lastStubMessage = nil,
		dismissedPadId = view.dismissedPadId,
		dismissedStationId = view.activeStationId,
	})
end

function LobbyInteractionCatalog.enterStation(
	view: LobbyInteractionView,
	stationId: string
): LobbyInteractionView
	if stationPromptsMap[stationId] == nil then
		return view
	end
	if view.dismissedStationId == stationId then
		return view
	end
	return LobbyInteractionCatalog.openStation(view, stationId)
end

function LobbyInteractionCatalog.leaveStation(
	view: LobbyInteractionView,
	stationId: string
): LobbyInteractionView
	if view.activeStationId ~= stationId and view.dismissedStationId ~= stationId then
		return view
	end
	return table.freeze({
		activeStationId = if view.activeStationId == stationId then nil else view.activeStationId,
		activePadId = view.activePadId,
		padStatus = view.padStatus,
		lastStubMessage = if view.activeStationId == stationId then nil else view.lastStubMessage,
		dismissedPadId = view.dismissedPadId,
		dismissedStationId = if view.dismissedStationId == stationId
			then nil
			else view.dismissedStationId,
	})
end

function LobbyInteractionCatalog.enterLaunchPad(
	view: LobbyInteractionView,
	padId: string
): LobbyInteractionView
	local pad = launchPadById[padId]
	if pad == nil then
		return view
	end
	if view.dismissedPadId == pad.padId then
		return view
	end
	if view.activePadId == pad.padId then
		return view
	end
	return table.freeze({
		activeStationId = view.activeStationId,
		activePadId = pad.padId,
		padStatus = "Ready" :: PadReadyStatus,
		lastStubMessage = string.format("%s READY (1/%d)", pad.label, pad.capacity),
		dismissedPadId = view.dismissedPadId,
		dismissedStationId = view.dismissedStationId,
	})
end

function LobbyInteractionCatalog.dismissLaunchPad(view: LobbyInteractionView): LobbyInteractionView
	if view.activePadId == nil then
		return view
	end
	return table.freeze({
		activeStationId = view.activeStationId,
		activePadId = nil,
		padStatus = "Idle" :: PadReadyStatus,
		lastStubMessage = if view.activeStationId == nil then nil else view.lastStubMessage,
		dismissedPadId = view.activePadId,
		dismissedStationId = view.dismissedStationId,
	})
end

function LobbyInteractionCatalog.leaveLaunchPad(
	view: LobbyInteractionView,
	padId: string
): LobbyInteractionView
	if view.activePadId ~= padId and view.dismissedPadId ~= padId then
		return view
	end
	local clearingActive = view.activePadId == padId
	return table.freeze({
		activeStationId = view.activeStationId,
		activePadId = if clearingActive then nil else view.activePadId,
		padStatus = if clearingActive then "Idle" :: PadReadyStatus else view.padStatus,
		lastStubMessage = if clearingActive and view.activeStationId == nil
			then nil
			else view.lastStubMessage,
		dismissedPadId = if view.dismissedPadId == padId then nil else view.dismissedPadId,
		dismissedStationId = view.dismissedStationId,
	})
end

function LobbyInteractionCatalog.triggerLaunchStub(view: LobbyInteractionView): LobbyInteractionView
	if view.activePadId == nil then
		return view
	end
	local pad = launchPadById[view.activePadId]
	if pad == nil then
		return view
	end
	return table.freeze({
		activeStationId = view.activeStationId,
		activePadId = view.activePadId,
		padStatus = "Queued" :: PadReadyStatus,
		lastStubMessage = string.format("Matchmaking stub queued: %s", pad.label),
		dismissedPadId = view.dismissedPadId,
		dismissedStationId = view.dismissedStationId,
	})
end

function LobbyInteractionCatalog.triggerStationAction(
	view: LobbyInteractionView,
	stationId: string,
	actionLabel: string
): LobbyInteractionView
	local prompt = stationPromptsMap[stationId]
	if prompt == nil then
		return view
	end
	return table.freeze({
		activeStationId = view.activeStationId,
		activePadId = view.activePadId,
		padStatus = view.padStatus,
		lastStubMessage = string.format("%s · %s (stub)", prompt.panelTitle, actionLabel),
		dismissedPadId = view.dismissedPadId,
		dismissedStationId = view.dismissedStationId,
	})
end

return table.freeze(LobbyInteractionCatalog)
