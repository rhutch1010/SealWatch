local addonName, SW = ...

local _, PLAYER_CLASS = UnitClass("player")
local IS_PALADIN = (PLAYER_CLASS == "PALADIN")

SW.unlocked = false
SW.testMode = nil -- nil | "active" | "noseal"
SW.inCombat = false
SW.lastEchoStacks = 0

local function GetAuraByIndex(index)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        return C_UnitAuras.GetAuraDataByIndex("player", index, "HELPFUL")
    end
    return nil
end

local function GetAuraBySpellID(spellID)
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        return C_UnitAuras.GetPlayerAuraBySpellID(spellID)
    end
    return nil
end

local function IsSealAura(aura)
    if not aura then
        return false
    end
    local spellId = aura.spellId
    if not SW.IsSecret(spellId) and spellId and SW.SEAL_SPELL_IDS[spellId] then
        return true
    end
    local name = aura.name
    if not SW.IsSecret(name) and type(name) == "string" then
        if SW.SEAL_NAMES[name] or name:match("^Seal of ") then
            return true
        end
    end
    return false
end

local function IsEchoAura(aura)
    if not aura then
        return false
    end
    local spellId = aura.spellId
    if not SW.IsSecret(spellId) and spellId and SW.ECHO_SPELL_IDS[spellId] then
        return true
    end
    local name = aura.name
    if not SW.IsSecret(name) and type(name) == "string" then
        if SW.ECHO_NAMES[name] or name:match("^Echo of ") then
            return true
        end
    end
    return false
end

-- Scan player buffs for active Seal and active Unsealed Wrath Echo
local function ScanPlayerAuras()
    local sealAura = nil
    local echoAura = nil
    local sawSecret = false

    for i = 1, 60 do
        local aura = GetAuraByIndex(i)
        if not aura then
            break
        end

        if SW.IsSecret(aura.spellId) or SW.IsSecret(aura.name) then
            sawSecret = true
        end

        if not sealAura and IsSealAura(aura) then
            sealAura = aura
        elseif IsEchoAura(aura) then
            -- If multiple Echoes ever exist simultaneously, keep the highest-stack one
            if not echoAura then
                echoAura = aura
            else
                local curApps = (not SW.IsSecret(echoAura.applications) and echoAura.applications) or 0
                local newApps = (not SW.IsSecret(aura.applications) and aura.applications) or 0
                if newApps > curApps then
                    echoAura = aura
                end
            end
        end
    end

    -- Fallback: if any aura was secret in combat, probe known whitelisted Spell IDs directly
    if sawSecret then
        if not sealAura then
            for _, spellID in ipairs(SW.SEAL_SPELL_ID_LIST) do
                local aura = GetAuraBySpellID(spellID)
                if aura then
                    sealAura = aura
                    break
                end
            end
        end
        if not echoAura then
            for _, spellID in ipairs(SW.ECHO_SPELL_ID_LIST) do
                local aura = GetAuraBySpellID(spellID)
                if aura then
                    echoAura = aura
                    break
                end
            end
        end
    end

    return sealAura, echoAura
end

local function RenderSealActive(aura)
    local f = SW.sealFrame
    f.icon:SetDesaturated(false)
    f.icon:SetVertexColor(1, 1, 1, 1)

    if aura.icon and not SW.IsSecret(aura.icon) then
        f.icon:SetTexture(aura.icon)
    elseif aura.icon then
        -- Blizzard Texture:SetTexture natively accepts secret icon handles in 12.0
        pcall(f.icon.SetTexture, f.icon, aura.icon)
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
    f.cooldown:Clear()
    f.stackText:Hide()
    f.alertText:SetText("NO\nSEAL")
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
    elseif aura.icon then
        pcall(f.icon.SetTexture, f.icon, aura.icon)
    else
        f.icon:SetTexture(SW.TEXTURES.PREVIEW_ECHO)
    end

    f.alertText:Hide()
    f.redGlow:SetActive(false)
    SW.ApplyAuraCooldown(f.cooldown, aura)

    local apps = aura.applications
    local shouldGlow = false

    if not SW.IsSecret(apps) and type(apps) == "number" then
        local count = (apps > 0) and apps or 1
        f.stackText:SetText(tostring(count))
        f.stackText:Show()

        if count >= SW.MAX_ECHO_STACKS then
            f.stackText:SetTextColor(1, 0.85, 0.1, 1)
            shouldGlow = SW.db.glowAtMaxStacks
            if not isPreview and SW.db.soundAtMaxStacks and SW.lastEchoStacks < SW.MAX_ECHO_STACKS and SW.inCombat then
                PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master")
            end
        else
            f.stackText:SetTextColor(1, 1, 1, 1)
        end
        if not isPreview then
            SW.lastEchoStacks = count
        end
    elseif aura.auraInstanceID and C_UnitAuras and C_UnitAuras.GetAuraApplicationDisplayCount then
        -- 12.0 fallback if stack count is secret in restricted combat
        local ok, displayCount = pcall(C_UnitAuras.GetAuraApplicationDisplayCount, "player", aura.auraInstanceID, 1, 99)
        if ok and displayCount then
            pcall(f.stackText.SetText, f.stackText, displayCount)
            f.stackText:SetTextColor(1, 1, 1, 1)
            f.stackText:Show()
        else
            f.stackText:Hide()
        end
    else
        f.stackText:Hide()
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

    -- Active seal + 3-stack glowing echo preview
    local fakeSeal = {
        icon = SW.TEXTURES.PREVIEW_SEAL,
        duration = 30,
        expirationTime = now + 22,
    }
    local fakeEcho = {
        icon = SW.TEXTURES.PREVIEW_ECHO,
        duration = 15,
        expirationTime = now + 11,
        applications = SW.MAX_ECHO_STACKS,
    }

    RenderSealActive(fakeSeal)
    RenderEchoActive(fakeEcho, true)
end

function SW.UpdateDisplay()
    if not SW.sealFrame or not SW.echoFrame then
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

    if not IS_PALADIN then
        SW.sealFrame:Hide()
        SW.echoFrame:Hide()
        return
    end

    local inCombat = SW.inCombat or InCombatLockdown() or UnitAffectingCombat("player")
    local isDead = UnitIsDeadOrGhost("player")

    if isDead or (SW.db.onlyInCombat and not inCombat) then
        SW.lastEchoStacks = 0
        SW.sealFrame.redGlow:SetActive(false)
        SW.sealFrame.goldGlow:SetActive(false)
        SW.sealFrame:Hide()
        SW.echoFrame.goldGlow:SetActive(false)
        SW.echoFrame:Hide()
        return
    end

    local sealAura, echoAura = ScanPlayerAuras()

    if sealAura then
        RenderSealActive(sealAura)
    elseif inCombat and SW.db.showNoSealWarning then
        RenderNoSealWarning()
    else
        SW.sealFrame.redGlow:SetActive(false)
        SW.sealFrame:Hide()
    end

    if echoAura then
        RenderEchoActive(echoAura)
    else
        SW.lastEchoStacks = 0
        SW.echoFrame.goldGlow:SetActive(false)
        SW.echoFrame:Hide()
    end
end

local function CloseSettingsUI()
    if InCombatLockdown() then
        return
    end
    if SettingsPanel and SettingsPanel:IsShown() then
        if HideUIPanel then
            pcall(HideUIPanel, SettingsPanel)
        else
            SettingsPanel:Hide()
        end
    end
    if GameMenuFrame and GameMenuFrame:IsShown() then
        if HideUIPanel then
            pcall(HideUIPanel, GameMenuFrame)
        else
            GameMenuFrame:Hide()
        end
    end
end

function SW.SetUnlocked(unlocked)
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
    if SW.RefreshOptionsPanel then
        SW.RefreshOptionsPanel()
    end
    if SW.unlocked then
        SW.Print("Icons UNLOCKED. Drag to move, drag bottom-right corner or scroll wheel to resize, right-click or click 'Lock Icons' when done.")
    else
        SW.Print("Icons LOCKED.")
    end
end

function SW.SetTestMode(mode)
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
        SW.Print("Test preview enabled (" .. mode .. "). Type '/seal test' again to exit.")
    else
        SW.Print("Test preview disabled.")
    end
    SW.UpdateDisplay()
end

function SW.DumpPlayerBuffs()
    SW.Print("--- Active Player Buffs ---")
    local count = 0
    for i = 1, 60 do
        local aura = GetAuraByIndex(i)
        if not aura then
            break
        end
        count = count + 1
        local nameStr = SW.IsSecret(aura.name) and "<secret>" or tostring(aura.name)
        local idStr = SW.IsSecret(aura.spellId) and "<secret>" or tostring(aura.spellId)
        local appsStr = SW.IsSecret(aura.applications) and "<secret>" or tostring(aura.applications)
        local durStr = SW.IsSecret(aura.duration) and "<secret>" or tostring(aura.duration)
        local tag = ""
        if IsSealAura(aura) then
            tag = " |cff00ff00[SEAL]|r"
        elseif IsEchoAura(aura) then
            tag = " |cffFFD100[ECHO]|r"
        end
        DEFAULT_CHAT_FRAME:AddMessage(
            string.format("  #%d: %s (ID: %s, Stacks: %s, Dur: %s)%s", i, nameStr, idStr, appsStr, durStr, tag)
        )
    end
    if count == 0 then
        SW.Print("No active buffs found.")
    end
end

-- Event driver
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")

eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then
            return
        end
        SealWatchDB = SW.CopyDefaults(SW.DEFAULTS, SealWatchDB)
        SW.db = SealWatchDB

        SW.RegisterSlashCommands()
        SW.CreateUI()
        local ok, err = pcall(SW.CreateOptionsPanel)
        if not ok then
            SW.Print("Options panel init error: " .. tostring(err))
        end

        if IS_PALADIN then
            local mmOk, mmErr = pcall(SW.CreateMinimapButton)
            if not mmOk then
                SW.Print("Minimap button init error: " .. tostring(mmErr))
            end
            self:RegisterEvent("PLAYER_ENTERING_WORLD")
            self:RegisterEvent("PLAYER_REGEN_DISABLED")
            self:RegisterEvent("PLAYER_REGEN_ENABLED")
            self:RegisterEvent("PLAYER_DEAD")
            self:RegisterEvent("PLAYER_ALIVE")
            self:RegisterEvent("PLAYER_UNGHOST")
            self:RegisterUnitEvent("UNIT_AURA", "player")
            SW.Print("Loaded. Type /seal unlock to move/resize icons, or /seal for options.")
        end

        self:UnregisterEvent("ADDON_LOADED")
        SW.inCombat = InCombatLockdown() or UnitAffectingCombat("player") or false
        SW.UpdateDisplay()

    elseif event == "PLAYER_REGEN_DISABLED" then
        SW.inCombat = true
        SW.UpdateDisplay()

    elseif event == "PLAYER_REGEN_ENABLED" then
        SW.inCombat = false
        SW.UpdateDisplay()

    elseif event == "PLAYER_ENTERING_WORLD" then
        SW.inCombat = InCombatLockdown() or UnitAffectingCombat("player") or false
        SW.UpdateDisplay()

    elseif event == "UNIT_AURA" or event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        SW.UpdateDisplay()
    end
end)
