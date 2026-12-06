local _, SW = ...

SW.ADDON_NAME = "SealWatch"
SW.MAX_ECHO_STACKS = 3
SW.MIN_ICON_SIZE = 28
SW.MAX_ICON_SIZE = 128
SW.POS_X_MIN = -800
SW.POS_X_MAX = 800
SW.POS_Y_MIN = -450
SW.POS_Y_MAX = 450

-- Standard Blizzard texture IDs (safe across WoW: Forever 16001)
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
    discoveredSeals = {},
    discoveredEchoes = {},
}

-- Canonical internal Seal keys mapped from Spell IDs (Classic + WoW: Forever ranks, locale-independent)
SW.SEAL_SPELL_TO_KEY = {
    -- Seal of Righteousness
    [20154] = "RIGHTEOUSNESS", [20287] = "RIGHTEOUSNESS", [20288] = "RIGHTEOUSNESS",
    [20289] = "RIGHTEOUSNESS", [20290] = "RIGHTEOUSNESS", [20291] = "RIGHTEOUSNESS",
    [20292] = "RIGHTEOUSNESS", [20293] = "RIGHTEOUSNESS", [21084] = "RIGHTEOUSNESS",
    [27155] = "RIGHTEOUSNESS",
    -- Seal of the Crusader
    [21082] = "CRUSADER", [20162] = "CRUSADER", [20305] = "CRUSADER",
    [20306] = "CRUSADER", [20307] = "CRUSADER", [20308] = "CRUSADER",
    [27158] = "CRUSADER",
    -- Seal of Command (Classic + WoW: Forever ranks)
    [20375] = "COMMAND", [20424] = "COMMAND", [20915] = "COMMAND",
    [20918] = "COMMAND", [20919] = "COMMAND", [20920] = "COMMAND",
    [27170] = "COMMAND",
    -- Seal of Justice
    [20164] = "JUSTICE", [31895] = "JUSTICE",
    -- Seal of Light
    [20165] = "LIGHT", [20347] = "LIGHT", [20348] = "LIGHT", [20349] = "LIGHT",
    [27160] = "LIGHT",
    -- Seal of Wisdom
    [20166] = "WISDOM", [20356] = "WISDOM", [20357] = "WISDOM",
    [27166] = "WISDOM",
    -- Seal of Fury (WoW: Forever Protection Seal)
    [20418] = "FURY", [20423] = "FURY", [1311649] = "FURY",
    -- Additional Paladin Seals (Blood / Martyr / Vengeance / Corruption)
    [31892] = "BLOOD", [31801] = "VENGEANCE", [348700] = "MARTYR",
    [53720] = "MARTYR", [53736] = "CORRUPTION", [407798] = "MARTYR",
}

-- Verified WoW: Forever Unsealed Wrath Echo Spell IDs mapped to canonical keys
-- Additional Forever Echo IDs are also auto-discovered at login via C_Spell.GetSpellInfo
SW.ECHO_SPELL_TO_KEY = {
    [1311701] = "FURY",
    [1311703] = "COMMAND",
    [1311704] = "RIGHTEOUSNESS",
    [1311705] = "JUSTICE",
}

-- Spell ID probe window around known WoW: Forever Seal & Echo blocks (1311649..1311705+)
SW.FOREVER_SPELL_PROBE_MIN = 1311600
SW.FOREVER_SPELL_PROBE_MAX = 1311800

-- Reverse map from canonical key to Echo Spell ID (for fetching Echo icon texture)
SW.KEY_TO_ECHO_SPELL_ID = {
    FURY = 1311701,
    COMMAND = 1311703,
    RIGHTEOUSNESS = 1311704,
    JUSTICE = 1311705,
}

-- English name fallbacks only used when an uncatalogued rank Spell ID is encountered
SW.SEAL_NAME_TO_KEY = {
    ["Seal of Righteousness"] = "RIGHTEOUSNESS",
    ["Seal of the Crusader"] = "CRUSADER",
    ["Seal of Command"] = "COMMAND",
    ["Seal of Justice"] = "JUSTICE",
    ["Seal of Light"] = "LIGHT",
    ["Seal of Wisdom"] = "WISDOM",
    ["Seal of Fury"] = "FURY",
}

SW.ECHO_NAME_TO_KEY = {
    ["Echo of Fury"] = "FURY",
    ["Echo of Command"] = "COMMAND",
    ["Echo of Righteousness"] = "RIGHTEOUSNESS",
    ["Echo of Justice"] = "JUSTICE",
    ["Echo of the Crusader"] = "CRUSADER",
    ["Echo of Light"] = "LIGHT",
    ["Echo of Wisdom"] = "WISDOM",
}

-- Secret-value and table-access guard for WoW: Forever (Interface 16001)
function SW.IsSecret(val)
    if val == nil then
        return false
    end
    if issecretvalue and issecretvalue(val) then
        return true
    end
    if type(val) == "table" then
        if issecrettable and issecrettable(val) then
            return true
        end
        if canaccesstable and not canaccesstable(val) then
            return true
        end
    end
    if canaccessvalue and not canaccessvalue(val) then
        return true
    end
    return false
end

function SW.Clamp(val, minVal, maxVal)
    if val < minVal then
        return minVal
    elseif val > maxVal then
        return maxVal
    end
    return val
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

local function SanitizePos(pos, defaultPos)
    if type(pos) ~= "table" then
        return SW.CopyDefaults(defaultPos, {})
    end
    local x = tonumber(pos.x)
    local y = tonumber(pos.y)
    return {
        point = (type(pos.point) == "string" and pos.point ~= "") and pos.point or defaultPos.point,
        relativePoint = (type(pos.relativePoint) == "string" and pos.relativePoint ~= "") and pos.relativePoint or defaultPos.relativePoint,
        x = math.floor(SW.Clamp(x or defaultPos.x, SW.POS_X_MIN, SW.POS_X_MAX) + 0.5),
        y = math.floor(SW.Clamp(y or defaultPos.y, SW.POS_Y_MIN, SW.POS_Y_MAX) + 0.5),
    }
end

local function SanitizeSpellIDMap(tbl)
    local clean = {}
    if type(tbl) == "table" then
        for k, v in pairs(tbl) do
            local id = tonumber(k)
            if id and id > 0 and v then
                clean[math.floor(id)] = true
            end
        end
    end
    return clean
end

-- Validate SavedVariables types/ranges while preserving intentional false booleans
function SW.SanitizeDB(db)
    db = SW.CopyDefaults(SW.DEFAULTS, db)

    local size = tonumber(db.iconSize)
    db.iconSize = math.floor(SW.Clamp(size or SW.DEFAULTS.iconSize, SW.MIN_ICON_SIZE, SW.MAX_ICON_SIZE) + 0.5)

    local boolKeys = { "onlyInCombat", "showNoSealWarning", "glowAtMaxStacks", "showMinimapButton" }
    for _, key in ipairs(boolKeys) do
        if type(db[key]) ~= "boolean" then
            db[key] = SW.DEFAULTS[key]
        end
    end

    local angle = tonumber(db.minimapPos)
    db.minimapPos = angle and SW.Clamp(angle, -360, 360) or SW.DEFAULTS.minimapPos

    db.sealPos = SanitizePos(db.sealPos, SW.DEFAULTS.sealPos)
    db.echoPos = SanitizePos(db.echoPos, SW.DEFAULTS.echoPos)
    db.discoveredSeals = SanitizeSpellIDMap(db.discoveredSeals)
    db.discoveredEchoes = SanitizeSpellIDMap(db.discoveredEchoes)

    return db
end

-- Build boolean { [spellID] = true } filter sets for CustomAuraContainer candidateFilters
function SW.BuildSpellIDFilterSet(baseMap, discoveredMap)
    local set = {}
    if type(baseMap) == "table" then
        for spellID in pairs(baseMap) do
            if type(spellID) == "number" and spellID > 0 then
                set[spellID] = true
            end
        end
    end
    if type(discoveredMap) == "table" then
        for spellID, enabled in pairs(discoveredMap) do
            if type(spellID) == "number" and spellID > 0 and enabled then
                set[spellID] = true
            end
        end
    end
    return set
end

function SW.Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffF48CBASealWatch:|r " .. tostring(msg))
end
