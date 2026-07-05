# ZONES.md — Creating Zones (Islands) & Player Spawns

Everything happens in ONE game/place. A zone = **one config entry** (code) +
**one island model** (Studio, optional but recommended). No new Studio project.

## A. Re-skin an EXISTING zone (art only — no code)

1. In Studio (Edit mode, `rojo serve` connected), build the island model
   anywhere in Workspace. Anchor all parts.
2. Add **marker parts** inside the model (plain Parts, exact names — they turn
   invisible at runtime and control the layout):

   | Marker name | What spawns there | Required? |
   |---|---|---|
   | `PlayerSpawn` | where players teleport in / spawn | no (default: island center) |
   | `NodeSpawn` (place many) | one mining stone each | no (default: auto ring) |
   | `EventNodeSpawn` | boss / event node | only on zones that have one |
   | `SellStation` | the Forge (sell/refine) | no (default position used) |
   | `UpgradeNPC` | upgrade station | Starter Island only |
   | `PickaxeStand` | Pickaxe Smith (buy/equip/upgrade pickaxes) | no (default: built next to the Upgrade NPC; add this marker to put one on any island) |
   | `Egg` | the zone's egg | no |
   | `ZonePortalNext` | OPEN portal to the NEXT island (auto-unlock) | no |
   | `ZonePortalGate` | GATED portal + energy wall — see "Portal variants" below. **The marker Part's size/rotation = the wall's** | no |
   | `ZonePortalBack` | portal to the PREVIOUS island | no |
   | `AscensionPortal` | ascension portal | Void Island only |

3. Group everything into **one Model**, set a **PrimaryPart**, name it exactly
   the zone id: `StarterIsland`, `EmberIsland`, `FrostIsland`, `StormIsland`
   or `VoidIsland`.
4. Right-click → **Save to File…** → `assets/Zones/<ZoneId>.rbxm` in the repo.
5. `git add assets/Zones/<ZoneId>.rbxm && git commit && git push`.
6. Stop → Play. The generated placeholder island is replaced by the model, and
   all stations/nodes/spawn appear at the markers.

Sizing note: the model is placed so its **bottom center sits at the zone's
`Origin`** from ZoneConfig. Build at any location — position doesn't matter,
only the model's own shape and marker placement inside it.

## B. Create a BRAND-NEW zone (code + art)

1. **ZoneConfig** (`src/shared/config/ZoneConfig.luau`): copy an existing entry.
   Must-set fields:
   - `Id` / `DisplayName` / `Order` (next number — portals chain by Order)
   - `Origin` — world position, keep ~250+ studs from the previous island
   - `Unlock = { Coins = … }` (or `QuestId` / `AscensionLevel`)
   - `NodeIds`, `NodeCount`, `EggId`, multipliers (`SellMultiplier`,
     `RewardMult`, `NodeHealthMult` — see BALANCING.md for the curve)
2. **NodeConfig**: add the new stone types listed in `NodeIds`.
3. **EggConfig** + **CompanionConfig**: add the egg, its pool, and new pets.
4. **AssetConfig**: add entries for the new nodes/egg/companions (a
   `Placeholder` spec each, plus the `Model = "Nodes/<Id>"` path).
5. Optional but recommended: build the island model per section A, saved as
   `assets/Zones/<NewZoneId>.rbxm`.
6. Play. Unlocking, portals, travel UI, mining, egg — all pick it up
   automatically from config.

## Portal variants & gates

There are **two kinds of next-island portals**, chosen per island by which
marker Part you place inside the island model:

### 1. OPEN portal — `ZonePortalNext` (default)
The classic simulator flow. The portal prompt says **Travel**; holding it
**auto-unlocks** the target island if the player meets the requirements
(coins are deducted right there), then teleports. No marker at all → the
portal is placed automatically at the island's edge.

### 2. GATED portal — `ZonePortalGate`
Place a Part named `ZonePortalGate` instead. This builds:
- a portal whose prompt says **Enter** and **never spends coins** — it only
  teleports players who have *already* unlocked the target island (unlocking
  happens in the **Islands menu**). Locked players get a toast telling them
  what's required.
- a translucent **energy wall** exactly where (and exactly as big as) your
  marker Part — so *size and rotate the marker like the wall you want*.
  The wall is per-player: solid while the target island is locked for you,
  then fades and stops colliding once you unlock it. (Character physics is
  client-owned, so local collision works per player.)

Use the gate when the next island should feel like a milestone unlocked
deliberately from the menu; use the open portal for the friction-free
"walk up and pay" flow. If both markers exist, the gate wins.

**Cheaters flying over walls get nothing**: mining, selling and hatching are
all server-validated against `UnlockedZones` regardless of where a character
physically stands. Walls and gates are presentation; the server is the law.

## C. Player spawns — how they work & how to set them

- Characters **never auto-spawn**. The server spawns you only after your data
  and the world are ready, always at your **current zone's spawn point**
  (rejoin = the island you left from; death = respawn on your current island;
  falling below the islands = teleported back).
- **To set the spawn point visually**: put a Part named `PlayerSpawn` inside
  the island model where players should appear (players spawn 3 studs above
  it). That's it.
- **No marker?** Default = island center, 4 studs above the surface.
- New players always start on `StarterIsland` (change `DefaultZone` in
  ZoneConfig to alter that).
- The visible `SpawnLocation` part on Starter Island is cosmetic/engine
  fallback only — the real logic is the above.

## Common mistakes

- ❌ Marker names misspelled (case-sensitive, no spaces: `PlayerSpawn`, not
  `Player Spawn`).
- ❌ Markers OUTSIDE the island model — they must be descendants of it.
- ❌ Forgetting to export the `.rbxm` — Studio-only edits are lost on rebuild.
- ❌ Two zones sharing the same `Order` — portal chain breaks.
- ❌ Unanchored parts — the island falls apart on Play.
