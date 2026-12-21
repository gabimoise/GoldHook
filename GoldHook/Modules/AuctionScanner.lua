local _, GH = ...
local Scanner = {}
GH.Scanner = Scanner

Scanner.isScanning = false
Scanner.isAHOpen = false
Scanner.queue = {}
Scanner.index = 0
Scanner.updatedCount = 0
Scanner.currentItemID = nil
Scanner.stepTimer = nil
Scanner.ahButton = nil
Scanner.statusLabel = nil
Scanner.progressFill = nil

local MODERN_QUERY_DELAY = 0.25
local CLASSIC_RETRY_DELAY = 0.35
local BUTTON_WIDTH = 176
local BUTTON_HEIGHT = 24

function Scanner:UsesModernAH()
    return (C_AuctionHouse ~= nil and C_AuctionHouse.SendSearchQuery ~= nil)
end

function Scanner:GetLastScanTimestamp()
    if not GH.db then
        return nil
    end
    local bucket = GH.DB:GetEconomyBucket()
    if not bucket then
        return nil
    end
    if bucket.lastScanTs and bucket.lastScanTs > 0 then
        return bucket.lastScanTs
    end
    local newest = 0
    for _, entry in pairs(bucket.prices or {}) do
        if entry and entry.ts and entry.ts > newest then
            newest = entry.ts
        end
    end
    return newest > 0 and newest or nil
end

function Scanner:FormatRelativeAge(ts)
    if not ts or ts <= 0 or not time then
        return nil
    end
    local diff = math.max(0, time() - ts)
    if diff < 60 then
        return "just now"
    elseif diff < 3600 then
        local mins = math.floor(diff / 60)
        return mins == 1 and "1 min ago" or (mins .. " mins ago")
    elseif diff < 86400 then
        local hours = math.floor(diff / 3600)
        return hours == 1 and "1 hour ago" or (hours .. " hours ago")
    else
        local days = math.floor(diff / 86400)
        return days == 1 and "1 day ago" or (days .. " days ago")
    end
end

function Scanner:ApplyGoldButtonTint(btn)
    -- Tint native UIPanelButtonTemplate textures to warm gold-amber matching WoW's native AH buttons
    local r, g, b = 0.86, 0.56, 0.14
    local parts = { btn.Left, btn.Middle, btn.Right }
    for i = 1, #parts do
        local tex = parts[i]
        if tex and tex.SetVertexColor then
            if tex.SetDesaturated then
                tex:SetDesaturated(true)
            end
            tex:SetVertexColor(r, g, b, 1)
        end
    end
end

function Scanner:AttachAHButton()
    if self.ahButton then
        self:UpdateButtonVisuals()
        return
    end
    if not CreateFrame then
        return
    end

    local parent = AuctionHouseFrame or AuctionFrame
    if not parent then
        return
    end

    local btn = CreateFrame("Button", "GoldHookAHScanButton", parent, "UIPanelButtonTemplate")
    btn:SetSize(BUTTON_WIDTH, BUTTON_HEIGHT)
    btn:SetFrameStrata("HIGH")
    btn:SetText("GoldHook: Scan")
    self:ApplyGoldButtonTint(btn)

    -- Anchor cleanly on the top shelf above the AH title bar (to the right of the portrait)
    -- so it matches Shopping List / Crafter's Journal without overlapping them.
    if AuctionHouseFrame then
        btn:SetPoint("BOTTOMLEFT", AuctionHouseFrame, "TOPLEFT", 72, 1)
    else
        btn:SetPoint("BOTTOMLEFT", parent, "TOPLEFT", 72, -11)
    end

    -- Progress fill bar inside button during active scans
    local fill = btn:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", btn, "TOPLEFT", 3, -3)
    fill:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 3, 3)
    fill:SetWidth(1)
    fill:SetColorTexture(0.25, 0.85, 0.45, 0.35)
    fill:Hide()
    self.progressFill = fill

    -- Subtle status caption perched directly above the button (e.g. "Prices from 10 mins ago - GoldHook")
    local status = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("BOTTOM", btn, "TOP", 0, 3)
    status:SetShadowOffset(1, -1)
    status:SetShadowColor(0, 0, 0, 0.9)
    self.statusLabel = status

    btn:SetScript("OnClick", function()
        if self.isScanning then
            self:Stop("cancelled by user")
        else
            self:Start()
        end
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        local queueCount = #self:BuildQueue()
        local lastAge = self:FormatRelativeAge(self:GetLastScanTimestamp())
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:AddLine("|cffffd100GoldHook: AH Scanner|r")
        GameTooltip:AddLine(
            string.format("Scans %d tracked fish, recipes & caught items for your Gold/Hour and Crafting Profit calculations.", queueCount),
            1, 1, 1, true
        )
        if lastAge then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine("Last scan:", lastAge, 0.78, 0.80, 0.85, 1, 0.82, 0)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(self.isScanning and "|cffff6666Click to cancel scan|r" or "|cff00ff88Click to start fast scan|r")
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self.ahButton = btn
    self:UpdateButtonVisuals()
end

function Scanner:UpdateButtonVisuals()
    if not self.ahButton then
        return
    end

    if self.isScanning then
        local total = math.max(1, #self.queue)
        local pct = math.min(1, self.index / total)
        self.ahButton:SetText(string.format("GoldHook: %d/%d", self.index, total))

        if self.progressFill then
            local innerWidth = math.max(1, (BUTTON_WIDTH - 6) * pct)
            self.progressFill:SetWidth(innerWidth)
            self.progressFill:Show()
        end

        if self.statusLabel then
            self.statusLabel:SetText(string.format("|cffffd100Scanning %d%% (%d updated)|r", math.floor(pct * 100), self.updatedCount))
        end
    else
        self.ahButton:SetText("GoldHook: Scan")
        if self.progressFill then
            self.progressFill:Hide()
        end
        if self.statusLabel then
            local age = self:FormatRelativeAge(self:GetLastScanTimestamp())
            if age then
                self.statusLabel:SetText("|cffc8ccd4Prices from " .. age .. " - GoldHook|r")
            else
                self.statusLabel:SetText("|cff9aa3b2Not scanned yet - GoldHook|r")
            end
        end
    end
end

function Scanner:BuildQueue()
    return GH.Data:GetScannableItemIDs()
end

function Scanner:Start()
    if not self.isAHOpen then
        GH:Print("Open the Auction House first to scan prices.")
        return false
    end
    if self.isScanning then
        GH:Print("An AH scan is already in progress.")
        return false
    end

    local items = self:BuildQueue()
    if #items == 0 then
        GH:Print("No fishing items or recipes in the scan queue.")
        return false
    end

    self.queue = items
    self.index = 0
    self.updatedCount = 0
    self.currentItemID = nil
    self.isScanning = true

    -- Pre-request item names (needed especially for Classic QueryAuctionItems)
    for _, id in ipairs(items) do
        GH.Compat:RequestLoadItemDataByID(id)
    end

    GH:Print(string.format("Starting AH scan for %d fishing/recipe items...", #items))
    self:UpdateButtonVisuals()
    self:NextStep()
    return true
end

function Scanner:Stop(reason)
    if self.stepTimer and self.stepTimer.Cancel then
        self.stepTimer:Cancel()
        self.stepTimer = nil
    end
    if not self.isScanning then
        return
    end
    local updated = self.updatedCount
    local total = #self.queue
    self.isScanning = false
    self.currentItemID = nil
    self.queue = {}
    self.index = 0

    if not reason and GH.db then
        local bucket = GH.DB:GetEconomyBucket()
        if bucket then
            bucket.lastScanTs = time and time() or 0
        end
    end

    self:UpdateButtonVisuals()

    if reason then
        GH:Print(string.format("AH scan stopped (%s). Prices updated: %d/%d.", reason, updated, total))
    else
        GH:Print(string.format("AH scan complete! Prices updated: %d/%d.", updated, total))
    end
    GH.Events:Emit("AH_SCAN_FINISHED", updated, total)
end

function Scanner:ScheduleNext(delay)
    if self.stepTimer and self.stepTimer.Cancel then
        self.stepTimer:Cancel()
    end
    if C_Timer and C_Timer.NewTimer then
        self.stepTimer = C_Timer.NewTimer(delay, function()
            self.stepTimer = nil
            if self.isScanning then
                self:NextStep()
            end
        end)
    else
        -- Synchronous fallback for headless unit tests
        self:NextStep()
    end
end

function Scanner:NextStep()
    if not self.isScanning or not self.isAHOpen then
        self:Stop("AH closed")
        return
    end

    self.index = self.index + 1
    if self.index > #self.queue then
        self:Stop(nil)
        return
    end

    self.currentItemID = self.queue[self.index]
    self:UpdateButtonVisuals()

    if self:UsesModernAH() then
        local itemKey = C_AuctionHouse.MakeItemKey
            and C_AuctionHouse.MakeItemKey(self.currentItemID)
            or { itemID = self.currentItemID }
        local sorts = { { sortOrder = 0, reverseSort = false } } -- Price ascending
        local ok = pcall(C_AuctionHouse.SendSearchQuery, itemKey, sorts, false)
        if not ok then
            GH:Debug("Modern AH query failed for itemID=" .. tostring(self.currentItemID))
        end
        self:ScheduleNext(MODERN_QUERY_DELAY)
    elseif CanSendAuctionQuery and QueryAuctionItems then
        if not CanSendAuctionQuery() then
            -- Re-try same item when AH query throttle clears
            self.index = self.index - 1
            self:ScheduleNext(CLASSIC_RETRY_DELAY)
            return
        end
        local itemName = select(1, GH.Compat:GetItemNameAndIcon(self.currentItemID))
        if itemName and itemName ~= "" then
            pcall(QueryAuctionItems, itemName, nil, nil, 0, nil, nil, false, true, nil)
        else
            GH:Debug("Item name not cached yet for itemID=" .. tostring(self.currentItemID) .. ", skipping.")
        end
        self:ScheduleNext(CLASSIC_RETRY_DELAY)
    else
        self:Stop("AH API unavailable")
    end
end

function Scanner:OnItemSearchUpdated(_, itemKey)
    if not itemKey or not itemKey.itemID or not C_AuctionHouse or not C_AuctionHouse.GetNumItemSearchResults then
        return
    end
    local num = C_AuctionHouse.GetNumItemSearchResults(itemKey)
    if not num or num <= 0 then
        return
    end
    local first = C_AuctionHouse.GetItemSearchResultInfo(itemKey, 1)
    local price = first and (first.buyoutAmount or first.minBid)
    if price and price > 0 then
        GH.Economy:SetNativeAHPrice(itemKey.itemID, price)
    end
end

GH.Events:Subscribe("PRICE_UPDATED", function(_, itemID)
    if Scanner.isScanning and itemID then
        Scanner.updatedCount = Scanner.updatedCount + 1
        Scanner:UpdateButtonVisuals()
    end
end)

GH.Events:Register("AUCTION_HOUSE_SHOW", function()
    Scanner.isAHOpen = true
    Scanner:AttachAHButton()
end)

GH.Events:Register("AUCTION_HOUSE_CLOSED", function()
    Scanner.isAHOpen = false
    if Scanner.isScanning then
        Scanner:Stop("AH closed")
    end
end)

GH.Events:Register("ITEM_SEARCH_RESULTS_UPDATED", function(_, _, itemKey)
    Scanner:OnItemSearchUpdated(nil, itemKey)
end)
