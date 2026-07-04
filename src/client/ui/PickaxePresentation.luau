--!strict
-- PickaxePresentation: client-side visual mapping for pickaxe cards
-- (accents, emoji). Gameplay numbers come from PickaxeConfig.

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local PickaxeConfig = require(Shared.config.PickaxeConfig)

local Theme = require(script.Parent.Theme)

export type PickaxeVisual = {
	Accent: Color3,
	Emoji: string,
}

local VISUALS: { [string]: PickaxeVisual } = {
	Wooden = { Accent = Color3.fromRGB(170, 130, 90), Emoji = "🪵" },
	Stone = { Accent = Theme.Colors.Slate, Emoji = "🪨" },
	Iron = { Accent = Color3.fromRGB(190, 195, 205), Emoji = "⚒️" },
	Golden = { Accent = Theme.Colors.Gold, Emoji = "🥇" },
	Crystal = { Accent = Theme.Colors.Accent, Emoji = "💠" },
	Ember = { Accent = Color3.fromRGB(255, 120, 70), Emoji = "🔥" },
	Frost = { Accent = Theme.Colors.Blue, Emoji = "❄️" },
	Void = { Accent = Theme.Colors.Purple, Emoji = "🌌" },
}

local DEFAULT: PickaxeVisual = { Accent = Theme.Colors.Accent, Emoji = "⛏️" }

local PickaxePresentation = {}

function PickaxePresentation.Get(pickaxeId: string): PickaxeVisual
	return VISUALS[pickaxeId] or DEFAULT
end

function PickaxePresentation.Sorted(): { PickaxeConfig.PickaxeDef }
	return PickaxeConfig.Ordered
end

return PickaxePresentation
