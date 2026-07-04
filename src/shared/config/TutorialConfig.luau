--!strict
-- TutorialConfig: beginner tutorial steps. TutorialService advances steps
-- server-side based on real actions (never client claims).

export type TutorialStep = {
	Step: number,
	Id: string,
	Text: string, -- banner text on client
	ObjectiveType: string, -- same vocabulary as QuestConfig objectives
	Target: number,
	ArrowTarget: string?, -- world hint: "Node" | "SellStation" | "UpgradeNPC" | "Egg" | "ZonePortal"
}

local Steps: { TutorialStep } = {
	{ Step = 1, Id = "MineFirst", Text = "Walk to a glowing Core Node and click/tap it to mine Energy!", ObjectiveType = "MineEnergy", Target = 10, ArrowTarget = "Node" },
	{ Step = 2, Id = "SellFirst", Text = "Great! Now refine your Energy into Coins at the Forge.", ObjectiveType = "SellCount", Target = 1, ArrowTarget = "SellStation" },
	{ Step = 3, Id = "BuyUpgrade", Text = "Buy your first upgrade from the Upgrade Station!", ObjectiveType = "BuyUpgrade", Target = 1, ArrowTarget = "UpgradeNPC" },
	{ Step = 4, Id = "HatchFirst", Text = "Hatch your first companion from the Starter Egg!", ObjectiveType = "Hatch", Target = 1, ArrowTarget = "Egg" },
	{ Step = 5, Id = "UnlockZone", Text = "Save up 2,500 Coins and unlock Ember Island!", ObjectiveType = "UnlockZone", Target = 1, ArrowTarget = "ZonePortal" },
}

return {
	Steps = Steps,
	-- Completion reward comes from BalanceConfig.TutorialReward.
}
