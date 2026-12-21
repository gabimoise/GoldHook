local _, GH = ...
local QoL = GH.QoL

QoL.ownerFrame = nil
QoL.castButton = nil
QoL.bindingActive = false
QoL.pendingClear = false
QoL.downTime = 0
QoL.downX = 0
QoL.downY = 0
QoL.downBlocked = false
QoL.armTimer = nil
QoL.disarmTimer = nil
QoL.isSoundBoosted = false
QoL.lastLureWarnTime = 0

local MAX_CLICK_HOLD_SEC = 0.22
local MAX_DRAG_DISTANCE_PX = 12
local ARM_DEFER_DELAY_SEC = 0.02
local LURE_WARN_COOLDOWN_SEC = 45
local FISHING_POLE_SUBCLASS_ID = 20

local INTERACTION_FRAMES = {
    "MailFrame",
    "MerchantFrame",
    "GossipFrame",
    "AuctionHouseFrame",
    "AuctionFrame",
    "BankFrame",
    "GuildBankFrame",
    "QuestFrame",
    "LootFrame",
    "TradeFrame",
    "ClassTrainerFrame",
    "SpellBookFrame",
    "ProfessionsFrame",
    "SettingsPanel",
}

function QoL:Initialize()
    if not CreateFrame or self.castButton then
        return
    end

    self.ownerFrame = CreateFrame("Frame", "GoldHookBindingOwner", UIParent)

    local btn = CreateFrame("Button", "GoldHookCastButton", UIParent, "SecureActionButtonTemplate")
    btn:SetSize(1, 1)
    btn:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
    -- Use RightButtonUp so the 2nd right-click completes both Down and Up cleanly on this button
    -- without leaking an unpaired MouseDown/MouseUp to TURNORACTION.
    btn:RegisterForClicks("RightButtonUp")
    btn:SetAttribute("type", "macro")
    self:RefreshCastMacro(btn)

    btn:SetScript("PostClick", function()
        self:DisarmBinding()
    end)

    self.castButton = btn
    self:HookWorldFrame()
    self:RestoreSoundIfCrashed()
end

function QoL:RefreshCastMacro(btn)
    local target = btn or self.castButton
    if not target or (InCombatLockdown and InCombatLockdown()) then
        return
    end
    local spellName = GH.Compat:GetFishingSpellName()
    target:SetAttribute("macrotext", "/cast [nocombat] " .. spellName)
end

function QoL:HasBlockingUIFrameOpen()
    for i = 1, #INTERACTION_FRAMES do
        local f = _G[INTERACTION_FRAMES[i]]
        if f and f.IsShown and f:IsShown() then
            return true
        end
    end
    return false
end

--- Returns true if the cursor is hovering a unit or non-pool world object (e.g. Mailbox, Herb, Bobber, NPC).
function QoL:IsHoveringInteractableWorldTarget()
    if UnitExists and UnitExists("mouseover") then
        return true
    end
    if GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown() then
        local titleLine = _G["GameTooltipTextLeft1"]
        local text = titleLine and titleLine.GetText and titleLine:GetText()
        if text and not GH:IsSecret(text) and text ~= "" then
            -- Allow double-clicking on fishing schools/pools, but never on Mailboxes, Bobbers, Chests, etc.
            if GH.Loot and GH.Loot.IsPoolName and GH.Loot:IsPoolName(text) then
                return false
            end
            return true
        end
    end
    return false
end

function QoL:CanArmDoubleClick()
    if not GH.db or not GH.db.settings or not GH.db.settings.doubleClickCast then
        return false
    end
    if GH.db.settings.doubleClickRequirePole and not self:HasFishingPoleEquipped() then
        return false
    end
    if InCombatLockdown and InCombatLockdown() then
        return false
    end
    if IsMouselooking and IsMouselooking() then
        return false
    end
    if IsMounted and IsMounted() then
        return false
    end
    if IsFlying and IsFlying() then
        return false
    end
    if IsFalling and IsFalling() then
        return false
    end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
        return false
    end
    if IsStealthed and IsStealthed() then
        return false
    end
    if self:HasBlockingUIFrameOpen() then
        return false
    end
    return true
end

function QoL:CancelPendingArm()
    if self.armTimer and self.armTimer.Cancel then
        self.armTimer:Cancel()
    end
    self.armTimer = nil
end

--- Defers arming until the next frame so Click 1's TURNORACTION MouseUp finishes cleanly
--- (preventing stuck clicks on Mailboxes, world objects, and camera turns).
function QoL:ScheduleArmBinding()
    self:CancelPendingArm()
    if C_Timer and C_Timer.NewTimer then
        self.armTimer = C_Timer.NewTimer(ARM_DEFER_DELAY_SEC, function()
            self.armTimer = nil
            if not self.bindingActive and self:CanArmDoubleClick() and not self:IsHoveringInteractableWorldTarget() then
                self:ArmBinding()
            end
        end)
    else
        if not self.bindingActive and self:CanArmDoubleClick() and not self:IsHoveringInteractableWorldTarget() then
            self:ArmBinding()
        end
    end
end

function QoL:ArmBinding()
    if not self.ownerFrame or not self.castButton then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        return
    end

    self:RefreshCastMacro()

    local window = (GH.db and GH.db.settings and GH.db.settings.doubleClickWindow) or 0.35
    SetOverrideBindingClick(self.ownerFrame, true, "BUTTON2", "GoldHookCastButton", "RightButton")
    self.bindingActive = true
    self.pendingClear = false

    if self.disarmTimer and self.disarmTimer.Cancel then
        self.disarmTimer:Cancel()
    end
    if C_Timer and C_Timer.NewTimer then
        self.disarmTimer = C_Timer.NewTimer(window, function()
            self:DisarmBinding()
        end)
    end
end

function QoL:DisarmBinding()
    self:CancelPendingArm()
    if self.disarmTimer and self.disarmTimer.Cancel then
        self.disarmTimer:Cancel()
        self.disarmTimer = nil
    end
    if not self.bindingActive or not self.ownerFrame then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        self.pendingClear = true
        return
    end
    ClearOverrideBindings(self.ownerFrame)
    self.bindingActive = false
    self.pendingClear = false
end

function QoL:HookWorldFrame()
    if not WorldFrame or not WorldFrame.HookScript then
        return
    end

    WorldFrame:HookScript("OnMouseDown", function(_, button)
        if button ~= "RightButton" then
            return
        end
        self.downTime = GetTime and GetTime() or 0
        if GetCursorPosition then
            self.downX, self.downY = GetCursorPosition()
        end
        self.downBlocked = self:IsHoveringInteractableWorldTarget() or not self:CanArmDoubleClick()
    end)

    WorldFrame:HookScript("OnMouseUp", function(_, button)
        if button ~= "RightButton" then
            return
        end
        if self.bindingActive or self.downBlocked or not self:CanArmDoubleClick() then
            return
        end

        local now = GetTime and GetTime() or 0
        if (now - self.downTime) > MAX_CLICK_HOLD_SEC then
            return
        end

        if GetCursorPosition then
            local upX, upY = GetCursorPosition()
            local dx = math.abs(upX - self.downX)
            local dy = math.abs(upY - self.downY)
            if dx > MAX_DRAG_DISTANCE_PX or dy > MAX_DRAG_DISTANCE_PX then
                return
            end
        end

        if self:IsHoveringInteractableWorldTarget() then
            return
        end

        self:ScheduleArmBinding()
    end)
end

-- ============================================================================
-- Optional Audio Boost During Fishing Channel (Crash/DC Safe via SavedVariables)
-- ============================================================================
function QoL:ApplySoundBoost()
    if self.isSoundBoosted or not GH.db or not GH.db.settings or not GH.db.settings.soundBoost then
        return
    end

    if not GH.db.soundBackup then
        GH.db.soundBackup = {
            sfx = GH.Compat:GetCVar("Sound_SFXVolume"),
            ambience = GH.Compat:GetCVar("Sound_AmbienceVolume"),
            music = GH.Compat:GetCVar("Sound_MusicVolume"),
        }
    end

    local boostSFX = GH.db.settings.soundBoostSFX or 1.0
    local quietOther = GH.db.settings.soundBoostOther or 0.15

    GH.Compat:SetCVar("Sound_SFXVolume", boostSFX)
    GH.Compat:SetCVar("Sound_AmbienceVolume", quietOther)
    GH.Compat:SetCVar("Sound_MusicVolume", quietOther)
    self.isSoundBoosted = true
end

function QoL:RestoreSoundBoost()
    if not GH.db or not GH.db.soundBackup then
        self.isSoundBoosted = false
        return
    end
    local b = GH.db.soundBackup
    if b.sfx then
        GH.Compat:SetCVar("Sound_SFXVolume", b.sfx)
    end
    if b.ambience then
        GH.Compat:SetCVar("Sound_AmbienceVolume", b.ambience)
    end
    if b.music then
        GH.Compat:SetCVar("Sound_MusicVolume", b.music)
    end
    GH.db.soundBackup = nil
    self.isSoundBoosted = false
end

function QoL:RestoreSoundIfCrashed()
    if GH.db and GH.db.soundBackup then
        self:RestoreSoundBoost()
        GH:Debug("Restored audio volume from a previously interrupted session.")
    end
end

-- ============================================================================
-- Fishing Pole & Lure Expiration Alerts + SoftTarget Interact Helper
-- ============================================================================
function QoL:HasFishingPoleEquipped()
    if not GetInventoryItemID then
        return false
    end
    local mainHandID = GetInventoryItemID("player", 16)
    if not mainHandID then
        return false
    end
    local _, _, _, _, _, classID, subClassID = GH.Compat:GetItemInfoInstant(mainHandID)
    -- Class 2 = Weapon, SubClass 20 = Fishing Pole across Retail, Forever, and Classic
    return (classID == 2 and subClassID == FISHING_POLE_SUBCLASS_ID)
end

function QoL:GetLureStatus()
    local hasPole = self:HasFishingPoleEquipped()
    if not hasPole then
        return {
            hasPole = false,
            hasLure = false,
            remainingSec = 0,
        }
    end
    if not GetWeaponEnchantInfo then
        return {
            hasPole = true,
            hasLure = false,
            remainingSec = 0,
        }
    end
    local hasMainHandEnchant, mainHandExpiration = GetWeaponEnchantInfo()
    local remainingSec = (hasMainHandEnchant and mainHandExpiration and mainHandExpiration > 0)
        and math.floor(mainHandExpiration / 1000)
        or 0
    return {
        hasPole = true,
        hasLure = hasMainHandEnchant and remainingSec > 0,
        remainingSec = remainingSec,
    }
end

function QoL:CheckLureOnCast()
    if not GH.db or not GH.db.settings or not GH.db.settings.lureAlert then
        return
    end
    local status = self:GetLureStatus()
    GH.Events:Emit("LURE_STATUS_CHANGED", status)
    if not status.hasPole then
        return
    end

    local threshold = GH.db.settings.lureAlertThreshold or 60
    local needsWarn = (not status.hasLure) or (status.remainingSec <= threshold)
    if not needsWarn then
        return
    end

    local now = (GetTime and GetTime()) or (os and os.time and os.time()) or 0
    if (now - self.lastLureWarnTime) < LURE_WARN_COOLDOWN_SEC then
        return
    end
    self.lastLureWarnTime = now

    if not status.hasLure then
        GH:Print("|cffffaa33[Lure]|r Your equipped fishing pole has no active lure!")
    else
        GH:Print(string.format("|cffffaa33[Lure]|r Your fishing pole lure expires in %ds!", status.remainingSec))
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.ALARM_CLOCK_WARNING_3 then
        pcall(PlaySound, SOUNDKIT.ALARM_CLOCK_WARNING_3)
    end
end

function QoL:IsSoftTargetEnabled()
    local val = GH.Compat:GetCVar("SoftTargetInteract")
    return val ~= nil and val ~= "0" and val ~= ""
end

function QoL:SetSoftTargetEnabled(enabled)
    -- 3 = SoftTargetInteract always enabled (modern Retail / Forever / Classic)
    GH.Compat:SetCVar("SoftTargetInteract", enabled and "3" or "0")
end

GH.Events:Subscribe("PLAYER_READY", function()
    QoL:Initialize()
end)

GH.Events:Subscribe("FISHING_CAST_STARTED", function()
    QoL:ApplySoundBoost()
    QoL:CheckLureOnCast()
end)

GH.Events:Register("UNIT_SPELLCAST_CHANNEL_STOP", function(_, _, unit)
    if unit == "player" then
        QoL:RestoreSoundBoost()
    end
end)

GH.Events:Register("UNIT_SPELLCAST_INTERRUPTED", function(_, _, unit)
    if unit == "player" then
        QoL:RestoreSoundBoost()
    end
end)

GH.Events:Register("PLAYER_LOGOUT", function()
    QoL:RestoreSoundBoost()
end)

GH.Events:Register("PLAYER_REGEN_DISABLED", function()
    QoL:CancelPendingArm()
    if QoL.bindingActive then
        QoL.pendingClear = true
    end
end)

GH.Events:Register("PLAYER_REGEN_ENABLED", function()
    if QoL.pendingClear or QoL.bindingActive then
        QoL:DisarmBinding()
    end
end)

-- Immediately cancel/clear any armed double-click binding whenever a world interaction window opens
local interactionEvents = {
    "MAIL_SHOW",
    "MERCHANT_SHOW",
    "GOSSIP_SHOW",
    "AUCTION_HOUSE_SHOW",
    "BANKFRAME_OPENED",
    "QUEST_DETAIL",
    "LOOT_OPENED",
    "PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
}

for i = 1, #interactionEvents do
    GH.Events:Register(interactionEvents[i], function()
        QoL:DisarmBinding()
    end)
end
