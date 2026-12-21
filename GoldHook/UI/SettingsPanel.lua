local _, GH = ...
local SettingsUI = {}
GH.UI.SettingsPanel = SettingsUI

local function CreateCheckbox(parent, label, tooltipText, yOffset, getter, setter)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, yOffset)

    local text = cb.Text or cb.text or cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if not cb.Text and not cb.text then
        text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    end
    text:SetText(label)

    cb:SetScript("OnShow", function(selfCB)
        selfCB:SetChecked(getter() and true or false)
    end)

    cb:SetScript("OnClick", function(selfCB)
        setter(selfCB:GetChecked() and true or false)
    end)

    if tooltipText then
        cb:SetScript("OnEnter", function(selfCB)
            GameTooltip:SetOwner(selfCB, "ANCHOR_RIGHT")
            GameTooltip:SetText(label, 1, 0.82, 0)
            GameTooltip:AddLine(tooltipText, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
    end

    return cb
end

function SettingsUI:Create()
    if self.panel or not CreateFrame then
        return
    end

    local panel = CreateFrame("Frame", "GoldHookSettingsPanel", UIParent)
    panel:Hide()

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("|cffffd100GoldHook|r - Fishing & Economy Settings")

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    subtitle:SetText(string.format(
        "Version v%s  |  Detected Client: %s (TOC %d)  |  Economy Key: %s",
        GH.VERSION,
        GH.Compat.Flavor.name,
        GH.Compat.Flavor.toc,
        GH.Compat:GetEconomyKey()
    ))

    local y = -58
    local step = -29

    CreateCheckbox(
        panel,
        "Double-Click Right-Click to Cast Fishing",
        "Two quick right-clicks on open water (out of combat) securely cast Fishing via a protected button.",
        y,
        function() return GH.db.settings.doubleClickCast end,
        function(val)
            GH.db.settings.doubleClickCast = val
            if not val then
                GH.QoL:DisarmBinding()
            end
        end
    )
    y = y + step

    CreateCheckbox(
        panel,
        "Require Equipped Fishing Pole for Double-Click Cast",
        "When enabled, Double-Click Right-Click only triggers while holding a fishing pole in your main hand.",
        y,
        function() return GH.db.settings.doubleClickRequirePole end,
        function(val) GH.db.settings.doubleClickRequirePole = val end
    )
    y = y + step

    CreateCheckbox(
        panel,
        "Automatic Audio Boost while Fishing",
        "Temporarily boosts SFX volume and lowers music/ambience while channeling Fishing so bobber splashes stand out.",
        y,
        function() return GH.db.settings.soundBoost end,
        function(val)
            GH.db.settings.soundBoost = val
            if not val then
                GH.QoL:RestoreSoundBoost()
            end
        end
    )
    y = y + step

    CreateCheckbox(
        panel,
        "Missing / Expiring Lure Alerts",
        "Alerts you in chat and on the HUD when fishing with a pole that has no active lure or less than 60s remaining.",
        y,
        function() return GH.db.settings.lureAlert end,
        function(val)
            GH.db.settings.lureAlert = val
            GH.UI.SessionHUD:Refresh()
        end
    )
    y = y + step

    CreateCheckbox(
        panel,
        "Enable Soft-Target Interact (Blizzard CVar for Bobber)",
        "Enables the SoftTargetInteract CVar so you can reel in the bobber using your Interact keybind without clicking it.",
        y,
        function() return GH.QoL:IsSoftTargetEnabled() end,
        function(val) GH.QoL:SetSoftTargetEnabled(val) end
    )
    y = y + step

    CreateCheckbox(
        panel,
        "Show GoldHook Info in Tooltips (Price & Drop Rate)",
        "Adds Auction House / Vendor value and your personal catch drop rate for the current zone to item tooltips.",
        y,
        function() return GH.db.settings.showTooltipInfo end,
        function(val) GH.db.settings.showTooltipInfo = val end
    )
    y = y + step

    CreateCheckbox(
        panel,
        "Show Crafting Profit Advice (Raw vs. Cooked / Alchemy)",
        "Calculates net crafting profit after the 5% Auction House cut and secondary reagent costs.",
        y,
        function() return GH.db.settings.showCraftingAdvice end,
        function(val) GH.db.settings.showCraftingAdvice = val end
    )
    y = y + step

    CreateCheckbox(
        panel,
        "Show Minimap Button",
        "Shows or hides the GoldHook icon on the edge of the minimap.",
        y,
        function() return not GH.db.settings.minimap.hide end,
        function(val) GH.UI.MinimapButton:SetHidden(not val) end
    )
    y = y + step

    CreateCheckbox(
        panel,
        "Lock HUD Position",
        "Prevents accidentally dragging the Gold/Hour HUD window.",
        y,
        function() return GH.db.settings.hud.locked end,
        function(val)
            GH.db.settings.hud.locked = val
            GH.UI.SessionHUD:UpdateLockVisual()
        end
    )
    y = y + step

    CreateCheckbox(
        panel,
        "Debug Mode (Verbose Chat Logs)",
        "Prints detailed catch, pool detection, and AH Cache update messages in chat.",
        y,
        function() return GH.db.settings.debug end,
        function(val) GH.db.settings.debug = val end
    )
    y = y + step - 10

    local Theme = GH.UI.Theme
    local toggleHudBtn = Theme:CreateButton(panel, 145, 24, "Toggle HUD", function()
        GH.UI.SessionHUD:Toggle()
    end)
    toggleHudBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", 18, y)

    local analyticsBtn = Theme:CreateButton(panel, 145, 24, "Open Analytics", function()
        if GH.UI.AnalyticsWindow then
            GH.UI.AnalyticsWindow:Open("zones")
        end
    end)
    analyticsBtn:SetPoint("LEFT", toggleHudBtn, "RIGHT", 8, 0)

    local resetPosBtn = Theme:CreateButton(panel, 145, 24, "Reset HUD Pos", function()
        GH.UI.SessionHUD:ResetPosition()
    end)
    resetPosBtn:SetPoint("LEFT", analyticsBtn, "RIGHT", 8, 0)

    local resetSessionBtn = Theme:CreateButton(panel, 130, 24, "Reset Session", function()
        GH.Session:Reset()
        GH:Print("Fishing session reset.")
    end)
    resetSessionBtn:SetPoint("LEFT", resetPosBtn, "RIGHT", 8, 0)

    self.panel = panel
    GH.Compat:RegisterSettingsPanel(panel, "GoldHook")
end

GH.Events:Subscribe("PLAYER_READY", function()
    SettingsUI:Create()
end)
