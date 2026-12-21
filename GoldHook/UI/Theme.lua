local _, GH = ...
local Theme = {}
GH.UI.Theme = Theme

Theme.COLORS = {
    bg         = { 0.06, 0.07, 0.10, 0.90 },
    headerBg   = { 0.10, 0.12, 0.17, 0.96 },
    border     = { 0.28, 0.31, 0.38, 0.85 },
    accentGold = { 1.00, 0.82, 0.00, 1.00 },
    textLight  = { 0.93, 0.94, 0.96, 1.00 },
    textMuted  = { 0.62, 0.66, 0.74, 1.00 },
    active     = { 0.25, 0.88, 0.45, 1.00 },
    paused     = { 0.95, 0.72, 0.22, 1.00 },
    btnBg      = { 0.15, 0.18, 0.24, 0.95 },
    btnHover   = { 0.22, 0.26, 0.35, 1.00 },
    divider    = { 0.25, 0.28, 0.34, 0.60 },
}

Theme.BACKDROP = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile = false,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

function Theme:ApplyPanelBackdrop(frame, bgColor, borderColor)
    if not frame or not frame.SetBackdrop then
        return
    end
    frame:SetBackdrop(self.BACKDROP)
    local bg = bgColor or self.COLORS.bg
    local bd = borderColor or self.COLORS.border
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
    frame:SetBackdropBorderColor(bd[1], bd[2], bd[3], bd[4])
end

function Theme:CreateDivider(parent, width)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    if width then
        line:SetWidth(width)
    end
    local c = self.COLORS.divider
    line:SetColorTexture(c[1], c[2], c[3], c[4])
    return line
end

function Theme:CreateButton(parent, width, height, label, onClick)
    local tpl = GH.Compat:GetBackdropTemplate()
    local btn = CreateFrame("Button", nil, parent, tpl)
    btn:SetSize(width, height)
    self:ApplyPanelBackdrop(btn, self.COLORS.btnBg, self.COLORS.border)

    local text = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("CENTER", 0, 0)
    text:SetText(label)
    local tc = self.COLORS.textLight
    text:SetTextColor(tc[1], tc[2], tc[3], tc[4])
    btn.label = text

    btn:SetScript("OnEnter", function(selfBtn)
        local h = Theme.COLORS.btnHover
        if selfBtn.SetBackdropColor then
            selfBtn:SetBackdropColor(h[1], h[2], h[3], h[4])
        end
    end)

    btn:SetScript("OnLeave", function(selfBtn)
        local bg = Theme.COLORS.btnBg
        if selfBtn.SetBackdropColor then
            selfBtn:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
        end
    end)

    if onClick then
        btn:SetScript("OnClick", onClick)
    end
    return btn
end
