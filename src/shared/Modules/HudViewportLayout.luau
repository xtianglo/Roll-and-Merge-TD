--!strict
-- Pure-Luau viewport scaling and anchoring helpers for full-screen root HUD frames.

local HudViewportLayout = {}

HudViewportLayout.MIN_SCALE = 0.5
HudViewportLayout.MAX_SCALE = 2.0

export type CompensatedSize = {
	scaleX: number,
	scaleY: number,
}

export type Point2D = {
	x: number,
	y: number,
}

export type Rect2D = {
	x: number,
	y: number,
	w: number,
	h: number,
}

export type LobbyHudRects = {
	logicalW: number,
	logicalH: number,
	topLeft: Rect2D?,
	topRight: Rect2D,
	midLeft: Rect2D,
	midRight: Rect2D,
	bottomPlay: Rect2D,
	overlayStack: Rect2D,
	walletGapWidth: number,
}

HudViewportLayout.LOBBY = table.freeze({
	MARGIN = 8,
	GAP = 8,
	TOPBAR_BUTTON_PX = 48,
	SCALED_MIN_TOUCH_PX = 64,
	SPECTATE_WIDTH = 112,
	SIDE_BUTTON_WIDTH = 84,
	SIDE_BUTTON_COUNT = 3,
	SIDE_STACK_HEIGHT = 208,
	SIDE_STACK_ANCHOR_Y = 0.44,
	PLAY_SIDE_WIDTH = 76,
	PLAY_BREACH_WIDTH = 176,
	PLAY_BREACH_HEIGHT = 72,
	PLAY_CLUSTER_WIDTH = 360,
	PLAY_CLUSTER_HEIGHT = 80,
	OVERLAY_BOTTOM_OFFSET = 96,
	OVERLAY_SIDE_CLEARANCE = 248,
	OVERLAY_MAX_WIDTH = 560,
	OVERLAY_MAX_HEIGHT = 315,
	OVERLAY_WORST_CASE_HEIGHT = 262,
	WALLET_RESERVED_MIN_WIDTH = 220,
	SIMULATED_CHAT_OFFSET_X = 132,
})

function HudViewportLayout.sanitizeScale(scale: number): number
	if scale ~= scale or scale <= 0 or math.abs(scale) == math.huge then
		return 1
	end
	return math.clamp(scale, HudViewportLayout.MIN_SCALE, HudViewportLayout.MAX_SCALE)
end

function HudViewportLayout.computeCompensatedSize(scale: number): CompensatedSize
	local s = HudViewportLayout.sanitizeScale(scale)
	local inv = 1 / s
	return {
		scaleX = inv,
		scaleY = inv,
	}
end

function HudViewportLayout.computeAnchoredPosition(
	viewportW: number,
	viewportH: number,
	scale: number,
	anchorX: number,
	anchorY: number,
	offsetX: number,
	offsetY: number
): Point2D
	local s = HudViewportLayout.sanitizeScale(scale)
	local comp = HudViewportLayout.computeCompensatedSize(s)
	local compensatedW = viewportW * comp.scaleX
	local compensatedH = viewportH * comp.scaleY
	return {
		x = (compensatedW * anchorX + offsetX) * s,
		y = (compensatedH * anchorY + offsetY) * s,
	}
end

function HudViewportLayout.rectsOverlap(a: Rect2D, b: Rect2D): boolean
	return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y
end

function HudViewportLayout.computeLobbyHudRects(
	viewportW: number,
	viewportH: number,
	scale: number,
	topbarInsetY: number?,
	sideInsetX: number?,
	includeInlineTopLeft: boolean?,
	topLeftOffsetX: number?
): LobbyHudRects
	local lobby = HudViewportLayout.LOBBY
	local s = HudViewportLayout.sanitizeScale(scale)
	local safeW = math.max(1, viewportW - (sideInsetX or 0) * 2)
	local safeH = math.max(1, viewportH - (topbarInsetY or 0))
	local logicalW = safeW / s
	local logicalH = safeH / s

	local topLeft: Rect2D? = nil
	if includeInlineTopLeft == true then
		topLeft = {
			x = topLeftOffsetX or lobby.MARGIN,
			y = lobby.MARGIN,
			w = lobby.SCALED_MIN_TOUCH_PX * 2 + lobby.GAP,
			h = lobby.SCALED_MIN_TOUCH_PX,
		}
	end

	local topRight: Rect2D = {
		x = logicalW - lobby.MARGIN - lobby.SPECTATE_WIDTH,
		y = lobby.MARGIN,
		w = lobby.SPECTATE_WIDTH,
		h = lobby.SCALED_MIN_TOUCH_PX,
	}

	local stackY = logicalH * lobby.SIDE_STACK_ANCHOR_Y - lobby.SIDE_STACK_HEIGHT * 0.5
	local midLeft: Rect2D = {
		x = lobby.MARGIN,
		y = stackY,
		w = lobby.SIDE_BUTTON_WIDTH,
		h = lobby.SIDE_STACK_HEIGHT,
	}

	local midRight: Rect2D = {
		x = logicalW - lobby.MARGIN - lobby.SIDE_BUTTON_WIDTH,
		y = stackY,
		w = lobby.SIDE_BUTTON_WIDTH,
		h = lobby.SIDE_STACK_HEIGHT,
	}

	local bottomPlay: Rect2D = {
		x = logicalW * 0.5 - lobby.PLAY_CLUSTER_WIDTH * 0.5,
		y = logicalH - lobby.MARGIN - lobby.PLAY_CLUSTER_HEIGHT,
		w = lobby.PLAY_CLUSTER_WIDTH,
		h = lobby.PLAY_CLUSTER_HEIGHT,
	}

	local overlayW =
		math.min(math.max(0, logicalW - lobby.OVERLAY_SIDE_CLEARANCE), lobby.OVERLAY_MAX_WIDTH)
	local overlayH = math.min(lobby.OVERLAY_WORST_CASE_HEIGHT, lobby.OVERLAY_MAX_HEIGHT)
	local overlayStack: Rect2D = {
		x = logicalW * 0.5 - overlayW * 0.5,
		y = logicalH - lobby.OVERLAY_BOTTOM_OFFSET - overlayH,
		w = overlayW,
		h = overlayH,
	}

	local walletGapWidth = if topLeft ~= nil
		then topRight.x - (topLeft.x + topLeft.w) - lobby.GAP
		else topRight.x - lobby.MARGIN

	return {
		logicalW = logicalW,
		logicalH = logicalH,
		topLeft = topLeft,
		topRight = topRight,
		midLeft = midLeft,
		midRight = midRight,
		bottomPlay = bottomPlay,
		overlayStack = overlayStack,
		walletGapWidth = walletGapWidth,
	}
end

return table.freeze(HudViewportLayout)
