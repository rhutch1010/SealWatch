local addonName, SW = ...
local L = SW.L

local _, PLAYER_CLASS = UnitClass("player")
local IS_PALADIN = (PLAYER_CLASS == "PALADIN")
SW.IS_PALADIN = IS_PALADIN

local DEFAULT_SEAL_DURATION = 30
local ECHO_DURATION = 15
local MAX_DEBUG_LINES = 250

SW.unlocked = false
SW.testMode = nil -- nil | "active" | "noseal"
SW.inCombat = false
SW.pendingFilterRefresh = false
SW.pendingAuraLayoutRefresh = false

local function SafeStr(val)
    if SW.IsSecret(val) then
        return "<secret>"
    end
    local ok, s = pcall(tostring, val)
    return ok and s or "<err>"
end

function SW.AreAurasRestricted()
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

local function GetSpellName(spellID)
    if not spellID or SW.IsSecret(spellID) then
        return nil
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
        if ok and info and not SW.IsSecret(info.name) then
            return info.name
        end
    elseif GetSpellInfo then
        local ok, name = pcall(GetSpellInfo, spellID)
        if ok and name and not SW.IsSecret(name) then
            return name
        end
    end
    return nil
end

-- Register a newly observed Seal Spell ID; returns true if the filter set changed
local function RegisterSealSpellID(spellID, name)
    if not spellID or SW.IsSecret(spellID) or type(spellID) ~= "number" or spellID <= 0 then
        return false
    end
    local key = SW.SEAL_SPELL_TO_KEY[spellID]
    if not key and name and not SW.IsSecret(name) and type(name) == "string" then
        key = SW.SEAL_NAME_TO_KEY[name]
        if not key then
            local suffix = name:match("^Seal of the (.+)$") or name:match("^Seal of (.+)$")
            if suffix then
                key = suffix:upper()
            end
        end
    end
    if not key then
        return false
    end

    local changed = false
    if not SW.SEAL_SPELL_TO_KEY[spellID] then
        SW.SEAL_SPELL_TO_KEY[spellID] = key
        changed = true
    end
    if SW.db and SW.db.discoveredSeals and not SW.db.discoveredSeals[spellID] then
        SW.db.discoveredSeals[spellID] = true
        changed = true
    end
    return changed
end

-- Register a newly observed Echo Spell ID; returns true if the filter set changed
local function RegisterEchoSpellID(spellID, name)
    if not spellID or SW.IsSecret(spellID) or type(spellID) ~= "number" or spellID <= 0 then
        return false
    end
    local key = SW.ECHO_SPELL_TO_KEY[spellID]
    if not key and name and not SW.IsSecret(name) and type(name) == "string" then
        key = SW.ECHO_NAME_TO_KEY[name]
        if not key then
            local suffix = name:match("^Echo of the (.+)$") or name:match("^Echo of (.+)$")
            if suffix then
                key = suffix:upper()
            end
        end
    end
    if not key then
        return false
    end

    local changed = false
    if not SW.ECHO_SPELL_TO_KEY[spellID] then
        SW.ECHO_SPELL_TO_KEY[spellID] = key
        changed = true
    end
    if SW.db and SW.db.discoveredEchoes and not SW.db.discoveredEchoes[spellID] then
        SW.db.discoveredEchoes[spellID] = true
        changed = true
    end
    return changed
end

-- Scan the player's spellbook for any learned Paladin Seal spell IDs (checking both spellID and actionID)
local function LearnSealsFromSpellBook()
    local changed = false
    if not C_SpellBook or not C_SpellBook.GetNumSpellBookSkillLines then
        return false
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
                    if id and RegisterSealSpellID(id, itemInfo.name) then
                        changed = true
                    end
                    if itemInfo.actionID and itemInfo.actionID ~= id then
                        if RegisterSealSpellID(itemInfo.actionID, itemInfo.name) then
                            changed = true
                        end
                    end
                end
            end
        end
    end
    return changed
end

-- Probe the WoW: Forever Paladin Seal/Echo spell ID block to automatically pick up all Echo variants
local function DiscoverForeverSpells()
    local changed = false
    local minID = SW.FOREVER_SPELL_PROBE_MIN or 1311640
    local maxID = SW.FOREVER_SPELL_PROBE_MAX or 1311760
    for spellID = minID, maxID do
        local name = GetSpellName(spellID)
        if name then
            if RegisterEchoSpellID(spellID, name) then
                changed = true
            elseif RegisterSealSpellID(spellID, name) then
                changed = true
            end
        end
    end
    return changed
end

-- Out-of-combat buff inspection to auto-learn any uncatalogued Seal or Echo Spell IDs
local function LearnFromUnrestrictedAuras()
    if SW.AreAurasRestricted() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
        return false
    end
    local changed = false
    for i = 1, 60 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or not aura then
            break
        end
        if not SW.IsSecret(aura) then
            local sid = aura.spellId
            local name = aura.name
            if RegisterSealSpellID(sid, name) then
                changed = true
            end
            if RegisterEchoSpellID(sid, name) then
                changed = true
            end
        end
    end
    return changed
end

function SW.RefreshAuraContainerFilters()
    if not SW.sealAuraContainer or not SW.echoAuraContainer then
        return
    end
    if SW.AreAurasRestricted() then
        SW.pendingFilterRefresh = true
        return
    end
    SW.pendingFilterRefresh = false
    local sealIDs = SW.BuildSpellIDFilterSet(SW.SEAL_SPELL_TO_KEY, SW.db and SW.db.discoveredSeals)
    local echoIDs = SW.BuildSpellIDFilterSet(SW.ECHO_SPELL_TO_KEY, SW.db and SW.db.discoveredEchoes)
    SW.UpdateAuraContainerFilters(sealIDs, echoIDs)
end

local function RenderPreview(mode)
    local sf = SW.sealFrame
    local ef = SW.echoFrame

    sf.liveHolder:Hide()
    ef.liveHolder:Hide()

    if mode == "noseal" then
        sf.previewLayer:HidePreview()
        sf.noSealLayer:SetActive(true)
        sf:Show()

        ef.previewLayer:HidePreview()
        ef:Hide()
        return
    end

    sf.noSealLayer:SetActive(false)
    sf.previewLayer:ShowPreview(DEFAULT_SEAL_DURATION, 22, false)
    sf:Show()

    ef.previewLayer:ShowPreview(ECHO_DURATION, 11, SW.db.glowAtMaxStacks)
    ef:Show()
end

local lastErrorMsg = nil

local function UpdateDisplayInternal()
    if not SW.sealFrame or not SW.echoFrame then
        return
    end

    local sf = SW.sealFrame
    local ef = SW.echoFrame

    if not IS_PALADIN then
        sf.noSealLayer:SetActive(false)
        sf.previewLayer:HidePreview()
        sf.liveHolder:Hide()
        sf:Hide()
        ef.previewLayer:HidePreview()
        ef.liveHolder:Hide()
        ef:Hide()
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

    if isDead or (SW.db.onlyInCombat and not inCombat) then
        sf.noSealLayer:SetActive(false)
        sf.previewLayer:HidePreview()
        sf.liveHolder:Hide()
        sf:Hide()

        ef.previewLayer:HidePreview()
        ef.liveHolder:Hide()
        ef:Hide()
        return
    end

    -- Live mode: Blizzard's secure CustomAuraContainer drives Seal icon/timer, Echo icon/timer/3-pip bar, and 3-stack glow
    sf.previewLayer:HidePreview()
    ef.previewLayer:HidePreview()

    sf.noSealLayer:SetActive(inCombat and SW.db.showNoSealWarning)
    sf.liveHolder:Show()
    sf:Show()

    ef.liveHolder:Show()
    ef:Show()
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
    local wantUnlock = unlocked and true or false
    if wantUnlock and (InCombatLockdown() or UnitAffectingCombat("player")) then
        SW.Print(L.CANNOT_UNLOCK_IN_COMBAT)
        return
    end
    SW.unlocked = wantUnlock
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
    if mode and (InCombatLockdown() or UnitAffectingCombat("player")) then
        SW.Print(L.CANNOT_UNLOCK_IN_COMBAT)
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
        f:SetSize(560, 340)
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

local function SortedKeys(tbl)
    local keys = {}
    for k in pairs(tbl) do
        keys[#keys + 1] = k
    end
    table.sort(keys)
    return keys
end

function SW.DumpPlayerBuffs()
    local out = {}
    local function log(msg)
        out[#out + 1] = msg
    end

    local ok, err = pcall(function()
        local inCombat = SW.inCombat or InCombatLockdown() or UnitAffectingCombat("player")
        local restricted = SW.AreAurasRestricted()
        log(string.format("--- SealWatch Debug (%s | Restricted=%s) ---", inCombat and "IN COMBAT" or "OUT OF COMBAT", tostring(restricted)))
        log(string.format("  [AuraContainer]: ready=%s | err=%s", tostring(SW.auraContainerReady == true), tostring(SW.auraContainerError or "none")))

        local sealSet = SW.BuildSpellIDFilterSet(SW.SEAL_SPELL_TO_KEY, SW.db and SW.db.discoveredSeals)
        local echoSet = SW.BuildSpellIDFilterSet(SW.ECHO_SPELL_TO_KEY, SW.db and SW.db.discoveredEchoes)
        local sealIDs = SortedKeys(sealSet)
        local echoIDs = SortedKeys(echoSet)

        log(string.format("  [Tracked Spell IDs]: %d Seals, %d Echoes", #sealIDs, #echoIDs))

        local echoList = {}
        for _, id in ipairs(echoIDs) do
            echoList[#echoList + 1] = string.format("%d (%s)", id, SafeStr(GetSpellName(id) or SW.ECHO_SPELL_TO_KEY[id]))
        end
        log("  [Echo IDs]: " .. table.concat(echoList, ", "))

        if not restricted and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            log("  [Active Player Buffs]:")
            for i = 1, 40 do
                local aOk, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
                if not aOk or not aura then
                    break
                end
                if not SW.IsSecret(aura) then
                    local tag = ""
                    if sealSet[aura.spellId] then
                        tag = " [SEAL]"
                    elseif echoSet[aura.spellId] then
                        tag = " [ECHO]"
                    end
                    log(string.format(
                        "    #%d: %s (ID: %s, Stacks: %s, Dur: %s)%s",
                        i, SafeStr(aura.name), SafeStr(aura.spellId), SafeStr(aura.applications), SafeStr(aura.duration), tag
                    ))
                end
            end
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

eventFrame:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then
            return
        end
        SealWatchDB = SW.SanitizeDB(SealWatchDB)
        SW.db = SealWatchDB
        SW.inCombat = InCombatLockdown() or UnitAffectingCombat("player") or false

        SW.RegisterSlashCommands()
        local ok, err = pcall(SW.CreateOptionsPanel)
        if not ok then
            SW.Print(string.format(L.OPTIONS_INIT_ERROR, tostring(err)))
        end

        if IS_PALADIN then
            pcall(DiscoverForeverSpells)
            pcall(LearnSealsFromSpellBook)

            SW.CreateUI()

            local sealIDs = SW.BuildSpellIDFilterSet(SW.SEAL_SPELL_TO_KEY, SW.db.discoveredSeals)
            local echoIDs = SW.BuildSpellIDFilterSet(SW.ECHO_SPELL_TO_KEY, SW.db.discoveredEchoes)
            local acOk = SW.InitAuraContainers(sealIDs, echoIDs)
            if not acOk and SW.auraContainerError then
                SW.Print(string.format(L.ERROR_PREFIX, SW.auraContainerError))
            end

            local mmOk, mmErr = pcall(SW.CreateMinimapButton)
            if not mmOk then
                SW.Print(string.format(L.MINIMAP_INIT_ERROR, tostring(mmErr)))
            end

            self:RegisterEvent("PLAYER_ENTERING_WORLD")
            self:RegisterEvent("PLAYER_REGEN_DISABLED")
            self:RegisterEvent("PLAYER_REGEN_ENABLED")
            self:RegisterEvent("PLAYER_DEAD")
            self:RegisterEvent("PLAYER_ALIVE")
            self:RegisterEvent("PLAYER_UNGHOST")
            self:RegisterEvent("SPELLS_CHANGED")
            self:RegisterUnitEvent("UNIT_AURA", "player")
            self:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
            pcall(self.RegisterEvent, self, "ADDON_RESTRICTION_STATE_CHANGED")

            SW.Print(L.ADDON_LOADED)
        end

        self:UnregisterEvent("ADDON_LOADED")
        SW.inCombat = InCombatLockdown() or UnitAffectingCombat("player") or false
        SW.UpdateDisplay()

    elseif event == "SPELLS_CHANGED" then
        local ok, changed = pcall(LearnSealsFromSpellBook)
        if ok and changed then
            SW.RefreshAuraContainerFilters()
        end

    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        -- arg1 = unit ("player"), arg2 = castGUID, arg3 = spellID
        if arg3 and not SW.IsSecret(arg3) then
            local name = GetSpellName(arg3)
            if RegisterSealSpellID(arg3, name) then
                SW.RefreshAuraContainerFilters()
            end
        end

    elseif event == "UNIT_AURA" then
        if not SW.AreAurasRestricted() then
            local ok, changed = pcall(LearnFromUnrestrictedAuras)
            if ok and changed then
                SW.RefreshAuraContainerFilters()
            end
        end

    elseif event == "PLAYER_REGEN_DISABLED" then
        SW.inCombat = true
        if SW.unlocked then
            SW.SetUnlocked(false, true)
            SW.Print(L.ICONS_AUTO_LOCKED)
        else
            SW.UpdateDisplay()
        end

    elseif event == "PLAYER_REGEN_ENABLED" then
        SW.inCombat = false
        SW.UpdateDisplay()
        if SW.pendingFilterRefresh then
            SW.RefreshAuraContainerFilters()
        end
        if SW.pendingAuraLayoutRefresh then
            SW.UpdateLiveAuraLayout(SW.db.iconSize)
        end

    elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
        if not SW.IsSecret(arg2) and arg2 == 0 then
            if SW.pendingFilterRefresh then
                SW.RefreshAuraContainerFilters()
            end
            if SW.pendingAuraLayoutRefresh then
                SW.UpdateLiveAuraLayout(SW.db.iconSize)
            end
        end

    elseif event == "PLAYER_ENTERING_WORLD" then
        local changed = false
        local ok1, c1 = pcall(DiscoverForeverSpells)
        if ok1 and c1 then changed = true end
        local ok2, c2 = pcall(LearnSealsFromSpellBook)
        if ok2 and c2 then changed = true end
        local ok3, c3 = pcall(LearnFromUnrestrictedAuras)
        if ok3 and c3 then changed = true end
        if changed then
            SW.RefreshAuraContainerFilters()
        end
        SW.inCombat = InCombatLockdown() or UnitAffectingCombat("player") or false
        SW.UpdateDisplay()

    elseif event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        SW.UpdateDisplay()
    end
end)
