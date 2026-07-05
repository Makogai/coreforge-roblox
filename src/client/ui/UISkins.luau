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
		Body = EMPTY, -- 9-slice modal background (whole window)
		Close = EMPTY, -- the X / close button art (shared everywhere)
	},

	-- egg hatch odds screen
	Hatch = {
		Button = EMPTY, -- HATCH button art (the price text is drawn on top)
		RarityCards = {
			Common = EMPTY,
			Uncommon = EMPTY,
			Rare = EMPTY,
			Epic = EMPTY,
			Legendary = EMPTY,
			Mythic = EMPTY,
			Secret = EMPTY,
		} :: { [string]: string },

		-- where content sits ON a rarity card (scale within the card):
		PetZone = { PosX = 0.5, PosY = 0.40, SizeX = 0.72, SizeY = 0.5, AnchorX = 0.5, AnchorY = 0.5 } :: Zone,
		NameZone = { PosX = 0.5, PosY = 0.75, SizeX = 0.92, SizeY = 0.13, AnchorX = 0.5, AnchorY = 0.5 } :: Zone,
		PctZone = { PosX = 0.5, PosY = 0.89, SizeX = 0.6, SizeY = 0.12, AnchorX = 0.5, AnchorY = 0.5 } :: Zone,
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
