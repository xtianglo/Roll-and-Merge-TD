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

	test.case(
		"Lobby HUD corner/edge layout has zero overlap and safe touch zones across mobile and desktop",
		function()
			local lobby = HudViewportLayout.LOBBY
			local scenarios = {
				{
					name = "phone_667x375_live",
					w = 667,
					h = 375,
					topbarInsetY = 58,
					sideInsetX = 0,
					inlineTopLeft = false,
					topLeftOffsetX = lobby.MARGIN,
				},
				{
					name = "phone_844x390_live_notched",
					w = 844,
					h = 390,
					topbarInsetY = 58,
					sideInsetX = 44,
					inlineTopLeft = false,
					topLeftOffsetX = lobby.MARGIN,
				},
				{
					name = "desktop_1280x720_live",
					w = 1280,
					h = 720,
					topbarInsetY = 58,
					sideInsetX = 0,
					inlineTopLeft = false,
					topLeftOffsetX = lobby.MARGIN,
				},
				{
					name = "desktop_1920x1080_live",
					w = 1920,
					h = 1080,
					topbarInsetY = 58,
					sideInsetX = 0,
					inlineTopLeft = false,
					topLeftOffsetX = lobby.MARGIN,
				},
				{
					name = "phone_667x375_story_flush",
					w = 667,
					h = 375,
					topbarInsetY = 0,
					sideInsetX = 0,
					inlineTopLeft = true,
					topLeftOffsetX = lobby.MARGIN,
				},
				{
					name = "phone_667x375_story_chat",
					w = 667,
					h = 375,
					topbarInsetY = 0,
					sideInsetX = 0,
					inlineTopLeft = true,
					topLeftOffsetX = lobby.SIMULATED_CHAT_OFFSET_X,
				},
				{
					name = "phone_844x390_story_chat",
					w = 844,
					h = 390,
					topbarInsetY = 0,
					sideInsetX = 0,
					inlineTopLeft = true,
					topLeftOffsetX = lobby.SIMULATED_CHAT_OFFSET_X,
				},
				{
					name = "desktop_1280x720_story_chat",
					w = 1280,
					h = 720,
					topbarInsetY = 0,
					sideInsetX = 0,
					inlineTopLeft = true,
					topLeftOffsetX = lobby.SIMULATED_CHAT_OFFSET_X,
				},
				{
					name = "desktop_1920x1080_story_chat",
					w = 1920,
					h = 1080,
					topbarInsetY = 0,
					sideInsetX = 0,
					inlineTopLeft = true,
					topLeftOffsetX = lobby.SIMULATED_CHAT_OFFSET_X,
				},
			}

			local function assertInBounds(
				label: string,
				r: HudViewportLayout.Rect2D,
				lw: number,
				lh: number
			): ()
				check.is_true(r.x >= -EPS, label .. " left bound")
				check.is_true(r.y >= -EPS, label .. " top bound")
				check.is_true(r.x + r.w <= lw + EPS, label .. " right bound")
				check.is_true(r.y + r.h <= lh + EPS, label .. " bottom bound")
			end

			local MIN_TARGET_PX = 48
			local BASE_VIEWPORT_HEIGHT = 1080

			for _, sc in ipairs(scenarios) do
				local scale = math.clamp(sc.h / BASE_VIEWPORT_HEIGHT, 0.75, 1.35)
				local rects = HudViewportLayout.computeLobbyHudRects(
					sc.w,
					sc.h,
					scale,
					sc.topbarInsetY,
					sc.sideInsetX,
					sc.inlineTopLeft,
					sc.topLeftOffsetX
				)

				local named: { { name: string, rect: HudViewportLayout.Rect2D } } = {
					{ name = "topRight", rect = rects.topRight },
					{ name = "midLeft", rect = rects.midLeft },
					{ name = "midRight", rect = rects.midRight },
					{ name = "bottomPlay", rect = rects.bottomPlay },
					{ name = "overlayStack", rect = rects.overlayStack },
				}
				if rects.topLeft ~= nil then
					table.insert(named, 1, { name = "topLeft", rect = rects.topLeft })
				end

				for _, item in ipairs(named) do
					assertInBounds(
						sc.name .. ":" .. item.name,
						item.rect,
						rects.logicalW,
						rects.logicalH
					)
				end

				for i = 1, #named do
					for j = i + 1, #named do
						check.is_false(
							HudViewportLayout.rectsOverlap(named[i].rect, named[j].rect),
							sc.name .. " overlap: " .. named[i].name .. " vs " .. named[j].name
						)
					end
				end

				check.is_true(lobby.SCALED_MIN_TOUCH_PX * scale >= MIN_TARGET_PX - EPS)
				check.is_true(lobby.TOPBAR_BUTTON_PX >= MIN_TARGET_PX - EPS)
				check.is_true(
					rects.walletGapWidth >= lobby.WALLET_RESERVED_MIN_WIDTH,
					sc.name .. " wallet gap too narrow: " .. tostring(rects.walletGapWidth)
				)

				if sc.w == 667 and sc.h == 375 then
					local leftLanePx = rects.bottomPlay.x * scale
					local rightLanePx = (rects.logicalW - (rects.bottomPlay.x + rects.bottomPlay.w))
						* scale
					check.is_true(leftLanePx >= 180, sc.name .. " left thumbstick lane")
					check.is_true(rightLanePx >= 180, sc.name .. " right jump lane")
				end

				if sc.h <= 400 then
					local leftBottomClearPx = (rects.logicalH - (rects.midLeft.y + rects.midLeft.h))
						* scale
					local rightBottomClearPx = (
						rects.logicalH - (rects.midRight.y + rects.midRight.h)
					) * scale
					check.is_true(leftBottomClearPx >= 95, sc.name .. " midLeft bottom clearance")
					check.is_true(rightBottomClearPx >= 95, sc.name .. " midRight bottom clearance")
				end
			end
		end
	)
end)
