--!strict
-- Mounts the Vide 0.4.1 Sky-Carrier Mobile Lobby HUD in PlayerGui and bridges Charm state via VideCharm.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Charm = require("@game/ReplicatedStorage/Packages/Charm")
local Trove = require("@game/ReplicatedStorage/Packages/Trove")
local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local VideCharm = require("@game/ReplicatedStorage/Packages/VideCharm")
local StudioBridge = require("@game/ReplicatedStorage/Shared/Devkit/StudioBridge")
local Theme = require("@game/ReplicatedStorage/Shared/Devkit/Theme")

local LobbyHud = require("../UI/LobbyHud")
local LobbyInteractionController = require("./LobbyInteractionController")
local SessionController = require("./SessionController")
local SettingsController = require("./SettingsController")

local HUD_GUI_NAME = "SkyCarrierLobbyHud"

local LobbyHudController = {}

local controllerTrove = Trove.new()
local initialized = false
local started = false
local mountedGui: ScreenGui? = nil

local function computeCurrentScale(): number
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return 1
	end
	local vp = camera.ViewportSize
	return Theme.computeViewportScale(vp.X, vp.Y)
end

function LobbyHudController.Init(_registry: { [string]: any }): ()
	if initialized then
		return
	end
	initialized = true
	debug.setmemorycategory("LobbyHudController")

	if __STUDIO_DEV__ ~= false and RunService:IsStudio() then
		StudioBridge.expose("LobbyHudController", {
			getSummary = function()
				return {
					started = started,
					guiMounted = mountedGui ~= nil and mountedGui.Parent ~= nil,
					guiName = HUD_GUI_NAME,
				}
			end,
			getScreenGui = function(): ScreenGui?
				return mountedGui
			end,
		})
	end
end

function LobbyHudController.Start(): ()
	if started then
		return
	end
	started = true

	local localPlayer = Players.LocalPlayer
	if localPlayer == nil then
		return
	end
	local playerGui = localPlayer:FindFirstChildOfClass("PlayerGui")
		or localPlayer:WaitForChild("PlayerGui", 10)
	if playerGui == nil then
		return
	end

	local existing = playerGui:FindFirstChild(HUD_GUI_NAME)
	if existing ~= nil then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = HUD_GUI_NAME
	screenGui.ScreenInsets = Theme.Layout.SafeInsets
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 10
	screenGui.Enabled = SessionController.sessionAtom().mode == "Lobby"
	screenGui.Parent = playerGui
	controllerTrove:Add(screenGui)
	mountedGui = screenGui

	controllerTrove:Add(
		Charm.subscribe(
			SessionController.sessionAtom,
			function(session: SessionController.ClientSessionView)
				screenGui.Enabled = session.mode == "Lobby"
			end
		)
	)

	local scaleSource = Vide.source(computeCurrentScale())
	local cameraTrove = controllerTrove:Extend()

	local function bindCameraViewport(camera: Camera?): ()
		cameraTrove:Clean()
		if camera == nil then
			return
		end
		scaleSource(computeCurrentScale())
		cameraTrove:Connect(camera:GetPropertyChangedSignal("ViewportSize"), function()
			scaleSource(computeCurrentScale())
		end)
	end

	bindCameraViewport(Workspace.CurrentCamera)
	controllerTrove:Connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), function()
		bindCameraViewport(Workspace.CurrentCamera)
	end)

	local unmount = Vide.mount(function()
		local interactionState = VideCharm.useAtom(LobbyInteractionController.stateAtom)
		local settings = VideCharm.useAtom(SettingsController.settingsAtom)

		return LobbyHud({
			interactionState = interactionState,
			viewportScale = scaleSource,
			settings = settings,
			onToggleStation = function(stationId: string)
				LobbyInteractionController.requestTeleport("Station", stationId)
			end,
			onCloseStation = LobbyInteractionController.dismissStation,
			onDismissLaunchPad = LobbyInteractionController.dismissLaunchPad,
			onStationAction = LobbyInteractionController.triggerStationAction,
			onTriggerLaunch = function(padId: string)
				LobbyInteractionController.triggerLaunchStub(padId)
			end,
		})
	end, screenGui)

	controllerTrove:Add(unmount)
end

function LobbyHudController.Destroy(): ()
	controllerTrove:Clean()
	mountedGui = nil
	started = false
end

return LobbyHudController
