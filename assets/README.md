# Assets

All game assets resolve through `src/shared/config/AssetConfig.luau`. Nothing in
code references an asset directly — swap art without touching a single service.

## How replacement works

At runtime the game looks for a real model at
`ReplicatedStorage/Assets/<Category>/<Name>`. If it's missing, it builds a
colored placeholder primitive from the `Placeholder` spec in AssetConfig. So:

1. Import/buy a model (Creator Store or custom).
2. In Studio, parent it under the matching `ReplicatedStorage/Assets` folder
   with the exact name AssetConfig expects (e.g. `Assets/Nodes/FireCore`).
3. Done — the placeholder disappears next server start.

For Models, set a **PrimaryPart** so prompts and placement anchor correctly.

## Naming convention / folder map

| Folder | Contents | Config source |
|---|---|---|
| `Assets/Zones` | island models, SellStation, UpgradeNPC, AscensionPortal, ZonePortal | `AssetConfig.Zones`, `.Stations` |
| `Assets/Nodes` | one model per node id (BasicCore, FireCore, …) | `AssetConfig.Nodes` |
| `Assets/Companions` | one model per companion `ModelAsset` (SparkPup, …) | `AssetConfig.Companions` |
| `Assets/Eggs` | one model per egg id (StarterEgg, …) | `AssetConfig.Eggs` |
| `Assets/UI` | image assets for icons (ids referenced in `AssetConfig.Icons`) | `AssetConfig.Icons` |
| `Assets/Sounds` | (optional) sound instances; direct ids also fine | `AssetConfig.Sounds` |
| `Assets/VFX` | ParticleEmitter templates (MineHit, NodeBreak, HatchBurst, AscendBeam, VIPAura) | `AssetConfig.VFX` |

These folders are created by `default.project.json`; they start empty on purpose.

## Sounds & animations

Sounds and animations use direct `rbxassetid://` ids in AssetConfig (placeholder
ids are currently free Roblox library sounds / zeroes). Upload your own, paste
the ids, done.
