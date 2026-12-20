--!strict
-- Server-authoritative Sky-Carrier Lobby world lifecycle & spawn orientation service.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local LemonSignal = require("@game/ReplicatedStorage/Packages/LemonSignal")
local Trove = require("@game/ReplicatedStorage/Packages/Trove")
local StudioBridge = require("@game/ReplicatedStorage/Shared/Devkit/StudioBridge")
local NetServer = require("@game/ReplicatedStorage/Shared/Generated/Net/Server")
local NetTypes = require("@game/ReplicatedStorage/Shared/Generated/Net/Types")
local LobbyInteractionCatalog =
	require("@game/ReplicatedStorage/Shared/Modules/LobbyInteractionCatalog")
local LobbyLayoutConfig = require("@game/ReplicatedStorage/Shared/Modules/LobbyLayoutConfig")
local LobbyWorldSelection = require("../LobbyWorldSelection")

export type LaunchCallback = (player: Player, padId: string) -> ()

local TELEPORT_COOLDOWN_SEC = 0.35
local DEFAULT_STATION_STAND_OFFSET = 3.0

local LobbyService = {}

local serviceTrove = Trove.new()
local playerTroves: { [Player]: any } = {}
local lastTeleportAt: { [Player]: number } = {}
local floorRayParams = RaycastParams.new()
floorRayParams.FilterType = Enum.RaycastFilterType.Include
floorRayParams.RespectCanCollide = true
local initialized = false
local started = false
local worldRoot: Instance? = nil
local sessionService: any = nil
local launchSignal = LemonSignal.new()

local anchors: LobbyWorldSelection.Anchors? = nil
local bindingTrove = Trove.new()

-- Replicate references only after validating the whole ship. Never edit borrowed instances.
local function publishBindings(index: LobbyWorldSelection.Anchors): ()
	bindingTrove:Clean()
	local folder = Instance.new("Folder")
	folder.Name = LobbyInteractionCatalog.BINDINGS_FOLDER_NAME
	bindingTrove:Add(folder)
	local function bind(id: string, target: Instance)
		local reference = Instance.new("ObjectValue")
		reference.Name = id
		reference.Value = target
		reference:AddTag(LobbyInteractionCatalog.TAG_BINDING)
		reference.Parent = folder
	end
	for id, trigger in index.pads do
		bind(id, trigger)
		for _, piece in index.visuals[id] do
			bind(id, piece)
		end
	end
	for id, prompt in index.prompts do
		bind(id, prompt)
	end
	folder.Parent = ReplicatedStorage
end

function LobbyService.isPlayerOnPad(player: Player, padId: string): boolean
	local pad = if anchors then anchors.pads[padId] else nil
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return pad ~= nil
		and pad:IsDescendantOf(Workspace)
		and root ~= nil
		and root:IsA("BasePart")
		and LobbyInteractionCatalog.containsPoint(pad.CFrame, pad.Size, root.Position)
end

local function isPlayerInLobby(player: Player): boolean
	if sessionService == nil or type(sessionService.isPlayerInLobby) ~= "function" then
		return true
	end
	return sessionService.isPlayerInLobby(player) == true
end

local function computeCharacterClearance(humanoid: Humanoid?, rootPart: BasePart?): number
	if humanoid ~= nil and rootPart ~= nil then
		return math.max(3.5, humanoid.HipHeight + rootPart.Size.Y / 2)
	end
	return 3.5
end

local function collectPadOccupancy(excludePlayer: Player?): { [string]: number }
	local occupancy: { [string]: number } = {}
	local index = anchors
	if index == nil then
		return occupancy
	end
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= excludePlayer and isPlayerInLobby(player) then
			local character = player.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if root ~= nil and root:IsA("BasePart") then
				for padId, pad in index.pads do
					if
						pad:IsDescendantOf(Workspace)
						and LobbyInteractionCatalog.containsPoint(
							pad.CFrame,
							pad.Size,
							root.Position
						)
					then
						occupancy[padId] = (occupancy[padId] or 0) + 1
						break
					end
				end
			end
		end
	end
	return occupancy
end

function LobbyService.resolveTeleportCFrame(
	kind: LobbyInteractionCatalog.LobbyTeleportKind,
	targetId: string,
	clearance: number,
	excludePlayer: Player?
): (CFrame?, string?)
	local index = anchors
	if index == nil then
		return nil, nil
	end

	if kind == "Pad" then
		local pad: BasePart? = index.pads[targetId]
		if pad == nil or not pad:IsDescendantOf(Workspace) then
			return nil, nil
		end
		return LobbyWorldSelection.padArrivalFrame(pad, clearance), targetId
	elseif kind == "Mode" then
		local padId =
			LobbyInteractionCatalog.resolveModePadId(targetId, collectPadOccupancy(excludePlayer))
		if padId == nil then
			return nil, nil
		end
		local pad: BasePart? = index.pads[padId]
		if pad == nil or not pad:IsDescendantOf(Workspace) then
			return nil, nil
		end
		return LobbyWorldSelection.padArrivalFrame(pad, clearance), padId
	elseif kind == "Station" then
		local prompt: ProximityPrompt? = index.prompts[targetId]
		if prompt == nil or not prompt:IsDescendantOf(Workspace) then
			return nil, nil
		end
		local parentPart = prompt.Parent
		if parentPart == nil or not parentPart:IsA("BasePart") then
			return nil, nil
		end
		local standOffset = math.min(
			DEFAULT_STATION_STAND_OFFSET,
			math.max(1.5, prompt.MaxActivationDistance * 0.4)
		)
		local prelim =
			LobbyWorldSelection.stationArrivalFrame(parentPart, clearance, standOffset, nil)
		local rayOrigin =
			Vector3.new(prelim.Position.X, parentPart.Position.Y + 6, prelim.Position.Z)
		local hit = Workspace:Raycast(rayOrigin, Vector3.new(0, -16, 0), floorRayParams)
		local floorY = if hit ~= nil then hit.Position.Y else nil
		return LobbyWorldSelection.stationArrivalFrame(parentPart, clearance, standOffset, floorY),
			targetId
	end

	return nil, nil
end

function LobbyService.teleportPlayerToTarget(
	player: Player,
	kind: LobbyInteractionCatalog.LobbyTeleportKind,
	targetId: string
): boolean
	if not started or anchors == nil or not isPlayerInLobby(player) then
		return false
	end

	local now = os.clock()
	local prevAt = lastTeleportAt[player]
	if prevAt ~= nil and (now - prevAt) < TELEPORT_COOLDOWN_SEC then
		return false
	end

	local character = player.Character
	local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if
		character == nil
		or rootPart == nil
		or not rootPart:IsA("BasePart")
		or humanoid == nil
		or humanoid.Health <= 0
	then
		return false
	end

	local clearance = computeCharacterClearance(humanoid, rootPart)
	local targetFrame = LobbyService.resolveTeleportCFrame(kind, targetId, clearance, player)
	if targetFrame == nil then
		return false
	end

	lastTeleportAt[player] = now
	humanoid.AutoRotate = true
	rootPart.Anchored = false
	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.AssemblyAngularVelocity = Vector3.zero
	character:PivotTo(targetFrame)
	return true
end

function LobbyService.spawnPlayerAtHQ(player: Player): ()
	local character = player.Character
	local index = anchors
	if character == nil or not index or not index.spawn:IsDescendantOf(Workspace) then
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil then
		humanoid.WalkSpeed = 16
		humanoid.JumpPower = 50
		humanoid.AutoRotate = true
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local baseRoot = if rootPart ~= nil and rootPart:IsA("BasePart") then rootPart else nil
	if baseRoot ~= nil then
		baseRoot.Anchored = false
		baseRoot.AssemblyLinearVelocity = Vector3.zero
		baseRoot.AssemblyAngularVelocity = Vector3.zero
	end

	local clearance = computeCharacterClearance(humanoid, baseRoot)
	character:PivotTo(LobbyWorldSelection.arrivalFrame(index.spawn, clearance))
end

local function onCharacterAdded(player: Player, character: Model): ()
	if not isPlayerInLobby(player) then
		return
	end
	local rootPart = character:WaitForChild("HumanoidRootPart", 5)
	if rootPart ~= nil and rootPart:IsA("BasePart") then
		task.defer(function()
			if
				character.Parent ~= nil
				and player.Character == character
				and isPlayerInLobby(player)
			then
				LobbyService.spawnPlayerAtHQ(player)
			end
		end)
	end
end

local function onPlayerRemoving(player: Player): ()
	lastTeleportAt[player] = nil
	local trove = playerTroves[player]
	if trove ~= nil then
		serviceTrove:Remove(trove)
		playerTroves[player] = nil
	end
end

local function onPlayerAdded(player: Player): ()
	onPlayerRemoving(player)
	local pTrove = serviceTrove:Extend()
	playerTroves[player] = pTrove
	if anchors then
		local previous = player.RespawnLocation
		player.RespawnLocation = anchors.spawn
		pTrove:Add(function()
			if anchors and player.RespawnLocation == anchors.spawn then
				player.RespawnLocation = previous
			end
		end)
	end
	pTrove:Connect(player.CharacterAdded, function(character: Model)
		onCharacterAdded(player, character)
	end)
	if player.Character ~= nil then
		onCharacterAdded(player, player.Character)
	end
end

local function bindSavedWorld(): boolean
	local root = LobbyWorldSelection.findSaved(Workspace, LobbyLayoutConfig)
	local index =
		LobbyWorldSelection.resolveInteractions(root, LobbyLayoutConfig, LobbyInteractionCatalog)
	worldRoot = root
	anchors = index
	floorRayParams.FilterDescendantsInstances = { root }
	publishBindings(index)
	for player in playerTroves do
		player.RespawnLocation = index.spawn
	end
	return true
end

function LobbyService.registerLaunchCallback(callback: LaunchCallback): () -> ()
	local conn = launchSignal:Connect(callback)
	return function()
		conn:Disconnect()
	end
end

function LobbyService.notifyLaunchStub(player: Player, padId: string): boolean
	if LobbyInteractionCatalog.getLaunchPad(padId) == nil then
		return false
	end
	launchSignal:Fire(player, padId)
	return true
end

function LobbyService.getInteractableSummary(): {
	launchPadCount: number,
	stationPromptCount: number,
	padIds: { string },
	stationIds: { string },
}
	local padIds: { string } = {}
	local stationIds: { string } = {}
	if anchors then
		for id in anchors.pads do
			table.insert(padIds, id)
		end
		for id in anchors.prompts do
			table.insert(stationIds, id)
		end
	end
	table.sort(padIds)
	table.sort(stationIds)

	return {
		launchPadCount = #padIds,
		stationPromptCount = #stationIds,
		padIds = padIds,
		stationIds = stationIds,
	}
end

function LobbyService.Init(registry: { [string]: any }): ()
	if initialized then
		return
	end
	initialized = true
	debug.setmemorycategory("LobbyService")
	sessionService = registry.SessionService

	if __STUDIO_DEV__ ~= false and RunService:IsStudio() then
		StudioBridge.expose("LobbyService", {
			getSummary = function()
				local modulesFolder = if worldRoot ~= nil
					then worldRoot:FindFirstChild(LobbyLayoutConfig.MODULES_FOLDER_NAME)
					else nil
				return {
					started = started,
					worldExists = worldRoot ~= nil and worldRoot.Parent ~= nil,
					moduleCount = if modulesFolder ~= nil then #modulesFolder:GetChildren() else 0,
				}
			end,
			getInteractableSummary = function()
				return LobbyService.getInteractableSummary()
			end,
			resolveTeleportCFrame = LobbyService.resolveTeleportCFrame,
			teleportPlayerToTarget = LobbyService.teleportPlayerToTarget,
		})
	end
end

function LobbyService.Start(): ()
	if started then
		return
	end
	if ReplicatedStorage:FindFirstChild(LobbyInteractionCatalog.BINDINGS_FOLDER_NAME) ~= nil then
		error("Remove the conflicting LobbyBindings folder before starting HQ", 0)
	end
	bindSavedWorld()
	started = true

	serviceTrove:Add(
		NetServer.LobbyTeleport.On(function(player: Player, payload: NetTypes.LobbyTeleportPayload)
			LobbyService.teleportPlayerToTarget(player, payload.Kind, payload.TargetId)
		end)
	)

	serviceTrove:Connect(Players.PlayerAdded, onPlayerAdded)
	serviceTrove:Connect(Players.PlayerRemoving, onPlayerRemoving)
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end
end

function LobbyService.Destroy(): ()
	bindingTrove:Clean()
	serviceTrove:Clean()
	anchors = nil
	table.clear(playerTroves)
	table.clear(lastTeleportAt)
	floorRayParams.FilterDescendantsInstances = {}
	launchSignal:DisconnectAll()
	worldRoot = nil
	started = false
end

return LobbyService
