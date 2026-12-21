local _, GH = ...
local TooltipUI = {}
GH.UI.Tooltip = TooltipUI

function TooltipUI:ShouldAnnotateItem(itemID, mapID, zoneName)
    if GH.Data:IsTrackedItem(itemID) then
        return true
    end
    local dropPct = GH.DB:GetItemZoneDropRate(itemID, mapID, zoneName)
    if dropPct then
        return true
    end
    local s = GH.Session:GetActive()
    if s and s.items and s.items[itemID] then
        return true
    end
    return false
end

function TooltipUI:OnItemTooltip(tooltip, itemID, itemLink)
    if not GH.db or not GH.db.settings or not GH.db.settings.showTooltipInfo then
        return
    end
    if not tooltip or not itemID or not tooltip.AddDoubleLine then
        return
    end

    local mapID, zoneName = GH.Compat:GetCurrentZoneInfo()
    if not self:ShouldAnnotateItem(itemID, mapID, zoneName) then
        return
    end

    local price, source = GH.Economy:GetItemPrice(itemID, itemLink)
    local advice = GH.db.settings.showCraftingAdvice and GH.Crafting:GetBestAdviceForFish(itemID, itemLink) or nil
    local dropPct, caught, zoneTotal, zName = GH.DB:GetItemZoneDropRate(itemID, mapID, zoneName)

    if price <= 0 and not advice and not dropPct then
        return
    end

    tooltip:AddLine(" ")
    tooltip:AddLine("|cffffd100GoldHook|r")

    if price > 0 then
        local srcLabel = GH.Economy:GetSourceLabel(source)
        tooltip:AddDoubleLine(
            "  Value (" .. srcLabel .. "):",
            GH:FormatMoney(price, true),
            0.78, 0.80, 0.85,
            1, 1, 1
        )
    end

    if advice then
        if advice.recommendCraft then
            local profitStr = string.format(
                "|cff40e073+%s (+%.0f%%)|r",
                GH:FormatMoney(advice.netProfitPerFish, false),
                advice.marginPct
            )
            tooltip:AddDoubleLine(
                "  Craft (" .. advice.outputName .. "):",
                profitStr,
                0.78, 0.80, 0.85,
                1, 1, 1
            )
        else
            local diffStr = string.format("|cffff9966%s|r", GH:FormatMoney(advice.netProfitPerFish, false))
            tooltip:AddDoubleLine(
                "  Sell Raw (" .. advice.outputName .. "):",
                diffStr,
                0.78, 0.80, 0.85,
                1, 1, 1
            )
        end
    end

    if dropPct then
        tooltip:AddDoubleLine(
            "  Drop Rate (" .. (zName or zoneName) .. "):",
            string.format("|cff66ccff%.1f%%|r (%d/%d)", dropPct, caught, zoneTotal),
            0.78, 0.80, 0.85,
            1, 1, 1
        )
    end

    if tooltip.Show then
        tooltip:Show()
    end
end

function TooltipUI:Initialize()
    if self.initialized then
        return
    end
    self.initialized = true
    GH.Compat:HookItemTooltip(function(tooltip, itemID, itemLink)
        self:OnItemTooltip(tooltip, itemID, itemLink)
    end)
end

GH.Events:Subscribe("PLAYER_READY", function()
    TooltipUI:Initialize()
end)
