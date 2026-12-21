local _, GH = ...
local Loot = GH.Loot

Loot.isLootProcessed = false
Loot.lastPoolName = nil
Loot.lastPoolTimestamp = 0
Loot.POOL_EXPIRY_SECONDS = 25

function Loot:Now()
    return (GetTime and GetTime()) or (os and os.time and os.time()) or 0
end

--- Heuristic check for Fishing Pool / School names across English & common localized strings.
function Loot:IsPoolName(text)
    if not text or GH:IsSecret(text) or text == "" then
        return false
    end
    local lower = string.lower(text)
    return string.find(lower, "school", 1, true) ~= nil
        or string.find(lower, "pool", 1, true) ~= nil
        or string.find(lower, "wreckage", 1, true) ~= nil
        or string.find(lower, "swarm", 1, true) ~= nil
        or string.find(lower, "shoal", 1, true) ~= nil
        or string.find(lower, "debris", 1, true) ~= nil
        or string.find(lower, "flotsam", 1, true) ~= nil
        or string.find(lower, "ripple", 1, true) ~= nil
        or string.find(lower, "hole", 1, true) ~= nil
end

--- Captures a likely Fishing Pool / School name from GameTooltip if hovering a world object.
function Loot:CaptureHoveredPool()
    if UnitExists and UnitExists("mouseover") then
        return
    end
    if not GameTooltip or not GameTooltip:IsShown() then
        return
    end
    local titleLine = _G["GameTooltipTextLeft1"]
    if not titleLine or not titleLine.GetText then
        return
    end
    local text = titleLine:GetText()
    if self:IsPoolName(text) then
        self.lastPoolName = text
        self.lastPoolTimestamp = self:Now()
        GH:Debug("Pool detected: " .. text)
    end
end

function Loot:GetRecentPoolName()
    if self.lastPoolName and (self:Now() - self.lastPoolTimestamp) <= self.POOL_EXPIRY_SECONDS then
        return self.lastPoolName
    end
    return "Open Water"
end

function Loot:IsPlayerChannelingFishing()
    if not UnitChannelInfo then
        return false
    end
    local spellName = UnitChannelInfo("player")
    if not spellName or GH:IsSecret(spellName) then
        return false
    end
    return spellName == GH.Compat:GetFishingSpellName()
end

function Loot:OnChannelStart(unit)
    if unit ~= "player" then
        return
    end
    if self:IsPlayerChannelingFishing() then
        self:CaptureHoveredPool()
        GH.Session:OnCast()
        GH.Events:Emit("FISHING_CAST_STARTED")
    end
end

function Loot:OnLootReady()
    if self.isLootProcessed then
        return
    end
    if not IsFishingLoot or not IsFishingLoot() then
        return
    end

    self.isLootProcessed = true

    local numItems = (GetNumLootItems and GetNumLootItems()) or 0
    if numItems <= 0 then
        return
    end

    local mapID, zoneName, subZone = GH.Compat:GetCurrentZoneInfo()
    local poolName = self:GetRecentPoolName()

    for slot = 1, numItems do
        local slotType = GetLootSlotType and GetLootSlotType(slot)
        local isItemSlot = (not Enum or not Enum.LootSlotType or not slotType)
            or (slotType == Enum.LootSlotType.Item)
            or (slotType == 1)

        if isItemSlot then
            local quantity = 1
            if GetLootSlotInfo then
                local _, _, qty = GetLootSlotInfo(slot)
                if qty and qty > 0 then
                    quantity = qty
                end
            end
            local itemLink = GetLootSlotLink and GetLootSlotLink(slot)
            local itemID = GH.Compat:GetItemIDFromLink(itemLink)

            if itemID then
                GH.Compat:RequestLoadItemDataByID(itemID)
                GH.DB:RecordZoneCatch(mapID, zoneName, subZone, poolName, itemID, quantity)
                GH.Session:OnCatch(itemID, quantity)
                GH:Debug(string.format("Catch: %dx itemID=%d (%s / %s)", quantity, itemID, zoneName, poolName))
            end
        end
    end
end

function Loot:OnLootClosed()
    self.isLootProcessed = false
end

GH.Events:Register("UNIT_SPELLCAST_CHANNEL_START", function(_, _, unit)
    Loot:OnChannelStart(unit)
end)

GH.Events:Register("LOOT_READY", function()
    Loot:OnLootReady()
end)

GH.Events:Register("LOOT_CLOSED", function()
    Loot:OnLootClosed()
end)

GH.Events:Register("GET_ITEM_INFO_RECEIVED", function(_, _, itemID, success)
    if not success or not itemID then
        return
    end
    local s = GH.Session:GetActive()
    if s and s.items and s.items[itemID] then
        GH.Events:Emit("SESSION_UPDATED")
    end
end)
