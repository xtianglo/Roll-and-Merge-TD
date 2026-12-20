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
	SurfaceDeep = Color3.fromRGB(11, 14, 21),
	SurfaceTop = Color3.fromRGB(36, 46, 66),
	SurfaceBottom = Color3.fromRGB(18, 24, 34),
	SurfacePressed = Color3.fromRGB(14, 18, 26),
	SurfaceActiveTop = Color3.fromRGB(48, 62, 88),
	InnerBevel = Color3.fromRGB(255, 255, 255),
	BreachPrimary = Color3.fromRGB(255, 69, 58),
	BreachTop = Color3.fromRGB(255, 112, 74),
	BreachBottom = Color3.fromRGB(182, 28, 34),
	BreachGlow = Color3.fromRGB(255, 138, 61),
	BreachPressed = Color3.fromRGB(196, 38, 40),
	BreachActiveTop = Color3.fromRGB(255, 232, 224),
	BreachActiveBottom = Color3.fromRGB(255, 186, 174),
	Coop2pAccent = Color3.fromRGB(56, 189, 248),
	Coop4pAccent = Color3.fromRGB(251, 146, 60),
	SpectateAccent = Color3.fromRGB(0, 229, 255),
	BadgeNotification = Color3.fromRGB(255, 69, 58),
	TextOnAccent = Color3.fromRGB(12, 16, 24),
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
	Micro = UDim.new(0, 1),
	Tiny = UDim.new(0, 4),
	Small = UDim.new(0, 6),
	Medium = UDim.new(0, 10),
	Large = UDim.new(0, 14),
	Pill = UDim.new(0.5, 0),
}

Theme.Strokes = {
	None = 0,
	Thin = 1,
	Medium = 1.5,
	Thick = 2,
	Heavy = 2.5,
	GearRing = 2.2,
}

Theme.Motion = {
	HoverScale = 1.05,
	PressScale = 0.94,
	ActiveScale = 1.02,
	RestScale = 1,
	SpringPeriod = 0.16,
	SpringDamping = 0.85,
}

Theme.Lobby = {
	TopbarVisualPx = 44,
	TopbarHitPx = 48,
	TopbarIconPx = 20,
	TopbarInsetOffsetX = 4,
	UtilityPillGap = 8,
	GearRingPx = 11,
	GearToothCount = 8,
	GearToothRadius = 7.6,
	GearToothWidth = 4.5,
	GearToothHeight = 2.8,
	UtilityPillTransparency = 0.08,
	UtilityPillActiveTransparency = 0.04,
	IconButtonWidth = 84,
	IconButtonHeight = 64,
	IconSlotPx = 26,
	CompactIconSlotPx = 20,
	LabelHeight = 16,
	CompactLabelSize = 11,
	IconGlyphSize = 17,
	BreachGlyphSize = 20,
	PlayLabelSize = 14,
	PlayCtaSize = 20,
	PlaySideWidth = 76,
	PlaySideHeight = 64,
	PlayBreachWidth = 176,
	PlayBreachHeight = 72,
	PlayBreachEmblemWidth = 40,
	PlayBreachEmblemHeight = 30,
	PlayDockWidth = 360,
	PlayDockHeight = 80,
	SpectateWidth = 112,
	BevelLipHeight = 3,
	InnerFrameInset = 2,
	AccentStripHeight = 3,
	GlowPadPx = 4,
	BadgeDotPx = 10,
	BadgeOffsetPx = 3,
	BadgeStrokePx = 1.5,
	GradientRotation = 90,
	PlateTransparency = 0.06,
	PlateHighContrastTransparency = 0.02,
	DockTransparency = 0.12,
	InnerBevelTransparency = 0.84,
	InnerBevelActiveTransparency = 0.62,
	InnerBevelHighContrastTransparency = 0.45,
	ShadowLipTransparency = 0.18,
	BreachGlowTransparency = 0.56,
	BreachGlowHoverTransparency = 0.36,
	BreachGlowActiveTransparency = 0.24,
	BreachGlowHighContrastTransparency = 0.18,
	IconContentPaddingY = 5,
	IconContentGap = 2,
	HorizontalContentPadding = 6,
	HorizontalContentGap = 4,
	BreachContentGap = 6,
	BorderDimTransparency = 0.25,
	GlowStrokeTransparency = 0.35,
	AccentTopMix = 0.18,
	AccentSelectedBgMix = 0.22,
	HoverBrightenMix = 0.12,
	DisabledTransparency = 0.5,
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
