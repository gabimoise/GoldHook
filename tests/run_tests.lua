-- Lightweight unit test suite for GoldHook v0.2.0 (run with: lua tests/run_tests.lua)
local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error(string.format("FAIL [%s]: expected %s, got %s", msg or "", tostring(expected), tostring(actual)), 2)
    end
end

local function assertTrue(cond, msg)
    if not cond then
        error("FAIL [" .. tostring(msg) .. "]", 2)
    end
end

-- Mock minimal WoW environment
local mockTime = 1000
local mockCVars = { SoftTargetInteract = "0" }
_G.GetTime = function() return mockTime end
_G.time = os.time
_G.GetBuildInfo = function() return "1.60.1", "55000", "Nov 4 2026", 16001 end
_G.GetCurrentRegionName = function() return "EU" end
_G.GetNormalizedRealmName = function() return "Normal" end
_G.GetRealmName = function() return "Normal" end
_G.UnitFactionGroup = function() return "Alliance" end
_G.GetRealZoneText = function() return "The Barrens" end
_G.GetSubZoneText = function() return "Wailing Caverns" end
_G.C_Map = { GetBestMapForUnit = function() return 1413 end }
_G.C_CVar = {
    GetCVar = function(k) return mockCVars[k] end,
    SetCVar = function(k, v) mockCVars[k] = tostring(v) end,
}
_G.C_Item = {
    GetItemInfo = function(id)
        local db = {
            [6522] = { "Deviate Fish", "|Hitem:6522|h[Deviate Fish]|h", 1, 10, 0, "Trade Goods", "Cooking", 20, "", 134302, 15 },
            [6657] = { "Savory Deviate Delight", "|Hitem:6657|h[Savory Deviate Delight]|h", 1, 15, 0, "Consumable", "Food", 20, "", 134302, 25 },
            [99901] = { "Forever Glowfin", "|Hitem:99901|h[Forever Glowfin]|h", 1, 60, 0, "Trade Goods", "Cooking", 20, "", 134302, 50 },
            [99902] = { "Glowfin Elixir", "|Hitem:99902|h[Glowfin Elixir]|h", 1, 60, 0, "Consumable", "Potion", 20, "", 134302, 100 },
        }
        local row = db[id]
        if row then
            return unpack(row)
        end
        return nil
    end,
    GetItemInfoInstant = function(id)
        if id == 6256 then -- Fishing Pole
            return 6256, "Weapon", "Fishing Poles", "INVTYPE_2HWEAPON", 132932, 2, 20
        end
        return id, "Trade Goods", "Cooking", "", 134302, 7, 8
    end,
    RequestLoadItemDataByID = function() end,
}

-- Load core + non-UI modules in TOC order
local GH = {}
local function loadAddonFile(path)
    local chunk, err = loadfile(path)
    assert(chunk, err)
    chunk("GoldHook", GH)
end

loadAddonFile("GoldHook/Core/Init.lua")
loadAddonFile("GoldHook/Core/Compat.lua")
loadAddonFile("GoldHook/Core/Events.lua")
loadAddonFile("GoldHook/Core/Database.lua")
loadAddonFile("GoldHook/Data/Recipes.lua")
loadAddonFile("GoldHook/Modules/EconomyEngine.lua")
loadAddonFile("GoldHook/Modules/AuctionScanner.lua")
loadAddonFile("GoldHook/Modules/CraftingAdvisor.lua")
loadAddonFile("GoldHook/Modules/SessionManager.lua")
loadAddonFile("GoldHook/Modules/LootTracker.lua")
loadAddonFile("GoldHook/Modules/FishingQoL.lua")
loadAddonFile("GoldHook/Modules/AnalyticsData.lua")

-- Test 1: Multi-version flavor detection (including WoW: Forever gotcha)
local forever = GH.Compat:DetectFlavor(16001)
assertTrue(forever.isForever and not forever.isRetail and not forever.isClassic, "WoW: Forever 16001 detection")
assertEq(GH.Compat:GetEconomyKey(), "Forever-EU-Normal", "Forever economy key")

local retail = GH.Compat:DetectFlavor(120100)
assertTrue(retail.isRetail and not retail.isForever, "Retail 120100 detection")
assertEq(GH.Compat:GetEconomyKey(), "Retail-EU", "Retail region-wide economy key")

local classic = GH.Compat:DetectFlavor(11506)
assertTrue(classic.isClassic and not classic.isForever, "Classic 11506 detection")
assertEq(GH.Compat:GetEconomyKey(), "Classic-Normal-Alliance", "Classic realm+faction economy key")

-- Switch back to Forever for economy/session tests
GH.Compat:DetectFlavor(16001)
GH.Events:DispatchGameEvent("ADDON_LOADED", "GoldHook")

-- Test 2: 3-tier price fallback, Custom Recipes & Crafting Advisor
GH.Economy:SetNativeAHPrice(6522, 10000) -- 1g raw Deviate Fish
GH.Economy:SetNativeAHPrice(6657, 25000) -- 2g 50s Savory Deviate Delight

local p, src = GH.Economy:GetItemPrice(6522)
assertEq(p, 10000, "Native AH price lookup")
assertEq(src, "NATIVE_AH", "Native AH source label")

local advice = GH.Crafting:GetBestAdviceForFish(6522)
assertTrue(advice ~= nil, "Crafting advice returned for Deviate Fish")
assertTrue(advice.recommendCraft, "Cooking Savory Deviate Delight should be profitable")
assertTrue(advice.netProfitPerFish > 10000, "Net profit should exceed 1g per fish")

-- Custom recipe registration (e.g. new WoW: Forever fish)
assertTrue(GH.Data:AddCustomRecipe(99901, 99902, 2, 1, "Alchemy"), "AddCustomRecipe succeeds")
GH.Economy:SetNativeAHPrice(99901, 5000)
GH.Economy:SetNativeAHPrice(99902, 30000)
local evals = GH.Crafting:GetAllRecipeEvaluations("Forever")
assertTrue(#evals >= 15, "GetAllRecipeEvaluations returns curated + custom recipes")
assertTrue(evals[1].hasPrices, "Top evaluated recipe has prices")

-- Test 3: Anti-duplicate LOOT_READY protection & Session Gold/Hour
_G.IsFishingLoot = function() return true end
_G.GetNumLootItems = function() return 1 end
_G.GetLootSlotInfo = function() return nil, "Deviate Fish", 2 end
_G.GetLootSlotLink = function() return "|cffffffff|Hitem:6522::::::::60:::::|h[Deviate Fish]|h|r" end

GH.Loot:OnLootReady()
GH.Loot:OnLootReady() -- duplicate event before LOOT_CLOSED must be ignored!
GH.Loot:OnLootClosed()

-- Advance session 360 seconds (0.1 hour)
for _ = 1, 360 do
    mockTime = mockTime + 1
    GH.Session:GetActive().lastActivityTime = mockTime
    GH.Session:Tick(1)
end

local m = GH.Session:GetMetrics(5)
assertEq(m.catches, 2, "Anti-duplicate guard counted exactly 2 fish")
assertEq(m.totalValue, 20000, "Total value = 2g")
assertEq(m.goldPerHour, 200000, "GPH = 20g/h after 6 minutes")

local dropPct, caught, total = GH.DB:GetItemZoneDropRate(6522, 1413, "The Barrens")
assertEq(dropPct, 100, "Zone drop rate 100%")
assertEq(caught, 2, "Zone caught count")
assertEq(total, 2, "Zone total count")

-- Test 4: Auto-pause & Reset archiving + CSV Export
mockTime = mockTime + 65
GH.Session:Tick(1)
assertTrue(GH.Session:GetActive().isPaused, "Session auto-paused after 60s inactivity")

GH.Session:Reset()
assertEq(#GH.charDB.recentSessions, 1, "Previous non-empty session archived on reset")

local zones = GH.Analytics:GetZoneSummaries()
assertEq(#zones, 1, "Zone summary contains 1 zone")
assertEq(zones[1].name, "The Barrens", "Zone summary name matches")

local zonesCSV = GH.Analytics:ExportZonesCSV()
assertTrue(string.find(zonesCSV, "The Barrens", 1, true) ~= nil, "Zones CSV contains zone name")
assertTrue(string.find(zonesCSV, "Deviate Fish", 1, true) ~= nil, "Zones CSV contains item name")

local sessionsCSV = GH.Analytics:ExportSessionsCSV()
assertTrue(string.find(sessionsCSV, "200000", 1, true) ~= nil, "Sessions CSV contains archived GPH")

-- Test 5: FishingQoL Lure status & SoftTarget toggle
_G.GetInventoryItemID = function() return 6256 end
_G.GetWeaponEnchantInfo = function() return true, 45000 end -- 45s left
local lure = GH.QoL:GetLureStatus()
assertTrue(lure.hasPole and lure.hasLure, "Detects equipped fishing pole with active lure")
assertEq(lure.remainingSec, 45, "Converts remaining lure ms to seconds")

GH.QoL:SetSoftTargetEnabled(true)
assertTrue(GH.QoL:IsSoftTargetEnabled(), "SoftTargetInteract CVar toggled on")

-- Verify Mailbox / world object tooltips block double-click arming, while Fishing Pools allow it
_G.GameTooltip = { IsShown = function() return true end }
_G.GameTooltipTextLeft1 = { GetText = function() return "Mailbox" end }
assertTrue(GH.QoL:IsHoveringInteractableWorldTarget(), "Mailbox tooltip must block double-click cast")

_G.GameTooltipTextLeft1 = { GetText = function() return "School of Deviate Fish" end }
assertTrue(not GH.QoL:IsHoveringInteractableWorldTarget(), "Fishing Pool tooltip should allow double-click cast")
_G.GameTooltip = { IsShown = function() return false end }

-- Test 6: Active AH Scanner (Modern AH mock)
local scannedIDs = {}
_G.C_AuctionHouse = {
    MakeItemKey = function(id) return { itemID = id } end,
    SendSearchQuery = function(itemKey)
        table.insert(scannedIDs, itemKey.itemID)
        GH.Events:DispatchGameEvent("COMMODITY_SEARCH_RESULTS_UPDATED", itemKey.itemID)
    end,
    GetNumCommoditySearchResults = function() return 1 end,
    GetCommoditySearchResultInfo = function() return { unitPrice = 12345 } end,
}
GH.Scanner.isAHOpen = true
assertTrue(GH.Scanner:Start(), "Modern AH scan starts when AH is open")
assertTrue(#scannedIDs > 10, "AH scanner queried scannable fish and recipe items")
assertTrue(not GH.Scanner.isScanning, "AH scanner finished cleanly")

print("ALL GOLDHOOK v0.2.0 UNIT TESTS PASSED!")
