# CoreForge: Infinite Isles

A complete Roblox incremental/simulator game built with [Rojo](https://rojo.space):
mine Energy from core nodes on floating islands, forge it into Coins, buy upgrades,
hatch companions, unlock rarer islands, and Ascend for permanent Core Shard boosts.

**Design:** [DESIGN.md](DESIGN.md) · **Balancing:** [BALANCING.md](BALANCING.md) ·
**Monetization setup:** [MONETIZATION.md](MONETIZATION.md) · **Roadmap:** [TODO.md](TODO.md)

## Quick Start

```bash
# 1. Install tools (Rojo 7.x via aftman)
aftman install

# 2. Build a place file
rojo build -o coreforge.rbxlx

# 3. Open coreforge.rbxlx in Roblox Studio, then start live sync
rojo serve
```

In Studio: `Plugins → Rojo → Connect`, then press **Play**. The whole world
(islands, nodes, forges, eggs, portals) is generated from config at runtime —
no manual Studio setup needed to play.

### Studio settings you MUST enable for full functionality

| Setting | Why |
|---|---|
| Game Settings → Security → **Enable Studio Access to API Services** | DataStores (saving), gifting inbox, leaderboards |
| Game Settings → Options → **Allow HTTP Requests** (optional) | future integrations |
| Publish the place | MessagingService (global hatch announcements), MarketplaceService |

Without API access the game still runs: profiles become in-memory (nothing
persists) and gifting/leaderboards disable themselves with a console warning.

## Project Layout

```
default.project.json      Rojo tree (world folders, assets folders)
src/
  client/
    init.client.luau      client bootstrap
    controllers/          Data, UI, Mining, Companion, Shop, Upgrade, Quest,
                          Zone, Trade, Gift, Leaderboard, Settings, Tutorial,
                          Notification controllers
    ui/                   Theme.luau (look & feel), Components.luau (widgets)
  server/
    init.server.luau      server bootstrap (service registry)
    services/             PlayerData, World, Mining, Economy, Upgrade, Boost,
                          Companion, Quest, Tutorial, DailyReward, Ascension,
                          Zone, Monetization, Gift, Trade, Social, Leaderboard,
                          Notify services
  shared/
    config/               ALL tunable values (see below)
    modules/              Signal, Trove, NumberFormatter, FormulaUtil, TableUtil,
                          TimeUtil, RemoteNames, Remotes, RateLimiter, BoostUtil,
                          AssetResolver
    types/                PlayerDataTypes.luau
assets/README.md          asset naming conventions + replacement guide
```

## Where to change things

| I want to… | Edit |
|---|---|
| Add/rebalance an island | `shared/config/ZoneConfig.luau` |
| Add a node type | `shared/config/NodeConfig.luau` + `AssetConfig.Nodes` |
| Add an upgrade | `shared/config/UpgradeConfig.luau` |
| Add a companion / change odds | `CompanionConfig.luau` / `EggConfig.luau` |
| Add quests/achievements | `shared/config/QuestConfig.luau` |
| Change daily rewards | `shared/config/DailyRewardConfig.luau` |
| Set real product/pass IDs | `shared/config/MonetizationConfig.luau` (see MONETIZATION.md) |
| Swap placeholder art/sounds | `shared/config/AssetConfig.luau` + drop models in `ReplicatedStorage/Assets` |
| Tune formulas | `shared/config/BalanceConfig.luau` (see BALANCING.md) |
| Kill-switch a system | `shared/config/GameConfig.luau` → `Flags` |

## Architecture rules (enforced by the codebase)

1. **Server owns everything.** Clients send intents (`RequestHit`, `SellAll`,
   `Purchase`) — never amounts, never results.
2. **One multiplier pipeline.** All boosts/passes/pets/upgrades compose in
   `shared/modules/BoostUtil.luau`; server and client use the same math.
3. **No hardcoded config.** Services read configs; configs never read services.
4. **All remotes declared in `RemoteNames.luau`** and created by the server at
   boot. Every handler validates types, ownership, distance and rate limits.
5. **Data safety:** session locking, autosave, save-on-leave, BindToClose flush,
   versioned migrations, idempotent purchase receipts, atomic trades.

## Testing checklist

- [ ] Join in Studio: Starter Island builds, tutorial banner shows step 1
- [ ] Click a node → damage numbers, energy bar fills, node breaks & respawns
- [ ] Fill backpack → Sell All at Forge → coins + quest progress
- [ ] Buy Pickaxe Power and Swift Boots → mining faster, walking faster
- [ ] Hatch Starter Egg → reveal overlay, companion in inventory, equip it
- [ ] Unlock Ember Island via portal (needs 2,500 coins) → teleport works
- [ ] Complete a daily quest → claim reward
- [ ] Claim daily login reward → streak advances (check with 2 UTC days)
- [ ] Two-player test: trade request → offers → both confirm → items swap
- [ ] Two-player test: gift a boost product (needs real ProductId) → inbox claim
- [ ] Reach 25M lifetime coins → Ascend at Void portal → shards granted, run reset
- [ ] Rejoin: everything persisted (needs API access enabled)
