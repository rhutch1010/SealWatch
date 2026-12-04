local _, SW = ...

local controls = {}

local function CreateCheckbox(parent, labelText, onClick)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)

    local label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("LEFT", cb, "RIGHT", 6, 0)
    label:SetText(labelText)
    cb.label = label

    cb:SetScript("OnClick", function(self)
        onClick(self:GetChecked() and true or false)
    end)

    return cb
end

-- Template-free slider so it works cleanly on WoW 12.0 / Forever 16001
local function CreateSizeSlider(parent, minVal, maxVal, onValueChanged)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(260, 44)

    local label = container:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    label:SetPoint("TOPLEFT", container, "TOPLEFT", 0, 0)
    label:SetText("Icon Size")

    local valueText = container:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    valueText:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, 0)

    local slider = CreateFrame("Slider", nil, container)
    slider:SetOrientation("HORIZONTAL")
    slider:EnableMouse(true)
    slider:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -20)
    slider:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, -20)
    slider:SetHeight(16)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(1)
    slider:SetObeyStepOnDrag(true)

    local trackBorder = slider:CreateTexture(nil, "BACKGROUND", nil, 0)
    trackBorder:SetColorTexture(0.45, 0.45, 0.5, 0.85)
    trackBorder:SetHeight(8)
    trackBorder:SetPoint("LEFT", slider, "LEFT", -1, 0)
    trackBorder:SetPoint("RIGHT", slider, "RIGHT", 1, 0)

    local track = slider:CreateTexture(nil, "BACKGROUND", nil, 1)
    track:SetColorTexture(0.15, 0.15, 0.2, 0.95)
    track:SetHeight(6)
    track:SetPoint("LEFT", slider, "LEFT", 0, 0)
    track:SetPoint("RIGHT", slider, "RIGHT", 0, 0)

    local thumb = slider:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    thumb:SetSize(24, 24)
    slider:SetThumbTexture(thumb)

    slider:SetScript("OnValueChanged", function(_, value)
        local rounded = math.floor(value + 0.5)
        valueText:SetText(rounded .. " px")
        onValueChanged(rounded)
    end)

    container.slider = slider
    container.valueText = valueText
    return container
end

function SW.RefreshOptionsPanel()
    if not SW.db then
        return
    end
    if controls.unlockBtn then
        controls.unlockBtn:SetText(SW.unlocked and "Lock Icons" or "Unlock & Move Icons")
    end
    if controls.onlyInCombat then
        controls.onlyInCombat:SetChecked(SW.db.onlyInCombat)
    end
    if controls.showNoSealWarning then
        controls.showNoSealWarning:SetChecked(SW.db.showNoSealWarning)
    end
    if controls.glowAtMaxStacks then
        controls.glowAtMaxStacks:SetChecked(SW.db.glowAtMaxStacks)
    end
    if controls.soundAtMaxStacks then
        controls.soundAtMaxStacks:SetChecked(SW.db.soundAtMaxStacks)
    end
    if controls.showMinimapButton then
        controls.showMinimapButton:SetChecked(SW.db.showMinimapButton)
    end
    if controls.sizeSlider then
        controls.sizeSlider.slider:SetValue(SW.db.iconSize)
        controls.sizeSlider.valueText:SetText(SW.db.iconSize .. " px")
    end
end

function SW.CreateOptionsPanel()
    if SW.optionsPanel then
        return
    end

    local panel = CreateFrame("Frame", "SealWatchOptionsPanel", UIParent)
    panel.name = "SealWatch"

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("SealWatch")

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    subtitle:SetText("Tracks your active Paladin Seal (left) and Unsealed Wrath Echo stacks (right).")

    -- Action buttons row
    local unlockBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    unlockBtn:SetSize(160, 26)
    unlockBtn:SetPoint("TOPLEFT", subtitle, "BOTTOMLEFT", 0, -18)
    unlockBtn:SetText("Unlock & Move Icons")
    unlockBtn:SetScript("OnClick", function()
        SW.SetUnlocked(not SW.unlocked)
    end)
    controls.unlockBtn = unlockBtn

    local resetBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetBtn:SetSize(140, 26)
    resetBtn:SetPoint("LEFT", unlockBtn, "RIGHT", 10, 0)
    resetBtn:SetText("Reset Layout")
    resetBtn:SetScript("OnClick", function()
        SW.ResetLayout()
    end)

    -- Icon size slider
    local sizeSlider = CreateSizeSlider(panel, SW.MIN_ICON_SIZE, SW.MAX_ICON_SIZE, function(val)
        if SW.db and SW.db.iconSize ~= val then
            SW.SetIconSize(val)
        end
    end)
    sizeSlider:SetPoint("TOPLEFT", unlockBtn, "BOTTOMLEFT", 0, -22)
    controls.sizeSlider = sizeSlider

    -- Checkboxes
    local onlyInCombat = CreateCheckbox(panel, "Only show in combat", function(checked)
        SW.db.onlyInCombat = checked
        SW.UpdateDisplay()
    end)
    onlyInCombat:SetPoint("TOPLEFT", sizeSlider, "BOTTOMLEFT", -2, -16)
    controls.onlyInCombat = onlyInCombat

    local showNoSealWarning = CreateCheckbox(panel, "Show warning when in combat with no active Seal", function(checked)
        SW.db.showNoSealWarning = checked
        SW.UpdateDisplay()
    end)
    showNoSealWarning:SetPoint("TOPLEFT", onlyInCombat, "BOTTOMLEFT", 0, -8)
    controls.showNoSealWarning = showNoSealWarning

    local glowAtMaxStacks = CreateCheckbox(panel, "Glow Echo icon at 3 stacks (time to swap Seals)", function(checked)
        SW.db.glowAtMaxStacks = checked
        SW.UpdateDisplay()
    end)
    glowAtMaxStacks:SetPoint("TOPLEFT", showNoSealWarning, "BOTTOMLEFT", 0, -8)
    controls.glowAtMaxStacks = glowAtMaxStacks

    local soundAtMaxStacks = CreateCheckbox(panel, "Play subtle alert sound when reaching 3 Echo stacks", function(checked)
        SW.db.soundAtMaxStacks = checked
    end)
    soundAtMaxStacks:SetPoint("TOPLEFT", glowAtMaxStacks, "BOTTOMLEFT", 0, -8)
    controls.soundAtMaxStacks = soundAtMaxStacks

    local showMinimapButton = CreateCheckbox(panel, "Show Minimap button", function(checked)
        SW.db.showMinimapButton = checked
        if SW.UpdateMinimapButton then
            SW.UpdateMinimapButton()
        end
    end)
    showMinimapButton:SetPoint("TOPLEFT", soundAtMaxStacks, "BOTTOMLEFT", 0, -8)
    controls.showMinimapButton = showMinimapButton

    -- Slash commands reference
    local helpHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    helpHeader:SetPoint("TOPLEFT", showMinimapButton, "BOTTOMLEFT", 2, -22)
    helpHeader:SetText("Slash Commands")

    local helpBody = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    helpBody:SetPoint("TOPLEFT", helpHeader, "BOTTOMLEFT", 0, -6)
    helpBody:SetJustifyH("LEFT")
    helpBody:SetText(
        "/seal unlock   - Unlock icons to drag & resize (right-click to lock)\n" ..
        "/seal align    - Align & mirror Echo Stacks to Active Seal\n" ..
        "/seal size <N> - Set icon size (" .. SW.MIN_ICON_SIZE .. "-" .. SW.MAX_ICON_SIZE .. " px)\n" ..
        "/seal test     - Toggle combat preview (or '/seal test noseal')\n" ..
        "/seal minimap  - Toggle the minimap button\n" ..
        "/seal reset    - Reset positions and size to defaults\n" ..
        "/seal debug    - List current player buffs & Spell IDs in chat"
    )

    panel.refresh = SW.RefreshOptionsPanel
    panel:SetScript("OnShow", SW.RefreshOptionsPanel)

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
        SW.settingsCategory = category
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end

    SW.optionsPanel = panel
    SW.RefreshOptionsPanel()
end

function SW.OpenOptions()
    if Settings and Settings.OpenToCategory and SW.settingsCategory then
        local catId = SW.settingsCategory.GetID and SW.settingsCategory:GetID() or SW.settingsCategory.ID
        if catId then
            Settings.OpenToCategory(catId)
            return
        end
    end
    if InterfaceOptionsFrame_OpenToCategory and SW.optionsPanel then
        InterfaceOptionsFrame_OpenToCategory(SW.optionsPanel)
        InterfaceOptionsFrame_OpenToCategory(SW.optionsPanel)
    else
        SW.Print("Use /seal unlock, /seal size <28-128>, /seal test, /seal reset, or /seal debug.")
    end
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
        elseif cmd == "size" then
            local num = tonumber(arg)
            if not num then
                SW.Print("Usage: /seal size <" .. SW.MIN_ICON_SIZE .. "-" .. SW.MAX_ICON_SIZE .. "> (current: " .. SW.db.iconSize .. ")")
            else
                SW.SetIconSize(num)
                SW.RefreshOptionsPanel()
                SW.Print("Icon size set to " .. SW.db.iconSize .. " px.")
            end
        elseif cmd == "reset" then
            SW.ResetLayout()
        elseif cmd == "align" or cmd == "mirror" then
            SW.AlignIconsToSeal()
        elseif cmd == "minimap" then
            SW.db.showMinimapButton = not SW.db.showMinimapButton
            if SW.UpdateMinimapButton then
                SW.UpdateMinimapButton()
            end
            SW.RefreshOptionsPanel()
            SW.Print("Minimap button " .. (SW.db.showMinimapButton and "shown." or "hidden."))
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
            SW.Print("Commands: /seal, /seal unlock, /seal lock, /seal size <28-128>, /seal test [noseal], /seal reset, /seal debug")
        end
    end
end
