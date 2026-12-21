# Architecture & Development Plan — GoldHook (WoW Fishing & Economy Addon)

## 1. Vision & Positioning
Most existing World of Warcraft fishing addons focus on only one half of the experience:
- **Ergonomics (QoL)** (e.g., *Better Fishing*): double-click casting and audio boosts, but no economic analytics.
- **Legacy Trackers** (e.g., *Fishing Buddy*): heavy historical codebases with external dependencies, harder to maintain across multiple game flavors, and lacking modern Auction House / Crafting profitability analysis.

**Our Goal:** A fast, modern, **100% native Lua (zero mandatory dependencies)** addon combining:
1. **Fishing QoL** (secure double-click cast, temporary splash audio boost, lure expiration alerts, pool detection, Soft-Target Interact helper).
2. **Real-Time Loot & Drop-Rate Telemetry** (catches per zone/subzone/pool, catches/hour, reload-safe session tracking & session history).
3. **Economy & Crafting Profit Engine** (live **Gold/Hour**, TSM/Auctionator integration + built-in AH scanner + instant **Raw vs. Cooked/Alchemy** profit advice in tooltips and Analytics UI).

---

## 2. Multi-Version Strategy (Retail + Classic + WoW: Forever)

All three official Blizzard branches share the modern client engine, with key API and economy differences:

| Game Branch | `tocversion` (`GetBuildInfo`) | Technical & Economy Notes |
| :--- | :--- | :--- |
| **Retail (Midnight 12.x)** | `120000+` (e.g., `120100`) | `C_Container`, `C_Item`, `C_AuctionHouse` (region-wide commodities), `TooltipDataProcessor`, `SoftTargetInteract`, `issecretvalue` guards. |
| **WoW: Forever (1.60.x)** | `16000–19999` (e.g., `16001`) | **Critical Gotcha:** Runs on the Mainline client engine so `WOW_PROJECT_ID` reports `1` (`WOW_PROJECT_MAINLINE`). Uses a **mega-server / ruleset** architecture (Normal, PvP, RP, Hardcore) with level 60 cap and new zones/fish/recipes. |
| **Classic (Era / Anniv / Prog)** | `11500+`, `20500+`, `40400+`, `50400+` | Hybrid APIs (`C_Container` present on updated clients; tooltips and Auction House may require fallbacks to `GameTooltip:HookScript` and `QueryAuctionItems`). Economy scoped by `Realm + Faction`. |

### Accurate Flavor Detection (`Core/Compat.lua`)
Distinguish WoW: Forever from Retail using `tocVersion` from `GetBuildInfo()`:
```lua
local _, _, _, tocVersion = GetBuildInfo()

Compat.Flavor = {
    isRetail  = tocVersion >= 120000,
    isForever = tocVersion >= 16000 and tocVersion < 20000,
    isClassic = tocVersion < 16000 or (tocVersion >= 20000 and tocVersion < 120000),
    toc       = tocVersion,
}
```

### Single Multi-Flavor `.toc`
```text
## Interface: 120100, 16001, 50400, 20504, 11506
```

---

## 3. Technical Architecture (Zero-Library Native Lua)

1. **No Bundled Ace3 / LibStub:**
   - Native `C_Timer.NewTicker` / `C_Timer.NewTimer` replaces `AceTimer`.
   - Lightweight 45-line `Core/Events.lua` replaces `AceEvent`.
   - Native `Settings.RegisterCanvasLayoutCategory` replaces `AceConfig`.
   - Standalone native minimap button replaces `LibDBIcon` (with optional 10-line `LibDataBroker-1.1` feed if already installed).
2. **Compatibility Adapter (`Core/Compat.lua`):**
   - Isolates all Retail / Forever / Classic differences behind clean wrappers (`Compat:GetItemInfo`, `Compat:HookItemTooltip`, `Compat:GetEconomyKey`, `Compat:GetCurrentZoneInfo`).
3. **3-Tier Economy Engine (`Modules/EconomyEngine.lua` & `Modules/AuctionScanner.lua`):**
   - **Tier 1 (External Bridges):** `pcall`-guarded lookups against **TradeSkillMaster** (`TSM_API`) and **Auctionator** (`Auctionator.API.v1` / `Atr_GetAuctionBuyout`).
   - **Tier 2 (Built-in Native AH Cache + Scanner):** Passive caching on AH queries + 1-click **"GoldHook Scan"** button on the AH window.
   - **Tier 3 (Vendor Fallback):** Vendor sell value via `C_Item.GetItemInfo` (essential for Hardcore / SSF or uncached items).

---

## 4. Directory & Module Layout

```text
GoldHook/
├── GoldHook.toc             # Multi-version manifest + SavedVariables
├── Core/
│   ├── Init.lua             # Namespace, formatting helpers, secret-value guards
│   ├── Compat.lua           # Retail vs WoW: Forever vs Classic detection & wrappers
│   ├── Events.lua           # Game event dispatcher + internal pub/sub bus
│   ├── Database.lua         # SavedVariables init, schema migration, zone catch stats
│   └── SlashCommands.lua    # /gh & /goldhook commands
├── Data/
│   └── Recipes.lua          # Curated Cooking/Alchemy recipes + custom recipe registry
├── Modules/
│   ├── EconomyEngine.lua    # 3-tier price resolver + passive AH cache
│   ├── AuctionScanner.lua   # Active 1-click AH scanner (modern + classic AH)
│   ├── CraftingAdvisor.lua  # Raw Fish vs. Cooked/Alchemy net profit evaluator
│   ├── SessionManager.lua   # Auto-pausing timer, casts, catches, live Gold/Hour
│   ├── LootTracker.lua      # LOOT_READY + IsFishingLoot(), anti-duplicate lock, pools
│   ├── FishingQoL.lua       # Secure double-click cast, audio boost, lure alerts, SoftTarget
│   └── AnalyticsData.lua    # Zone/pool aggregation, session history & CSV exporter
└── UI/
    ├── Theme.lua            # Dark-slate & warm-gold palette and UI helpers
    ├── SessionHUD.lua       # Compact draggable Gold/Hour HUD with Top 5 catches
    ├── AnalyticsWindow.lua  # 4-tab Analytics window (Zones, Crafting, History, CSV)
    ├── Tooltip.lua          # Price, Raw vs. Crafted advice & personal drop rate
    ├── MinimapButton.lua    # Native minimap button + optional LDB feed
    └── SettingsPanel.lua    # Native Options -> AddOns -> GoldHook panel
```

---

## 5. Implementation Roadmap

### Phase 1 — Core MVP (`GoldHook` v0.1.0) — COMPLETE
- [x] Multi-version bootstrap (`.toc`, `Init.lua`, `Compat.lua` for Retail, WoW: Forever & Classic).
- [x] `LootTracker` + `SessionManager` (casts, zone/pool catches, anti-duplicate loot guard, auto-pause timer, `/reload` persistence).
- [x] `EconomyEngine` v1 (TSM + Auctionator + passive AH cache + Vendor fallback) & `CraftingAdvisor` v1 + `Tooltip.lua`.
- [x] Draggable `SessionHUD` (Gold/Hour, Session Total, Active Time, Top 5 Catches, Lock/Pause/Reset), `MinimapButton`, `SettingsPanel`, and `/gh` slash commands.
- [x] `FishingQoL` v1 (secure Double-Click Right-Click Cast + crash-safe Audio Boost).

### Phase 2 — Advanced Economy & Crafting Advisor (`GoldHook` v0.2.0) — COMPLETE
- [x] Active 1-click Auction House scanner (`AuctionScanner.lua`) supporting modern `C_AuctionHouse` and Classic `QueryAuctionItems`.
- [x] Expanded Cooking & Alchemy recipe database + persistent custom recipes (`/gh addrecipe`) for WoW: Forever and Retail Midnight.
- [x] CSV export for Zones/Catches and Session History.

### Phase 3 — Analytics UI, QoL v2 & Distribution (`GoldHook` v0.2.0) — COMPLETE
- [x] 4-tab `AnalyticsWindow` (*Zones & Pools*, *Crafting Profit*, *Session History*, *Export CSV*).
- [x] `FishingQoL` v2: missing/expiring lure alerts (chat + HUD badge) and `SoftTargetInteract` CVar helper.
- [x] Packager config (`.pkgmeta` for CurseForge / Wago / GitHub Releases) and expanded unit test suite (`tests/run_tests.lua`).
