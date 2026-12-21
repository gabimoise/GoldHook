local _, GH = ...
local Economy = GH.Economy

Economy.SOURCE_LABELS = {
    TSM = "TSM",
    AUCTIONATOR = "Auctionator",
    NATIVE_AH = "AH Cache",
    VENDOR = "Vendor",
    NONE = "N/A",
}

function Economy:GetTSMPrice(itemID, itemLink)
    local itemString = itemID and ("i:" .. tostring(itemID)) or itemLink
    if not itemString then
        return nil
    end

    if TSM_API and TSM_API.GetCustomPriceValue then
        local ok, price = pcall(TSM_API.GetCustomPriceValue, "dbmarket", itemString)
        if ok and type(price) == "number" and price > 0 then
            return price
        end
    elseif TSMAPI_FOUR and TSMAPI_FOUR.CustomPrice and TSMAPI_FOUR.CustomPrice.GetPrice then
        local ok, price = pcall(TSMAPI_FOUR.CustomPrice.GetPrice, "dbmarket", itemString)
        if ok and type(price) == "number" and price > 0 then
            return price
        end
    end
    return nil
end

function Economy:GetAuctionatorPrice(itemID, itemLink)
    if Auctionator and Auctionator.API and Auctionator.API.v1 then
        local api = Auctionator.API.v1
        if itemLink and api.GetAuctionPriceByItemLink then
            local ok, price = pcall(api.GetAuctionPriceByItemLink, GH.NAME, itemLink)
            if ok and type(price) == "number" and price > 0 then
                return price
            end
        end
        if itemID and api.GetAuctionPriceByItemID then
            local ok, price = pcall(api.GetAuctionPriceByItemID, GH.NAME, itemID)
            if ok and type(price) == "number" and price > 0 then
                return price
            end
        end
    end

    if Atr_GetAuctionBuyout then
        local query = itemLink or (itemID and select(1, GH.Compat:GetItemInfo(itemID)))
        if query then
            local ok, price = pcall(Atr_GetAuctionBuyout, query)
            if ok and type(price) == "number" and price > 0 then
                return price
            end
        end
    end
    return nil
end

function Economy:GetNativeAHPrice(itemID)
    if not itemID or not GH.db then
        return nil, nil
    end
    local bucket = GH.DB:GetEconomyBucket()
    local entry = bucket and bucket.prices and bucket.prices[itemID]
    if entry and type(entry.buyout) == "number" and entry.buyout > 0 then
        local now = time and time() or 0
        local age = (entry.ts and now >= entry.ts) and (now - entry.ts) or nil
        return entry.buyout, age
    end
    return nil, nil
end

function Economy:SetNativeAHPrice(itemID, buyoutCopper)
    if not itemID or not buyoutCopper or buyoutCopper <= 0 or not GH.db then
        return
    end
    local bucket = GH.DB:GetEconomyBucket()
    bucket.prices[itemID] = {
        buyout = math.floor(buyoutCopper),
        ts = time and time() or 0,
    }
    GH.Events:Emit("PRICE_UPDATED", itemID, buyoutCopper)
end

--- Resolves an item's unit value in copper using the configured priority chain.
-- @return priceCopper (number), sourceKey (string), ageSeconds (number|nil)
function Economy:GetItemPrice(itemID, itemLink)
    if not itemID and itemLink then
        itemID = GH.Compat:GetItemIDFromLink(itemLink)
    end
    if not itemID then
        return 0, "NONE", nil
    end

    local priority = (GH.db and GH.db.settings and GH.db.settings.priceSourcePriority)
        or { "TSM", "AUCTIONATOR", "NATIVE_AH", "VENDOR" }

    for _, source in ipairs(priority) do
        if source == "TSM" then
            local price = self:GetTSMPrice(itemID, itemLink)
            if price and price > 0 then
                return price, "TSM", nil
            end
        elseif source == "AUCTIONATOR" then
            local price = self:GetAuctionatorPrice(itemID, itemLink)
            if price and price > 0 then
                return price, "AUCTIONATOR", nil
            end
        elseif source == "NATIVE_AH" then
            local price, age = self:GetNativeAHPrice(itemID)
            if price and price > 0 then
                return price, "NATIVE_AH", age
            end
        elseif source == "VENDOR" then
            local vendor = GH.Compat:GetVendorPrice(itemLink or itemID)
            if vendor and vendor > 0 then
                return vendor, "VENDOR", nil
            end
        end
    end

    return 0, "NONE", nil
end

function Economy:GetSourceLabel(sourceKey)
    return self.SOURCE_LABELS[sourceKey] or tostring(sourceKey or "N/A")
end

-- ============================================================================
-- Passive Native AH Price Caching (works across Retail, Forever, and Classic)
-- ============================================================================
function Economy:OnCommoditySearchUpdated(_, itemID)
    if not itemID or not C_AuctionHouse or not C_AuctionHouse.GetNumCommoditySearchResults then
        return
    end
    local num = C_AuctionHouse.GetNumCommoditySearchResults(itemID)
    if not num or num <= 0 then
        return
    end
    local first = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, 1)
    if first and first.unitPrice and first.unitPrice > 0 then
        self:SetNativeAHPrice(itemID, first.unitPrice)
        GH:Debug(string.format("AH Cache updated (Commodity): item %d = %s", itemID, GH:FormatMoney(first.unitPrice)))
    end
end

function Economy:OnClassicAuctionListUpdate()
    if not GetNumAuctionItems or not GetAuctionItemInfo or not GetAuctionItemLink then
        return
    end
    local numBatch = GetNumAuctionItems("list")
    if not numBatch or numBatch <= 0 then
        return
    end

    local minPrices = {}
    for i = 1, numBatch do
        local _, _, count, _, _, _, _, _, _, buyoutPrice = GetAuctionItemInfo("list", i)
        local link = GetAuctionItemLink("list", i)
        if link and buyoutPrice and buyoutPrice > 0 and count and count > 0 then
            local itemID = GH.Compat:GetItemIDFromLink(link)
            if itemID then
                local unitBuyout = math.floor(buyoutPrice / count)
                if unitBuyout > 0 and (not minPrices[itemID] or unitBuyout < minPrices[itemID]) then
                    minPrices[itemID] = unitBuyout
                end
            end
        end
    end

    for itemID, unitPrice in pairs(minPrices) do
        self:SetNativeAHPrice(itemID, unitPrice)
    end
end

GH.Events:Register("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, _, itemID)
    Economy:OnCommoditySearchUpdated(nil, itemID)
end)

GH.Events:Register("AUCTION_ITEM_LIST_UPDATE", function()
    Economy:OnClassicAuctionListUpdate()
end)
