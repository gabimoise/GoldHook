local _, GH = ...

local function PrintHelp()
    GH:Print("Available commands (|cff00ff88/gh|r or |cff00ff88/goldhook|r):")
    GH:Print("  |cff00ff88/gh|r - Toggle the Gold/Hour HUD")
    GH:Print("  |cff00ff88/gh analytics|r (or |cff00ff88/gh a|r) - Open Analytics window (Zones, Profit, History)")
    GH:Print("  |cff00ff88/gh craft|r - Open the Crafting Profit table")
    GH:Print("  |cff00ff88/gh export|r - Open the CSV Export tab")
    GH:Print("  |cff00ff88/gh scan|r - Start fast AH scan (while Auction House is open)")
    GH:Print("  |cff00ff88/gh pause|r - Pause / resume the active session")
    GH:Print("  |cff00ff88/gh reset|r - Reset active session (archives current run)")
    GH:Print("  |cff00ff88/gh stats|r - Print lifetime and current zone stats")
    GH:Print("  |cff00ff88/gh price <link|itemID>|r - Check item price and crafting advice")
    GH:Print("  |cff00ff88/gh addrecipe <fishID> <outID> [fishCnt] [yield]|r - Add a custom recipe")
    GH:Print("  |cff00ff88/gh options|r - Open Settings panel")
    GH:Print("  |cff00ff88/gh debug|r - Toggle debug logging")
end

local function PrintStats()
    local stats = GH.DB:GetFlavorStats()
    local m = GH.Session:GetMetrics(5)
    local mapID, zoneName = GH.Compat:GetCurrentZoneInfo()

    GH:Print(string.format(
        "Stats [%s]: %d total casts, %d total catches.",
        GH.Compat.Flavor.name,
        stats.totalCasts or 0,
        stats.totalCatches or 0
    ))
    GH:Print(string.format(
        "Current session: %s | %d catches | Total: %s | %s/h",
        GH:FormatDuration(m.activeSeconds),
        m.catches,
        GH:FormatMoney(m.totalValue, true),
        GH:FormatMoney(m.goldPerHour, false)
    ))

    local zoneKey = (mapID and mapID > 0) and mapID or zoneName
    local z = stats.zones and stats.zones[zoneKey]
    if z and z.total and z.total > 0 then
        GH:Print(string.format("Current zone (%s): %d catches recorded.", z.name or zoneName, z.total))
    end
end

local function HandlePriceQuery(arg)
    if not arg or arg == "" then
        GH:Print("Usage: /gh price <itemLink or itemID>")
        return
    end
    local itemID = tonumber(arg) or GH.Compat:GetItemIDFromLink(arg)
    if not itemID then
        GH:Print("Could not resolve itemID from: " .. tostring(arg))
        return
    end

    local name = select(1, GH.Compat:GetItemNameAndIcon(itemID)) or ("Item #" .. itemID)
    local price, source = GH.Economy:GetItemPrice(itemID, arg)
    GH:Print(string.format(
        "%s - Price: %s (source: %s)",
        name,
        GH:FormatMoney(price, true),
        GH.Economy:GetSourceLabel(source)
    ))

    local advice = GH.Crafting:GetBestAdviceForFish(itemID, arg)
    if advice then
        local verdict = advice.recommendCraft and "|cff40e073CRAFT|r" or "|cffff9966SELL RAW|r"
        GH:Print(string.format(
            "  Advice: %s (%s) -> Net diff/fish: %s (%.1f%%)",
            verdict,
            advice.outputName,
            GH:FormatMoney(advice.netProfitPerFish, true),
            advice.marginPct
        ))
    end
end

local function HandleAddRecipe(rest)
    local a, b, c, d, prof = (rest or ""):match("^(%S+)%s+(%S+)%s*(%S*)%s*(%S*)%s*(%S*)$")
    local fishID = tonumber(a) or GH.Compat:GetItemIDFromLink(a)
    local outID = tonumber(b) or GH.Compat:GetItemIDFromLink(b)
    if not fishID or not outID then
        GH:Print("Usage: /gh addrecipe <fishID> <outputID> [fishCount] [yield] [Cooking|Alchemy]")
        return
    end
    local fishCount = tonumber(c) or 1
    local yield = tonumber(d) or 1
    local profession = (prof and prof ~= "") and prof or "Cooking"

    if GH.Data:AddCustomRecipe(fishID, outID, fishCount, yield, profession) then
        GH:Print(string.format(
            "Custom recipe saved for %s: %dx #%d -> %dx #%d (%s).",
            GH.Compat.Flavor.name,
            fishCount,
            fishID,
            yield,
            outID,
            profession
        ))
        if GH.UI.AnalyticsWindow then
            GH.UI.AnalyticsWindow:RefreshActiveTab()
        end
    end
end

local function SlashHandler(input)
    local trimmed = (input or ""):match("^%s*(.-)%s*$")
    local cmd, rest = trimmed:match("^(%S+)%s*(.*)$")
    cmd = cmd and string.lower(cmd) or ""

    if cmd == "" or cmd == "toggle" then
        GH.UI.SessionHUD:Toggle()
    elseif cmd == "show" then
        GH.UI.SessionHUD:SetShown(true)
    elseif cmd == "hide" then
        GH.UI.SessionHUD:SetShown(false)
    elseif cmd == "analytics" or cmd == "a" or cmd == "ui" then
        GH.UI.AnalyticsWindow:Toggle("zones")
    elseif cmd == "craft" or cmd == "crafting" then
        GH.UI.AnalyticsWindow:Open("crafting")
    elseif cmd == "history" then
        GH.UI.AnalyticsWindow:Open("history")
    elseif cmd == "export" or cmd == "csv" then
        GH.UI.AnalyticsWindow:Open("export")
    elseif cmd == "scan" then
        GH.Scanner:Start()
    elseif cmd == "pause" then
        local paused = GH.Session:TogglePause()
        GH:Print(paused and "Session paused." or "Session resumed.")
    elseif cmd == "reset" then
        GH.Session:Reset()
        GH:Print("Session reset.")
    elseif cmd == "stats" then
        PrintStats()
    elseif cmd == "price" then
        HandlePriceQuery(rest)
    elseif cmd == "addrecipe" then
        HandleAddRecipe(rest)
    elseif cmd == "options" or cmd == "config" or cmd == "settings" then
        GH.Compat:OpenSettingsPanel()
    elseif cmd == "debug" then
        GH.db.settings.debug = not GH.db.settings.debug
        GH:Print("Debug mode: " .. (GH.db.settings.debug and "|cff40e073ON|r" or "|cffff5555OFF|r"))
    else
        PrintHelp()
    end
end

SLASH_GOLDHOOK1 = "/goldhook"
SLASH_GOLDHOOK2 = "/gh"
if SlashCmdList then
    SlashCmdList["GOLDHOOK"] = SlashHandler
end
