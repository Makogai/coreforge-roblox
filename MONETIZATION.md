# MONETIZATION.md — Passes, Products & Setup

Philosophy: **convenience and speed, never necessity.** Free players can reach
everything; paying players get there faster or with less friction. No paid-only
progression walls anywhere in the codebase.

## Where the IDs go

Everything is in `src/shared/config/MonetizationConfig.luau`. Every `PassId = 0`
and `ProductId = 0` is a placeholder. **Items with id 0 are automatically hidden
as "COMING SOON" in the shop and refuse purchase prompts** — the game is safe to
ship before you configure any of them.

### Step-by-step

1. Creator Dashboard → your experience → **Monetization → Passes** → create each
   pass below → paste its numeric id into `GamePasses.<Key>.PassId`.
2. **Monetization → Developer Products** → create each product → paste ids into
   `Products.<Key>.ProductId`.
3. (Optional) **Subscriptions**: create "Core Club", paste the id string into
   `Subscription.SubscriptionId`, implement the status check marked
   `██ SETUP REQUIRED ██` in `MonetizationService:HasCoreClub`, and flip
   `GameConfig.Flags.SubscriptionsEnabled = true`.
4. Badges for achievements: create Badges, paste ids into `QuestConfig`
   achievement `BadgeId` fields.

## Game Passes (one-time)

| Key | Effect (implemented in) |
|---|---|
| VIP | +20% coins (BoostUtil), VIP daily chest (DailyRewardService), chat tag & aura hooks (`AssetConfig.VFX.VIPAura` — wire up in a chat/cosmetic pass) |
| AutoSell | auto-refine when backpack full (MiningService → EconomyService.AutoSell, scaled by Auto-Forge upgrade) |
| DoubleEnergy | ×2 energy (BoostUtil.EnergyMultiplier) |
| DoubleCoins | ×2 coins (BoostUtil.CoinMultiplier) |
| ExtraCompanionSlots | +3 equip slots (BoostUtil.CompanionSlots) |
| FastHatch | hatch animation ×0.4 duration (client-side pacing only) |
| TripleHatch | 3 rolls per hatch, 3× cost (CompanionService.Hatch) |

## Developer Products (repeatable)

Coin packs ×3, Gem packs ×3, three 15-minute boosts (2x Energy / 2x Coins /
Lucky Hatch), Instant Backpack Fill, Event Token pack, and the **giftable Boost
Bundle**. Grant logic: `MonetizationService.grantProduct` keyed by
`Products.<Key>.Grant`.

## Receipt safety (already implemented — don't weaken)

- `ProcessReceipt` checks the profile's `ProcessedReceipts` ledger before
  granting → **idempotent** across retries, rejoins, and server crashes.
- The ledger is force-saved **before** returning `PurchaseGranted`.
- Player offline / profile not loaded → `NotProcessedYet` (Roblox retries).
- Unknown ProductId → logged + `NotProcessedYet` (fix the config, the purchase
  retries automatically).

## Gifting flow

1. Buyer picks a recipient in the Gifts panel → client calls
   `Monetization/PromptProduct(productKey, recipientUserId)`.
2. Server records the intent (5-min expiry) and prompts the purchase.
3. Receipt arrives → if the product is `Giftable` and gifting is enabled, the
   grant is written to the **GiftInbox DataStore** keyed by recipient (works
   offline); otherwise it safely self-grants to the buyer.
4. Recipient claims from their inbox — removal is atomic (UpdateAsync) so a
   gift can never be claimed twice, even across servers.

Only products flagged `Giftable = true` can ever be gifted. Progression
currencies (Coins) and Core Shards are deliberately not giftable.

## Ethics guardrails baked in

- Boosts extend duration instead of stacking (no whale-stacking ×32 multipliers).
- Trading excludes all paid/premium currencies.
- Gem egg (Royal Egg) has good-but-not-best odds; the best companions come from
  the late-game Void Egg that anyone can reach.
- Subscription is off by default and adds only +10% / convenience.
