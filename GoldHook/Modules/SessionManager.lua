local _, GH = ...
local Session = GH.Session

Session.ticker = nil

function Session:GetActive()
    return GH.charDB and GH.charDB.activeSession
end

function Session:Now()
    return (GetTime and GetTime()) or (os and os.time and os.time()) or 0
end

function Session:StartTicker()
    if self.ticker or not C_Timer or not C_Timer.NewTicker then
        return
    end
    self.ticker = C_Timer.NewTicker(1, function()
        self:Tick(1)
    end)
end

function Session:Tick(deltaSeconds)
    local s = self:GetActive()
    if not s or s.isPaused then
        return
    end

    local delta = deltaSeconds or 1
    local timeout = (GH.db and GH.db.settings and GH.db.settings.autoPauseTimeout) or 60
    local now = self:Now()

    if timeout > 0 and s.lastActivityTime and s.lastActivityTime > 0 and (now - s.lastActivityTime) >= timeout then
        s.isPaused = true
        GH:Debug("Session auto-paused due to inactivity.")
        GH.Events:Emit("SESSION_UPDATED")
        return
    end

    s.activeSeconds = (s.activeSeconds or 0) + delta
    GH.Events:Emit("SESSION_TICK")
end

function Session:MarkActivity()
    local s = self:GetActive()
    if not s then
        return
    end
    s.lastActivityTime = self:Now()
    if s.isPaused then
        s.isPaused = false
        GH.Events:Emit("SESSION_UPDATED")
    end
end

function Session:OnCast()
    local s = self:GetActive()
    if not s then
        return
    end
    self:MarkActivity()
    s.casts = (s.casts or 0) + 1

    local stats = GH.DB:GetFlavorStats()
    stats.totalCasts = (stats.totalCasts or 0) + 1

    GH.Events:Emit("SESSION_UPDATED")
end

function Session:OnCatch(itemID, count)
    local s = self:GetActive()
    if not s or not itemID or not count or count <= 0 then
        return
    end
    self:MarkActivity()
    s.catches = (s.catches or 0) + count
    s.items[itemID] = (s.items[itemID] or 0) + count

    GH.Events:Emit("SESSION_UPDATED")
end

function Session:TogglePause()
    local s = self:GetActive()
    if not s then
        return false
    end
    s.isPaused = not s.isPaused
    if not s.isPaused then
        s.lastActivityTime = self:Now()
    end
    GH.Events:Emit("SESSION_UPDATED")
    return s.isPaused
end

function Session:Reset()
    local s = self:GetActive()
    if not s then
        return
    end

    -- Archive non-empty session before clearing
    if (s.catches or 0) > 0 or (s.activeSeconds or 0) >= 30 then
        local metrics = self:GetMetrics()
        table.insert(GH.charDB.recentSessions, 1, {
            endedAt = time and time() or 0,
            activeSeconds = s.activeSeconds,
            casts = s.casts,
            catches = s.catches,
            totalValue = metrics.totalValue,
            goldPerHour = metrics.goldPerHour,
        })
        while #GH.charDB.recentSessions > 20 do
            table.remove(GH.charDB.recentSessions)
        end
    end

    GH.charDB.activeSession = {
        activeSeconds = 0,
        casts = 0,
        catches = 0,
        items = {},
        lastActivityTime = 0,
        isPaused = true,
    }
    GH.Events:Emit("SESSION_UPDATED")
end

--- Computes live session totals, Gold/Hour, Catches/Hour, and top items sorted by value.
function Session:GetMetrics(maxTopItems)
    local s = self:GetActive()
    if not s then
        return {
            activeSeconds = 0,
            casts = 0,
            catches = 0,
            isPaused = true,
            totalValue = 0,
            goldPerHour = 0,
            catchesPerHour = 0,
            topItems = {},
        }
    end

    local totalValue = 0
    local itemsList = {}

    for itemID, count in pairs(s.items) do
        local unitPrice, source = GH.Economy:GetItemPrice(itemID)
        local lineValue = unitPrice * count
        totalValue = totalValue + lineValue
        table.insert(itemsList, {
            itemID = itemID,
            count = count,
            unitPrice = unitPrice,
            totalValue = lineValue,
            source = source,
        })
    end

    table.sort(itemsList, function(a, b)
        if a.totalValue ~= b.totalValue then
            return a.totalValue > b.totalValue
        end
        return a.count > b.count
    end)

    local limit = maxTopItems or 5
    local topItems = {}
    for i = 1, math.min(#itemsList, limit) do
        topItems[i] = itemsList[i]
    end

    local seconds = s.activeSeconds or 0
    local goldPerHour = 0
    local catchesPerHour = 0
    if seconds >= 5 then
        local hours = seconds / 3600
        goldPerHour = math.floor(totalValue / hours)
        catchesPerHour = (s.catches or 0) / hours
    end

    return {
        activeSeconds = seconds,
        casts = s.casts or 0,
        catches = s.catches or 0,
        isPaused = s.isPaused,
        totalValue = totalValue,
        goldPerHour = goldPerHour,
        catchesPerHour = catchesPerHour,
        topItems = topItems,
    }
end

GH.Events:Subscribe("ADDON_READY", function()
    -- Reset lastActivityTime on reload/login so we don't immediately auto-pause from stale GetTime()
    local s = Session:GetActive()
    if s and not s.isPaused then
        s.lastActivityTime = Session:Now()
    end
    Session:StartTicker()
end)
