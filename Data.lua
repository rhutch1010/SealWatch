local _, SW = ...

SW.ADDON_NAME = "SealWatch"
SW.MAX_ECHO_STACKS = 3

-- Standard Blizzard texture IDs (safe across WoW Forever 16001 / modern clients)
SW.TEXTURES = {
    NO_SEAL = 135924,          -- Spell_Holy_RighteousnessAura
    PREVIEW_SEAL = 132347,     -- Ability_Warrior_InnerRage (Seal of Command icon)
    PREVIEW_ECHO = 135924,     -- Spell_Holy_RighteousnessAura
}

-- Default saved variables
SW.DEFAULTS = {
    iconSize = 56,
    onlyInCombat = true,
    showNoSealWarning = true,
    glowAtMaxStacks = true,
    soundAtMaxStacks = false,
    showMinimapButton = true,
    minimapPos = 220,
    sealPos = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = -140,
        y = -20,
    },
    echoPos = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = 140,
        y = -20,
    },
}

-- Known Paladin Seal spell IDs (Classic + WoW Forever ranks)
SW.SEAL_SPELL_IDS = {
    -- Seal of Righteousness
    [20154] = true, [20287] = true, [20288] = true, [20289] = true,
    [20290] = true, [20291] = true, [20292] = true, [20293] = true,
    [21084] = true,
    -- Seal of the Crusader
    [21082] = true, [20162] = true, [20305] = true, [20306] = true,
    [20307] = true, [20308] = true,
    -- Seal of Command
    [20375] = true, [20915] = true, [20918] = true, [20919] = true,
    [20920] = true,
    -- Seal of Justice
    [20164] = true,
    -- Seal of Light
    [20165] = true, [20347] = true, [20348] = true, [20349] = true,
    -- Seal of Wisdom
    [20166] = true, [20356] = true, [20357] = true,
    -- Seal of Fury (WoW Forever Protection Seal)
    [20418] = true, [20423] = true, [1311649] = true,
}

-- Ordered list for fallback GetPlayerAuraBySpellID probing if aura listing is restricted
SW.SEAL_SPELL_ID_LIST = {}
for id in pairs(SW.SEAL_SPELL_IDS) do
    SW.SEAL_SPELL_ID_LIST[#SW.SEAL_SPELL_ID_LIST + 1] = id
end

-- Known Paladin Seal buff names (English client + fallback prefix match)
SW.SEAL_NAMES = {
    ["Seal of Righteousness"] = true,
    ["Seal of the Crusader"] = true,
    ["Seal of Command"] = true,
    ["Seal of Justice"] = true,
    ["Seal of Light"] = true,
    ["Seal of Wisdom"] = true,
    ["Seal of Fury"] = true,
    ["Seal of Blood"] = true,
    ["Seal of the Martyr"] = true,
    ["Seal of Vengeance"] = true,
    ["Seal of Corruption"] = true,
}

-- Verified WoW Forever Unsealed Wrath Echo spell IDs
SW.ECHO_SPELL_IDS = {
    [1311701] = true, -- Echo of Fury
    [1311703] = true, -- Echo of Command
    [1311704] = true, -- Echo of Righteousness
    [1311705] = true, -- Echo of Justice
}

SW.ECHO_SPELL_ID_LIST = {}
for id in pairs(SW.ECHO_SPELL_IDS) do
    SW.ECHO_SPELL_ID_LIST[#SW.ECHO_SPELL_ID_LIST + 1] = id
end

-- Known Echo buff names (plus fallback "^Echo of " match for any additional seals)
SW.ECHO_NAMES = {
    ["Echo of Fury"] = true,
    ["Echo of Command"] = true,
    ["Echo of Righteousness"] = true,
    ["Echo of Justice"] = true,
    ["Echo of the Crusader"] = true,
    ["Echo of Light"] = true,
    ["Echo of Wisdom"] = true,
}

-- Secret-value guard for WoW 12.0 / Forever 16001 combat API
function SW.IsSecret(val)
    return issecretvalue ~= nil and issecretvalue(val)
end

-- Deep-copy defaults into target table without overwriting saved values
function SW.CopyDefaults(src, dst)
    if type(dst) ~= "table" then
        dst = {}
    end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = SW.CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

function SW.Clamp(val, minVal, maxVal)
    if val < minVal then
        return minVal
    elseif val > maxVal then
        return maxVal
    end
    return val
end

function SW.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffF48CBASealWatch:|r " .. tostring(msg))
end
