# TODO.md — Future Expansion

## Before first playtest
- [ ] Enable Studio API access; verify save/load across rejoins
- [ ] Paste real GamePass/Product ids (see MONETIZATION.md)
- [ ] Replace placeholder sound ids in `AssetConfig.Sounds` with picked SFX
- [ ] Upload a mining swing animation → `AssetConfig.Animations.MineSwing`
- [ ] Run the README testing checklist with 2 accounts

## Art pass (all swappable via AssetConfig — zero code changes)
- [ ] Island models → `ReplicatedStorage/Assets/Zones/<ZoneId>`
- [ ] Crystal node models → `Assets/Nodes/<NodeId>`
- [ ] Egg models → `Assets/Eggs/<EggId>`
- [ ] Companion models → `Assets/Companions/<ModelAsset>`
- [ ] UI icons → `AssetConfig.Icons` + currency chip icons
- [ ] VFX particle templates → `Assets/VFX/*` (MineHit, NodeBreak, HatchBurst, AscendBeam, VIPAura)
- [ ] Hatch reveal: replace color swatch with ViewportFrame pet render

## Systems — next iterations
- [ ] **Shiny/golden evolution**: data model ready (`Companions[uid].Shiny`,
      `ShinyMultBonus`); add a fuse-N-duplicates machine + shiny hatch chance
- [ ] **Companion lock UI**: `Locked` flag exists & is enforced (delete/trade);
      add the toggle button in the inventory panel
- [ ] **Cosmetics**: auras/trails as a new config + equip slots; make them tradable
- [ ] **First live event**: fill `EventConfig`, flip `Flags.EventsEnabled`,
      event shop panel (architecture stubbed)
- [ ] **Event/boss chest rewards**: event nodes currently pay energy only —
      add loot tables (tokens, eggs)
- [ ] **Offline earnings**: grant a fraction of energy/coins for time away
- [ ] **Rebirth tiers**: multiple ascension currencies at higher milestones
- [ ] **Server-wide boost when someone buys a boost** (social monetization)
- [ ] **VIP chat tag + aura**: wire TextChatService tag and VIPAura attachment
- [ ] **Friend invites**: rewards via Roblox invite prompts
- [ ] **Tutorial arrows**: `TutorialConfig.ArrowTarget` is set; render a beam
      from player to target station
- [ ] **Analytics**: hook AnalyticsService funnels (tutorial steps, first hatch,
      zone unlocks, ascensions)
- [ ] **Soak test rate limits** under high player counts; tune GameConfig.RateLimits

## Tech debt / hardening
- [ ] Consider migrating PlayerDataService internals to community ProfileStore
      (public API already matches)
- [ ] Node lookup cache on client (MineResult currently scans World descendants)
- [ ] Localize UI strings (wrap in a Strings module for translation)
- [ ] Unit tests for FormulaUtil/BoostUtil via a test runner place
