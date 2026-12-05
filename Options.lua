local _, SW = ...
local L = SW.L

local LAYOUT_SETTING_VARS = {
    "SEALWATCH_ICON_SIZE",
    "SEALWATCH_SEAL_X",
    "SEALWATCH_SEAL_Y",
    "SEALWATCH_ECHO_X",
    "SEALWATCH_ECHO_Y",
}

local function AddSectionHeader(category, title, tooltip)
    if CreateSettingsListSectionHeaderInitializer and Settings.RegisterInitializer then
        local header = CreateSettingsListSectionHeaderInitializer(title, tooltip)
        Settings.RegisterInitializer(category, header)
    end
end

local function AddActionButton(category, name, buttonText, onClick, tooltip)
    if CreateSettingsButtonInitializer and Settings.RegisterInitializer then
        local btnInit = CreateSettingsButtonInitializer(name, buttonText, onClick, tooltip, true)
        Settings.RegisterInitializer(category, btnInit)
    end
end

local function CreatePixelSlider(category, variable, name, tooltip, minVal, maxVal, step, defaultVal, getValue, setValue)
    local setting = Settings.RegisterProxySetting(
        category,
        variable,
        Settings.VarType.Number,
        name,
        defaultVal,
        getValue,
        setValue
    )
    local options = Settings.CreateSliderOptions(minVal, maxVal, step)
    if MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label and MinimalSliderWithSteppersMixin.Label.Right then
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(val)
            return string.format(L.FMT_PIXELS, math.floor(val + 0.5))
        end)
    end
    Settings.CreateSlider(category, setting, options, tooltip)
    return setting
end

function SW.NotifyLayoutSettings()
    if not (Settings and Settings.NotifyUpdate) then
        return
    end
    for _, varName in ipairs(LAYOUT_SETTING_VARS) do
        Settings.NotifyUpdate(varName)
    end
end

function SW.CreateOptionsPanel()
    if SW.settingsCategory then
        return
    end

    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnCategory) then
        return
    end

    local category = Settings.RegisterVerticalLayoutCategory(SW.ADDON_NAME)

    if not SW.IS_PALADIN then
        AddSectionHeader(category, L.PALADIN_ONLY_NOTICE)
        Settings.RegisterAddOnCategory(category)
        SW.settingsCategory = category
        return
    end

    -- Section 1: Display & Alerts
    AddSectionHeader(category, L.SECTION_DISPLAY)

    local onlyInCombat = Settings.RegisterAddOnSetting(
        category, "SEALWATCH_ONLY_IN_COMBAT", "onlyInCombat", SW.db,
        Settings.VarType.Boolean, L.OPT_ONLY_IN_COMBAT, SW.DEFAULTS.onlyInCombat
    )
    onlyInCombat:SetValueChangedCallback(function()
        SW.UpdateDisplay()
    end)
    Settings.CreateCheckbox(category, onlyInCombat, L.OPT_ONLY_IN_COMBAT_TIP)

    local noSealWarning = Settings.RegisterAddOnSetting(
        category, "SEALWATCH_NO_SEAL_WARNING", "showNoSealWarning", SW.db,
        Settings.VarType.Boolean, L.OPT_NO_SEAL_WARNING, SW.DEFAULTS.showNoSealWarning
    )
    noSealWarning:SetValueChangedCallback(function()
        SW.UpdateDisplay()
    end)
    Settings.CreateCheckbox(category, noSealWarning, L.OPT_NO_SEAL_WARNING_TIP)

    local glowAtMax = Settings.RegisterAddOnSetting(
        category, "SEALWATCH_GLOW_MAX_STACKS", "glowAtMaxStacks", SW.db,
        Settings.VarType.Boolean, L.OPT_GLOW_MAX_STACKS, SW.DEFAULTS.glowAtMaxStacks
    )
    glowAtMax:SetValueChangedCallback(function()
        SW.UpdateDisplay()
    end)
    Settings.CreateCheckbox(category, glowAtMax, L.OPT_GLOW_MAX_STACKS_TIP)

    local soundAtMax = Settings.RegisterAddOnSetting(
        category, "SEALWATCH_SOUND_MAX_STACKS", "soundAtMaxStacks", SW.db,
        Settings.VarType.Boolean, L.OPT_SOUND_MAX_STACKS, SW.DEFAULTS.soundAtMaxStacks
    )
    Settings.CreateCheckbox(category, soundAtMax, L.OPT_SOUND_MAX_STACKS_TIP)

    local showMinimap = Settings.RegisterAddOnSetting(
        category, "SEALWATCH_SHOW_MINIMAP", "showMinimapButton", SW.db,
        Settings.VarType.Boolean, L.OPT_SHOW_MINIMAP, SW.DEFAULTS.showMinimapButton
    )
    showMinimap:SetValueChangedCallback(function()
        if SW.UpdateMinimapButton then
            SW.UpdateMinimapButton()
        end
    end)
    Settings.CreateCheckbox(category, showMinimap, L.OPT_SHOW_MINIMAP_TIP)

    -- Section 2: Icon Size & Position (also makes layout fully reachable via Gamepad SmartNavigation)
    AddSectionHeader(category, L.SECTION_LAYOUT)

    CreatePixelSlider(
        category, "SEALWATCH_ICON_SIZE", L.OPT_ICON_SIZE, L.OPT_ICON_SIZE_TIP,
        SW.MIN_ICON_SIZE, SW.MAX_ICON_SIZE, 1, SW.DEFAULTS.iconSize,
        function()
            return SW.db.iconSize
        end,
        function(val)
            SW.SetIconSize(val)
        end
    )

    CreatePixelSlider(
        category, "SEALWATCH_SEAL_X", L.OPT_SEAL_X, L.OPT_SEAL_X_TIP,
        SW.POS_X_MIN, SW.POS_X_MAX, 5, SW.DEFAULTS.sealPos.x,
        function()
            return SW.db.sealPos.x
        end,
        function(val)
            SW.db.sealPos.x = math.floor(SW.Clamp(val, SW.POS_X_MIN, SW.POS_X_MAX) + 0.5)
            SW.ApplyAllLayout()
        end
    )

    CreatePixelSlider(
        category, "SEALWATCH_SEAL_Y", L.OPT_SEAL_Y, L.OPT_SEAL_Y_TIP,
        SW.POS_Y_MIN, SW.POS_Y_MAX, 5, SW.DEFAULTS.sealPos.y,
        function()
            return SW.db.sealPos.y
        end,
        function(val)
            SW.db.sealPos.y = math.floor(SW.Clamp(val, SW.POS_Y_MIN, SW.POS_Y_MAX) + 0.5)
            SW.ApplyAllLayout()
        end
    )

    CreatePixelSlider(
        category, "SEALWATCH_ECHO_X", L.OPT_ECHO_X, L.OPT_ECHO_X_TIP,
        SW.POS_X_MIN, SW.POS_X_MAX, 5, SW.DEFAULTS.echoPos.x,
        function()
            return SW.db.echoPos.x
        end,
        function(val)
            SW.db.echoPos.x = math.floor(SW.Clamp(val, SW.POS_X_MIN, SW.POS_X_MAX) + 0.5)
            SW.ApplyAllLayout()
        end
    )

    CreatePixelSlider(
        category, "SEALWATCH_ECHO_Y", L.OPT_ECHO_Y, L.OPT_ECHO_Y_TIP,
        SW.POS_Y_MIN, SW.POS_Y_MAX, 5, SW.DEFAULTS.echoPos.y,
        function()
            return SW.db.echoPos.y
        end,
        function(val)
            SW.db.echoPos.y = math.floor(SW.Clamp(val, SW.POS_Y_MIN, SW.POS_Y_MAX) + 0.5)
            SW.ApplyAllLayout()
        end
    )

    -- Section 3: Quick Actions
    AddSectionHeader(category, L.SECTION_ACTIONS)

    AddActionButton(category, L.OPT_ACTION_UNLOCK, L.BTN_UNLOCK_ICONS, function()
        SW.SetUnlocked(not SW.unlocked)
    end, L.OPT_ACTION_UNLOCK_TIP)

    AddActionButton(category, L.OPT_ACTION_ALIGN, L.BTN_ALIGN_ICONS, function()
        SW.AlignIconsToSeal()
    end, L.OPT_ACTION_ALIGN_TIP)

    AddActionButton(category, L.OPT_ACTION_TEST, L.OPT_ACTION_TEST, function()
        if SW.testMode then
            SW.SetTestMode(nil)
        else
            SW.SetTestMode("active")
        end
    end, L.OPT_ACTION_TEST_TIP)

    AddActionButton(category, L.OPT_ACTION_RESET, L.BTN_RESET_LAYOUT, function()
        SW.ResetLayout()
    end, L.OPT_ACTION_RESET_TIP)

    Settings.RegisterAddOnCategory(category)
    SW.settingsCategory = category
end

function SW.OpenOptions()
    if InCombatLockdown() then
        SW.Print(L.CANNOT_OPEN_IN_COMBAT)
        return
    end
    if Settings and Settings.OpenToCategory and SW.settingsCategory then
        local catId = SW.settingsCategory:GetID()
        if catId then
            Settings.OpenToCategory(catId)
            return
        end
    end
    SW.Print(L.OPTIONS_UNAVAILABLE)
end

function SW.RegisterSlashCommands()
    SLASH_SEALWATCH1 = "/sealwatch"
    SLASH_SEALWATCH2 = "/seal"

    SlashCmdList["SEALWATCH"] = function(rawMsg)
        local msg = (rawMsg or ""):match("^%s*(.-)%s*$")
        local cmd, arg = msg:match("^(%S+)%s*(.-)$")
        cmd = cmd and cmd:lower() or ""
        arg = arg and arg:lower() or ""

        if cmd == "" or cmd == "options" or cmd == "config" then
            SW.OpenOptions()
        elseif cmd == "unlock" or cmd == "move" then
            SW.SetUnlocked(true)
        elseif cmd == "lock" then
            SW.SetUnlocked(false)
        elseif cmd == "toggle" then
            SW.SetUnlocked(not SW.unlocked)
        elseif cmd == "align" or cmd == "mirror" then
            if SW.IS_PALADIN then
                SW.AlignIconsToSeal()
            else
                SW.Print(L.PALADIN_ONLY_NOTICE)
            end
        elseif cmd == "size" then
            local num = tonumber(arg)
            if not num then
                SW.Print(string.format(L.USAGE_SIZE, SW.MIN_ICON_SIZE, SW.MAX_ICON_SIZE, SW.db.iconSize))
            else
                SW.SetIconSize(num)
                SW.NotifyLayoutSettings()
                SW.Print(string.format(L.SIZE_SET, SW.db.iconSize))
            end
        elseif cmd == "reset" then
            if SW.IS_PALADIN then
                SW.ResetLayout()
            else
                SW.Print(L.PALADIN_ONLY_NOTICE)
            end
        elseif cmd == "minimap" then
            if not SW.IS_PALADIN then
                SW.Print(L.PALADIN_ONLY_NOTICE)
                return
            end
            SW.db.showMinimapButton = not SW.db.showMinimapButton
            if SW.UpdateMinimapButton then
                SW.UpdateMinimapButton()
            end
            if Settings and Settings.NotifyUpdate then
                Settings.NotifyUpdate("SEALWATCH_SHOW_MINIMAP")
            end
            SW.Print(SW.db.showMinimapButton and L.MINIMAP_SHOWN or L.MINIMAP_HIDDEN)
        elseif cmd == "test" then
            if arg == "noseal" then
                SW.SetTestMode("noseal")
            elseif SW.testMode then
                SW.SetTestMode(nil)
            else
                SW.SetTestMode("active")
            end
        elseif cmd == "debug" then
            SW.DumpPlayerBuffs()
        else
            SW.Print(string.format(L.SLASH_HELP, SW.MIN_ICON_SIZE, SW.MAX_ICON_SIZE))
        end
    end
end
