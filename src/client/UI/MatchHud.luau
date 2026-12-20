--!strict
--#selene: allow(mixed_table)
-- Root Vide 0.4.1 Match HUD composing TopStatusBar, bottom docks, MatchEndOverlay, and SettingsModal.

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local Theme = require("@game/ReplicatedStorage/Shared/Devkit/Theme")
local CombatTelemetry = require("@game/ReplicatedStorage/Shared/Modules/CombatTelemetry")
local HudViewportLayout = require("@game/ReplicatedStorage/Shared/Modules/HudViewportLayout")
local MatchTypes = require("@game/ReplicatedStorage/Shared/Modules/MatchTypes")
local MatchViewCodec = require("@game/ReplicatedStorage/Shared/Modules/MatchViewCodec")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")
local BattleStatsDrawer = require("./BattleStatsDrawer")
local BossWarningBanner = require("./BossWarningBanner")
local BottomControlsBar = require("./BottomControlsBar")
local BountyMissionBar = require("./BountyMissionBar")
local FieldManualModal = require("./FieldManualModal")
local HudHelpers = require("./HudHelpers")
local KeywordPopover = require("./KeywordPopover")
local MatchEndOverlay = require("./MatchEndOverlay")
local PostBossDraftModal = require("./PostBossDraftModal")
local SelectedTileBar = require("./SelectedTileBar")
local SettingsModal = require("./SettingsModal")
local TopStatusBar = require("./TopStatusBar")
local UpgradesPanel = require("./UpgradesPanel")

type MatchView = MatchViewCodec.MatchView
type MatchActionSink = MatchViewCodec.MatchActionSink
type PlayerSettingsData = PlayerSettings.PlayerSettingsData
type SettingsActionSink = PlayerSettings.SettingsActionSink
type TelemetryBoardScope = MatchTypes.TelemetryBoardScope
type TelemetrySnapshotView = MatchTypes.TelemetrySnapshotView
type TelemetryWindowId = MatchTypes.TelemetryWindowId

export type MatchHudProps = {
	matchState: () -> MatchView,
	telemetry: (() -> TelemetrySnapshotView)?,
	selectedTile: () -> number?,
	avatarMoveMode: () -> boolean,
	settings: () -> PlayerSettingsData,
	settingsOpen: () -> boolean,
	viewportScale: () -> number,
	fpsPingText: () -> string,
	matchActions: MatchActionSink,
	settingsActions: SettingsActionSink,
}

local EMPTY_TELEMETRY = table.freeze(CombatTelemetry.createEmptySnapshot("FullMatch", "Mine"))
local create = Vide.create

local function MatchHud(props: MatchHudProps): Frame
	local upgradesOpen = Vide.source(false)
	local telemetryOpen = Vide.source(false)
	local manualOpen = Vide.source(false)
	local inspectedKeywordId = Vide.source(nil :: string?)
	local telemetryWindow = HudHelpers.createWindowSource("FullMatch")
	local telemetryScope = HudHelpers.createScopeSource("Mine")
	local matchActions = props.matchActions
	local settingsActions = props.settingsActions

	local function readTelemetry(): TelemetrySnapshotView
		return if props.telemetry ~= nil then props.telemetry() else EMPTY_TELEMETRY
	end

	local function inspectKeyword(keywordId: string): ()
		inspectedKeywordId(keywordId)
	end

	local function safeScale(): number
		return HudViewportLayout.sanitizeScale(props.viewportScale())
	end

	local function compensatedSize(): UDim2
		local comp = HudViewportLayout.computeCompensatedSize(safeScale())
		return UDim2.fromScale(comp.scaleX, comp.scaleY)
	end

	return create("Frame")({
		Name = "MatchHudRoot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,

		create("Frame")({
			Name = "ScaledContent",
			Size = compensatedSize,
			BackgroundTransparency = 1,

			create("UIScale")({
				Scale = safeScale,
			}),

			TopStatusBar({
				matchState = props.matchState,
				settings = props.settings,
				fpsPingText = props.fpsPingText,
				onToggleSettings = settingsActions.toggleOpen,
				onOpenManual = function()
					manualOpen(not manualOpen())
				end,
				onReturnToLobby = matchActions.returnToLobby,
			}),

			BattleStatsDrawer({
				telemetry = readTelemetry,
				settings = props.settings,
				isOpen = function()
					return telemetryOpen() and props.matchState().status == "Active"
				end,
				onToggleOpen = function()
					local nextOpen = not telemetryOpen()
					telemetryOpen(nextOpen)
					if matchActions.setTelemetrySubscription ~= nil then
						matchActions.setTelemetrySubscription(
							nextOpen,
							telemetryWindow(),
							telemetryScope()
						)
					end
				end,
				onSelectWindow = function(windowId: TelemetryWindowId, scope: TelemetryBoardScope)
					telemetryWindow(windowId)
					telemetryScope(scope)
					if matchActions.setTelemetrySubscription ~= nil then
						matchActions.setTelemetrySubscription(telemetryOpen(), windowId, scope)
					end
				end,
			}),

			BossWarningBanner({
				matchState = props.matchState,
				settings = props.settings,
				onInspectKeyword = inspectKeyword,
			}),

			BountyMissionBar({
				matchState = props.matchState,
				onTriggerBounty = matchActions.triggerBounty,
			}),

			PostBossDraftModal({
				matchState = props.matchState,
				settings = props.settings,
				onSelectDraftPick = matchActions.selectDraftPick,
				onInspectKeyword = inspectKeyword,
			}),

			create("Frame")({
				Name = "BottomDock",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -Theme.Spacing.Sm),
				Size = UDim2.fromScale(0.96, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				BackgroundTransparency = 1,

				create("UISizeConstraint")({
					MaxSize = Vector2.new(820, 320),
				}),

				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Vertical,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Bottom,
					Padding = UDim.new(0, Theme.Spacing.Sm),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),

				SelectedTileBar({
					matchState = props.matchState,
					selectedTile = props.selectedTile,
					settings = props.settings,
					onInspectKeyword = inspectKeyword,
					onMerge = matchActions.mergeTile,
					onPeelReroll = matchActions.peelRerollTile,
					onSell = matchActions.sellTileUnit,
				}),

				UpgradesPanel({
					matchState = props.matchState,
					visible = function()
						return upgradesOpen() and props.matchState().status == "Active"
					end,
					onPurchaseUpgrade = matchActions.purchaseUpgrade,
				}),

				BottomControlsBar({
					matchState = props.matchState,
					upgradesOpen = upgradesOpen,
					avatarMoveMode = props.avatarMoveMode,
					onSummon = matchActions.summon,
					onCastAvatarSkill = matchActions.castAvatarSkill,
					onToggleAvatarMoveMode = matchActions.toggleAvatarMoveMode,
					onToggleUpgrades = function()
						upgradesOpen(not upgradesOpen())
					end,
				}),
			}),

			MatchEndOverlay({
				matchState = props.matchState,
				settings = props.settings,
				telemetry = readTelemetry,
				onRestart = function()
					telemetryOpen(false)
					matchActions.restartMatch()
				end,
				onReturnToHq = matchActions.returnToLobby,
			}),

			SettingsModal({
				visible = props.settingsOpen,
				settings = props.settings,
				onClose = settingsActions.close,
				onUpdateSetting = settingsActions.updateSetting,
				onApplyPreset = settingsActions.applyPerformancePreset,
				onResetTab = settingsActions.resetTab,
				onResetAll = settingsActions.resetAll,
			}),

			Vide.show(manualOpen, function()
				return FieldManualModal({
					isOpen = manualOpen,
					settings = props.settings,
					onClose = function()
						manualOpen(false)
					end,
					onInspectKeyword = inspectKeyword,
				})
			end),

			Vide.show(function()
				return inspectedKeywordId() ~= nil
			end, function()
				return KeywordPopover({
					keywordId = inspectedKeywordId,
					settings = props.settings,
					onClose = function()
						inspectedKeywordId(nil)
					end,
					onOpenManual = function()
						manualOpen(true)
					end,
				})
			end),
		}),
	})
end

return MatchHud
