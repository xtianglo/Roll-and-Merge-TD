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

return table.freeze(HudViewportLayout)
