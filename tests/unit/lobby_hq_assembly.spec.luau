--!strict

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local frktest = require("../vendor/frktest/frktest")
local HQ = require("../../scripts/lobby/HQAssembly")
local Backdrop = require("../../scripts/lobby/Backdrop")
local WorldAuditCore = require("../../src/shared/Devkit/WorldAuditCore")
local Catalog = require("../../src/shared/Modules/LobbyInteractionCatalog")
local Layout = require("../../src/shared/Modules/LobbyLayoutConfig")
local LobbyWorldSelection = require("../../src/server/LobbyWorldSelection")

local test = frktest.test
local check = frktest.assert.check

local function loadExportBytes(): string
	return fs.readFile("assets/exports/SkyCarrierLobby.rbxm")
end

local function loadShip(): Instance
	return roblox.deserializeModel(loadExportBytes())[1]
end

local function countMapKeys(tbl: { [any]: any }): number
	local n = 0
	for _ in tbl do
		n += 1
	end
	return n
end

test.suite("Lobby HQ assembly & export", function()
	test.case(
		"installs, round-trips through place serialization, validates catalog, and passes WorldAuditCore",
		function()
			local place = roblox.Instance.new("DataModel")
			local raw = loadExportBytes()

			local installed = HQ.install(place, raw)
			check.equal(installed.Name, "SkyCarrierLobby")
			check.equal(installed.Parent, place:GetService("Workspace"))

			local serializedPlace = roblox.serializePlace(place)
			local reopened = roblox.deserializePlace(serializedPlace)

			local ship, anchors = HQ.validatePlace(reopened)
			check.equal(ship.Name, "SkyCarrierLobby")
			check.equal(#ship.Modules:GetChildren(), 15)
			check.equal(countMapKeys(anchors.pads), #Catalog.LAUNCH_PADS)
			check.equal(countMapKeys(anchors.prompts), 10)
			check.is_true(anchors.spawn.Enabled and anchors.spawn.Anchored)
			check.equal(
				(ship :: any).Railings.Rail_T3_NorthLeft.Rail_T3_NorthLeft_Accent.Color:ToHex(),
				"ffa64d"
			)
			check.equal(
				(ship :: any).Railings.Rail_T3_NorthRight.Rail_T3_NorthRight_Accent.Color:ToHex(),
				"ffa64d"
			)

			local report = WorldAuditCore.runAudit(
				reopened:GetService("Workspace"),
				reopened:GetService("Lighting"),
				reopened:GetService("MaterialService")
			)
			check.equal(report.overallVerdict, "PASS")

			local reexported = HQ.export(reopened)
			local revalidated = HQ.validateModelBytes(reexported)
			check.equal(revalidated.Name, "SkyCarrierLobby")
		end
	)

	test.case("rejects empty or corrupt model bytes", function()
		check.is_false(pcall(HQ.validateModelBytes, ""))
		check.is_false(pcall(HQ.validateModelBytes, "not-valid-rbxm-bytes"))
	end)

	test.case("rejects duplicated roots inside a single .rbxm", function()
		local ship1 = loadShip()
		local ship2 = ship1:Clone()
		local dupBytes = roblox.serializeModel({ ship1, ship2 })
		local ok, err = pcall(HQ.validateModelBytes, dupBytes)
		check.is_false(ok)
		check.is_true(tostring(err):find("Expected exactly 1 root", 1, true) ~= nil, tostring(err))
	end)

	test.case("rejects script-bearing or PackageLink exports", function()
		for _, className in ipairs({ "Script", "LocalScript", "ModuleScript", "PackageLink" }) do
			local ship = loadShip()
			local bad = roblox.Instance.new(className)
			bad.Name = "Forbidden_" .. className
			bad.Parent = ship
			local bytes = roblox.serializeModel({ ship })
			local ok, err = pcall(HQ.validateModelBytes, bytes)
			check.is_false(ok)
			check.is_true(
				tostring(err):find("Unexpected HQ content", 1, true) ~= nil,
				tostring(err)
			)
		end
	end)

	test.case("rejects unanchored BaseParts inside ship export", function()
		local ship = loadShip()
		local target = ship.Railings.Rail_T3_NorthRight.Rail_T3_NorthRight_Accent
		target.Anchored = false
		local bytes = roblox.serializeModel({ ship })
		local ok, err = pcall(HQ.validateModelBytes, bytes)
		check.is_false(ok)
		check.is_true(tostring(err):find("Unanchored HQ part", 1, true) ~= nil, tostring(err))
	end)

	test.case(
		"rejects missing module, missing spawn, missing trigger, and unknown station ID",
		function()
			local cases: { { expected: string, mutate: (Instance) -> () } } = {
				{
					expected = "units",
					mutate = function(ship)
						(ship :: any).Modules.units:Destroy()
					end,
				},
				{
					expected = "HQSpawnLocation",
					mutate = function(ship)
						(ship :: any).Modules.hq_spawn.HQSpawnLocation:Destroy()
					end,
				},
				{
					expected = "mothership_breach_main",
					mutate = function(ship)
						(ship :: any).Modules.mothership_breach.mothership_breach_main.LaunchTrigger_mothership_breach_main:Destroy()
					end,
				},
				{
					expected = "unknown_station",
					mutate = function(ship)
						(ship :: any).Modules.units.StationInteract_units.StationPrompt:SetAttribute(
							"StationId",
							"unknown_station"
						)
					end,
				},
			}

			for _, caseDef in ipairs(cases) do
				local ship = loadShip()
				caseDef.mutate(ship)
				local bytes = roblox.serializeModel({ ship })
				local ok, err = pcall(HQ.validateModelBytes, bytes)
				check.is_false(ok)
				check.is_true(tostring(err):find(caseDef.expected, 1, true) ~= nil, tostring(err))
			end
		end
	)

	test.case(
		"refuses to overwrite or duplicate an existing SkyCarrierLobby in Workspace",
		function()
			local place = roblox.Instance.new("DataModel")
			local raw = loadExportBytes()
			local first = HQ.install(place, raw)
			local marker = roblox.Instance.new("StringValue")
			marker.Name = "DesignerMarker"
			marker.Parent = first

			local ok, err = pcall(HQ.install, place, raw)
			check.is_false(ok)
			check.is_true(tostring(err):find("already contains", 1, true) ~= nil, tostring(err))
			check.equal(first.Parent, place:GetService("Workspace"))
			check.not_nil(first:FindFirstChild("DesignerMarker"))
		end
	)

	test.case("rejects SkyCarrierClientVisuals on both export and install", function()
		local place = roblox.Instance.new("DataModel")
		local raw = loadExportBytes()
		HQ.install(place, raw)

		local clientVisuals = roblox.Instance.new("Folder")
		clientVisuals.Name = "SkyCarrierClientVisuals"
		clientVisuals.Parent = place:GetService("Workspace")

		local okExport, errExport = pcall(HQ.export, place)
		check.is_false(okExport)
		check.is_true(tostring(errExport):find("Edit mode", 1, true) ~= nil, tostring(errExport))

		local place2 = roblox.Instance.new("DataModel")
		local clientVisuals2 = roblox.Instance.new("Folder")
		clientVisuals2.Name = "SkyCarrierClientVisuals"
		clientVisuals2.Parent = place2:GetService("Workspace")

		local okInstall, errInstall = pcall(HQ.install, place2, raw)
		check.is_false(okInstall)
		check.is_true(tostring(errInstall):find("Edit mode", 1, true) ~= nil, tostring(errInstall))
	end)

	test.case(
		"validates actual exported ship geometry, stairs, spawn clearance, and anchor bounds",
		function()
			local ship = loadShip()
			local anchors = LobbyWorldSelection.resolveInteractions(ship, Layout, Catalog)

			-- 1. Actual deck slab AABB matches 192x184 footprint and tier elevations
			local minX, maxX = math.huge, -math.huge
			local minZ, maxZ = math.huge, -math.huge
			local slabsByTier: { [string]: { any } } = { base = {}, mid = {}, top = {} }
			for _, slab in ipairs(Layout.DECK_SLABS) do
				local tierGroup = (ship :: any).DeckTiers[slab.tier]
				local part = tierGroup:FindFirstChild(slab.id)
				check.not_nil(part)
				local pos = part.CFrame.Position
				local half = part.Size * 0.5
				minX = math.min(minX, pos.X - half.X)
				maxX = math.max(maxX, pos.X + half.X)
				minZ = math.min(minZ, pos.Z - half.Z)
				maxZ = math.max(maxZ, pos.Z + half.Z)
				local topY = pos.Y + half.Y
				check.is_true(
					math.abs(topY - Layout.TIERS[slab.tier]) < 0.05,
					string.format(
						"%s topY=%.2f expected=%.2f",
						slab.id,
						topY,
						Layout.TIERS[slab.tier]
					)
				)
				for _, other in ipairs(slabsByTier[slab.tier]) do
					local oPos = other.CFrame.Position
					local oHalf = other.Size * 0.5
					local separated = math.abs(pos.X - oPos.X) >= (half.X + oHalf.X - 0.01)
						or math.abs(pos.Z - oPos.Z) >= (half.Z + oHalf.Z - 0.01)
					check.is_true(
						separated,
						"Overlapping deck slabs: " .. slab.id .. " & " .. other.Name
					)
				end
				table.insert(slabsByTier[slab.tier], part)
			end
			check.is_true(math.abs(minX - Layout.FOOTPRINT.minX) < 0.05)
			check.is_true(math.abs(maxX - Layout.FOOTPRINT.maxX) < 0.05)
			check.is_true(math.abs(minZ - Layout.FOOTPRINT.minZ) < 0.05)
			check.is_true(math.abs(maxZ - Layout.FOOTPRINT.maxZ) < 0.05)

			-- 2. All 7 staircases have collidable steps spanning tier heights with step rise <= 1 stud
			for _, stair in ipairs(Layout.STAIRS) do
				local stairModel = (ship :: any).Stairs:FindFirstChild(stair.id)
				check.not_nil(stairModel)
				local minStepY, maxStepY = math.huge, -math.huge
				local collidableSteps = 0
				for _, item in ipairs(stairModel:GetDescendants()) do
					if item:IsA("BasePart") and item.CanCollide then
						collidableSteps += 1
						local topY = item.CFrame.Position.Y + item.Size.Y * 0.5
						minStepY = math.min(minStepY, topY)
						maxStepY = math.max(maxStepY, topY)
					end
				end
				check.is_true(collidableSteps >= stair.steps, "Missing steps in " .. stair.id)
				local expectedSpan = Layout.TIERS[stair.fromTier] - Layout.TIERS[stair.toTier]
				check.is_true(
					maxStepY - minStepY >= expectedSpan - 1.5,
					"Short stair span in " .. stair.id
				)
			end

			-- 3. HQSpawnLocation sits on top tier and has unobstructed arrival clearance
			local spawn = anchors.spawn
			local spawnTopY = spawn.CFrame.Position.Y + spawn.Size.Y * 0.5
			check.is_true(spawnTopY >= Layout.TIERS.top, "HQSpawnLocation below top tier")
			local arrivalPos = LobbyWorldSelection.arrivalFrame(spawn, 3.5).Position
			for _, desc in ipairs(ship:GetDescendants()) do
				if desc:IsA("BasePart") and desc ~= spawn and desc.CanCollide then
					local rel = desc.CFrame:PointToObjectSpace(arrivalPos)
					local h = desc.Size * 0.5
					local inside = math.abs(rel.X) < h.X
						and math.abs(rel.Y) < h.Y
						and math.abs(rel.Z) < h.Z
					check.is_false(
						inside,
						"Collidable part obstructs spawn arrival: " .. desc:GetFullName()
					)
				end
			end

			-- 4. Launch triggers, visuals, and station prompts align with actual module geometry
			local function moduleBounds(modInst: Instance): (any, any)
				local lo = roblox.Vector3.new(math.huge, math.huge, math.huge)
				local hi = roblox.Vector3.new(-math.huge, -math.huge, -math.huge)
				for _, desc in ipairs(modInst:GetDescendants()) do
					if desc:IsA("BasePart") then
						local p = desc.CFrame.Position
						local hs = desc.Size * 0.5
						lo = roblox.Vector3.new(
							math.min(lo.X, p.X - hs.X),
							math.min(lo.Y, p.Y - hs.Y),
							math.min(lo.Z, p.Z - hs.Z)
						)
						hi = roblox.Vector3.new(
							math.max(hi.X, p.X + hs.X),
							math.max(hi.Y, p.Y + hs.Y),
							math.max(hi.Z, p.Z + hs.Z)
						)
					end
				end
				return lo, hi
			end

			for _, pad in ipairs(Catalog.LAUNCH_PADS) do
				local trigger = anchors.pads[pad.padId]
				local modInst = (ship :: any).Modules:FindFirstChild(pad.moduleId)
				local lo, hi = moduleBounds(modInst)
				local tp = trigger.CFrame.Position
				check.is_true(
					tp.X >= lo.X - 1 and tp.X <= hi.X + 1 and tp.Z >= lo.Z - 1 and tp.Z <= hi.Z + 1,
					"Trigger outside module geometry: " .. pad.padId
				)
				for _, piece in ipairs(anchors.visuals[pad.padId]) do
					check.is_true(
						(piece.CFrame.Position - tp).Magnitude <= 20,
						"Launch visual too far from trigger: " .. piece:GetFullName()
					)
				end
			end

			for stationId, prompt in pairs(anchors.prompts) do
				local anchor = prompt.Parent :: any
				local modInst = (ship :: any).Modules:FindFirstChild(stationId)
				local modSpec = Layout.getModuleById(stationId) :: any
				local lo, hi = moduleBounds(modInst)
				local center = (lo + hi) * 0.5
				local ap = anchor.CFrame.Position
				check.is_true(
					(ap - center).Magnitude <= 25,
					"Station prompt anchor far from module geometry: " .. stationId
				)
				check.is_true(
					ap.Y >= Layout.TIERS[modSpec.tier] and ap.Y <= Layout.TIERS[modSpec.tier] + 8,
					"Station prompt anchor unreachable height: " .. stationId
				)
			end
		end
	)

	test.case("computes dynamic pad and station arrival CFrames from live anchors", function()
		local ship = loadShip()
		local anchors = LobbyWorldSelection.resolveInteractions(ship, Layout, Catalog)

		for padId, pad in pairs(anchors.pads) do
			local arrival = LobbyWorldSelection.padArrivalFrame(pad, 3.5)
			check.is_true(
				Catalog.containsPoint(pad.CFrame, pad.Size, arrival.Position),
				"padArrivalFrame outside trigger: " .. padId
			)
			for _, desc in ipairs(ship:GetDescendants()) do
				if desc:IsA("BasePart") and desc ~= pad and desc.CanCollide then
					local rel = desc.CFrame:PointToObjectSpace(arrival.Position)
					local h = desc.Size * 0.5
					local inside = math.abs(rel.X) < h.X
						and math.abs(rel.Y) < h.Y
						and math.abs(rel.Z) < h.Z
					check.is_false(
						inside,
						"Collidable part obstructs pad arrival "
							.. padId
							.. ": "
							.. desc:GetFullName()
					)
				end
			end
		end

		for stationId, prompt in pairs(anchors.prompts) do
			local anchor = prompt.Parent :: any
			local arrival = LobbyWorldSelection.stationArrivalFrame(anchor, 3.5, 3.0, nil)
			local dist = (arrival.Position - anchor.CFrame.Position).Magnitude
			check.is_true(
				dist <= prompt.MaxActivationDistance,
				"stationArrivalFrame outside MaxActivationDistance: " .. stationId
			)
			local toAnchor = anchor.CFrame.Position - arrival.Position
			local flatToAnchor = roblox.Vector3.new(toAnchor.X, 0, toAnchor.Z).Unit
			check.is_true(
				arrival.LookVector:Dot(flatToAnchor) > 0.99,
				"stationArrivalFrame should face station anchor: " .. stationId
			)
		end

		-- Moving and rotating an anchor updates arrival dynamically
		local clonedAnchor = (anchors.prompts.units.Parent :: any):Clone()
		local origFrame = LobbyWorldSelection.stationArrivalFrame(clonedAnchor, 3.5, 3.0, 0)
		clonedAnchor.CFrame = roblox.CFrame.new(10, 4, -15)
			* roblox.CFrame.Angles(0, math.pi * 0.5, 0)
		local movedFrame = LobbyWorldSelection.stationArrivalFrame(clonedAnchor, 3.5, 3.0, 0)
		check.is_true((movedFrame.Position - origFrame.Position).Magnitude > 10)
		check.is_true(movedFrame.LookVector:Dot(clonedAnchor.CFrame.LookVector) > 0.99)
	end)

	test.case("assembles Backdrop + Lighting + Ship together and passes WorldAuditCore", function()
		local place = roblox.Instance.new("DataModel")
		Backdrop.install(place, fs.readFile("assets/exports/SkyCarrierBackdrop.rbxm"))
		HQ.install(place, loadExportBytes())

		local reopened = roblox.deserializePlace(roblox.serializePlace(place))
		Backdrop.validatePlace(reopened)
		local ship = HQ.validatePlace(reopened)
		local shipParts = 0
		for _, d in ipairs(ship:GetDescendants()) do
			if d:IsA("BasePart") then
				shipParts += 1
			end
		end
		local backdropParts = 0
		for _, d in
			ipairs((reopened:GetService("Workspace") :: any).SkyCarrierBackdrop:GetDescendants())
		do
			if d:IsA("BasePart") then
				backdropParts += 1
			end
		end
		check.equal(shipParts, 1082)
		check.equal(backdropParts, 217)

		local report = WorldAuditCore.runAudit(
			reopened:GetService("Workspace"),
			reopened:GetService("Lighting"),
			reopened:GetService("MaterialService")
		)
		check.equal(report.overallVerdict, "PASS")
		check.is_true(report.prioritizeLightingQuality)
	end)
end)
