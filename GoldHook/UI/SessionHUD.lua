local _, GH = ...
local HUD = {}
GH.UI.SessionHUD = HUD

local HUD_WIDTH = 256
local BASE_HEIGHT = 152
local ROW_HEIGHT = 18
local MAX_ROWS = 5

function HUD:Create()
    if self.frame or not CreateFrame then
        return
    end

    local Theme = GH.UI.Theme
    local tpl = GH.Compat:GetBackdropTemplate()
    local f = CreateFrame("Frame", "GoldHookSessionHUD", UIParent, tpl)
    f:SetSize(HUD_WIDTH, BASE_HEIGHT)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    Theme:ApplyPanelBackdrop(f)

    f:SetScript("OnDragStart", function(selfFrame)
        if GH.db and GH.db.settings.hud.locked then
            return
        end
        selfFrame:StartMoving()
    end)

    f:SetScript("OnDragStop", function(selfFrame)
        selfFrame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = selfFrame:GetPoint()
        if GH.db and GH.db.settings and GH.db.settings.hud then
            GH.db.settings.hud.point = point
            GH.db.settings.hud.relativePoint = relativePoint
            GH.db.settings.hud.x = math.floor(x + 0.5)
            GH.db.settings.hud.y = math.floor(y + 0.5)
        end
    end)

    -- Header bar
    local header = CreateFrame("Frame", nil, f, tpl)
    header:SetHeight(24)
    header:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
    Theme:ApplyPanelBackdrop(header, Theme.COLORS.headerBg, Theme.COLORS.headerBg)

    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("LEFT", header, "LEFT", 8, 0)
    title:SetText("|cffffd100GoldHook|r")

    local statusText = header:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    statusText:SetPoint("LEFT", title, "RIGHT", 6, 0)
    self.statusText = statusText

    local closeBtn = Theme:CreateButton(header, 18, 18, "x", function()
        self:SetShown(false)
    end)
    closeBtn:SetPoint("RIGHT", header, "RIGHT", -3, 0)

    local lockBtn = Theme:CreateButton(header, 20, 18, "U", function()
        self:ToggleLock()
    end)
    lockBtn:SetPoint("RIGHT", closeBtn, "LEFT", -3, 0)
    lockBtn:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText(GH.db.settings.hud.locked and "Unlock HUD position" or "Lock HUD position")
        GameTooltip:Show()
    end)
    lockBtn:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    self.lockBtn = lockBtn

    local statsBtn = Theme:CreateButton(header, 20, 18, "A", function()
        if GH.UI.AnalyticsWindow then
            GH.UI.AnalyticsWindow:Toggle()
        end
    end)
    statsBtn:SetPoint("RIGHT", lockBtn, "LEFT", -3, 0)
    statsBtn:HookScript("OnEnter", function(selfBtn)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
        GameTooltip:SetText("Open GoldHook Analytics (Zones, Crafting, Export)")
        GameTooltip:Show()
    end)
    statsBtn:HookScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local muted = Theme.COLORS.textMuted

    -- Gold / Hour highlight section
    local gphLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    gphLabel:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 10, -8)
    gphLabel:SetText("Gold / Hour")
    gphLabel:SetTextColor(muted[1], muted[2], muted[3], muted[4])

    local gphValue = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    gphValue:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -10, -5)
    self.gphValue = gphValue

    -- Metrics row: Total Value
    local totalLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    totalLabel:SetPoint("TOPLEFT", gphLabel, "BOTTOMLEFT", 0, -8)
    totalLabel:SetText("Session Total")
    totalLabel:SetTextColor(muted[1], muted[2], muted[3], muted[4])

    local totalValue = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    totalValue:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -10, -28)
    self.totalValue = totalValue

    -- Metrics row: Time + Casts/Catches
    local timeLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    timeLabel:SetPoint("TOPLEFT", totalLabel, "BOTTOMLEFT", 0, -6)
    timeLabel:SetText("Active Time")
    timeLabel:SetTextColor(muted[1], muted[2], muted[3], muted[4])

    local timeValue = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    timeValue:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -10, -45)
    self.timeValue = timeValue

    local catchesLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    catchesLabel:SetPoint("TOPLEFT", timeLabel, "BOTTOMLEFT", 0, -6)
    catchesLabel:SetText("Catches / Casts")
    catchesLabel:SetTextColor(muted[1], muted[2], muted[3], muted[4])

    local catchesValue = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    catchesValue:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", -10, -62)
    self.catchesValue = catchesValue

    -- Divider before Top Catches
    local div1 = Theme:CreateDivider(f)
    div1:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -104)
    div1:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -104)

    -- Top catches rows container
    self.rows = {}
    for i = 1, MAX_ROWS do
        local row = CreateFrame("Frame", nil, f)
        row:SetHeight(ROW_HEIGHT)
        row:SetPoint("TOPLEFT", div1, "BOTTOMLEFT", 0, -4 - ((i - 1) * ROW_HEIGHT))
        row:SetPoint("TOPRIGHT", div1, "BOTTOMRIGHT", 0, -4 - ((i - 1) * ROW_HEIGHT))
        row:EnableMouse(true)

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(14, 14)
        icon:SetPoint("LEFT", row, "LEFT", 0, 0)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.icon = icon

        local nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        nameText:SetPoint("LEFT", icon, "RIGHT", 5, 0)
        nameText:SetPoint("RIGHT", row, "RIGHT", -72, 0)
        nameText:SetJustifyH("LEFT")
        nameText:SetWordWrap(false)
        row.nameText = nameText

        local valText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        valText:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        valText:SetJustifyH("RIGHT")
        row.valText = valText

        row:SetScript("OnEnter", function(selfRow)
            if selfRow.itemID then
                GameTooltip:SetOwner(selfRow, "ANCHOR_LEFT")
                if GameTooltip.SetItemByID then
                    GameTooltip:SetItemByID(selfRow.itemID)
                end
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)

        row:Hide()
        self.rows[i] = row
    end

    -- Empty state hint when no catches yet
    local emptyText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    emptyText:SetPoint("TOP", div1, "BOTTOM", 0, -7)
    emptyText:SetText("Cast your fishing line to start...")
    emptyText:SetTextColor(muted[1], muted[2], muted[3], muted[4])
    self.emptyText = emptyText

    -- Footer controls
    local pauseBtn = Theme:CreateButton(f, 76, 20, "Resume", function()
        GH.Session:TogglePause()
    end)
    pauseBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 8, 8)
    self.pauseBtn = pauseBtn

    local resetBtn = Theme:CreateButton(f, 76, 20, "Reset", function()
        GH.Session:Reset()
    end)
    resetBtn:SetPoint("BOTTOM", f, "BOTTOM", 0, 8)

    local optBtn = Theme:CreateButton(f, 76, 20, "Options", function()
        GH.Compat:OpenSettingsPanel()
    end)
    optBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)

    self.frame = f
    self:RestorePosition()
    self:UpdateLockVisual()
    self:Refresh()
end

function HUD:RestorePosition()
    if not self.frame or not GH.db then
        return
    end
    local cfg = GH.db.settings.hud
    self.frame:ClearAllPoints()
    self.frame:SetPoint(cfg.point or "CENTER", UIParent, cfg.relativePoint or "CENTER", cfg.x or 320, cfg.y or 120)
    self.frame:SetScale(cfg.scale or 1.0)
    self.frame:SetShown(cfg.shown ~= false)
end

function HUD:ResetPosition()
    if not GH.db then
        return
    end
    local cfg = GH.db.settings.hud
    cfg.point = "CENTER"
    cfg.relativePoint = "CENTER"
    cfg.x = 320
    cfg.y = 120
    self:RestorePosition()
end

function HUD:SetShown(shown)
    if GH.db and GH.db.settings and GH.db.settings.hud then
        GH.db.settings.hud.shown = shown and true or false
    end
    if self.frame then
        self.frame:SetShown(shown and true or false)
    end
end

function HUD:Toggle()
    if not self.frame then
        return
    end
    self:SetShown(not self.frame:IsShown())
end

function HUD:ToggleLock()
    if not GH.db then
        return
    end
    GH.db.settings.hud.locked = not GH.db.settings.hud.locked
    self:UpdateLockVisual()
end

function HUD:UpdateLockVisual()
    if not self.lockBtn or not GH.db then
        return
    end
    local locked = GH.db.settings.hud.locked
    self.lockBtn.label:SetText(locked and "L" or "U")
    if locked then
        self.lockBtn.label:SetTextColor(1, 0.45, 0.45)
    else
        self.lockBtn.label:SetTextColor(0.93, 0.94, 0.96)
    end
end

function HUD:Refresh()
    if not self.frame then
        return
    end
    local m = GH.Session:GetMetrics(MAX_ROWS)

    local lureTag = ""
    if GH.db and GH.db.settings and GH.db.settings.lureAlert and GH.QoL and GH.QoL.GetLureStatus then
        local lure = GH.QoL:GetLureStatus()
        if lure.hasPole then
            local threshold = GH.db.settings.lureAlertThreshold or 60
            if not lure.hasLure then
                lureTag = " |cffff6633[Lure!]|r"
            elseif lure.remainingSec <= threshold then
                lureTag = string.format(" |cffffaa33[%ds]|r", lure.remainingSec)
            end
        end
    end

    if m.isPaused then
        self.statusText:SetText("|cfff2b838[PAUSED]|r" .. lureTag)
        self.pauseBtn.label:SetText("Resume")
    else
        self.statusText:SetText("|cff40e073[ACTIVE]|r" .. lureTag)
        self.pauseBtn.label:SetText("Pause")
    end

    self.gphValue:SetText(GH:FormatMoney(m.goldPerHour, false))
    self.totalValue:SetText(GH:FormatMoney(m.totalValue, true))
    self.timeValue:SetText(GH:FormatDuration(m.activeSeconds))

    local rateStr = (m.catchesPerHour > 0) and string.format(" (%.0f/h)", m.catchesPerHour) or ""
    self.catchesValue:SetText(string.format("%d / %d%s", m.catches, m.casts, rateStr))

    local count = #m.topItems
    if count == 0 then
        self.emptyText:Show()
        for i = 1, MAX_ROWS do
            self.rows[i]:Hide()
        end
        self.frame:SetHeight(BASE_HEIGHT)
    else
        self.emptyText:Hide()
        for i = 1, MAX_ROWS do
            local row = self.rows[i]
            local item = m.topItems[i]
            if item then
                local name, icon = GH.Compat:GetItemNameAndIcon(item.itemID)
                row.itemID = item.itemID
                row.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_Fish_02")
                row.nameText:SetText(string.format("%dx %s", item.count, name or ("Item #" .. item.itemID)))
                row.valText:SetText(GH:FormatMoney(item.totalValue, false))
                row:Show()
            else
                row.itemID = nil
                row:Hide()
            end
        end
        self.frame:SetHeight(BASE_HEIGHT - 16 + (count * ROW_HEIGHT))
    end
end

GH.Events:Subscribe("PLAYER_READY", function()
    HUD:Create()
end)

GH.Events:Subscribe("SESSION_UPDATED", function()
    HUD:Refresh()
end)

GH.Events:Subscribe("SESSION_TICK", function()
    HUD:Refresh()
end)

GH.Events:Subscribe("PRICE_UPDATED", function()
    HUD:Refresh()
end)

GH.Events:Subscribe("LURE_STATUS_CHANGED", function()
    HUD:Refresh()
end)
