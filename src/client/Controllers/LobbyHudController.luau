--!strict
-- Mounts the Vide 0.4.1 Sky-Carrier Mobile Lobby HUD in PlayerGui:
-- - SkyCarrierLobbyTopbar (TopbarSafeInsets) for native-aligned Top-Left ? Guide & Settings.
-- - SkyCarrierLobbyHud (CoreUISafeInsets) for edge stacks, Spectate, play cluster, and modals.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Charm = require("@game/ReplicatedStorage/Packages/Charm")
local Trove = require("@game/ReplicatedStorage/Packages/Trove")
local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local VideCharm = require("@game/ReplicatedStorage/Packages/VideCharm")
local StudioBridge = require("@game/ReplicatedStorage/Shared/Devkit/StudioBridge")
local Theme = require("@game/ReplicatedStorage/Shared/Devkit/Theme")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")

local LobbyHud = require("../UI/LobbyHud")
local LobbyInteractionController = require("./LobbyInteractionController")
local SessionController = require("./SessionController")
local SettingsController = require("./SettingsController")

local HUD_GUI_NAME = "SkyCarrierLobbyHud"
local TOPBAR_GUI_NAME = "SkyCarrierLobbyTopbar"

local SETTINGS_ACTIONS: PlayerSettings.SettingsActionSink = table.freeze({
	toggleOpen = SettingsController.toggleOpen,
	close = function()
		SettingsController.setOpen(false)
	end,
	updateSetting = SettingsController.updateSetting,
	applyPerformancePreset = SettingsController.applyPerformancePreset,
	resetTab = SettingsController.resetTab,
	resetAll = SettingsController.resetAll,
})

local LobbyHudController = {}

local controllerTrove = Trove.new()
local initialized = false
local started = false
local mountedGui: ScreenGui? = nil
local mountedTopbarGui: ScreenGui? = nil

local function computeCurrentScale(): number
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return 1
	end
	local vp = camera.ViewportSize
	return Theme.computeViewportScale(vp.X, vp.Y)
end

local function destroyExistingGui(playerGui: Instance, name: string): ()
	local existing = playerGui:FindFirstChild(name)
	if existing ~= nil then
		existing:Destroy()
	end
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
				local topLeftInset, _ = GuiService:GetGuiInset()
				local topbarRect = GuiService.TopbarInset
				return {
					started = started,
					guiMounted = mountedGui ~= nil and mountedGui.Parent ~= nil,
					topbarMounted = mountedTopbarGui ~= nil and mountedTopbarGui.Parent ~= nil,
					guiName = HUD_GUI_NAME,
					topbarGuiName = TOPBAR_GUI_NAME,
					guiInsetTop = topLeftInset.Y,
					topbarInsetMinX = topbarRect.Min.X,
					topbarInsetHeight = topbarRect.Height,
				}
			end,
			getScreenGui = function(): ScreenGui?
				return mountedGui
			end,
			getTopbarGui = function(): ScreenGui?
				return mountedTopbarGui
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

	destroyExistingGui(playerGui, TOPBAR_GUI_NAME)
	destroyExistingGui(playerGui, HUD_GUI_NAME)

	local isLobby = SessionController.sessionAtom().mode == "Lobby"

	local topbarGui = Instance.new("ScreenGui")
	topbarGui.Name = TOPBAR_GUI_NAME
	topbarGui.ScreenInsets = Theme.Layout.TopbarSafeInsets
	topbarGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	topbarGui.ResetOnSpawn = false
	topbarGui.DisplayOrder = 9
	topbarGui.Enabled = isLobby
	topbarGui.Parent = playerGui
	controllerTrove:Add(topbarGui)
	mountedTopbarGui = topbarGui

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = HUD_GUI_NAME
	screenGui.ScreenInsets = Theme.Layout.SafeInsets
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.ResetOnSpawn = false
	screenGui.DisplayOrder = 10
	screenGui.Enabled = isLobby
	screenGui.Parent = playerGui
	controllerTrove:Add(screenGui)
	mountedGui = screenGui

	local manualOpenSource = Vide.source(false)

	local function toggleManual(): ()
		local nextOpen = not manualOpenSource()
		if nextOpen and SettingsController.settingsOpenAtom() then
			SettingsController.setOpen(false)
		end
		manualOpenSource(nextOpen)
	end

	local function closeManual(): ()
		manualOpenSource(false)
	end

	controllerTrove:Add(
		Charm.subscribe(
			SessionController.sessionAtom,
			function(session: SessionController.ClientSessionView)
				local showLobby = session.mode == "Lobby"
				screenGui.Enabled = showLobby
				topbarGui.Enabled = showLobby
				if not showLobby then
					manualOpenSource(false)
					SettingsController.setOpen(false)
				end
			end
		)
	)

	local baseScaleSource = Vide.source(computeCurrentScale())
	local cameraTrove = controllerTrove:Extend()

	local function bindCameraViewport(camera: Camera?): ()
		cameraTrove:Clean()
		if camera == nil then
			return
		end
		baseScaleSource(computeCurrentScale())
		cameraTrove:Connect(camera:GetPropertyChangedSignal("ViewportSize"), function()
			baseScaleSource(computeCurrentScale())
		end)
	end

	bindCameraViewport(Workspace.CurrentCamera)
	controllerTrove:Connect(Workspace:GetPropertyChangedSignal("CurrentCamera"), function()
		bindCameraViewport(Workspace.CurrentCamera)
	end)

	local function teleportStation(stationId: string): ()
		LobbyInteractionController.requestTeleport("Station", stationId)
	end

	local function teleportMode(modeId: string): ()
		LobbyInteractionController.requestTeleport("Mode", modeId)
	end

	local function triggerLaunch(padId: string): ()
		LobbyInteractionController.triggerLaunchStub(padId)
	end

	local unmountTopbar = Vide.mount(function()
		local interactionState = VideCharm.useAtom(LobbyInteractionController.stateAtom)
		local settings = VideCharm.useAtom(SettingsController.settingsAtom)
		local settingsOpen = VideCharm.useAtom(SettingsController.settingsOpenAtom)

		return LobbyHud({
			interactionState = interactionState,
			viewportScale = baseScaleSource,
			settings = settings,
			settingsOpen = settingsOpen,
			settingsActions = SETTINGS_ACTIONS,
			manualOpen = manualOpenSource,
			onToggleManual = toggleManual,
			onCloseManual = closeManual,
			mountMode = "TopbarOnly",
			onTeleportStation = teleportStation,
			onTeleportMode = teleportMode,
			onCloseStation = LobbyInteractionController.dismissStation,
			onDismissLaunchPad = LobbyInteractionController.dismissLaunchPad,
			onStationAction = LobbyInteractionController.triggerStationAction,
			onTriggerLaunch = triggerLaunch,
		})
	end, topbarGui)
	controllerTrove:Add(unmountTopbar)

	local unmountHud = Vide.mount(function()
		local interactionState = VideCharm.useAtom(LobbyInteractionController.stateAtom)
		local settings = VideCharm.useAtom(SettingsController.settingsAtom)
		local settingsOpen = VideCharm.useAtom(SettingsController.settingsOpenAtom)

		local effectiveScale = Vide.derive(function(): number
			return math.clamp(
				baseScaleSource() * PlayerSettings.getHudScaleMultiplier(settings()),
				0.65,
				1.5
			)
		end)

		return LobbyHud({
			interactionState = interactionState,
			viewportScale = effectiveScale,
			settings = settings,
			settingsOpen = settingsOpen,
			settingsActions = SETTINGS_ACTIONS,
			manualOpen = manualOpenSource,
			onToggleManual = toggleManual,
			onCloseManual = closeManual,
			mountMode = "HudOnly",
			onTeleportStation = teleportStation,
			onTeleportMode = teleportMode,
			onCloseStation = LobbyInteractionController.dismissStation,
			onDismissLaunchPad = LobbyInteractionController.dismissLaunchPad,
			onStationAction = LobbyInteractionController.triggerStationAction,
			onTriggerLaunch = triggerLaunch,
		})
	end, screenGui)
	controllerTrove:Add(unmountHud)
end

function LobbyHudController.Destroy(): ()
	controllerTrove:Clean()
	mountedGui = nil
	mountedTopbarGui = nil
	started = false
end

return LobbyHudController
