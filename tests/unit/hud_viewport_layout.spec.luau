--!strict
-- Offline Lune unit tests for pure-Luau HUD viewport scaling and anchoring math.

local frktest = require("../vendor/frktest/frktest")
local HudViewportLayout = require("../../src/shared/Modules/HudViewportLayout")

local test = frktest.test
local check = frktest.assert.check

local EPS = 1e-4

local function approxEqual(a: number, b: number): boolean
	return math.abs(a - b) <= EPS
end

test.suite("HudViewportLayout", function()
	test.case("sanitizeScale preserves valid scales and guards invalid inputs", function()
		check.is_true(approxEqual(HudViewportLayout.sanitizeScale(0.75), 0.75))
		check.is_true(approxEqual(HudViewportLayout.sanitizeScale(1.0), 1.0))
		check.is_true(approxEqual(HudViewportLayout.sanitizeScale(1.35), 1.35))
		check.is_true(approxEqual(HudViewportLayout.sanitizeScale(0), 1.0))
		check.is_true(approxEqual(HudViewportLayout.sanitizeScale(-0.5), 1.0))
		check.is_true(approxEqual(HudViewportLayout.sanitizeScale(0 / 0), 1.0))
		check.is_true(approxEqual(HudViewportLayout.sanitizeScale(math.huge), 1.0))
		check.is_true(
			approxEqual(HudViewportLayout.sanitizeScale(0.1), HudViewportLayout.MIN_SCALE)
		)
		check.is_true(
			approxEqual(HudViewportLayout.sanitizeScale(5.0), HudViewportLayout.MAX_SCALE)
		)
	end)

	test.case("computeCompensatedSize keeps scaled root equal to full viewport bounds", function()
		local scales = { 0.65, 0.75, 0.85, 1.0, 1.15, 1.35, 1.5 }
		for _, scale in ipairs(scales) do
			local comp = HudViewportLayout.computeCompensatedSize(scale)
			check.is_true(approxEqual(comp.scaleX * scale, 1.0))
			check.is_true(approxEqual(comp.scaleY * scale, 1.0))
		end
	end)

	test.case(
		"computeAnchoredPosition aligns all 5 corners/edges to true safe-area margins",
		function()
			local viewports = {
				{ w = 1920, h = 1080 },
				{ w = 1280, h = 720 },
				{ w = 844, h = 390 },
				{ w = 667, h = 375 },
			}
			local scales = { 0.75, 0.85, 1.0, 1.15, 1.35 }
			local margin = 8

			for _, vp in ipairs(viewports) do
				for _, scale in ipairs(scales) do
					local topLeft = HudViewportLayout.computeAnchoredPosition(
						vp.w,
						vp.h,
						scale,
						0,
						0,
						margin,
						margin
					)
					check.is_true(approxEqual(topLeft.x, margin * scale))
					check.is_true(approxEqual(topLeft.y, margin * scale))

					local topRight = HudViewportLayout.computeAnchoredPosition(
						vp.w,
						vp.h,
						scale,
						1,
						0,
						-margin,
						margin
					)
					check.is_true(approxEqual(topRight.x, vp.w - margin * scale))
					check.is_true(approxEqual(topRight.y, margin * scale))

					local midLeft = HudViewportLayout.computeAnchoredPosition(
						vp.w,
						vp.h,
						scale,
						0,
						0.5,
						margin,
						0
					)
					check.is_true(approxEqual(midLeft.x, margin * scale))
					check.is_true(approxEqual(midLeft.y, vp.h * 0.5))

					local midRight = HudViewportLayout.computeAnchoredPosition(
						vp.w,
						vp.h,
						scale,
						1,
						0.5,
						-margin,
						0
					)
					check.is_true(approxEqual(midRight.x, vp.w - margin * scale))
					check.is_true(approxEqual(midRight.y, vp.h * 0.5))

					local bottomCenter = HudViewportLayout.computeAnchoredPosition(
						vp.w,
						vp.h,
						scale,
						0.5,
						1,
						0,
						-margin
					)
					check.is_true(approxEqual(bottomCenter.x, vp.w * 0.5))
					check.is_true(approxEqual(bottomCenter.y, vp.h - margin * scale))
				end
			end
		end
	)
end)
