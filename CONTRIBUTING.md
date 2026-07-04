# Contributing — Studio + VS Code + Rojo + Git Workflow

How to add assets (islands, pets, stones, eggs, stations) and code to CoreForge
when everyone works through **git**, with Studio only as the visual editor.

## One-time setup (each contributor)

1. Install: [Git](https://git-scm.com), [VS Code](https://code.visualstudio.com),
   [Aftman](https://github.com/LPGhatguy/aftman), and in Studio the
   **Rojo plugin** (Plugins → Manage → search "Rojo").
2. Clone and build:
   ```bash
   git clone <repo-url> coreforge
   cd coreforge
   aftman install          # installs the pinned rojo version
   rojo build -o coreforge.rbxlx
   ```
3. Recommended VS Code extensions: **Rojo**, **Luau Language Server**, **StyLua**.

## Daily workflow

```bash
git pull                     # always start fresh
rojo build -o coreforge.rbxlx
rojo serve                   # keep running while you work
```

Open `coreforge.rbxlx` in Studio → Rojo plugin → **Connect**. Now the repo is
live-synced INTO Studio. Code edits happen in VS Code; Studio is for building,
testing (Play), and exporting models.

> **Golden rule: the git repo is the source of truth, not the place file.**
> `coreforge.rbxlx` is disposable and gitignored — never publish it as "the game"
> from your machine, and never treat Studio edits as saved until they're in git.

## Adding ASSETS (islands, pets, stones, eggs…) — the important part

Rojo sync is **one-way for code**, so anything you build in Studio must be
**exported into the repo** to survive. Full loop:

1. **Build/import the model in Studio** (Toolbox, or your own parts).
   Test it wherever you like in the workspace first.
2. **Prepare it**: group into a single Model, set its **PrimaryPart**, anchor
   all parts, delete stray scripts from Toolbox models (security!).
3. **Name it exactly** as the game expects — the registry of names is
   [`src/shared/config/AssetConfig.luau`](src/shared/config/AssetConfig.luau):
   | Category | Folder in repo | Example names |
   |---|---|---|
   | Islands & stations | `assets/Zones/` | `EmberIsland`, `SellStation`, `ZonePortal`, `AscensionPortal`, `UpgradeNPC` |
   | Mining stones | `assets/Nodes/` | `BasicCore`, `FireCore`, `IceCore`, `VoidCore`, `EmberBoss` |
   | Pets | `assets/Companions/` | `SparkPup`, `AshHound`, `BlazePhoenix`, `StormTitan` |
   | Eggs | `assets/Eggs/` | `StarterEgg`, `EmberEgg`, `RoyalEgg` |
   | VFX templates | `assets/VFX/` | `MineHit`, `NodeBreak`, `HatchBurst` |
4. **Export to the repo**: right-click the model in Explorer →
   **Save to File…** → save as `assets/<Category>/<ExactName>.rbxm`
   (e.g. `assets/Nodes/FireCore.rbxm`). The filename becomes the instance name.
5. Rojo (already serving) syncs it into `ReplicatedStorage/Assets/<Category>`
   automatically. Press **Play** — the placeholder for that asset is gone,
   your model is live. No code changes.
6. **Commit**:
   ```bash
   git add assets/Nodes/FireCore.rbxm
   git commit -m "Add FireCore crystal model"
   git push
   ```
   Everyone else gets it on their next `git pull` (Rojo picks it up live).

Icons, sounds and animations are **asset IDs**, not files: upload via Creator
Dashboard, then paste the `rbxassetid://…` id into `AssetConfig.Icons` /
`.Sounds` / `.Animations` in VS Code, and commit that.

Adding a brand-new asset name (a 6th island, a new pet)? Add its entry to the
matching config (`ZoneConfig`/`NodeConfig`/`CompanionConfig`/`EggConfig`) *and*
`AssetConfig`, then drop the `.rbxm` — see README's "Where to change things".

## Adding/editing CODE

All in VS Code under `src/` — never edit scripts inside Studio (Rojo will
overwrite them on next sync). Standard git flow:

```bash
git checkout -b feature/frost-boss
# edit, test in Studio via rojo serve + Play
git commit -am "Add Frost boss node"
git push -u origin feature/frost-boss   # open a PR, or merge to master
```

Optional check before committing (what CI would run):
```bash
rojo build -o /tmp/check.rbxlx && rojo sourcemap -o sourcemap.json
luau-lsp analyze --defs=scratch-types.d.luau --sourcemap=sourcemap.json src
```

## Publishing the game

One person (or CI) publishes: `git pull` → `rojo build -o coreforge.rbxlx` →
open in Studio → **File → Publish to Roblox As…** the experience. Because
everything (code + assets) lives in git, the fresh build is always complete.

## Don'ts

- ❌ Don't use Team Create together with Rojo serve — they fight. Each person
  works on their own local build; git is the collaboration layer.
- ❌ Don't leave models only in the place file — unexported work is lost.
- ❌ Don't commit `coreforge.rbxlx` or `sourcemap.json` (gitignored anyway).
- ❌ Don't insert Toolbox models without deleting their Scripts.
- ❌ Don't use copyrighted IP models (Pokémon etc.) — moderation risk.
