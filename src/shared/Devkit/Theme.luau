--!strict
-- Shared UI design tokens for Vide 0.4.1 components and UI Stories.

local Theme = {}

Theme.Colors = {
	Background = Color3.fromRGB(16, 20, 28),
	Surface = Color3.fromRGB(24, 30, 42),
	SurfaceHover = Color3.fromRGB(36, 46, 64),
	Border = Color3.fromRGB(64, 86, 118),
	Accent = Color3.fromRGB(72, 160, 240),
	Success = Color3.fromRGB(88, 210, 130),
	Warning = Color3.fromRGB(245, 190, 72),
	Danger = Color3.fromRGB(235, 86, 86),
	TextPrimary = Color3.fromRGB(238, 243, 250),
	TextSecondary = Color3.fromRGB(162, 176, 198),
	TopbarPill = Color3.fromRGB(18, 18, 21),
	TopbarPillHover = Color3.fromRGB(36, 36, 40),
	TopbarIcon = Color3.fromRGB(255, 255, 255),
}

Theme.Combat = {
	Physical = Color3.fromRGB(251, 191, 36),
	Emp = Color3.fromRGB(56, 189, 248),
	Elemental = Color3.fromRGB(103, 232, 249),
	Shield = Color3.fromRGB(56, 189, 248),
	Boss = Color3.fromRGB(239, 68, 68),
	GoldProc = Color3.fromRGB(250, 204, 21),
	DebuffText = Color3.fromRGB(103, 232, 249),
}

Theme.Typography = {
	HeadingFont = Enum.Font.GothamBold,
	BodyFont = Enum.Font.GothamMedium,
	MonoFont = Enum.Font.Code,
	TitleSize = 20,
	BodySize = 15,
	CaptionSize = 12,
}

Theme.Radii = {
	Small = UDim.new(0, 6),
	Medium = UDim.new(0, 10),
	Large = UDim.new(0, 14),
}

Theme.Spacing = {
	Xs = 4,
	Sm = 8,
	Md = 12,
	Lg = 16,
	Xl = 24,
}

Theme.Touch = {
	MinTargetPx = 48,
}

Theme.Layout = {
	SafeInsets = Enum.ScreenInsets.CoreUISafeInsets,
	TopbarSafeInsets = Enum.ScreenInsets.TopbarSafeInsets,
	BaseViewportHeight = 1080,
}

function Theme.computeViewportScale(width: number, height: number, baseHeight: number?): number
	local targetBase = if baseHeight ~= nil and baseHeight > 0
		then baseHeight
		else Theme.Layout.BaseViewportHeight
	local minAxis = math.min(width, height)
	if minAxis <= 0 then
		return 1
	end
	return math.clamp(height / targetBase, 0.75, 1.35)
end

return table.freeze(Theme)
