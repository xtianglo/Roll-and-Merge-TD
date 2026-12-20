--!strict
--#selene: allow(mixed_table)

local Vide = require("@game/ReplicatedStorage/Packages/Vide")
local Theme = require("@game/ReplicatedStorage/Shared/Devkit/Theme")
local LobbyBuildKit = require("@game/ReplicatedStorage/Shared/Modules/Lobby/LobbyBuildKit")
local LobbyInteractionCatalog =
	require("@game/ReplicatedStorage/Shared/Modules/LobbyInteractionCatalog")
local PlayerSettings = require("@game/ReplicatedStorage/Shared/Modules/PlayerSettings")
local HudHelpers = require("./HudHelpers")
local LobbyIconButton = require("./LobbyIconButton")

local create = Vide.create

local function stationAccent(stationId: string, fallback: Color3): Color3
	local shortcut = LobbyInteractionCatalog.getShortcutByStationId(stationId)
	if shortcut ~= nil then
		return LobbyBuildKit.hexColor3(shortcut.accentHex)
	end
	return fallback
end

return {
	vide = Vide,
	controls = {
		selected = "units",
		showBadge = true,
		highContrastText = false,
		largeText = false,
		reducedMotion = false,
	},
	story = function(props: { controls: { [string]: any } })
		local selectedSource = Vide.source(HudHelpers.readControl(props.controls.selected, "units"))
		Vide.effect(function()
			local ctrl = HudHelpers.readControl(props.controls.selected, "units")
			if type(ctrl) == "string" and ctrl ~= "" then
				selectedSource(ctrl)
			end
		end)

		local settingsDerived = Vide.derive(function(): PlayerSettings.PlayerSettingsData
			local cfg = HudHelpers.createMockSettings()
			cfg.highContrastText = HudHelpers.readControl(props.controls.highContrastText, false)
			cfg.textSize = if HudHelpers.readControl(props.controls.largeText, false)
				then "Large"
				else "Normal"
			cfg.reducedMotion = HudHelpers.readControl(props.controls.reducedMotion, false)
			return cfg
		end)

		local function isBadgeShown(): boolean
			return HudHelpers.readControl(props.controls.showBadge, true)
		end

		local function activeId(): string
			return selectedSource()
		end

		local items = {
			{
				id = "units",
				label = "Units",
				glyph = "U",
				accent = stationAccent("units", Theme.Colors.Accent),
			},
			{
				id = "classes",
				label = "Classes",
				glyph = "C",
				accent = stationAccent("classes", Theme.Colors.Accent),
			},
			{
				id = "charms",
				label = "Charms",
				glyph = "*",
				accent = stationAccent("charms", Theme.Colors.Success),
			},
			{
				id = "clan_hall",
				label = "Clans",
				glyph = "G",
				accent = stationAccent("clan_hall", Theme.Colors.Accent),
			},
			{
				id = "shop",
				label = "Shop",
				glyph = "$",
				accent = stationAccent("shop", Theme.Colors.Warning),
			},
			{
				id = "battlepass",
				label = "Pass",
				glyph = "P",
				accent = stationAccent("battlepass", Theme.Colors.Warning),
			},
		}

		local children: { any } = {
			Name = "LobbyIconButtonStory",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.Colors.Background,

			create("UIPadding")({
				PaddingLeft = UDim.new(0, Theme.Spacing.Xl),
				PaddingRight = UDim.new(0, Theme.Spacing.Xl),
				PaddingTop = UDim.new(0, Theme.Spacing.Xl),
				PaddingBottom = UDim.new(0, Theme.Spacing.Xl),
			}),

			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, Theme.Spacing.Md),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
		}

		for idx, item in ipairs(items) do
			local id = item.id
			table.insert(
				children,
				LobbyIconButton({
					name = "Preview_" .. id,
					layoutOrder = idx,
					label = item.label,
					glyph = item.glyph,
					accentColor = item.accent,
					selected = function()
						return activeId() == id
					end,
					showBadge = function()
						return isBadgeShown() and (id == "units" or id == "battlepass")
					end,
					settings = settingsDerived,
					onActivated = function()
						selectedSource(id)
					end,
				})
			)
		end

		table.insert(
			children,
			LobbyIconButton({
				name = "Preview_Spectate",
				layoutOrder = #items + 1,
				label = "SPECTATE",
				glyph = "◎",
				accentColor = Theme.Colors.SpectateAccent,
				width = Theme.Lobby.SpectateWidth,
				height = Theme.Lobby.IconButtonHeight,
				layout = "Horizontal",
				selected = function()
					return activeId() == "command_tablet"
				end,
				settings = settingsDerived,
				onActivated = function()
					selectedSource("command_tablet")
				end,
			})
		)

		return create("Frame")(children)
	end,
}
