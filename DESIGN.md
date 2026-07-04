# CoreForge: Infinite Isles — Design Document

## 1. High Concept

An incremental / simulator game set on floating islands powered by ancient energy
cores. Players **mine Energy**, **forge it into Coins**, **upgrade**, **hatch
companions**, **unlock rarer islands**, and **Ascend** for permanent Core Shard
multipliers. Bright, premium, mobile-friendly, socially sticky (gifting, trading,
rare-hatch announcements), ethically monetized.

## 2. Core Loop

| Timescale | Loop |
|---|---|
| Seconds | Hit node → floating damage numbers → Energy gained |
| Minutes | Backpack fills → refine at Forge → Coins → buy upgrade |
| Session | Daily quests → hatch eggs → equip companions → daily reward |
| Days | Unlock Ember → Frost → Storm → Void → **Ascend** → Core Shards → permanent upgrades |

## 3. Zones

| Zone | Unlock | Theme | Special |
|---|---|---|---|
| Starter Island | free | green crystal | Tutorial, Sell/Forge, Upgrade NPC, Starter Egg |
| Ember Island | 2,500 Coins | fire | Mini-boss event node, Ember Egg |
| Frost Island | 50,000 Coins | ice | Frozen forge (better sell mult), Frost Egg |
| Storm Island | 750,000 Coins | lightning | Timed storm event (2x nodes), Storm Egg |
| Void Island | 10M Coins + 1 Ascension-ready milestone | void | Ascension Portal, Void Egg, rare nodes |

## 4. Currencies

| Currency | Source | Sink | Tradable |
|---|---|---|---|
| Energy | mining | refining | no |
| Coins | refining, quests | upgrades, zones, eggs | no |
| Gems | quests, dailies, products | premium eggs, boosts, cosmetics | no |
| Core Shards | Ascension | permanent upgrades | no |
| Event Tokens | events, products | event shop | no |

Only **companions and cosmetics** are tradable. Boosts/crates/gem-packs are giftable
via dev products only.

## 5. Systems Overview

- **Mining** — server-authoritative node health; hit rate limited by player's real
  swing cooldown; proximity auto-mine supported (config flag). Nodes respawn.
- **Economy** — Sell All at Forge stations; zone sell multipliers; boost/pass/pet
  multipliers all composed server-side in one place (`BoostService`).
- **Upgrades** — config-driven (`UpgradeConfig`), exponential cost curves.
- **Companions** — 7 rarities (Common→Secret), weighted hatch odds with luck
  modifiers, equip slots upgradeable, server validates everything. Shiny/golden
  evolution reserved in the data model (`Shiny` flag).
- **Quests** — main (tutorial/progression), daily (rotating 3/day), repeatable.
- **Daily rewards** — 7-day streak track, server timestamps.
- **Achievements** — long-term goals with badge hooks.
- **Ascension** — resets Coins/Energy/Upgrades/Zones, keeps companions & gems,
  grants Core Shards = f(lifetime coins). Shard shop = permanent multipliers.
- **Gifting** — dev-product-purchased gift SKUs delivered through a dedicated
  inbox DataStore (works offline, never fights session locks).
- **Trading** — companions/cosmetics only; two-phase confirm→accept; any change
  resets confirmations; atomic server-side swap; cooldown; history log; kill switch.
- **Social** — profile panel, friend-in-server boost, global Mythic/Secret hatch
  announcements (MessagingService), 4 OrderedDataStore leaderboards.
- **Events** — architecture reserved: EventConfig with currency, quests, shop,
  egg, leaderboard, zone placeholder.

## 6. Multiplier Composition (server-side, single source of truth)

`Energy gain = base × miningPowerUpgrade × petEnergyMult × zoneMult ×
(2 if DoubleEnergy pass) × (2 if energy boost) × ascensionEnergyMult × friendBoost`

`Coin gain = energySold × zoneSellMult × sellUpgrade × petCoinMult ×
(1.2 if VIP) × (2 if DoubleCoins pass) × (2 if coin boost) × ascensionCoinMult × friendBoost`

All factors from configs — see BALANCING.md.

## 7. Anti-Exploit Principles

1. Client sends **intents**, never amounts.
2. Range + cooldown + ownership checks on every action remote.
3. Rate limiter (token bucket) on all spammy remotes.
4. Idempotent receipts; trade atomicity; session-locked profiles.
5. Kill switches: `GameConfig.Flags` (TradingEnabled, GiftingEnabled, EventsEnabled…).

## 8. UI Map

Top HUD (currencies, zone, boost timers) • left button rail (Shop, Upgrades,
Companions, Quests, Daily, Zones, Trade, Gifts, Settings) • modal panels •
toast notifications • hatch overlay • tutorial banner. All programmatic,
theme-driven (`ui/Theme.luau`), reusable components (`ui/Components.luau`).

## 9. Roadmap

Phases 1–11 (architecture → data → mining/economy → zones → companions →
quests/dailies/achievements → monetization → gifts/trading → UI → docs) are all
implemented in the initial build. See TODO.md for post-launch expansion.
