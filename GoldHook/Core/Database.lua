local _, GH = ...
local DB = GH.DB

DB.SCHEMA_VERSION = 2

DB.DEFAULTS = {
    version = DB.SCHEMA_VERSION,
    settings = {
        debug = false,
        doubleClickCast = true,
        doubleClickRequirePole = false,
        doubleClickWindow = 0.35,
        soundBoost = false,
        soundBoostSFX = 1.0,
        soundBoostOther = 0.15,
        lureAlert = true,
        lureAlertThreshold = 60,
        autoPauseTimeout = 60,
        showTooltipInfo = true,
        showCraftingAdvice = true,
        ahCutPercent = 0.05,
        priceSourcePriority = { "TSM", "AUCTIONATOR", "NATIVE_AH", "VENDOR" },
        hud = {
            shown = true,
            locked = false,
            point = "CENTER",
            relativePoint = "CENTER",
            x = 320,
            y = 120,
            scale = 1.0,
        },
        minimap = {
            hide = false,
            angle = 215,
        },
    },
    economy = {},
    stats = {},
    customRecipes = {},
    soundBackup = nil,
}

DB.CHAR_DEFAULTS = {
    activeSession = {
        activeSeconds = 0,
        casts = 0,
        catches = 0,
        items = {},
        lastActivityTime = 0,
        isPaused = true,
    },
    recentSessions = {},
}

function DB:Initialize()
    if type(_G.GoldHookDB) ~= "table" then
        _G.GoldHookDB = {}
    end
    if type(_G.GoldHookCharDB) ~= "table" then
        _G.GoldHookCharDB = {}
    end

    GH.db = GH:MergeDefaults(_G.GoldHookDB, self.DEFAULTS)
    GH.charDB = GH:MergeDefaults(_G.GoldHookCharDB, self.CHAR_DEFAULTS)
    GH.db.version = self.SCHEMA_VERSION

    local flavor = GH.Compat.Flavor.name
    if not GH.db.stats[flavor] then
        GH.db.stats[flavor] = {
            totalCasts = 0,
            totalCatches = 0,
            zones = {},
        }
    end

    local econKey = GH.Compat:GetEconomyKey()
    if not GH.db.economy[econKey] then
        GH.db.economy[econKey] = {
            prices = {},
        }
    end

    if GH.Data and GH.Data.LoadCustomRecipes then
        GH.Data:LoadCustomRecipes()
    end
end

function DB:GetFlavorStats()
    local flavor = GH.Compat.Flavor.name
    if not GH.db.stats[flavor] then
        GH.db.stats[flavor] = {
            totalCasts = 0,
            totalCatches = 0,
            zones = {},
        }
    end
    return GH.db.stats[flavor]
end

function DB:GetEconomyBucket()
    local econKey = GH.Compat:GetEconomyKey()
    if not GH.db.economy[econKey] then
        GH.db.economy[econKey] = {
            prices = {},
        }
    end
    return GH.db.economy[econKey]
end

function DB:RecordZoneCatch(mapID, zoneName, subZone, poolName, itemID, count)
    if not itemID or not count or count <= 0 then
        return
    end
    local stats = self:GetFlavorStats()
    stats.totalCatches = (stats.totalCatches or 0) + count

    local zoneKey = (mapID and mapID > 0) and mapID or zoneName
    if not stats.zones[zoneKey] then
        stats.zones[zoneKey] = {
            name = zoneName or "Unknown Zone",
            total = 0,
            pools = {},
            items = {},
        }
    end

    local z = stats.zones[zoneKey]
    z.name = zoneName or z.name
    z.total = (z.total or 0) + count
    z.items[itemID] = (z.items[itemID] or 0) + count

    local pKey = (poolName and poolName ~= "") and poolName or "Open Water"
    if not z.pools[pKey] then
        z.pools[pKey] = {
            total = 0,
            subZone = subZone,
            items = {},
        }
    end
    local p = z.pools[pKey]
    p.total = (p.total or 0) + count
    p.items[itemID] = (p.items[itemID] or 0) + count
end

function DB:GetItemZoneDropRate(itemID, mapID, zoneName)
    if not GH.db then
        return nil
    end
    local stats = self:GetFlavorStats()
    local zoneKey = (mapID and mapID > 0) and mapID or zoneName
    local z = stats.zones[zoneKey]
    if not z or not z.total or z.total <= 0 then
        return nil
    end
    local caught = z.items[itemID]
    if not caught or caught <= 0 then
        return nil
    end
    return (caught / z.total) * 100, caught, z.total, z.name
end

GH.Events:Register("ADDON_LOADED", function(_, _, loadedName)
    if loadedName ~= GH.NAME then
        return
    end
    DB:Initialize()
    GH.Events:Emit("ADDON_READY")
end)

GH.Events:Register("PLAYER_LOGIN", function()
    GH.Events:Emit("PLAYER_READY")
    GH:Print(string.format(
        "v%s loaded (%s, TOC %d). Type |cff00ff88/gh|r for commands.",
        GH.VERSION,
        GH.Compat.Flavor.name,
        GH.Compat.Flavor.toc
    ))
end)
