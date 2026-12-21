local _, GH = ...
local Compat = GH.Compat

-- Detect game flavor safely across Retail (Midnight 12.x), WoW: Forever (1.60.x), and Classic.
-- Note: WoW: Forever runs on the Mainline client architecture so WOW_PROJECT_ID == 1.
-- We therefore distinguish Forever from Retail using GetBuildInfo() tocVersion.
function Compat:DetectFlavor(overrideToc)
    local tocVersion = overrideToc
    if not tocVersion and GetBuildInfo then
        local _, _, _, buildToc = GetBuildInfo()
        tocVersion = buildToc
    end
    tocVersion = tonumber(tocVersion) or 120100

    local isRetail = tocVersion >= 120000
    local isForever = tocVersion >= 16000 and tocVersion < 20000
    local isClassic = not isRetail and not isForever

    local name = "Classic"
    if isRetail then
        name = "Retail"
    elseif isForever then
        name = "Forever"
    end

    self.Flavor = {
        toc = tocVersion,
        name = name,
        isRetail = isRetail,
        isForever = isForever,
        isClassic = isClassic,
        usesMainlineEngine = isRetail or isForever,
    }
    return self.Flavor
end

Compat:DetectFlavor()

--- Returns a stable key for scoping cached Auction House prices by economy boundary.
-- Retail: commodities (fish, food, potions) are region-wide.
-- WoW: Forever: mega-server architecture keyed by region + ruleset/realm identifier.
-- Classic: realm + faction economy.
function Compat:GetEconomyKey()
    local region = (GetCurrentRegionName and GetCurrentRegionName()) or "REGION"
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName())
        or (GetRealmName and GetRealmName())
        or "UnknownRealm"
    local faction = (UnitFactionGroup and UnitFactionGroup("player")) or "Neutral"

    if self.Flavor.isRetail then
        return string.format("Retail-%s", region)
    elseif self.Flavor.isForever then
        return string.format("Forever-%s-%s", region, realm)
    else
        return string.format("Classic-%s-%s", realm, faction)
    end
end

function Compat:GetSpellName(spellID)
    if not spellID then
        return nil
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellID)
        if info and info.name then
            return info.name
        end
    end
    if GetSpellInfo then
        local name = GetSpellInfo(spellID)
        return name
    end
    return nil
end

--- Resolves the localized Fishing spell name across all WoW versions.
function Compat:GetFishingSpellName()
    -- 131474 = Unified Retail/Forever Fishing; 7620 = Apprentice Fishing (exists in all DBs)
    local ids = self.Flavor.isClassic and { 7620, 131474 } or { 131474, 7620 }
    for _, id in ipairs(ids) do
        local name = self:GetSpellName(id)
        if name and name ~= "" then
            return name
        end
    end
    return "Fishing"
end

function Compat:GetItemInfo(item)
    if not item then
        return nil
    end
    if C_Item and C_Item.GetItemInfo then
        return C_Item.GetItemInfo(item)
    end
    if GetItemInfo then
        return GetItemInfo(item)
    end
    return nil
end

function Compat:GetItemInfoInstant(item)
    if not item then
        return nil
    end
    if C_Item and C_Item.GetItemInfoInstant then
        return C_Item.GetItemInfoInstant(item)
    end
    if GetItemInfoInstant then
        return GetItemInfoInstant(item)
    end
    return nil
end

function Compat:RequestLoadItemDataByID(itemID)
    if not itemID then
        return
    end
    if C_Item and C_Item.RequestLoadItemDataByID then
        C_Item.RequestLoadItemDataByID(itemID)
    elseif C_Item and C_Item.GetItemInfo then
        C_Item.GetItemInfo(itemID)
    elseif GetItemInfo then
        GetItemInfo(itemID)
    end
end

function Compat:GetItemIDFromLink(itemLink)
    if not itemLink or GH:IsSecret(itemLink) then
        return nil
    end
    if type(itemLink) == "number" then
        return itemLink
    end
    local id = string.match(itemLink, "item:(%d+)")
    if id then
        return tonumber(id)
    end
    local instantID = self:GetItemInfoInstant(itemLink)
    return instantID
end

function Compat:GetVendorPrice(item)
    local _, _, _, _, _, _, _, _, _, _, sellPrice = self:GetItemInfo(item)
    if sellPrice and sellPrice > 0 then
        return sellPrice
    end
    return 0
end

function Compat:GetItemNameAndIcon(item)
    local name, link, quality, _, _, _, _, _, _, icon = self:GetItemInfo(item)
    if name then
        return name, icon, quality, link
    end
    local itemID, _, _, _, instantIcon = self:GetItemInfoInstant(item)
    return nil, instantIcon, nil, nil, itemID
end

function Compat:GetCurrentZoneInfo()
    local mapID = 0
    if C_Map and C_Map.GetBestMapForUnit then
        mapID = C_Map.GetBestMapForUnit("player") or 0
    end

    local zoneName = (GetRealZoneText and GetRealZoneText())
        or (GetZoneText and GetZoneText())
        or "Unknown Zone"
    if zoneName == "" and mapID > 0 and C_Map and C_Map.GetMapInfo then
        local mapInfo = C_Map.GetMapInfo(mapID)
        if mapInfo and mapInfo.name then
            zoneName = mapInfo.name
        end
    end

    local subZone = (GetSubZoneText and GetSubZoneText()) or ""
    if subZone == "" then
        subZone = zoneName
    end

    return mapID, zoneName, subZone
end

function Compat:GetBackdropTemplate()
    if BackdropTemplateMixin then
        return "BackdropTemplate"
    end
    return nil
end

--- Hooks item tooltips safely across Retail/Forever (TooltipDataProcessor) and Classic.
function Compat:HookItemTooltip(callback)
    if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
            if not tooltip or GH:IsSecret(data) then
                return
            end
            local itemID = data and data.id
            local itemLink = data and data.hyperlink
            if not itemID and itemLink then
                itemID = self:GetItemIDFromLink(itemLink)
            end
            if not itemID and tooltip.GetItem then
                local _, link = tooltip:GetItem()
                if link and not GH:IsSecret(link) then
                    itemLink = link
                    itemID = self:GetItemIDFromLink(link)
                end
            end
            if itemID then
                callback(tooltip, itemID, itemLink)
            end
        end)
        return true
    end

    local function onSetItem(tooltip)
        if not tooltip or not tooltip.GetItem then
            return
        end
        local _, itemLink = tooltip:GetItem()
        if not itemLink or GH:IsSecret(itemLink) then
            return
        end
        local itemID = self:GetItemIDFromLink(itemLink)
        if itemID then
            callback(tooltip, itemID, itemLink)
        end
    end

    if GameTooltip and GameTooltip.HookScript then
        GameTooltip:HookScript("OnTooltipSetItem", onSetItem)
    end
    if ItemRefTooltip and ItemRefTooltip.HookScript then
        ItemRefTooltip:HookScript("OnTooltipSetItem", onSetItem)
    end
    return true
end

function Compat:GetCVar(name)
    if C_CVar and C_CVar.GetCVar then
        return C_CVar.GetCVar(name)
    elseif GetCVar then
        return GetCVar(name)
    end
    return nil
end

function Compat:SetCVar(name, value)
    if C_CVar and C_CVar.SetCVar then
        C_CVar.SetCVar(name, tostring(value))
    elseif SetCVar then
        SetCVar(name, tostring(value))
    end
end

function Compat:RegisterSettingsPanel(panel, displayName)
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, displayName)
        Settings.RegisterAddOnCategory(category)
        self.settingsCategoryID = category:GetID()
        return self.settingsCategoryID
    elseif InterfaceOptions_AddCategory then
        panel.name = displayName
        InterfaceOptions_AddCategory(panel)
        self.settingsPanel = panel
        return panel
    end
    return nil
end

function Compat:OpenSettingsPanel()
    if Settings and Settings.OpenToCategory and self.settingsCategoryID then
        Settings.OpenToCategory(self.settingsCategoryID)
    elseif InterfaceOptionsFrame_OpenToCategory and self.settingsPanel then
        InterfaceOptionsFrame_OpenToCategory(self.settingsPanel)
        InterfaceOptionsFrame_OpenToCategory(self.settingsPanel)
    else
        GH:Print("Settings panel is not available on this client.")
    end
end
