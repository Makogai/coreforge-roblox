--!strict
-- UISkins: OPTIONAL pasteable art for menus. Paste an rbxassetid:// to skin an
-- element; leave it EMPTY ("rbxassetid://0") to keep the code-drawn fallback.
--
-- The idea: your PNG is the BACKGROUND, and the code draws the dynamic content
-- (pet model, %, price text) ON TOP at the "zone" rects below. Design your art
-- with matching empty space in those spots. Zones are SCALE (0-1) within the
-- element, so they stretch with any card size -- tweak the numbers to line up
-- with your art.
--
-- This is an experiment scoped to the egg-hatch flow + shared modal chrome; it
-- can be rolled back as one commit. Once you like it we extend the same pattern
-- to every menu.

local EMPTY = "rbxassetid://0"

export type Zone = {
	PosX: number,
	PosY: number,
	SizeX: number,
	SizeY: number,
	AnchorX: number,
	AnchorY: number,
}

local UISkins = {
	-- shared chrome across every Components.Panel modal
	Modal = {
		Body = "rbxassetid://129502198218355", -- 9-slice modal background (whole window)
		Close = EMPTY, -- the X / close button art (shared everywhere)

		-- ██ 9-SLICE BORDER for the Body art ██ This is what makes ONE panel PNG
		-- fit every menu size without cutting off. Set it to your art's border
		-- thickness in SOURCE PIXELS: Rect.new(left, top, right, bottom) where
		-- right/bottom = imageSize - border. e.g. a 1280x953 image with a ~70px
		-- decorative border -> Rect.new(70, 70, 1210, 883).
		-- Design the art with a uniform border and a FLAT center (the center is
		-- what stretches). Corners never distort.
		BodySlice = Rect.new(56, 56, 968, 706),
	},

	-- egg hatch odds screen
	Hatch = {
		Button = EMPTY, -- HATCH button art (the price text is drawn on top)
		-- 9-slice border for the button art (same idea: Rect in source pixels)
		ButtonSlice = Rect.new(40, 40, 216, 88),
		RarityCards = {
			Common = "rbxassetid://134769410825527",
			Uncommon = "rbxassetid://136409512689675",
			Rare = "rbxassetid://70721568941157",
			Epic = "rbxassetid://99765515731661",
			Legendary = "rbxassetid://125072764517113",
			Mythic = EMPTY,
			Secret = EMPTY,
		} :: { [string]: string },

		-- where content sits ON a rarity card (scale within the card):
		PetZone = { PosX = 0.5, PosY = 0.40, SizeX = 0.82, SizeY = 0.58, AnchorX = 0.5, AnchorY = 0.5 } :: Zone,
		NameZone = { PosX = 0.5, PosY = 0.75, SizeX = 0.92, SizeY = 0.13, AnchorX = 0.5, AnchorY = 0.5 } :: Zone,
		PctZone = { PosX = 0.5, PosY = 0.918, SizeX = 0.6, SizeY = 0.12, AnchorX = 0.5, AnchorY = 0.5 } :: Zone,
	},
}

function UISkins.IsSet(id: string?): boolean
	return type(id) == "string" and id ~= "" and id ~= EMPTY
end

-- Convert a Zone to (Position, Size, AnchorPoint) for a GuiObject.
function UISkins.Place(zone: Zone): (UDim2, UDim2, Vector2)
	return UDim2.fromScale(zone.PosX, zone.PosY),
		UDim2.fromScale(zone.SizeX, zone.SizeY),
		Vector2.new(zone.AnchorX, zone.AnchorY)
end

return UISkins
