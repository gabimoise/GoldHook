local _, GH = ...
local MinimapUI = {}
GH.UI.MinimapButton = MinimapUI

local BUTTON_RADIUS = 80

function MinimapUI:UpdatePosition()
    if not self.button or not Minimap then
        return
    end
    local angle = (GH.db and GH.db.settings and GH.db.settings.minimap and GH.db.settings.minimap.angle) or 215
    local rad = math.rad(angle)
    local radius = (Minimap:GetWidth() / 2) + 8
    if radius < 60 then
        radius = BUTTON_RADIUS
    end
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius
    self.button:ClearAllPoints()
    self.button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function MinimapUI:SetHidden(hidden)
    if GH.db and GH.db.settings and GH.db.settings.minimap then
        GH.db.settings.minimap.hide = hidden and true or false
    end
    if self.button then
        self.button:SetShown(not hidden)
    end
end

function MinimapUI:Create()
    if self.button or not CreateFrame or not Minimap then
        return
    end

    local btn = CreateFrame("Button", "GoldHookMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetPoint("CENTER", 0, 0)
    bg:SetTexture("Interface\\Icons\\Trade_Fishing")
    bg:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    btn:SetScript("OnClick", function(_, mouseButton)
        local shift = IsShiftKeyDown and IsShiftKeyDown()
        if mouseButton == "RightButton" then
            if shift then
                GH.Compat:OpenSettingsPanel()
            elseif GH.UI.AnalyticsWindow then
                GH.UI.AnalyticsWindow:Toggle()
            end
        elseif shift then
            GH.Session:TogglePause()
        else
            GH.UI.SessionHUD:Toggle()
        end
    end)

    btn:SetScript("OnDragStart", function(selfBtn)
        selfBtn:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            if GH.db and GH.db.settings and GH.db.settings.minimap then
                GH.db.settings.minimap.angle = angle
            end
            MinimapUI:UpdatePosition()
        end)
    end)

    btn:SetScript("OnDragStop", function(selfBtn)
        selfBtn:SetScript("OnUpdate", nil)
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        local m = GH.Session:GetMetrics(1)
        GameTooltip:SetOwner(selfBtn, "ANCHOR_LEFT")
        GameTooltip:AddLine("|cffffd100GoldHook|r v" .. GH.VERSION)
        GameTooltip:AddDoubleLine("Gold / Hour:", GH:FormatMoney(m.goldPerHour, false), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Session Total:", GH:FormatMoney(m.totalValue, true), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddDoubleLine("Catches:", tostring(m.catches), 0.8, 0.8, 0.8, 1, 1, 1)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cff00ff88Left-Click:|r Toggle HUD", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("|cff00ff88Shift + Left-Click:|r Pause / Resume session", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("|cff00ff88Right-Click:|r Open Analytics (Zones & Profit)", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("|cff00ff88Shift + Right-Click:|r Options", 0.9, 0.9, 0.9)
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    self.button = btn
    self:UpdatePosition()
    local hidden = GH.db and GH.db.settings and GH.db.settings.minimap and GH.db.settings.minimap.hide
    btn:SetShown(not hidden)

    self:RegisterOptionalLDB()
end

--- Optionally exposes a LibDataBroker-1.1 feed if the user already runs TitanPanel/Bazooka.
function MinimapUI:RegisterOptionalLDB()
    if not LibStub then
        return
    end
    local ldb = LibStub("LibDataBroker-1.1", true)
    if not ldb then
        return
    end
    self.ldbObject = ldb:NewDataObject("GoldHook", {
        type = "data source",
        text = "GoldHook",
        icon = "Interface\\Icons\\Trade_Fishing",
        OnClick = function(_, button)
            if button == "RightButton" then
                GH.Compat:OpenSettingsPanel()
            else
                GH.UI.SessionHUD:Toggle()
            end
        end,
    })
end

function MinimapUI:RefreshLDB()
    if not self.ldbObject then
        return
    end
    local m = GH.Session:GetMetrics(1)
    self.ldbObject.text = GH:FormatMoney(m.goldPerHour, false) .. "/h"
end

GH.Events:Subscribe("PLAYER_READY", function()
    MinimapUI:Create()
end)

GH.Events:Subscribe("SESSION_UPDATED", function()
    MinimapUI:RefreshLDB()
end)

GH.Events:Subscribe("SESSION_TICK", function()
    MinimapUI:RefreshLDB()
end)
