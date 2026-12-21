local _, GH = ...
local AnalyticsUI = {}
GH.UI.AnalyticsWindow = AnalyticsUI

local WIN_WIDTH = 580
local WIN_HEIGHT = 420

AnalyticsUI.frame = nil
AnalyticsUI.activeTab = "zones"
AnalyticsUI.selectedZoneKey = nil
AnalyticsUI.exportMode = "zones"

local function CreateScrollArea(parent, width, height)
    local scrollFrame = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    scrollFrame:SetSize(width, height)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(width - 24, height)
    scrollFrame:SetScrollChild(content)
    return scrollFrame, content
end

function AnalyticsUI:Create()
    if self.frame or not CreateFrame then
        return
    end

    local Theme = GH.UI.Theme
    local tpl = GH.Compat:GetBackdropTemplate()
    local f = CreateFrame("Frame", "GoldHookAnalyticsWindow", UIParent, tpl)
    f:SetSize(WIN_WIDTH, WIN_HEIGHT)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:Hide()
    Theme:ApplyPanelBackdrop(f)

    f:SetScript("OnDragStart", function(selfFrame)
        selfFrame:StartMoving()
    end)
    f:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
    end)

    if UISpecialFrames then
        table.insert(UISpecialFrames, "GoldHookAnalyticsWindow")
    end

    -- Header
    local header = CreateFrame("Frame", nil, f, tpl)
    header:SetHeight(28)
    header:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    Theme:ApplyPanelBackdrop(header, Theme.COLORS.headerBg, Theme.COLORS.headerBg)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", header, "LEFT", 10, 0)
    title:SetText(string.format(
        "|cffffd100GoldHook Analytics|r  |cff9aa3b2(%s — %s)|r",
        GH.Compat.Flavor.name,
        GH.Compat:GetEconomyKey()
    ))

    local closeBtn = Theme:CreateButton(header, 20, 20, "x", function()
        f:Hide()
    end)
    closeBtn:SetPoint("RIGHT", header, "RIGHT", -4, 0)

    -- Tabs bar
    local tabDefs = {
        { key = "zones", label = "Zones & Pools" },
        { key = "crafting", label = "Crafting Profit" },
        { key = "history", label = "Session History" },
        { key = "export", label = "Export CSV" },
    }
    self.tabButtons = {}
    self.tabPanels = {}

    local tabX = 10
    for _, def in ipairs(tabDefs) do
        local btn = Theme:CreateButton(f, 132, 24, def.label, function()
            self:SelectTab(def.key)
        end)
        btn:SetPoint("TOPLEFT", header, "BOTTOMLEFT", tabX, -8)
        self.tabButtons[def.key] = btn
        tabX = tabX + 138

        local panel = CreateFrame("Frame", nil, f)
        panel:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 10, -40)
        panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)
        panel:Hide()
        self.tabPanels[def.key] = panel
    end

    self:BuildZonesTab(self.tabPanels.zones)
    self:BuildCraftingTab(self.tabPanels.crafting)
    self:BuildHistoryTab(self.tabPanels.history)
    self:BuildExportTab(self.tabPanels.export)

    self.frame = f
    self:SelectTab("zones")
end

function AnalyticsUI:SelectTab(tabKey)
    self.activeTab = tabKey
    local Theme = GH.UI.Theme
    for key, panel in pairs(self.tabPanels) do
        local active = (key == tabKey)
        panel:SetShown(active)
        local btn = self.tabButtons[key]
        if btn and btn.SetBackdropBorderColor then
            local c = active and Theme.COLORS.accentGold or Theme.COLORS.border
            btn:SetBackdropBorderColor(c[1], c[2], c[3], c[4])
        end
    end
    self:RefreshActiveTab()
end

-- ============================================================================
-- Tab 1: Zones & Pools Breakdown
-- ============================================================================
function AnalyticsUI:BuildZonesTab(panel)
    local Theme = GH.UI.Theme
    local tpl = GH.Compat:GetBackdropTemplate()

    local leftBox = CreateFrame("Frame", nil, panel, tpl)
    leftBox:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    leftBox:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 0)
    leftBox:SetWidth(175)
    Theme:ApplyPanelBackdrop(leftBox, Theme.COLORS.headerBg, Theme.COLORS.border)

    local leftScroll, leftContent = CreateScrollArea(leftBox, 165, 336)
    leftScroll:SetPoint("TOPLEFT", leftBox, "TOPLEFT", 4, -4)
    self.zoneListContent = leftContent
    self.zoneButtons = {}

    local rightBox = CreateFrame("Frame", nil, panel, tpl)
    rightBox:SetPoint("TOPLEFT", leftBox, "TOPRIGHT", 8, 0)
    rightBox:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
    Theme:ApplyPanelBackdrop(rightBox, Theme.COLORS.headerBg, Theme.COLORS.border)

    local rightScroll, rightContent = CreateScrollArea(rightBox, 365, 336)
    rightScroll:SetPoint("TOPLEFT", rightBox, "TOPLEFT", 6, -4)
    self.poolDetailContent = rightContent
    self.poolDetailRows = {}
end

function AnalyticsUI:RefreshZonesTab()
    local Theme = GH.UI.Theme
    local zones = GH.Analytics:GetZoneSummaries()

    for _, btn in ipairs(self.zoneButtons) do
        btn:Hide()
    end
    for _, row in ipairs(self.poolDetailRows) do
        row:Hide()
    end

    if #zones == 0 then
        local empty = self:GetOrCreateDetailRow(1)
        empty.icon:Hide()
        empty.leftText:SetText("|cff9aa3b2No catches recorded yet. Cast your fishing line!|r")
        empty.rightText:SetText("")
        empty.itemID = nil
        empty:SetPoint("TOPLEFT", self.poolDetailContent, "TOPLEFT", 4, -6)
        empty:Show()
        return
    end

    local selectedZone = nil
    for _, z in ipairs(zones) do
        if z.key == self.selectedZoneKey then
            selectedZone = z
            break
        end
    end
    if not selectedZone then
        selectedZone = zones[1]
        self.selectedZoneKey = selectedZone.key
    end

    for i, z in ipairs(zones) do
        local btn = self.zoneButtons[i]
        if not btn then
            btn = Theme:CreateButton(self.zoneListContent, 142, 24, "", nil)
            btn.label:SetJustifyH("LEFT")
            btn.label:ClearAllPoints()
            btn.label:SetPoint("LEFT", btn, "LEFT", 6, 0)
            btn.label:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
            self.zoneButtons[i] = btn
        end
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", self.zoneListContent, "TOPLEFT", 2, -((i - 1) * 27))
        btn.label:SetText(string.format("%s (%d)", z.name, z.total))
        local c = (z.key == selectedZone.key) and Theme.COLORS.accentGold or Theme.COLORS.border
        if btn.SetBackdropBorderColor then
            btn:SetBackdropBorderColor(c[1], c[2], c[3], c[4])
        end
        btn:SetScript("OnClick", function()
            self.selectedZoneKey = z.key
            self:RefreshZonesTab()
        end)
        btn:Show()
    end
    self.zoneListContent:SetHeight(math.max(330, #zones * 27 + 10))

    -- Render pools & item drop rates for selectedZone
    local rowIdx = 0
    local y = -4

    for _, pool in ipairs(selectedZone.pools) do
        rowIdx = rowIdx + 1
        local hdr = self:GetOrCreateDetailRow(rowIdx)
        hdr.icon:Hide()
        hdr.itemID = nil
        hdr.leftText:ClearAllPoints()
        hdr.leftText:SetPoint("LEFT", hdr, "LEFT", 2, 0)
        hdr.leftText:SetText(string.format("|cffffd100%s|r  |cff9aa3b2(%d catches)|r", pool.name, pool.total))
        hdr.rightText:SetText(string.format("|cff9aa3b2Avg:|r %s", GH:FormatMoney(pool.expectedValue, false)))
        hdr:ClearAllPoints()
        hdr:SetPoint("TOPLEFT", self.poolDetailContent, "TOPLEFT", 2, y)
        hdr:Show()
        y = y - 20

        for _, item in ipairs(pool.items) do
            rowIdx = rowIdx + 1
            local row = self:GetOrCreateDetailRow(rowIdx)
            local name, icon = GH.Compat:GetItemNameAndIcon(item.itemID)
            row.itemID = item.itemID
            row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_Fish_02")
            row.icon:Show()
            row.leftText:ClearAllPoints()
            row.leftText:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
            row.leftText:SetPoint("RIGHT", row, "RIGHT", -130, 0)
            row.leftText:SetText(string.format("%dx %s", item.count, name or ("Item #" .. item.itemID)))
            row.rightText:SetText(string.format(
                "|cff66ccff%.1f%%|r  %s",
                item.dropRate,
                GH:FormatMoney(item.unitPrice, false)
            ))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", self.poolDetailContent, "TOPLEFT", 10, y)
            row:Show()
            y = y - 19
        end
        y = y - 8
    end

    self.poolDetailContent:SetHeight(math.max(330, math.abs(y) + 12))
end

function AnalyticsUI:GetOrCreateDetailRow(index)
    local row = self.poolDetailRows[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, self.poolDetailContent)
    row:SetSize(332, 18)
    row:EnableMouse(true)

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(14, 14)
    icon:SetPoint("LEFT", row, "LEFT", 0, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.icon = icon

    local leftText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    leftText:SetJustifyH("LEFT")
    leftText:SetWordWrap(false)
    row.leftText = leftText

    local rightText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rightText:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    rightText:SetJustifyH("RIGHT")
    row.rightText = rightText

    row:SetScript("OnEnter", function(selfRow)
        if selfRow.itemID then
            GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
            if GameTooltip.SetItemByID then
                GameTooltip:SetItemByID(selfRow.itemID)
            end
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self.poolDetailRows[index] = row
    return row
end

-- ============================================================================
-- Tab 2: Crafting Profit Advisor Table
-- ============================================================================
function AnalyticsUI:BuildCraftingTab(panel)
    local Theme = GH.UI.Theme
    local tpl = GH.Compat:GetBackdropTemplate()

    local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -2)
    hint:SetText("|cff9aa3b2Raw Fish vs. Cooked/Alchemy comparison (includes 5% AH cut and secondary reagents).|r")

    local box = CreateFrame("Frame", nil, panel, tpl)
    box:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -20)
    box:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
    Theme:ApplyPanelBackdrop(box, Theme.COLORS.headerBg, Theme.COLORS.border)

    local scroll, content = CreateScrollArea(box, 548, 316)
    scroll:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -4)
    self.craftingContent = content
    self.craftingRows = {}
end

function AnalyticsUI:RefreshCraftingTab()
    local evals = GH.Crafting:GetAllRecipeEvaluations()
    for _, row in ipairs(self.craftingRows) do
        row:Hide()
    end

    local y = -4
    for i, ev in ipairs(evals) do
        local row = self.craftingRows[i]
        if not row then
            row = CreateFrame("Frame", nil, self.craftingContent)
            row:SetSize(518, 22)
            row:EnableMouse(true)

            local icon = row:CreateTexture(nil, "ARTWORK")
            icon:SetSize(16, 16)
            icon:SetPoint("LEFT", row, "LEFT", 0, 0)
            icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.icon = icon

            local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            nameText:SetPoint("LEFT", icon, "RIGHT", 6, 0)
            nameText:SetWidth(215)
            nameText:SetJustifyH("LEFT")
            nameText:SetWordWrap(false)
            row.nameText = nameText

            local pricesText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            pricesText:SetPoint("LEFT", nameText, "RIGHT", 6, 0)
            pricesText:SetWidth(155)
            pricesText:SetJustifyH("LEFT")
            row.pricesText = pricesText

            local verdictText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            verdictText:SetPoint("RIGHT", row, "RIGHT", 0, 0)
            verdictText:SetJustifyH("RIGHT")
            row.verdictText = verdictText

            row:SetScript("OnEnter", function(selfRow)
                if selfRow.outputItemID then
                    GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
                    if GameTooltip.SetItemByID then
                        GameTooltip:SetItemByID(selfRow.outputItemID)
                    end
                    GameTooltip:Show()
                end
            end)
            row:SetScript("OnLeave", function()
                GameTooltip:Hide()
            end)

            self.craftingRows[i] = row
        end

        local _, icon = GH.Compat:GetItemNameAndIcon(ev.outputItemID)
        row.outputItemID = ev.outputItemID
        row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_Food_15")
        row.nameText:SetText(string.format("[%s] %s", string.sub(ev.profession, 1, 4), ev.outputName))

        if ev.hasPrices then
            row.pricesText:SetText(string.format(
                "%s -> %s",
                GH:FormatMoney(ev.rawPrice, false),
                GH:FormatMoney(ev.outputPrice, false)
            ))
            if ev.recommendCraft then
                row.verdictText:SetText(string.format(
                    "|cff40e073CRAFT +%s (+%.0f%%)|r",
                    GH:FormatMoney(ev.netProfitPerFish, false),
                    ev.marginPct
                ))
            else
                row.verdictText:SetText(string.format(
                    "|cffff9966SELL RAW (%s)|r",
                    GH:FormatMoney(ev.netProfitPerFish, false)
                ))
            end
        else
            row.pricesText:SetText("|cff7f8899Scan AH to populate prices|r")
            row.verdictText:SetText("|cff7f8899N/A|r")
        end

        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.craftingContent, "TOPLEFT", 2, y)
        row:Show()
        y = y - 24
    end

    self.craftingContent:SetHeight(math.max(310, math.abs(y) + 12))
end

-- ============================================================================
-- Tab 3: Session History
-- ============================================================================
function AnalyticsUI:BuildHistoryTab(panel)
    local Theme = GH.UI.Theme
    local tpl = GH.Compat:GetBackdropTemplate()

    local summary = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    summary:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -2)
    self.historySummary = summary

    local box = CreateFrame("Frame", nil, panel, tpl)
    box:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -22)
    box:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
    Theme:ApplyPanelBackdrop(box, Theme.COLORS.headerBg, Theme.COLORS.border)

    local scroll, content = CreateScrollArea(box, 548, 314)
    scroll:SetPoint("TOPLEFT", box, "TOPLEFT", 6, -4)
    self.historyContent = content
    self.historyRows = {}
end

function AnalyticsUI:RefreshHistoryTab()
    local hist = GH.Analytics:GetSessionHistory()
    self.historySummary:SetText(string.format(
        "|cffffd100Lifetime (%s):|r %d casts  |  %d catches  |  %d archived sessions",
        GH.Compat.Flavor.name,
        hist.lifetimeCasts,
        hist.lifetimeCatches,
        #hist.sessions
    ))

    for _, row in ipairs(self.historyRows) do
        row:Hide()
    end

    if #hist.sessions == 0 then
        local row = self:GetOrCreateHistoryRow(1)
        row.leftText:SetText("|cff9aa3b2No archived sessions yet. Click Reset on the HUD after a fishing run.|r")
        row.rightText:SetText("")
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.historyContent, "TOPLEFT", 4, -8)
        row:Show()
        return
    end

    local y = -4
    for i, s in ipairs(hist.sessions) do
        local row = self:GetOrCreateHistoryRow(i)
        local dateStr = (date and s.endedAt and s.endedAt > 0) and date("%Y-%m-%d %H:%M", s.endedAt) or ("Session #" .. i)
        row.leftText:SetText(string.format(
            "|cffffd100%s|r  |  Time: %s  |  %d catches / %d casts",
            dateStr,
            GH:FormatDuration(s.activeSeconds),
            s.catches or 0,
            s.casts or 0
        ))
        row.rightText:SetText(string.format(
            "%s  (|cff40e073%s/h|r)",
            GH:FormatMoney(s.totalValue, false),
            GH:FormatMoney(s.goldPerHour, false)
        ))
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.historyContent, "TOPLEFT", 4, y)
        row:Show()
        y = y - 22
    end
    self.historyContent:SetHeight(math.max(308, math.abs(y) + 12))
end

function AnalyticsUI:GetOrCreateHistoryRow(index)
    local row = self.historyRows[index]
    if row then
        return row
    end
    row = CreateFrame("Frame", nil, self.historyContent)
    row:SetSize(514, 20)

    local leftText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    leftText:SetPoint("LEFT", row, "LEFT", 0, 0)
    leftText:SetJustifyH("LEFT")
    row.leftText = leftText

    local rightText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rightText:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    rightText:SetJustifyH("RIGHT")
    row.rightText = rightText

    self.historyRows[index] = row
    return row
end

-- ============================================================================
-- Tab 4: CSV Export
-- ============================================================================
function AnalyticsUI:BuildExportTab(panel)
    local Theme = GH.UI.Theme
    local tpl = GH.Compat:GetBackdropTemplate()

    local zonesBtn = Theme:CreateButton(panel, 165, 22, "Zones & Catches (CSV)", function()
        self.exportMode = "zones"
        self:RefreshExportTab()
    end)
    zonesBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)

    local sessBtn = Theme:CreateButton(panel, 165, 22, "Session History (CSV)", function()
        self.exportMode = "sessions"
        self:RefreshExportTab()
    end)
    sessBtn:SetPoint("LEFT", zonesBtn, "RIGHT", 8, 0)

    local selectBtn = Theme:CreateButton(panel, 130, 22, "Select All", function()
        if self.exportEditBox then
            self.exportEditBox:SetFocus()
            self.exportEditBox:HighlightText()
        end
    end)
    selectBtn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)

    local box = CreateFrame("Frame", nil, panel, tpl)
    box:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -30)
    box:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
    Theme:ApplyPanelBackdrop(box, Theme.COLORS.headerBg, Theme.COLORS.border)

    local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", box, "TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -28, 8)

    local editBox = CreateFrame("EditBox", nil, scroll)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject("ChatFontNormal")
    editBox:SetWidth(510)
    editBox:SetScript("OnEscapePressed", function(selfBox)
        selfBox:ClearFocus()
    end)
    scroll:SetScrollChild(editBox)
    self.exportEditBox = editBox
end

function AnalyticsUI:RefreshExportTab()
    if not self.exportEditBox then
        return
    end
    local csv = (self.exportMode == "sessions")
        and GH.Analytics:ExportSessionsCSV()
        or GH.Analytics:ExportZonesCSV()
    self.exportEditBox:SetText(csv)
    self.exportEditBox:SetCursorPosition(0)
end

-- ============================================================================
-- Public Controls
-- ============================================================================
function AnalyticsUI:RefreshActiveTab()
    if not self.frame or not self.frame:IsShown() then
        return
    end
    if self.activeTab == "zones" then
        self:RefreshZonesTab()
    elseif self.activeTab == "crafting" then
        self:RefreshCraftingTab()
    elseif self.activeTab == "history" then
        self:RefreshHistoryTab()
    elseif self.activeTab == "export" then
        self:RefreshExportTab()
    end
end

function AnalyticsUI:Open(tabKey)
    if not self.frame then
        self:Create()
    end
    if not self.frame then
        return
    end
    self.frame:Show()
    self:SelectTab(tabKey or self.activeTab or "zones")
end

function AnalyticsUI:Toggle(tabKey)
    if not self.frame then
        self:Create()
    end
    if not self.frame then
        return
    end
    if self.frame:IsShown() and (not tabKey or tabKey == self.activeTab) then
        self.frame:Hide()
    else
        self:Open(tabKey)
    end
end

GH.Events:Subscribe("PLAYER_READY", function()
    AnalyticsUI:Create()
end)

GH.Events:Subscribe("SESSION_UPDATED", function()
    AnalyticsUI:RefreshActiveTab()
end)

GH.Events:Subscribe("PRICE_UPDATED", function()
    AnalyticsUI:RefreshActiveTab()
end)
