local addonName, GH = ...

GH.NAME = addonName or "GoldHook"
GH.VERSION = "0.2.0"
GH.PREFIX = "|cffffd100[GoldHook]|r "

GH.Compat = {}
GH.Events = {}
GH.DB = {}
GH.Data = {}
GH.Economy = {}
GH.Scanner = {}
GH.Crafting = {}
GH.Session = {}
GH.Loot = {}
GH.QoL = {}
GH.Analytics = {}
GH.UI = {}

-- Export global table for macros / inspection
_G.GoldHook = GH

function GH:Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(self.PREFIX .. tostring(msg))
    end
end

function GH:Debug(msg)
    if self.db and self.db.settings and self.db.settings.debug then
        self:Print("|cff88ccff[Debug]|r " .. tostring(msg))
    end
end

--- Formats a copper amount into a clean colored WoW currency string (e.g., "12g 34s 56c").
function GH:FormatMoney(copper, showCopper)
    if not copper or copper == 0 then
        return "|cff9d9d9d0c|r"
    end

    local negative = copper < 0
    local absCopper = math.floor(math.abs(copper) + 0.5)
    local gold = math.floor(absCopper / 10000)
    local silver = math.floor((absCopper % 10000) / 100)
    local remCopper = absCopper % 100

    local parts = {}
    if gold > 0 then
        table.insert(parts, string.format("|cffffd700%dg|r", gold))
    end
    if silver > 0 or gold > 0 then
        table.insert(parts, string.format("|cffc7c7cf%ds|r", silver))
    end
    if showCopper or (gold == 0 and silver == 0) then
        table.insert(parts, string.format("|cffeda55f%dc|r", remCopper))
    end

    local result = table.concat(parts, " ")
    if negative then
        return "|cffff5555-|r" .. result
    end
    return result
end

--- Formats seconds into HH:MM:SS or MM:SS.
function GH:FormatDuration(seconds)
    local total = math.max(0, math.floor(seconds or 0))
    local hours = math.floor(total / 3600)
    local mins = math.floor((total % 3600) / 60)
    local secs = total % 60
    if hours > 0 then
        return string.format("%d:%02d:%02d", hours, mins, secs)
    end
    return string.format("%02d:%02d", mins, secs)
end

--- Safe helper to avoid Patch 12.0+ secret value errors inside instances.
function GH:IsSecret(value)
    if issecretvalue and issecretvalue(value) then
        return true
    end
    return false
end

--- Safe table deep-copy for default settings.
function GH:DeepCopy(src)
    if type(src) ~= "table" then
        return src
    end
    local dst = {}
    for k, v in pairs(src) do
        dst[k] = self:DeepCopy(v)
    end
    return dst
end

--- Fills missing keys in target from defaults without overwriting user values.
function GH:MergeDefaults(target, defaults)
    if type(target) ~= "table" then
        target = {}
    end
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then
                target[k] = self:DeepCopy(v)
            else
                self:MergeDefaults(target[k], v)
            end
        elseif target[k] == nil then
            target[k] = v
        end
    end
    return target
end
