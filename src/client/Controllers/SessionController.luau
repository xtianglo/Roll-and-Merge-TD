--!strict
-- Client-side Lobby <-> Match session state controller backed by Charm and Blink.

local RunService = game:GetService("RunService")

local Charm = require("@game/ReplicatedStorage/Packages/Charm")
local Trove = require("@game/ReplicatedStorage/Packages/Trove")
local StudioBridge = require("@game/ReplicatedStorage/Shared/Devkit/StudioBridge")
local NetClient = require("@game/ReplicatedStorage/Shared/Generated/Net/Client")
local NetTypes = require("@game/ReplicatedStorage/Shared/Generated/Net/Types")
local MatchTypes = require("@game/ReplicatedStorage/Shared/Modules/MatchTypes")

export type SessionMode = MatchTypes.SessionMode

export type ClientSessionView = {
	mode: SessionMode,
	padId: string,
	arenaOrigin: Vector3,
	lastMessage: string?,
}

local function createInitialSession(): ClientSessionView
	return {
		mode = "Lobby",
		padId = "",
		arenaOrigin = Vector3.zero,
		lastMessage = nil,
	}
end

local SessionController = {}

local sessionAtom = Charm.atom(createInitialSession())
SessionController.sessionAtom = sessionAtom

local controllerTrove = Trove.new()
local initialized = false
local started = false

function SessionController.requestLaunch(padId: string): ()
	NetClient.LaunchFromPad.Fire({
		PadId = padId,
	})
end

function SessionController.requestReturnToLobby(): ()
	NetClient.ReturnToLobby.Fire()
end

function SessionController.requestLobbyTeleport(
	kind: NetTypes.LobbyTeleportKindEnum,
	targetId: string
): ()
	NetClient.LobbyTeleport.Fire({
		Kind = kind,
		TargetId = targetId,
	})
end

function SessionController.isMatchMode(): boolean
	return sessionAtom().mode == "Match"
end

function SessionController.getArenaOrigin(): Vector3
	return sessionAtom().arenaOrigin
end

function SessionController.Init(_registry: { [string]: any }): ()
	if initialized then
		return
	end
	initialized = true
	debug.setmemorycategory("SessionController")

	if __STUDIO_DEV__ ~= false and RunService:IsStudio() then
		StudioBridge.expose("SessionController", {
			getSession = function(): ClientSessionView
				return sessionAtom()
			end,
			requestLaunch = SessionController.requestLaunch,
			requestReturnToLobby = SessionController.requestReturnToLobby,
			requestLobbyTeleport = SessionController.requestLobbyTeleport,
		})
	end
end

function SessionController.Start(): ()
	if started then
		return
	end
	started = true

	controllerTrove:Add(
		NetClient.SessionChanged.On(function(payload: NetTypes.SessionChangedPayload)
			local mode: SessionMode = payload.Mode
			sessionAtom({
				mode = mode,
				padId = payload.PadId,
				arenaOrigin = Vector3.new(payload.OriginX, payload.OriginY, payload.OriginZ),
				lastMessage = if payload.Message ~= "" then payload.Message else nil,
			})
		end)
	)
end

function SessionController.Destroy(): ()
	controllerTrove:Clean()
	sessionAtom(createInitialSession())
	started = false
end

return SessionController
