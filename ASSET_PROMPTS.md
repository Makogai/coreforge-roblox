# ASSET_PROMPTS.md — CoreForge UI Asset Manifest

Everything you need to make + link the UI art. The code already **falls back**
to code-drawn shapes for every slot, so you can paste IDs **a few at a time**
and test as you go — nothing breaks while slots are empty.

## How linking works (the loop)

1. **Make** the art as a **transparent PNG** (see sizes + style below).
2. **Upload** it in Roblox Studio → **Asset Manager** → Images → *Add Images*.
   (Free; goes through moderation, usually minutes.)
3. **Copy** the asset id it gives you → it looks like `rbxassetid://123456789`.
4. **Paste** it into the matching slot in
   [`src/client/ui/UIAssets.luau`](src/client/ui/UIAssets.luau) — that's the
   **only** file you touch. Or just hand me the list of `id → slot` and I'll paste.
5. Playtest. That element instantly swaps from code-drawn to your art.

> You never edit controllers. One registry, `UIAssets.luau`, feeds the whole game.

## Golden rules

- **Transparent background** (PNG). Generate on white, then cut the background
  (remove.bg / Photoshop) before uploading.
- **Icons** = a single subject, filling ~70% of the frame, big and readable at
  ~32 px. Detail is wasted — bold shapes win.
- **Frames** (panels, buttons, bars) = **9-slice**. Keep all the "art" (border,
  bevel, gloss) in the **outer margin**, and leave the **center flat/empty** so
  it can stretch to any size. Rule of thumb: corner art stays within the outer
  ~25% on each side. Tell me the corner inset per frame (or just use the sizes
  below) and **I set the 9-slice rect in code** — you don't deal with that.
- **One style across everything** — generate in one session, say *"same style as
  previous"* each time.

## Style guide (match your kit)

> bright glossy cartoon Roblox UI, candy sky-blue theme, chunky rounded shapes,
> thick dark-navy outline, strong top-to-bottom gloss (bright top, deeper
> bottom), soft top highlight sheen, white inner content areas on panels,
> hyper-saturated, high contrast, flat clean vector-cartoon shading, no
> photorealism, no thin lines, front view, transparent background

Per-color buttons use these hues: **green** = buy/confirm, **gold** = claim,
**blue** = open/neutral, **purple** = special/premium, **red** = cancel/close.

---

# TIER 1 — Icons (wired ✓ — paste & go)

Paste into `UIAssets.Icons.*`. These give the biggest instant boost (painted
icons on the nav, HUD, currencies). Suggested **1024×1024**, transparent.

| Icon | UIAssets key | Subject |
|---|---|---|
| Coins | `Icons.Coins` | gold coin, embossed anvil, sparkle *(already set)* |
| Gems | `Icons.Gems` | cut sapphire-blue gem *(already set)* |
| Core Shards | `Icons.CoreShards` | jagged glowing purple crystal shard *(already set)* |
| Energy | `Icons.Energy` | emerald crystal lightning bolt |
| Plus | `Icons.Plus` | cyan circle with bold white `+` |
| Island / Zone | `Icons.Zone` | tiny floating island + portal ring |
| Upgrades | `Icons.Upgrades` | anvil + cyan hammer + sparks *(already set)* |
| Shop | `Icons.Shop` | shopping cart + gold coins |
| Pets / Companions | `Icons.Pets` (`Icons.Companions`) | blue paw print + sparkle |
| Quests | `Icons.Quests` | parchment scroll + cyan check |
| Daily | `Icons.Daily` | gift box + calendar page |
| Islands / Zones | `Icons.Islands` (`Icons.Zones`) | island + portal (same as Zone ok) |
| Gifts | `Icons.Gifts` | red gift box + ribbon |
| Ranks | `Icons.Ranks` | gold trophy + laurel |
| Leaderboards | `Icons.Leaderboards` | podium 1-2-3 + star |
| Mail | `Icons.Mail` | blue envelope + seal |
| News | `Icons.News` | rolled newspaper + megaphone |
| Settings | `Icons.Settings` | chunky gear, cyan center |
| Sell / Forge | `Icons.Sell` | coins pouring into a glowing forge |
| Auto-Mine | `Icons.AutoMine` | robot arm + crystal pickaxe |
| Close | `Icons.Close` | bold white X on nothing (used on red button) |
| VIP Badge | `Icons.VIPBadge` | gold crown |
| Rank Badge / Star | `Icons.RankBadge` | gold star (profile level badge) |
| Avatar Frame | `Icons.AvatarFrame` | round glossy blue avatar ring |
| Energy 2× | `Icons.Energy2x` | lightning + "2×" glow |
| Coins 2× | `Icons.Coins2x` | coin + "2×" glow |
| Lucky Hatch | `Icons.LuckyHatch` | clover / horseshoe |
| Settings: Audio | `Icons.Audio` | speaker |
| Settings: Display | `Icons.Display` | monitor / sun |
| Settings: Gameplay | `Icons.Gameplay` | joystick / gear |
| Settings: Privacy | `Icons.Privacy` | shield / lock |
| Trophy Gold/Silver/Bronze | `Icons.TrophyGold` / `Silver` / `Bronze` | trophies (ranks) |

*Trade + Gifts icons: `Icons.Trade` exists but trading is dormant — skip Trade.*

---

# TIER 2 — HUD frame sprites (wired ✓ — 9-slice)

Paste into `UIAssets.Frames.*`. Stretchable painted chrome for the main HUD.
Keep the **center flat**, art in the border.

| Frame | UIAssets key | Suggested px | Notes |
|---|---|---|---|
| Stat pill (default) | `Frames.StatCapsule` | 256×64 | rounded pill, dark navy, light rim |
| Stat pill gold/purple/cyan | `Frames.StatCapsuleGold` / `Purple` / `Cyan` | 256×64 | tinted variants for Coins/Gems/Shards |
| Utility button | `Frames.UtilityButton` | 128×128 | rounded square, top-right icons |
| Utility button hover | `Frames.UtilityButtonHover` | 128×128 | brighter version |
| Profile card | `Frames.ProfileCard` | 320×120 | rounded panel, bottom-left |
| Bottom bar | `Frames.BottomBar` | 640×96 | wide rounded bar |
| Quest tracker | `Frames.QuestTracker` | 280×200 | right-side panel |
| List row | `Frames.ListRow` | 512×80 | inner row (quests, lists) |

---

# TIER 3 — Panels, buttons, cards (art to make; I wire the hook)

These are **code-drawn today** (they already look glossy via code). To swap in
your painted kit art, make the PNGs below and give me the IDs — I'll add the
sprite hook so they link. Grouped by what they skin.

| Element | Suggested px | Skins | Status |
|---|---|---|---|
| Window/modal body | 512×512 | every panel background | needs hook |
| Modal header bar | 512×96 | panel title strip | needs hook |
| Button — green (BUY) | 256×96 | confirm buttons | needs hook |
| Button — gold (CLAIM) | 256×96 | claim buttons | needs hook |
| Button — blue (OPEN) | 256×96 | neutral buttons | needs hook |
| Button — purple (SPECIAL) | 256×96 | premium buttons | needs hook |
| Button — red (CANCEL) | 256×96 | close/cancel | needs hook |
| Button pressed/disabled | 256×96 | darker state per color | needs hook |
| Tab (normal/active/locked) | 256×72 | tab pills | needs hook |
| Toggle track on/off + knob | 128×64 / 64×64 | settings toggles | needs hook |
| Progress track + fill | 256×48 | all bars | needs hook |
| Card frame | 320×360 | shop/upgrade/pet/quest cards | needs hook |
| **Hexagon icon chip** | 128×128 | upgrade/card icon holder | needs hook — *code can't draw a hexagon* |
| **Soft glow / bloom** | 256×256 | halo behind panels/gems | needs hook — *code can't blur* |
| Item/egg slot | 128×128 | inventory slots | needs hook |
| Slot — empty (dashed) | 128×128 | empty slots | needs hook — *code can't dash* |
| Nav button (normal/hover/selected) | 256×96 | left menu pills | needs hook (rewritten to code pill) |

The **bold** ones are the elements code genuinely can't fake (hexagon, glow,
dashed) — those are the highest-value PNGs to prioritize.

---

## Recommended batch order

1. **Tier 1 icons** — currencies → nav → utility → gameplay (biggest visible win).
2. **Tier 2 HUD frames** — stat pills, utility button, profile, bottom bar.
3. **Tier 3 hexagon chip + glow** — the code-impossible pieces.
4. **Tier 3 buttons** (5 colors + states) and **panel/header**.
5. Cards, tabs, toggle, slots, progress.

## Dead slots — don't make these

The nav was rebuilt as a single code pill, so the old split-plate slots are
unused: `SideButton.IconPlate/TextPlate` (+ hover/selected), and
`Frames.SideMenuNormal/Hover/Selected` are only needed if you want to skin the
nav pill (Tier 3 "Nav button" above) — one rounded button per state, not the
old two-piece plates.
