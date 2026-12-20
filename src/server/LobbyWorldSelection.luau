--!strict

type Layout = typeof(require("@game/ReplicatedStorage/Shared/Modules/LobbyLayoutConfig"))
type Catalog = typeof(require("@game/ReplicatedStorage/Shared/Modules/LobbyInteractionCatalog"))

local LobbyWorldSelection = {}

local function check(condition: boolean, message: string): ()
	if not condition then
		error(message, 0)
	end
end

local function uniqueChild(parent: Instance, name: string): Instance?
	local match: Instance? = nil
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == name then
			if match ~= nil then
				error("Rename the duplicate " .. child:GetFullName() .. " before starting HQ", 0)
			end
			match = child
		end
	end
	return match
end

local function checkGroup(group: Instance): ()
	check(
		group:IsA("Folder") or group:IsA("Model"),
		group:GetFullName() .. " must be a Folder or Model"
	)
end

local function requireGroup(parent: Instance, name: string): Instance
	local group = uniqueChild(parent, name)
	if group == nil then
		error("Restore missing " .. parent:GetFullName() .. "." .. name, 0)
	end
	checkGroup(group)
	if group:FindFirstChildWhichIsA("BasePart", true) == nil then
		error("Restore geometry in " .. group:GetFullName(), 0)
	end
	return group
end

local function deckTiers(decks: Instance, layout: Layout): { [string]: Instance }
	local tiers: { [string]: Instance } = {}
	for _, group in decks:GetChildren() do
		local tier = group.Name
		if layout.TIERS[tier] ~= nil then
			check(not tiers[tier], "Duplicate deck tier " .. tier)
			checkGroup(group)
			tiers[tier] = group
		end
	end
	return tiers
end

local function requireSpawn(root: Instance): SpawnLocation
	local spawn: SpawnLocation? = nil
	for _, item in root:GetDescendants() do
		if item.Name == "HQSpawnLocation" or item:IsA("SpawnLocation") then
			if
				not (
					item:IsA("SpawnLocation")
					and item.Name == "HQSpawnLocation"
					and item.Enabled
					and item.Anchored
				)
			then
				error("Expected an enabled, anchored HQSpawnLocation at " .. item:GetFullName(), 0)
			end
			if spawn ~= nil then
				error("Duplicate HQSpawnLocation at " .. item:GetFullName(), 0)
			end
			spawn = item
		end
	end
	if spawn == nil then
		error("Restore HQSpawnLocation in " .. root:GetFullName(), 0)
	end
	return spawn
end

function LobbyWorldSelection.arrivalFrame(spawn: SpawnLocation, clearance: number): CFrame
	return spawn.CFrame + spawn.CFrame.UpVector * (spawn.Size.Y / 2 + clearance)
end

function LobbyWorldSelection.padArrivalFrame(pad: BasePart, clearance: number): CFrame
	local halfY = pad.Size.Y * 0.5
	local localY = math.clamp(clearance - halfY, -halfY + 0.25, halfY - 0.25)
	return pad.CFrame + pad.CFrame.UpVector * localY
end

function LobbyWorldSelection.stationArrivalFrame(
	anchorPart: BasePart,
	clearance: number,
	standOffset: number?,
	floorY: number?
): CFrame
	-- Every StationInteract_<id> anchor's LookVector points INTO the station module,
	-- so -flatLook points outward onto the open deck.
	-- Express the world offset in the anchor's orthonormal basis so both Roblox and Lune work
	-- without referencing Roblox globals.
	local frame = anchorPart.CFrame
	local look = frame.LookVector
	local up = frame.UpVector
	local right = frame.RightVector
	local pos = frame.Position
	local flatX = look.X
	local flatZ = look.Z
	local flatMag = math.sqrt(flatX * flatX + flatZ * flatZ)
	if flatMag > 1e-4 then
		flatX /= flatMag
		flatZ /= flatMag
	else
		flatX = 0
		flatZ = -1
	end
	local offset = if standOffset ~= nil then standOffset else 3.0
	local deltaX = -flatX * offset
	local deltaZ = -flatZ * offset
	local deltaY = if floorY ~= nil then (floorY + clearance) - pos.Y else 0
	local shift = right * (deltaX * right.X + deltaY * right.Y + deltaZ * right.Z)
		+ up * (deltaX * up.X + deltaY * up.Y + deltaZ * up.Z)
		+ look * (deltaX * look.X + deltaY * look.Y + deltaZ * look.Z)
	return frame + shift
end

export type Anchors = {
	spawn: SpawnLocation,
	pads: { [string]: BasePart },
	visuals: { [string]: { BasePart } },
	prompts: { [string]: ProximityPrompt },
}

function LobbyWorldSelection.resolveInteractions(
	root: Instance,
	layout: Layout,
	catalog: Catalog
): Anchors
	local anchors: Anchors = { spawn = requireSpawn(root), pads = {}, visuals = {}, prompts = {} }
	local modules = requireGroup(root, "Modules")
	local byId: { [string]: Instance } = {}
	local stationParts: { [string]: BasePart } = {}
	for _, module in modules:GetChildren() do
		check(layout.getModuleById(module.Name) ~= nil, "Unknown module " .. module:GetFullName())
		check(not byId[module.Name], "Duplicate module " .. module:GetFullName())
		byId[module.Name] = module
	end
	for _, spec in layout.MODULES do
		check(byId[spec.id] :: any ~= nil, "Missing module " .. spec.id)
	end

	check(anchors.spawn:IsDescendantOf(byId.hq_spawn), "Move HQSpawnLocation into hq_spawn")

	for _, item in root:GetDescendants() do
		local trigger = item:HasTag(catalog.TAG_LAUNCH_PAD)
		local visual = item:HasTag(catalog.TAG_LAUNCH_PAD_VISUAL)
		if trigger or visual then
			local id = item:GetAttribute("LaunchPadId")
			local path = item:GetFullName()
			if not (item:IsA("BasePart") and item.Anchored and trigger ~= visual) then
				error("Invalid pad part " .. path, 0)
			end
			if type(id) ~= "string" then
				error("Missing LaunchPadId at " .. path, 0)
			end
			local spec = catalog.getLaunchPad(id)
			if spec == nil then
				error("Unknown LaunchPadId " .. id .. " at " .. path, 0)
			end
			local module = byId[spec.moduleId]
			local bay = uniqueChild(module, id)
			if not (bay and item:IsDescendantOf(bay)) then
				error("Misplaced pad piece for " .. id .. " at " .. path, 0)
			end
			if trigger then
				check(item:GetAttribute("ModuleId") == spec.moduleId, "Wrong ModuleId at " .. path)
				check(not anchors.pads[id], "Duplicate launch trigger " .. id .. " at " .. path)
				anchors.pads[id] = item
			else
				local hex = item:GetAttribute("BaseColorHex")
				check(
					type(hex) == "string" and hex:match("^#%x%x%x%x%x%x$") ~= nil,
					"Invalid BaseColorHex at " .. path
				)
				local pieces = anchors.visuals[id] or {}
				table.insert(pieces, item)
				anchors.visuals[id] = pieces
			end
		elseif
			item:GetAttribute("LaunchPadId") ~= nil or item:GetAttribute("BaseColorHex") ~= nil
		then
			error("Missing launch tag at " .. item:GetFullName(), 0)
		elseif item:HasTag(catalog.TAG_STATION_PROMPT) then
			local id = item:GetAttribute("StationId")
			local path = item:GetFullName()
			if not (item:IsA("ProximityPrompt") and item.Enabled) then
				error("Invalid prompt " .. path, 0)
			end
			if type(id) ~= "string" then
				error("Missing StationId at " .. path, 0)
			end
			check(catalog.getStationPrompt(id) ~= nil, "Unknown StationId " .. id .. " at " .. path)
			local part = item.Parent
			if
				not (
					part
					and part:IsA("BasePart")
					and part.Anchored
					and part:GetAttribute("StationId") == id
					and part:IsDescendantOf(byId[id])
				)
			then
				error("Wrong anchor for " .. id .. " at " .. path, 0)
			end
			check(not anchors.prompts[id], "Duplicate prompt " .. id .. " at " .. path)
			anchors.prompts[id] = item
		elseif item:GetAttribute("StationId") ~= nil then
			local id = item:GetAttribute("StationId")
			if
				not (
					item:IsA("BasePart")
					and type(id) == "string"
					and catalog.getStationPrompt(id) ~= nil
				)
			then
				error("Invalid station anchor " .. tostring(id) .. " at " .. item:GetFullName(), 0)
			end
			check(
				not stationParts[id],
				"Duplicate station anchor " .. id .. " at " .. item:GetFullName()
			)
			stationParts[id] = item
		end
	end
	for _, pad in catalog.LAUNCH_PADS do
		check(anchors.pads[pad.padId] :: any ~= nil, "Missing launch trigger for " .. pad.padId)
		check(anchors.visuals[pad.padId] ~= nil, "Missing pad visuals for " .. pad.padId)
	end
	for id in catalog.STATION_PROMPTS do
		check(anchors.prompts[id] :: any ~= nil, "Missing station prompt for " .. id)
		check(stationParts[id] == anchors.prompts[id].Parent, "Missing station anchor for " .. id)
	end
	for _, shortcut in catalog.HUD_SHORTCUTS do
		check(
			anchors.prompts[shortcut.stationId] :: any ~= nil,
			"Missing shortcut target " .. shortcut.stationId
		)
	end
	return anchors
end

function LobbyWorldSelection.findSaved(world: Instance, layout: Layout): Instance
	local root = uniqueChild(world, layout.SERVER_FOLDER_NAME)
	if root == nil then
		error(
			"Missing Workspace."
				.. layout.SERVER_FOLDER_NAME
				.. ". Open a fresh place with scripts/build-dev.ps1 (or scripts/build-dev.sh) or restore assets/exports/SkyCarrierLobby.rbxm from Git.",
			0
		)
	end
	if not root:IsA("Model") then
		error(root:GetFullName() .. " must be a Model", 0)
	end

	local modules = requireGroup(root, "Modules")
	for _, spec in ipairs(layout.MODULES) do
		requireGroup(modules, spec.id)
	end
	local stairs = requireGroup(root, "Stairs")
	for _, stair in ipairs(layout.STAIRS) do
		requireGroup(stairs, stair.id)
	end
	requireGroup(root, "Hull")
	local decks = requireGroup(root, "DeckTiers")
	local tiers = deckTiers(decks, layout)
	for _, slab in ipairs(layout.DECK_SLABS) do
		local parent: Instance? = tiers[slab.tier]
		if parent == nil then
			error("Restore deck tier " .. slab.tier, 0)
		end
		local part = uniqueChild(parent, slab.id)
		if not (part and part:IsA("BasePart")) then
			error("Restore deck slab " .. parent:GetFullName() .. "." .. slab.id, 0)
		end
		check(not uniqueChild(decks, slab.id), "Remove duplicate loose slab " .. slab.id)
		for _, other in tiers do
			check(other == parent or not uniqueChild(other, slab.id), "Duplicate slab " .. slab.id)
		end
	end
	for _, name in ipairs({ "Railings", "HoverThrusters", "ArrivalFraming" }) do
		requireGroup(root, name)
	end

	requireSpawn(root)
	return root
end

return table.freeze(LobbyWorldSelection)
