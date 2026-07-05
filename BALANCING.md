# BALANCING.md — Formulas & Tuning Guide

Every number referenced here lives in `src/shared/config/` (mostly
`BalanceConfig.luau`, `UpgradeConfig.luau`, `ZoneConfig.luau`, `NodeConfig.luau`,
`EggConfig.luau`). Formulas live in `src/shared/modules/FormulaUtil.luau` and
compose in `src/shared/modules/BoostUtil.luau`. **Never** tune inside services.

## 1. Upgrade costs

```
cost(nextLevel) = BaseCost × Growth ^ currentLevel        (FormulaUtil.UpgradeCost)
value(level)    = BaseValue + PerLevel × level            (ValueMode "add")
                | BaseValue × PerLevel ^ level            (ValueMode "mult")
```

Tuning intuition: `Growth = 1.35` doubles cost roughly every 2.3 levels.
Raise Growth to slow late-game; raise PerLevel to make each buy feel better.

## 2. Node scaling

```
effectiveHealth = NodeConfig.Health × ZoneConfig.NodeHealthMult
perHitEnergy    = NodeConfig.RewardPerHit × Zone.RewardMult × EnergyMultiplier
breakEnergy     = NodeConfig.Reward × Zone.RewardMult × EnergyMultiplier
```

Zone RewardMult grows faster than NodeHealthMult (4/3, 15/10, 60/35, 300/150) so
each new island is a clear upgrade even before player power catches up.

### Why backpack MUST be multiplicative
Because `perHitEnergy` is multiplied by `Zone.RewardMult` (up to 300×) and the
whole EnergyMultiplier stack (pets, boosts, passes), a *linear* backpack can't
keep up — on Void one hit dumps 10k-100k+ energy, so a fixed ~2.6k pack fills
in one click. `BackpackCapacity` is therefore `ValueMode = "mult"`
(60 × 1.16^level, ~4.7M at max) and `ShardBackpack` is a permanent ×multiplier
(1 + 0.3/level, up to 7×). Target "time to fill": ~10-30 active hits at any
island. If a zone fills too fast, raise backpack `PerLevel` or lower that
zone's `RewardMult` — never go back to additive.

## 3. Multiplier composition (BoostUtil)

Additive within a source, multiplicative across sources:

```
EnergyMult = (1 + Σ pet EnergyMult)            -- pets add together
           × ShardMiningMult upgrade value      -- ascension shop
           × 2 if DoubleEnergy pass
           × 2 if 2x Energy boost active
           × (1 + 0.10) if Core Club
           × (1 + 0.05 × friendsInServer, cap 4)

CoinMult   = SellMultiplier upgrade × (1 + Σ pet CoinMult) × ShardCoinMult
           × 1.2 if VIP × 2 if DoubleCoins pass × 2 if coin boost
           × Core Club × friend boost
Coins from a sell = Energy × Zone.SellMultiplier × CoinMult
```

Same-type timed boosts never stack multiplicatively — buying again **extends
duration** (capped at `Boosts.MaxStackedDuration = 4h`).

## 4. Ascension

```
Requirement: RunLifetimeCoins ≥ 25,000,000        (Ascension.UnlockLifetimeCoins)
Shards      = floor((RunLifetimeCoins / 5,000,000) ^ 0.6), min 1
```

At exactly 25M → 2 shards. 100M → 6. 1B → 24. The 0.6 exponent means grinding
4× longer gives ~2.3× shards — encourages ascending early and often. First
shard upgrades cost 3–5 shards, so 2–3 ascensions fund the first permanent boost.

## 5. Hatch odds

Weighted pool per egg (`EggConfig`). Luck multiplies the WEIGHT of Rare+ tiers:

```
luck = (2.5 if LuckyHatch boost) × (1 + 0.10 × ShardLuck level)
```

Example: Starter Egg Aurora Fox base 0.5% → with Lucky boost ≈ 1.24%.
Displayed odds in the hatch UI are base odds; server rolls with luck applied.

## 6. Intended pacing (tune toward this)

| Milestone | Target time (new player) |
|---|---|
| First sell | < 60s |
| First upgrade | ~2 min |
| First hatch (250 coins) | ~4 min |
| Ember Island (2.5K) | ~10 min |
| Frost Island (50K) | ~35 min |
| Storm Island (750K) | session 2 |
| Void Island (10M) | session 3–4 |
| First Ascension (25M lifetime) | session 4–5 |

If a gap feels too long: raise the previous zone's `RewardMult` or lower the next
zone's unlock cost. Prefer touching zone multipliers over node bases — node bases
set the *feel* per hit, zones set the *economy*.

## 7. Rate limits & anti-cheat budgets

`GameConfig.RateLimits` (token buckets) and `GameConfig.Mining` bound the maximum
legitimate throughput. Max mining rate = 1 hit / `BaseSwingCooldown` (0.45s) with
`MaxHitDistance` 18 studs. If you buy/craft faster swing speeds later, keep the
server cooldown as the single source of truth.
