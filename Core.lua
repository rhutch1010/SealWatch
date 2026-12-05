local addonName, SW = ...
local L = SW.L

local _, PLAYER_CLASS = UnitClass("player")
local IS_PALADIN = (PLAYER_CLASS == "PALADIN")
SW.IS_PALADIN = IS_PALADIN

local DEFAULT_SEAL_DURATION = 30
local ECHO_DURATION = 15
local MAINHAND_SLOT = 16
local MAINHAND_SWING_TYPE = (Enum and Enum.PlayerSwingType and Enum.PlayerSwingType.MainHand) or 0
local SWING_CORRELATION_WINDOW = 0.85
local MAX_DEBUG_LINES = 200

SW.unlocked = false
SW.testMode = nil -- nil | "active" | "noseal"
SW.inCombat = false
SW.isAutoAttacking = false
SW.lastEchoStacks = 0

-- Event-driven Seal & Unsealed Wrath Echo state
SW.trackedSeal = nil
SW.trackedEcho = nil
SW.sealDurations = {}
SW.echoIconCache = {}
SW.sealExpireTimer = nil
SW.echoExpireTimer = nil

-- Swing tracking state (Forever C_SwingTimer / PLAYER_SWING)
SW.hasSeenPlayerSwing = false
SW.lastSwingDuration = nil
SW.cachedAttackSpeed = 2.5
SW.lastSwingCountedTime = 0
SW.unsealedSwingTime = 0
SW.lastSwingSnapshot = nil -- { time, hadEcho, echoCopy } for miss/dodge/parry rollback

-- Ring buffer of recent combat events for /seal debug diagnostics
SW.recentEvents = {}
local function RecordEvent(msg)
    SW.recentEvents[#SW.recentEvents + 1] = string.format("[%.1f] %s", GetTime() % 1000, msg)
    if #SW.recentEvents > 25 then
        table.remove(SW.recentEvents, 1)
    end
end

local function SafeStr(val)
    if SW.IsSecret(val) then
        return "<secret>"
    end
    local ok, s = pcall(tostring, val)
    return ok and s or "<err>"
end

local function AreAurasRestricted()
    if C_Secrets and C_Secrets.ShouldAurasBeSecret then
        local ok, secret = pcall(C_Secrets.ShouldAurasBeSecret)
        if ok and secret then
            return true
        end
    end
    if C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive and Enum and Enum.AddOnRestrictionType then
        local restrictTypes = {
            Enum.AddOnRestrictionType.Combat,
            Enum.AddOnRestrictionType.Encounter,
            Enum.AddOnRestrictionType.ChallengeMode,
            Enum.AddOnRestrictionType.PvPMatch,
        }
        for _, rType in ipairs(restrictTypes) do
            if rType ~= nil then
                local ok, active = pcall(C_RestrictedActions.IsAddOnRestrictionActive, rType)
                if ok and active then
                    return true
                end
            end
        end
    end
    return SW.inCombat or InCombatLockdown() or UnitAffectingCombat("player") or false
end

local function GetSpellNameAndIcon(spellID)
    if not spellID or SW.IsSecret(spellID) then
        return nil, nil
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellID)
        if info then
            return info.name, info.iconID
        end
    elseif GetSpellInfo then
        local name, _, icon = GetSpellInfo(spellID)
        return name, icon
    end
    return nil, nil
end

local function GetSpellIcon(spellID)
    if not spellID or SW.IsSecret(spellID) then
        return nil
    end
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, tex = pcall(C_Spell.GetSpellTexture, spellID)
        if ok and tex and not SW.IsSecret(tex) then
            return tex
        end
    end
    local _, icon = GetSpellNameAndIcon(spellID)
    return icon
end

local function UpdateCachedAttackSpeed()
    if not UnitAttackSpeed then
        return SW.cachedAttackSpeed
    end
    local ok, mainSpeed = pcall(UnitAttackSpeed, "player")
    if ok and mainSpeed and not SW.IsSecret(mainSpeed) and type(mainSpeed) == "number" and mainSpeed > 0 then
        SW.cachedAttackSpeed = mainSpeed
    end
    return SW.cachedAttackSpeed
end

local function GetEffectiveSwingDuration()
    if SW.lastSwingDuration and not SW.IsSecret(SW.lastSwingDuration) and SW.lastSwingDuration > 0 then
        return SW.lastSwingDuration
    end
    return UpdateCachedAttackSpeed()
end

-- Canonical Seal key resolution (Spell ID first so non-English clients work cleanly)
local function ResolveSealKey(spellID, name)
    if spellID and not SW.IsSecret(spellID) and SW.SEAL_SPELL_TO_KEY[spellID] then
        return SW.SEAL_SPELL_TO_KEY[spellID]
    end
    if name and not SW.IsSecret(name) and type(name) == "string" then
        if SW.SEAL_NAME_TO_KEY[name] then
            local key = SW.SEAL_NAME_TO_KEY[name]
            if spellID and not SW.IsSecret(spellID) and type(spellID) == "number" then
                SW.SEAL_SPELL_TO_KEY[spellID] = key
            end
            return key
        end
        local suffix = name:match("^Seal of the (.+)$") or name:match("^Seal of (.+)$")
        if suffix then
            local key = suffix:upper()
            if spellID and not SW.IsSecret(spellID) and type(spellID) == "number" then
                SW.SEAL_SPELL_TO_KEY[spellID] = key
            end
            return key
        end
    end
    return nil
end

local function ResolveEchoKey(spellID, name)
    if spellID and not SW.IsSecret(spellID) and SW.ECHO_SPELL_TO_KEY[spellID] then
        return SW.ECHO_SPELL_TO_KEY[spellID]
    end
    if name and not SW.IsSecret(name) and type(name) == "string" then
        if SW.ECHO_NAME_TO_KEY[name] then
            local key = SW.ECHO_NAME_TO_KEY[name]
            if spellID and not SW.IsSecret(spellID) and type(spellID) == "number" then
                SW.ECHO_SPELL_TO_KEY[spellID] = key
                if not SW.KEY_TO_ECHO_SPELL_ID[key] then
                    SW.KEY_TO_ECHO_SPELL_ID[key] = spellID
                end
            end
            return key
        end
        local suffix = name:match("^Echo of the (.+)$") or name:match("^Echo of (.+)$")
        if suffix then
            local key = suffix:upper()
            if spellID and not SW.IsSecret(spellID) and type(spellID) == "number" then
                SW.ECHO_SPELL_TO_KEY[spellID] = key
                if not SW.KEY_TO_ECHO_SPELL_ID[key] then
                    SW.KEY_TO_ECHO_SPELL_ID[key] = spellID
                end
            end
            return key
        end
    end
    return nil
end

local function GetEchoIconForKey(key, fallbackIcon)
    if key and SW.echoIconCache[key] then
        return SW.echoIconCache[key]
    end
    local echoSpellID = key and SW.KEY_TO_ECHO_SPELL_ID[key] or nil
    if echoSpellID then
        local tex = GetSpellIcon(echoSpellID)
        if tex then
            SW.echoIconCache[key] = tex
            return tex
        end
    end
    return fallbackIcon or SW.TEXTURES.PREVIEW_ECHO
end

-- Pre-learn any Paladin Seal Spell IDs (checking both spellID and actionID per SpellBookDocumentation.lua)
local function LearnSealsFromSpellBook()
    if not C_SpellBook or not C_SpellBook.GetNumSpellBookSkillLines then
        return
    end
    local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
    local numLines = C_SpellBook.GetNumSpellBookSkillLines()
    for line = 1, numLines do
        local lineInfo = C_SpellBook.GetSpellBookSkillLineInfo(line)
        if lineInfo and lineInfo.itemIndexOffset and lineInfo.numSpellBookItems then
            for i = lineInfo.itemIndexOffset + 1, lineInfo.itemIndexOffset + lineInfo.numSpellBookItems do
                local itemInfo = C_SpellBook.GetSpellBookItemInfo(i, bank)
                if itemInfo then
                    local id = itemInfo.spellID or itemInfo.actionID
                    if id then
                        ResolveSealKey(id, itemInfo.name)
                    end
                end
            end
        end
    end
end

local function ClearTrackedSeal()
    SW.trackedSeal = nil
    if SW.sealExpireTimer then
        SW.sealExpireTimer:Cancel()
        SW.sealExpireTimer = nil
    end
end

local function ClearTrackedEcho()
    SW.trackedEcho = nil
    SW.lastEchoStacks = 0
    if SW.echoExpireTimer then
        SW.echoExpireTimer:Cancel()
        SW.echoExpireTimer = nil
    end
end

local function ScheduleSealExpirationTimer(expirationTime)
    if SW.sealExpireTimer then
        SW.sealExpireTimer:Cancel()
        SW.sealExpireTimer = nil
    end
    if not expirationTime or SW.IsSecret(expirationTime) or type(expirationTime) ~= "number" then
        return
    end
    local remaining = expirationTime - GetTime()
    if remaining > 0 and C_Timer and C_Timer.NewTimer then
        SW.sealExpireTimer = C_Timer.NewTimer(remaining + 0.1, function()
            SW.sealExpireTimer = nil
            SW.UpdateDisplay()
        end)
    end
end

local function ScheduleEchoExpirationTimer(expirationTime)
    if SW.echoExpireTimer then
        SW.echoExpireTimer:Cancel()
        SW.echoExpireTimer = nil
    end
    if not expirationTime or SW.IsSecret(expirationTime) or type(expirationTime) ~= "number" then
        return
    end
    local remaining = expirationTime - GetTime()
    if remaining > 0 and C_Timer and C_Timer.NewTimer then
        SW.echoExpireTimer = C_Timer.NewTimer(remaining + 0.1, function()
            SW.echoExpireTimer = nil
            SW.UpdateDisplay()
        end)
    end
end

local function GetActiveTrackedSeal()
    local ts = SW.trackedSeal
    if not ts then
        return nil
    end
    if ts.expirationTime and GetTime() >= ts.expirationTime then
        ClearTrackedSeal()
        return nil
    end
    return ts
end

local function GetActiveTrackedEcho()
    local te = SW.trackedEcho
    if not te then
        return nil
    end
    if te.expirationTime and GetTime() >= te.expirationTime then
        ClearTrackedEcho()
        return nil
    end
    return te
end

local function PlayMaxStacksSound()
    local soundID = (SOUNDKIT and SOUNDKIT.UI_POWER_AURA_GENERIC) or 23287
    if C_Sound and C_Sound.PlaySound then
        pcall(C_Sound.PlaySound, soundID)
    elseif PlaySound then
        pcall(PlaySound, soundID)
    end
end

local function CopyEchoState(te)
    if not te then
        return nil
    end
    return {
        name = te.name,
        sealKey = te.sealKey,
        icon = te.icon,
        applications = te.applications,
        duration = te.duration,
        expirationTime = te.expirationTime,
    }
end

-- Apply one landed main-hand melee swing toward Unsealed Wrath Echo stacks
local function ProcessMeleeSwing(now, sourceTag)
    local seal = GetActiveTrackedSeal()
    if not seal then
        SW.unsealedSwingTime = now
        return
    end

    SW.unsealedSwingTime = 0
    SW.lastSwingCountedTime = now

    local echo = GetActiveTrackedEcho()
    -- Save pre-swing snapshot so a MISS/DODGE/PARRY from UNIT_COMBAT can cleanly roll it back
    SW.lastSwingSnapshot = {
        time = now,
        echoCopy = CopyEchoState(echo),
    }

    local activeKey = seal.sealKey

    if echo and echo.sealKey and activeKey and echo.sealKey ~= activeKey then
        RecordEvent("ECHO_CONSUME(" .. sourceTag .. ") " .. SafeStr(echo.sealKey) .. " x" .. tostring(echo.applications) .. " via " .. SafeStr(activeKey))
        ClearTrackedEcho()
    elseif echo then
        local newStacks = math.min(SW.MAX_ECHO_STACKS, (echo.applications or 1) + 1)
        echo.applications = newStacks
        echo.duration = ECHO_DURATION
        echo.expirationTime = now + ECHO_DURATION
        RecordEvent("ECHO_STACK(" .. sourceTag .. ") " .. SafeStr(echo.sealKey) .. " -> " .. tostring(newStacks))
        ScheduleEchoExpirationTimer(echo.expirationTime)
    else
        local expTime = now + ECHO_DURATION
        SW.trackedEcho = {
            name = activeKey or "ECHO",
            sealKey = activeKey,
            icon = GetEchoIconForKey(activeKey, seal.icon),
            applications = 1,
            duration = ECHO_DURATION,
            expirationTime = expTime,
        }
        RecordEvent("ECHO_START(" .. sourceTag .. ") " .. SafeStr(activeKey) .. " -> 1")
        ScheduleEchoExpirationTimer(expTime)
    end

    SW.UpdateDisplay()
end

-- Roll back the most recent swing if UNIT_COMBAT reports MISS/DODGE/PARRY/IMMUNE/BLOCK
local function RollbackAvoidedSwing(actionName)
    local snap = SW.lastSwingSnapshot
    if not snap then
        return
    end
    if (GetTime() - snap.time) > SWING_CORRELATION_WINDOW then
        SW.lastSwingSnapshot = nil
        return
    end

    SW.lastSwingSnapshot = nil
    if snap.echoCopy then
        SW.trackedEcho = snap.echoCopy
        SW.lastEchoStacks = snap.echoCopy.applications or 1
        ScheduleEchoExpirationTimer(snap.echoCopy.expirationTime)
    else
        ClearTrackedEcho()
    end
    RecordEvent("SWING_ROLLBACK(" .. SafeStr(actionName) .. ")")
    SW.UpdateDisplay()
end

local function OnSealCast(spellID)
    if not spellID or SW.IsSecret(spellID) then
        return
    end
    local name, icon = GetSpellNameAndIcon(spellID)
    local key = ResolveSealKey(spellID, name)
    if not key then
        return
    end

    local now = GetTime()
    local dur = SW.sealDurations[spellID] or DEFAULT_SEAL_DURATION
    local expTime = now + dur

    SW.trackedSeal = {
        spellId = spellID,
        name = name or key,
        sealKey = key,
        icon = icon or SW.TEXTURES.NO_SEAL,
        duration = dur,
        expirationTime = expTime,
    }

    RecordEvent("SEAL_CAST " .. key .. " (ID:" .. SafeStr(spellID) .. ")")
    ScheduleSealExpirationTimer(expTime)

    -- Handle client event-order race where PLAYER_SWING fires ~0.1s before UNIT_SPELLCAST_SUCCEEDED
    if SW.unsealedSwingTime > 0 and (now - SW.unsealedSwingTime) <= 0.30 then
        ProcessMeleeSwing(now, "CAST_RACE")
        return
    end

    SW.UpdateDisplay()
end

-- Direct local player main-hand swing from Forever's PLAYER_SWING event (zero lag, player-only)
local function OnPlayerSwing(swingDuration, swingType)
    if swingType ~= MAINHAND_SWING_TYPE then
        return
    end
    SW.hasSeenPlayerSwing = true
    if swingDuration and not SW.IsSecret(swingDuration) and type(swingDuration) == "number" and swingDuration > 0 then
        SW.lastSwingDuration = swingDuration
    end
    RecordEvent(string.format("PLAYER_SWING dur=%.2fs", SW.lastSwingDuration or 0))
    ProcessMeleeSwing(GetTime(), "SWING")
end

-- Fallback ONLY if PLAYER_SWING is unavailable on a given build
local function OnFallbackMeleeHitTarget()
    if SW.hasSeenPlayerSwing then
        return
    end
    if not SW.isAutoAttacking then
        return
    end
    local now = GetTime()
    local minGap = GetEffectiveSwingDuration() * 0.72
    if (now - SW.lastSwingCountedTime) < minGap then
        return
    end
    ProcessMeleeSwing(now, "COMBAT_FB")
end

-- Returns (ok, auraData); propagates failure so callers never confuse blocked access with 0 buffs
local function SafeGetAuraByIndex(index)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
        return false, nil
    end
    local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
    if not ok then
        return false, nil
    end
    return true, aura
end

-- Sync ground-truth Seal and Echo buffs from C_UnitAuras ONLY when auras are genuinely unrestricted
local function SyncUnrestrictedAuras()
    if AreAurasRestricted() then
        return nil, nil
    end

    local sealAura = nil
    local sealKey = nil
    local echoAura = nil
    local echoKey = nil

    for i = 1, 60 do
        local ok, aura = SafeGetAuraByIndex(i)
        if not ok then
            -- Aura access blocked (e.g., encounter/PvP restriction active): preserve tracked state
            return nil, nil
        end
        if not aura then
            break
        end
        if not SW.IsSecret(aura) then
            if not sealAura then
                local sKey = ResolveSealKey(aura.spellId, aura.name)
                if sKey then
                    sealAura = aura
                    sealKey = sKey
                end
            end
            local eKey = ResolveEchoKey(aura.spellId, aura.name)
            if eKey then
                if not echoAura then
                    echoAura = aura
                    echoKey = eKey
                else
                    local curApps = (not SW.IsSecret(echoAura.applications) and echoAura.applications) or 0
                    local newApps = (not SW.IsSecret(aura.applications) and aura.applications) or 0
                    if newApps > curApps then
                        echoAura = aura
                        echoKey = eKey
                    end
                end
            end
        end
    end

    -- Sync trackedSeal with exact live buff
    if sealAura then
        local sid = (not SW.IsSecret(sealAura.spellId)) and sealAura.spellId or nil
        local sname = (not SW.IsSecret(sealAura.name)) and sealAura.name or nil
        local dur = (not SW.IsSecret(sealAura.duration) and type(sealAura.duration) == "number" and sealAura.duration > 0) and sealAura.duration or DEFAULT_SEAL_DURATION
        local exp = (not SW.IsSecret(sealAura.expirationTime) and type(sealAura.expirationTime) == "number" and sealAura.expirationTime > 0) and sealAura.expirationTime or (GetTime() + dur)
        local icon = (not SW.IsSecret(sealAura.icon)) and sealAura.icon or SW.TEXTURES.NO_SEAL

        if sid and dur then
            SW.sealDurations[sid] = dur
        end
        SW.trackedSeal = {
            spellId = sid,
            name = sname or sealKey,
            sealKey = sealKey,
            icon = icon,
            duration = dur,
            expirationTime = exp,
        }
        ScheduleSealExpirationTimer(exp)
    else
        ClearTrackedSeal()
    end

    -- Sync trackedEcho with exact live buff (carries accurate stacks/duration into the next pull)
    if echoAura then
        local ename = (not SW.IsSecret(echoAura.name)) and echoAura.name or nil
        local dur = (not SW.IsSecret(echoAura.duration) and type(echoAura.duration) == "number" and echoAura.duration > 0) and echoAura.duration or ECHO_DURATION
        local exp = (not SW.IsSecret(echoAura.expirationTime) and type(echoAura.expirationTime) == "number" and echoAura.expirationTime > 0) and echoAura.expirationTime or (GetTime() + dur)
        local icon = (not SW.IsSecret(echoAura.icon)) and echoAura.icon or GetEchoIconForKey(echoKey)
        local apps = (not SW.IsSecret(echoAura.applications) and type(echoAura.applications) == "number" and echoAura.applications > 0) and echoAura.applications or 1

        if echoKey and icon then
            SW.echoIconCache[echoKey] = icon
        end
        SW.trackedEcho = {
            name = ename or echoKey,
            sealKey = echoKey,
            icon = icon,
            applications = apps,
            duration = dur,
            expirationTime = exp,
        }
        SW.lastEchoStacks = apps
        ScheduleEchoExpirationTimer(exp)
    else
        ClearTrackedEcho()
    end

    return sealAura, echoAura
end

local function RenderSealActive(aura)
    local f = SW.sealFrame
    f.icon:SetDesaturated(false)
    f.icon:SetVertexColor(1, 1, 1, 1)

    if aura.icon and not SW.IsSecret(aura.icon) then
        f.icon:SetTexture(aura.icon)
    else
        f.icon:SetTexture(SW.TEXTURES.NO_SEAL)
    end

    f.alertText:Hide()
    f.stackText:Hide()
    f.redGlow:SetActive(false)
    f.goldGlow:SetActive(false)
    SW.ApplyAuraCooldown(f.cooldown, aura)
    f:Show()
end

local function RenderNoSealWarning()
    local f = SW.sealFrame
    f.icon:SetTexture(SW.TEXTURES.NO_SEAL)
    f.icon:SetDesaturated(true)
    f.icon:SetVertexColor(1, 0.35, 0.35, 0.9)
    SW.ClearAuraCooldown(f.cooldown)
    f.stackText:Hide()
    f.alertText:SetText(L.ALERT_NO_SEAL)
    f.alertText:Show()
    f.goldGlow:SetActive(false)
    f.redGlow:SetActive(true)
    f:Show()
end

local function RenderEchoActive(aura, isPreview)
    local f = SW.echoFrame
    f.icon:SetDesaturated(false)
    f.icon:SetVertexColor(1, 1, 1, 1)

    if aura.icon and not SW.IsSecret(aura.icon) then
        f.icon:SetTexture(aura.icon)
    else
        f.icon:SetTexture(SW.TEXTURES.PREVIEW_ECHO)
    end

    f.alertText:Hide()
    f.redGlow:SetActive(false)
    SW.ApplyAuraCooldown(f.cooldown, aura)

    local apps = aura.applications
    local count = (not SW.IsSecret(apps) and type(apps) == "number" and apps > 0) and apps or 1
    local isMax = (count >= SW.MAX_ECHO_STACKS)

    -- Keep icon center clear for the duration countdown; show 3 glowing pip bars below
    f.stackText:Hide()
    if f.pipBar then
        f.pipBar:SetStacks(count, isMax)
        f.pipBar:Show()
    end

    local shouldGlow = false
    if isMax then
        shouldGlow = SW.db.glowAtMaxStacks
        if not isPreview and SW.db.soundAtMaxStacks and SW.lastEchoStacks < SW.MAX_ECHO_STACKS and SW.inCombat then
            PlayMaxStacksSound()
        end
    end

    if not isPreview then
        SW.lastEchoStacks = count
    end

    f.goldGlow:SetActive(shouldGlow)
    f:Show()
end

local function RenderPreview(mode)
    local now = GetTime()
    if mode == "noseal" then
        RenderNoSealWarning()
        SW.echoFrame.goldGlow:SetActive(false)
        SW.echoFrame:Hide()
        return
    end

    local fakeSeal = {
        icon = SW.TEXTURES.PREVIEW_SEAL,
        duration = DEFAULT_SEAL_DURATION,
        expirationTime = now + 22,
    }
    local fakeEcho = {
        icon = SW.TEXTURES.PREVIEW_ECHO,
        duration = ECHO_DURATION,
        expirationTime = now + 11,
        applications = SW.MAX_ECHO_STACKS,
    }

    RenderSealActive(fakeSeal)
    RenderEchoActive(fakeEcho, true)
end

local lastErrorMsg = nil

local function UpdateDisplayInternal()
    if not SW.sealFrame or not SW.echoFrame then
        return
    end

    if not IS_PALADIN then
        SW.sealFrame:Hide()
        SW.echoFrame:Hide()
        return
    end

    if SW.unlocked then
        RenderPreview("active")
        return
    end

    if SW.testMode then
        RenderPreview(SW.testMode)
        return
    end

    local inCombat = SW.inCombat or InCombatLockdown() or UnitAffectingCombat("player")
    local isDead = UnitIsDeadOrGhost("player")

    if isDead then
        ClearTrackedSeal()
        ClearTrackedEcho()
        SW.sealFrame.redGlow:SetActive(false)
        SW.sealFrame.goldGlow:SetActive(false)
        SW.sealFrame:Hide()
        SW.echoFrame.goldGlow:SetActive(false)
        SW.echoFrame:Hide()
        return
    end

    local liveSeal, liveEcho = nil, nil
    if not AreAurasRestricted() then
        liveSeal, liveEcho = SyncUnrestrictedAuras()
        UpdateCachedAttackSpeed()
    end

    if SW.db.onlyInCombat and not inCombat then
        SW.sealFrame.redGlow:SetActive(false)
        SW.sealFrame.goldGlow:SetActive(false)
        SW.sealFrame:Hide()
        SW.echoFrame.goldGlow:SetActive(false)
        SW.echoFrame:Hide()
        return
    end

    local effectiveSeal = liveSeal or GetActiveTrackedSeal()
    local effectiveEcho = liveEcho or GetActiveTrackedEcho()

    if effectiveSeal then
        RenderSealActive(effectiveSeal)
    elseif inCombat and SW.db.showNoSealWarning then
        RenderNoSealWarning()
    else
        SW.sealFrame.redGlow:SetActive(false)
        SW.sealFrame:Hide()
    end

    if effectiveEcho then
        RenderEchoActive(effectiveEcho, false)
    else
        SW.lastEchoStacks = 0
        SW.echoFrame.goldGlow:SetActive(false)
        SW.echoFrame:Hide()
    end
end

function SW.UpdateDisplay()
    local ok, err = pcall(UpdateDisplayInternal)
    if not ok and err ~= lastErrorMsg then
        lastErrorMsg = err
        SW.Print(string.format(L.ERROR_PREFIX, tostring(err)))
    end
end

local function CloseSettingsUI()
    if InCombatLockdown() then
        return
    end
    if SettingsPanel and SettingsPanel:IsShown() then
        if SettingsPanel.Close then
            pcall(SettingsPanel.Close, SettingsPanel, true)
        elseif HideUIPanel then
            pcall(HideUIPanel, SettingsPanel)
        end
    end
    if GameMenuFrame and GameMenuFrame:IsShown() and HideUIPanel then
        pcall(HideUIPanel, GameMenuFrame)
    end
end

function SW.SetUnlocked(unlocked, silent)
    if not IS_PALADIN then
        SW.Print(L.PALADIN_ONLY_NOTICE)
        return
    end
    SW.unlocked = unlocked and true or false
    if SW.unlocked then
        SW.testMode = nil
        CloseSettingsUI()
    end
    if SW.sealFrame and SW.echoFrame then
        SW.sealFrame:SetUnlockVisuals(SW.unlocked)
        SW.echoFrame:SetUnlockVisuals(SW.unlocked)
    end
    if SW.unlockBar then
        SW.unlockBar:SetShown(SW.unlocked)
    end
    SW.UpdateDisplay()
    if not silent then
        SW.Print(SW.unlocked and L.ICONS_UNLOCKED or L.ICONS_LOCKED)
    end
end

function SW.SetTestMode(mode)
    if not IS_PALADIN then
        SW.Print(L.PALADIN_ONLY_NOTICE)
        return
    end
    SW.testMode = mode
    if mode then
        SW.unlocked = false
        if SW.sealFrame and SW.echoFrame then
            SW.sealFrame:SetUnlockVisuals(false)
            SW.echoFrame:SetUnlockVisuals(false)
        end
        if SW.unlockBar then
            SW.unlockBar:Hide()
        end
        SW.Print(string.format(L.TEST_ENABLED, mode))
    else
        SW.Print(L.TEST_DISABLED)
    end
    SW.UpdateDisplay()
end

-- Copyable debug popup (uses modern ScrollingEditBoxTemplate + UISpecialFrames)
local debugWindow = nil
local debugLines = {}

local function ShowDebugCopyBox(lines)
    if not debugWindow then
        local f = CreateFrame("Frame", "SealWatchDebugFrame", UIParent)
        f:SetSize(560, 320)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        f:SetClampedToScreen(true)
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)

        if UISpecialFrames then
            tinsert(UISpecialFrames, "SealWatchDebugFrame")
        end

        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(f)
        bg:SetColorTexture(0.06, 0.06, 0.1, 0.95)

        local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -10)
        title:SetText(L.DEBUG_TITLE)

        local closeBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        closeBtn:SetSize(70, 22)
        closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -8)
        closeBtn:SetText(L.DEBUG_CLOSE)
        closeBtn:SetScript("OnClick", function()
            f:Hide()
        end)

        local clearBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        clearBtn:SetSize(70, 22)
        clearBtn:SetPoint("RIGHT", closeBtn, "LEFT", -6, 0)
        clearBtn:SetText(L.DEBUG_CLEAR)
        clearBtn:SetScript("OnClick", function()
            debugLines = {}
            if f.scrollingEditBox then
                f.scrollingEditBox:SetText("")
            end
        end)

        local scrollBox = CreateFrame("Frame", nil, f, "ScrollingEditBoxTemplate")
        scrollBox:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -38)
        scrollBox:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 12)

        local eb = scrollBox:GetEditBox()
        if eb then
            eb:SetScript("OnEscapePressed", function(self)
                self:ClearFocus()
                f:Hide()
            end)
            eb:SetScript("OnMouseUp", function(self)
                self:SetFocus()
                self:HighlightText()
            end)
        end
        f.scrollingEditBox = scrollBox
        f.editBox = eb

        debugWindow = f
    end

    for _, line in ipairs(lines) do
        debugLines[#debugLines + 1] = line
    end
    debugLines[#debugLines + 1] = ""
    while #debugLines > MAX_DEBUG_LINES do
        table.remove(debugLines, 1)
    end

    debugWindow.scrollingEditBox:SetText(table.concat(debugLines, "\n"))
    debugWindow:Show()
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function()
            if debugWindow and debugWindow:IsShown() and debugWindow.editBox then
                debugWindow.editBox:SetFocus()
                debugWindow.editBox:HighlightText()
            end
        end)
    elseif debugWindow.editBox then
        debugWindow.editBox:SetFocus()
        debugWindow.editBox:HighlightText()
    end
end

function SW.DumpPlayerBuffs()
    local out = {}
    local function log(msg)
        out[#out + 1] = msg
    end

    local ok, err = pcall(function()
        local inCombat = SW.inCombat or InCombatLockdown() or UnitAffectingCombat("player")
        local restricted = AreAurasRestricted()
        log(string.format("--- SealWatch Debug (%s | Restricted=%s) ---", inCombat and "IN COMBAT" or "OUT OF COMBAT", tostring(restricted)))

        local ts = GetActiveTrackedSeal()
        if ts then
            local rem = ts.expirationTime and math.max(0, ts.expirationTime - GetTime()) or 0
            log(string.format("  [TrackedSeal]: %s [%s] (ID: %s, Rem: %.1fs)", SafeStr(ts.name), SafeStr(ts.sealKey), SafeStr(ts.spellId), rem))
        else
            log("  [TrackedSeal]: none")
        end

        local te = GetActiveTrackedEcho()
        if te then
            local rem = te.expirationTime and math.max(0, te.expirationTime - GetTime()) or 0
            log(string.format("  [TrackedEcho]: %s [%s] x%s (Rem: %.1fs)", SafeStr(te.name), SafeStr(te.sealKey), SafeStr(te.applications), rem))
        else
            log("  [TrackedEcho]: none")
        end

        log(string.format(
            "  [Swing]: seenPlayerSwing=%s | lastDur=%.2fs | cachedSpeed=%.2fs | autoAttack=%s",
            tostring(SW.hasSeenPlayerSwing), SW.lastSwingDuration or 0, SW.cachedAttackSpeed or 0, tostring(SW.isAutoAttacking)
        ))

        if not restricted then
            for i = 1, 40 do
                local aOk, aura = SafeGetAuraByIndex(i)
                if not aOk or not aura then
                    break
                end
                if not SW.IsSecret(aura) then
                    local tag = ""
                    if ResolveSealKey(aura.spellId, aura.name) then
                        tag = " [SEAL]"
                    elseif ResolveEchoKey(aura.spellId, aura.name) then
                        tag = " [ECHO]"
                    end
                    log(string.format(
                        "  #%d: %s (ID: %s, Stacks: %s, Dur: %s)%s",
                        i, SafeStr(aura.name), SafeStr(aura.spellId), SafeStr(aura.applications), SafeStr(aura.duration), tag
                    ))
                end
            end
        end

        log("  [Recent Combat Events (" .. #SW.recentEvents .. ")]:")
        for _, ev in ipairs(SW.recentEvents) do
            log("    " .. ev)
        end
    end)
    if not ok then
        log("Debug error: " .. tostring(err))
    end

    ShowDebugCopyBox(out)
end

-- Event driver
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")

eventFrame:SetScript("OnEvent", function(self, event, arg1, arg2, arg3, arg4, arg5)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then
            return
        end
        SealWatchDB = SW.SanitizeDB(SealWatchDB)
        SW.db = SealWatchDB

        SW.RegisterSlashCommands()
        local ok, err = pcall(SW.CreateOptionsPanel)
        if not ok then
            SW.Print(string.format(L.OPTIONS_INIT_ERROR, tostring(err)))
        end

        if IS_PALADIN then
            SW.CreateUI()
            local mmOk, mmErr = pcall(SW.CreateMinimapButton)
            if not mmOk then
                SW.Print(string.format(L.MINIMAP_INIT_ERROR, tostring(mmErr)))
            end
            pcall(LearnSealsFromSpellBook)
            UpdateCachedAttackSpeed()

            self:RegisterEvent("PLAYER_ENTERING_WORLD")
            self:RegisterEvent("PLAYER_REGEN_DISABLED")
            self:RegisterEvent("PLAYER_REGEN_ENABLED")
            self:RegisterEvent("PLAYER_ENTER_COMBAT")
            self:RegisterEvent("PLAYER_LEAVE_COMBAT")
            self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
            self:RegisterEvent("PLAYER_DEAD")
            self:RegisterEvent("PLAYER_ALIVE")
            self:RegisterEvent("PLAYER_UNGHOST")
            self:RegisterEvent("SPELLS_CHANGED")
            self:RegisterUnitEvent("UNIT_AURA", "player")
            self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
            self:RegisterUnitEvent("UNIT_COMBAT", "target")
            pcall(self.RegisterEvent, self, "PLAYER_SWING")
            pcall(self.RegisterEvent, self, "ADDON_RESTRICTION_STATE_CHANGED")

            SW.Print(L.ADDON_LOADED)
        end

        self:UnregisterEvent("ADDON_LOADED")
        SW.inCombat = InCombatLockdown() or UnitAffectingCombat("player") or false
        SW.UpdateDisplay()

    elseif event == "SPELLS_CHANGED" then
        pcall(LearnSealsFromSpellBook)

    elseif event == "PLAYER_ENTER_COMBAT" then
        SW.isAutoAttacking = true

    elseif event == "PLAYER_LEAVE_COMBAT" then
        SW.isAutoAttacking = false

    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        if arg1 == MAINHAND_SLOT then
            RecordEvent("MAINHAND_SWAP -> clear Echo")
            ClearTrackedEcho()
            UpdateCachedAttackSpeed()
            SW.UpdateDisplay()
        end

    elseif event == "PLAYER_SWING" then
        -- arg1 = swingDuration, arg2 = swingType (Enum.PlayerSwingType.MainHand == 0)
        OnPlayerSwing(arg1, arg2)

    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        -- arg1 = unit ("player"), arg2 = castGUID, arg3 = spellID
        OnSealCast(arg3)

    elseif event == "UNIT_COMBAT" then
        -- Registered specifically for "target": arg2 = action, arg5 = schoolMask (1 = Physical; avoided swings may pass 0)
        if UnitExists("target") and UnitCanAttack("player", "target") then
            if arg2 == "WOUND" and not SW.IsSecret(arg5) and arg5 == 1 then
                -- Confirm landed hit (prevents any later avoid from rolling back a landed swing)
                SW.lastSwingSnapshot = nil
                OnFallbackMeleeHitTarget()
            elseif arg2 == "MISS" or arg2 == "DODGE" or arg2 == "PARRY" or arg2 == "IMMUNE" or arg2 == "BLOCK" then
                RollbackAvoidedSwing(arg2)
            end
        end

    elseif event == "PLAYER_REGEN_DISABLED" then
        SW.inCombat = true
        SW.recentEvents = {}
        RecordEvent("COMBAT_START")
        if SW.unlocked then
            SW.SetUnlocked(false, true)
            SW.Print(L.ICONS_AUTO_LOCKED)
        else
            SW.UpdateDisplay()
        end

    elseif event == "PLAYER_REGEN_ENABLED" then
        SW.inCombat = false
        SW.isAutoAttacking = false
        RecordEvent("COMBAT_END")
        if C_Timer and C_Timer.After then
            C_Timer.After(0.05, function()
                SW.UpdateDisplay()
            end)
        else
            SW.UpdateDisplay()
        end

    elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
        -- arg1 = restrictionType, arg2 = state (0 = Inactive)
        if not SW.IsSecret(arg2) and arg2 == 0 then
            if C_Timer and C_Timer.After then
                C_Timer.After(0, SW.UpdateDisplay)
            else
                SW.UpdateDisplay()
            end
        end

    elseif event == "PLAYER_ENTERING_WORLD" then
        pcall(LearnSealsFromSpellBook)
        UpdateCachedAttackSpeed()
        SW.inCombat = InCombatLockdown() or UnitAffectingCombat("player") or false
        SW.UpdateDisplay()

    elseif event == "UNIT_AURA" then
        if not AreAurasRestricted() then
            SW.UpdateDisplay()
        end

    elseif event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        SW.UpdateDisplay()
    end
end)
