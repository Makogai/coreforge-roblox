# ASSET_PROMPTS.md — CoreForge UI Asset Generation Bible

Generate with ChatGPT (DALL·E), Midjourney, etc. Upload PNGs via Studio **Asset
Manager**, paste `rbxassetid://...` IDs into [`UIAssets.luau`](src/client/ui/UIAssets.luau).

## Global style suffix (icons)

Append this to every **icon** prompt:

> flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, no realistic lighting, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

**If the result is still too glossy or busy**, add:

> make it flatter, simpler, bolder outline, fewer details, brighter colors, more contrast

**Negative / avoid:** 3D render, photorealistic, soft gradients, thin outline, muted colors, tiny details, isometric view, drop shadows on background

## Workflow notes

- Icons display at **~34px** in the left nav — prioritize **big simple shapes** over detail.
- Generate all icons in the **same chat/session** and say *"same flat style as previous"* each time.
- Generate on **white background**, remove background later (remove.bg / Photoshop), export **transparent PNG**.
- Optional post-pass: bump saturation/contrast slightly so icons pop on dark navy HUD buttons.
- Import PNGs in Roblox Studio Asset Manager.
- Paste uploaded asset IDs into `UIAssets.luau` (not scattered in controllers).
- If an asset ID is empty (`rbxassetid://0`), UI falls back to Frame/UIStroke/UICorner/ImageLabel styling — nothing breaks.

---

## Side HUD Button Assets

Paste frame IDs into `UIAssets.SideButton.*`.

### `SideButtonIconPlate`
**UIAssets key:** `SideButton.IconPlate`

**Prompt:**
> futuristic angled parallelogram icon plate for a Roblox simulator HUD button, dark navy glossy surface, cyan neon glowing border, subtle blue gradient brighter near the top, faint hex pattern, soft outer glow, bottom edge perfectly horizontal, left and right sides slightly slanted, empty center for an icon, no text, no watermark, transparent-ready, 1024x1024

### `SideButtonIconPlateHover`
**UIAssets key:** `SideButton.IconPlateHover`

**Prompt:**
> hover state futuristic angled parallelogram icon plate for a Roblox simulator HUD button, dark navy glossy surface, brighter cyan neon glowing border, stronger blue top glow, faint hex pattern, soft outer glow, empty center for an icon, no text, no watermark, transparent-ready, 1024x1024

### `SideButtonIconPlateSelected`
**UIAssets key:** `SideButton.IconPlateSelected`

**Prompt:**
> selected active state futuristic angled parallelogram icon plate for a Roblox simulator HUD button, dark navy glossy surface, intense cyan neon border, bright electric blue inner glow, subtle energy particles, faint hex pattern, empty center for an icon, no text, no watermark, transparent-ready, 1024x1024

### `SideButtonTextPlate`
**UIAssets key:** `SideButton.TextPlate`

**Prompt:**
> long futuristic rectangular text plate for a Roblox simulator side HUD button, dark navy glossy panel, thin cyan neon outline, subtle blue gradient, angled cut corners, empty center for text, left edge designed to attach behind a larger icon plate, bottom edge perfectly horizontal, no text, no watermark, transparent-ready, 1024x512

### `SideButtonTextPlateHover`
**UIAssets key:** `SideButton.TextPlateHover`

**Prompt:**
> hover state long futuristic rectangular text plate for a Roblox simulator side HUD button, dark navy glossy panel, brighter cyan neon outline, subtle electric blue glow, angled cut corners, empty center for text, left edge designed to attach behind a larger icon plate, bottom edge perfectly horizontal, no text, no watermark, transparent-ready, 1024x512

### `SideButtonTextPlateSelected`
**UIAssets key:** `SideButton.TextPlateSelected`

**Prompt:**
> selected active state long futuristic rectangular text plate for a Roblox simulator side HUD button, dark navy glossy panel, intense cyan neon outline, soft blue inner glow, angled cut corners, empty center for text, left edge designed to attach behind a larger icon plate, bottom edge perfectly horizontal, no text, no watermark, transparent-ready, 1024x512

### `NotificationBadge`
**UIAssets key:** `SideButton.Badge`

**Prompt:**
> small glossy red circular notification badge for a Roblox game UI, bright red gradient, thick dark navy outline, subtle shine highlight, soft shadow, empty center for white number text, no text, no watermark, isolated on plain white background, 1024x1024

### `NotificationBadgeImportant`
**UIAssets key:** `SideButton.BadgeImportant`

**Prompt:**
> small glossy orange-red circular alert badge for a Roblox game UI, vibrant warning gradient, thick dark navy outline, subtle shine highlight, soft glow, empty center for exclamation mark text, no text, no watermark, isolated on plain white background, 1024x1024

### `SideButtonGlow` (optional overlay)
**UIAssets key:** `SideButton.Glow`

**Prompt:**
> soft cyan neon glow aura overlay for a Roblox simulator HUD button, transparent center, radial electric blue light, no text, no watermark, transparent-ready, 1024x1024

---

## Side menu icons (left rail)

Paste into `UIAssets.Icons.*` (aliases: `Pets` = Companions, `Islands` = Zones).

### `IconUpgrades`
**UIAssets key:** `Icons.Upgrades`

**Prompt:**
> simple blacksmith anvil with bold cyan hammer and a few bright sparks, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconShop`
**UIAssets key:** `Icons.Shop`

**Prompt:**
> simple shopping cart with two big gold coins, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconPets`
**UIAssets key:** `Icons.Pets` / `Icons.Companions`

**Prompt:**
> cute blue paw print with tiny magical sparkles, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconQuests`
**UIAssets key:** `Icons.Quests`

**Prompt:**
> unrolled parchment quest scroll with glowing cyan checkmark and gold coin seal, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconDaily`
**UIAssets key:** `Icons.Daily`

**Prompt:**
> wrapped gift box with calendar page and golden bow, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconIslands`
**UIAssets key:** `Icons.Islands` / `Icons.Zones`

**Prompt:**
> tiny floating island with one tree and a bright cyan portal ring, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconTrade`
**UIAssets key:** `Icons.Trade`

**Prompt:**
> two curved golden arrows forming an exchange circle around a small gem and coin, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconGifts`
**UIAssets key:** `Icons.Gifts`

**Prompt:**
> red gift box with gold ribbon and small hearts bursting out, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconRanks`
**UIAssets key:** `Icons.Ranks`

**Prompt:**
> golden trophy cup with laurel wreath and blue gem accent, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

---

## Utility top icons

### `IconLeaderboard`
**UIAssets key:** `Icons.Leaderboards`

**Prompt:**
> golden leaderboard podium with trophy and ranking stars, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconMail`
**UIAssets key:** `Icons.Mail`

**Prompt:**
> blue envelope with glowing message seal and small notification sparkle, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconNews`
**UIAssets key:** `Icons.News`

**Prompt:**
> rolled newspaper with tiny megaphone and blue update sparkle, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconSettings`
**UIAssets key:** `Icons.Settings`

**Prompt:**
> chunky silver gear with glowing cyan center, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

---

## Gameplay icons

### `IconSell`
**UIAssets key:** `Icons.Sell`

**Prompt:**
> gold coins pouring into a glowing magical forge furnace, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `IconAutoMine`
**UIAssets key:** `Icons.AutoMine`

**Prompt:**
> cute robot arm holding a tiny crystal pickaxe with cyan energy spark, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

---

## Currency icons

### `CurrencyEnergy`
**UIAssets key:** `Icons.Energy`

**Prompt:**
> glowing emerald-green lightning bolt made of crystal energy, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `CurrencyCoins`
**UIAssets key:** `Icons.Coins`

**Prompt:**
> shiny gold coin with embossed anvil symbol and small sparkles, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `CurrencyGems`
**UIAssets key:** `Icons.Gems`

**Prompt:**
> brilliant-cut sapphire blue gem with sparkling facets, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `CurrencyShards`
**UIAssets key:** `Icons.CoreShards`

**Prompt:**
> jagged glowing purple crystal shard fragment with inner cosmic light, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

### `CurrencyPlus`
**UIAssets key:** `Icons.Plus`

**Prompt:**
> small glossy cyan circle button with bold white plus sign, flat 2D cartoon game icon, Roblox simulator mobile UI style, bold chunky shapes, maximum visibility at small size, hyper-saturated bright colors, very high contrast, extra-thick dark-navy outline stroke, simple flat color fills with minimal shading, no 3D, no perspective, straight-on front view, single clear subject filling 70% of the frame, crisp hard edges, centered composition, clean readable silhouette, isolated on plain white background, no text, no watermark, 1024x1024

---

## Other HUD / modal frame sprites

Paste into `UIAssets.Frames.*` — 9-slice PNGs with empty stretchable center.

| Asset | Size | UIAssets key |
|-------|------|--------------|
| Stat pill | 256×64 | `Frames.StatCapsule` (+ Gold/Purple/Cyan variants) |
| Utility button | 128×128 | `Frames.UtilityButton`, `UtilityButtonHover` |
| Profile card | 320×120 | `Frames.ProfileCard` |
| Bottom bar | 640×96 | `Frames.BottomBar` |
| Quest tracker | 280×200 | `Frames.QuestTracker` |
| Modal body | 512×512 | `Frames.ModalBackground` |
| Modal header | 512×96 | `Frames.ModalHeader` |
| List row | 512×80 | `Frames.ListRow` |
| Gold action btn | 256×96 | `Frames.ActionButtonGold`, `ActionButtonGoldHover` |

**Frame template:**
> Glossy UI frame for Roblox simulator, dark navy, cyan neon edge, soft top highlight, empty flat center for 9-slice stretch, no text, transparent PNG, {WIDTH}x{HEIGHT}

---

## Generation batch order (recommended)

1. Side button plates (icon + text, normal/hover/selected)
2. Notification badges
3. Currency icons
4. Side menu icons (Upgrades → Gifts)
5. Utility icons (Leaderboard, Mail, News, Settings)
6. Gameplay icons (Sell, AutoMine)
7. HUD frame sprites (stat pills, utility, profile, bottom bar)
8. Modal frames + upgrade icons

---

## Logo (future)

**Prompt:**
> glowing cyan energy crystal above a tiny flat island — NO text, flat 2D cartoon style, bold chunky shapes, hyper-saturated colors, extra-thick dark-navy outline, minimal shading, front view, white background, 1024x1024
