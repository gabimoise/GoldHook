# GoldHook — World of Warcraft Fishing & Economy Addon (v0.2.0)

**GoldHook** is a multi-version World of Warcraft addon (100% native Lua, zero mandatory external libraries) that combines Fishing Quality-of-Life with real-time economy analytics for **WoW Retail (Midnight 12.x)**, **WoW: Forever (1.60.x)**, and **WoW Classic (Era / Anniversary / Progression)**.

## Features (Phases 1, 2 & 3 Complete)

### 1. Multi-Version Native Architecture (`Compat.lua`)
- Single multi-flavor `.toc` supporting Retail (`120100`), WoW: Forever (`16001`), and Classic (`50400`, `20504`, `11506`).
- Accurate **WoW: Forever** detection via `GetBuildInfo()` `tocVersion` (avoiding the `WOW_PROJECT_ID == 1` pitfall) and flavor-aware economy scoping (region-wide commodities on Retail, mega-server rulesets on Forever, realm+faction on Classic).

### 2. Secure Fishing QoL (`FishingQoL.lua`)
- **Double-Click Right-Click Cast** using `SecureActionButtonTemplate` + `SetOverrideBindingClick`, safely guarded against `InCombatLockdown()`, camera drags, and NPC/mob mouseovers.
- **Optional Audio Boost** while channeling *Fishing*, backed up in `SavedVariables` with automatic restore even after a disconnect or crash.
- **Missing / Expiring Lure Alerts** for equipped fishing poles (chat warning + `[Lure!]` HUD badge) and a one-click **`SoftTargetInteract`** CVar toggle in Settings.

### 3. Loot, Zone & Pool Telemetry (`LootTracker.lua` & `SessionManager.lua`)
- Reliable catch detection via `LOOT_READY` + `IsFishingLoot()` with an anti-duplicate lock until `LOOT_CLOSED`.
- Automatic **Fishing Pool vs. Open Water** detection (*School*, *Wreckage*, *Pool*, *Swarm*, etc.).
- Session state persists across `/reload`, auto-pauses after 60s of inactivity to keep **Gold/Hour** accurate, and archives up to 20 completed sessions on Reset.

### 4. 3-Tier Economy Engine, Active AH Scanner & Crafting Advisor (`EconomyEngine.lua`, `AuctionScanner.lua`, `CraftingAdvisor.lua`)
- Price resolution priority chain: **TSM** $\rightarrow$ **Auctionator** $\rightarrow$ **Native AH Cache** $\rightarrow$ **Vendor**.
- **1-Click "GoldHook Scan" button** attached directly to the Auction House window (supports both modern `C_AuctionHouse` on Retail/Forever and throttled `QueryAuctionItems` on Classic), scanning only relevant fish, recipes, and caught items.
- **Crafting Profit Advisor (Raw vs. Cooked / Alchemy)**: computes net profit per fish after the 5% AH cut and secondary reagent costs, with persistent **custom recipes** (`/gh addrecipe`) for newly discovered **WoW: Forever** or **Midnight** fish.

### 5. Complete UI & Export (`SessionHUD.lua`, `AnalyticsWindow.lua`, `Tooltip.lua`, `MinimapButton.lua`, `SettingsPanel.lua`)
- **Session HUD** (compact & draggable): Gold/Hour, Session Total, Active Time, Catches/Casts, Lure alert badge, Top 5 catches with item tooltips on hover, plus Analytics (`A`), Lock (`L`/`U`), Pause, Reset, and Options controls.
- **GoldHook Analytics Window** (4 tabs):
  1. *Zones & Pools* — zone/pool breakdown, personal drop rate %, and expected value per catch.
  2. *Crafting Profit* — ranked `CRAFT` vs `SELL RAW` profitability table.
  3. *Session History* — lifetime stats and archived session runs.
  4. *Export CSV* — one-click CSV export for Zones/Catches and Session History ready to paste into Excel or Google Sheets.
- **Enhanced Tooltips**, standalone **Minimap Button** (+ optional `LibDataBroker-1.1` feed), and native **Options -> AddOns -> GoldHook** panel.

## Installation

Copy the **`GoldHook/`** folder (the entire directory, not the loose files inside it) into your WoW client's `Interface/AddOns/` directory:

- **Retail:** `<WoW>/_retail_/Interface/AddOns/GoldHook`
- **WoW: Forever:** `<WoW>/_forever_/Interface/AddOns/GoldHook` *(or your Forever install folder)*
- **Classic Era:** `<WoW>/_classic_era_/Interface/AddOns/GoldHook`
- **Classic Progression / Anniversary:** `<WoW>/_classic_/Interface/AddOns/GoldHook`

## Slash Commands (`/gh` or `/goldhook`)

- `/gh` — Toggle the Gold/Hour HUD
- `/gh analytics` (or `/gh a`) — Open the Analytics window (Zones, Crafting Profit, History, CSV)
- `/gh craft` — Open the Crafting Profit tab directly
- `/gh export` — Open the CSV Export tab directly
- `/gh scan` — Start the fast AH scan (while the Auction House is open)
- `/gh pause` / `/gh reset` — Pause / reset the active session
- `/gh stats` — Print lifetime and current zone stats in chat
- `/gh price <link|itemID>` — Check item price and crafting profit advice in chat
- `/gh addrecipe <fishID> <outID> [fishCount] [yield] [Cooking|Alchemy]` — Add a custom recipe
- `/gh options` — Open the Settings panel
- `/gh debug` — Toggle verbose debug logs

## Tests & Packaging

- **Unit tests** (run locally with Lua 5.1 / LuaJIT): `lua tests/run_tests.lua`
- **CurseForge / Wago / GitHub Releases packaging:** configured via `.pkgmeta` (BigWigs Packager compatible).
