# Changelog

## v0.2.0 (2026-12-21)
- **Active Auction House Scanner:** Native WoW-styled `GoldHook: Scan` button perched cleanly on top of the Auction House frame with progress fill bar and relative last-scan timestamp (`C_AuctionHouse` on Retail/WoW: Forever + throttled `QueryAuctionItems` on Classic).
- **GoldHook Analytics Window:** 4-tab window (*Zones & Pools*, *Crafting Profit*, *Session History*, *Export CSV*) accessible via HUD, minimap button, or `/gh analytics`.
- **Fishing QoL v2:**
  - Fixed right-click override synchronization so Mailboxes and other world objects never stick on click.
  - Added missing/expiring fishing pole Lure alerts (chat + HUD badge), `SoftTargetInteract` CVar helper, and optional "Require Equipped Fishing Pole" setting.
- **Expanded Recipes & Custom Recipes:** Expanded Cooking & Alchemy recipes for Classic/WoW: Forever and Retail, plus `/gh addrecipe` for persistent user-defined recipes.
- **Full English Localization** across all UI, tooltips, slash commands, and logs.

## v0.1.0 (2026-12-21)
- Initial multi-version release supporting **WoW Retail (Midnight 12.x)**, **WoW: Forever (1.60.x)**, and **WoW Classic** in a single 100% native Lua codebase.
- Draggable Gold/Hour Session HUD, 3-tier economy price engine (TSM -> Auctionator -> Native AH Cache -> Vendor), Raw vs. Cooked/Alchemy Crafting Advisor, pool/zone loot tracking, secure Double-Click Cast, crash-safe Audio Boost, enhanced tooltips, minimap button, and native Settings panel.
