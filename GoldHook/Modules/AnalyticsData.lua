local _, GH = ...
local Analytics = {}
GH.Analytics = Analytics

local function escapeCSV(val)
    local s = tostring(val or "")
    if string.find(s, '[,"\n\r]') then
        s = '"' .. string.gsub(s, '"', '""') .. '"'
    end
    return s
end

--- Aggregates recorded zone & pool statistics sorted by total catches descending.
function Analytics:GetZoneSummaries()
    if not GH.db then
        return {}
    end
    local stats = GH.DB:GetFlavorStats()
    local zones = {}

    for zoneKey, z in pairs(stats.zones or {}) do
        local pools = {}
        local poolCount = 0

        for poolName, p in pairs(z.pools or {}) do
            poolCount = poolCount + 1
            local poolItems = {}
            local poolTotal = p.total or 0
            local expectedValue = 0

            for itemID, count in pairs(p.items or {}) do
                local dropRate = (poolTotal > 0) and ((count / poolTotal) * 100) or 0
                local unitPrice, source = GH.Economy:GetItemPrice(itemID)
                local lineValue = unitPrice * count
                expectedValue = expectedValue + ((dropRate / 100) * unitPrice)

                table.insert(poolItems, {
                    itemID = itemID,
                    count = count,
                    dropRate = dropRate,
                    unitPrice = unitPrice,
                    totalValue = lineValue,
                    source = source,
                })
            end

            table.sort(poolItems, function(a, b)
                if a.count ~= b.count then
                    return a.count > b.count
                end
                return a.totalValue > b.totalValue
            end)

            table.insert(pools, {
                name = poolName,
                subZone = p.subZone,
                total = poolTotal,
                expectedValue = math.floor(expectedValue + 0.5),
                items = poolItems,
            })
        end

        table.sort(pools, function(a, b)
            if a.total ~= b.total then
                return a.total > b.total
            end
            return a.name < b.name
        end)

        local uniqueCount = 0
        for _ in pairs(z.items or {}) do
            uniqueCount = uniqueCount + 1
        end

        table.insert(zones, {
            key = zoneKey,
            name = z.name or tostring(zoneKey),
            total = z.total or 0,
            poolCount = poolCount,
            uniqueItems = uniqueCount,
            pools = pools,
        })
    end

    table.sort(zones, function(a, b)
        if a.total ~= b.total then
            return a.total > b.total
        end
        return a.name < b.name
    end)

    return zones
end

function Analytics:GetSessionHistory()
    local stats = GH.db and GH.DB:GetFlavorStats() or { totalCasts = 0, totalCatches = 0 }
    local sessions = (GH.charDB and GH.charDB.recentSessions) or {}
    return {
        lifetimeCasts = stats.totalCasts or 0,
        lifetimeCatches = stats.totalCatches or 0,
        sessions = sessions,
    }
end

function Analytics:ExportZonesCSV()
    local flavor = (GH.Compat.Flavor and GH.Compat.Flavor.name) or "Unknown"
    local lines = {
        "Flavor,Zone,Pool,ItemID,ItemName,Count,PoolTotal,DropRatePct,UnitPriceCopper,PriceSource",
    }

    local zones = self:GetZoneSummaries()
    for _, z in ipairs(zones) do
        for _, p in ipairs(z.pools) do
            for _, item in ipairs(p.items) do
                local name = select(1, GH.Compat:GetItemNameAndIcon(item.itemID)) or ("Item #" .. item.itemID)
                table.insert(lines, table.concat({
                    escapeCSV(flavor),
                    escapeCSV(z.name),
                    escapeCSV(p.name),
                    tostring(item.itemID),
                    escapeCSV(name),
                    tostring(item.count),
                    tostring(p.total),
                    string.format("%.2f", item.dropRate),
                    tostring(item.unitPrice or 0),
                    escapeCSV(item.source or "NONE"),
                }, ","))
            end
        end
    end

    return table.concat(lines, "\n")
end

function Analytics:ExportSessionsCSV()
    local lines = {
        "EndedAt,ActiveSeconds,Casts,Catches,TotalValueCopper,GoldPerHourCopper",
    }
    local hist = self:GetSessionHistory()
    for _, s in ipairs(hist.sessions) do
        table.insert(lines, table.concat({
            tostring(s.endedAt or 0),
            tostring(s.activeSeconds or 0),
            tostring(s.casts or 0),
            tostring(s.catches or 0),
            tostring(s.totalValue or 0),
            tostring(s.goldPerHour or 0),
        }, ","))
    end
    return table.concat(lines, "\n")
end
