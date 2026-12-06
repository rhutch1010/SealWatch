local _, SW = ...
local L = SW.L

-- Helper: create a crisp solid outer border around a frame
local function CreateBorder(parent, r, g, b, a, thickness, layer)
    local t = thickness or 2
    local drawLayer = layer or "OVERLAY"
    local border = {}

    local top = parent:CreateTexture(nil, drawLayer)
    top:SetColorTexture(r, g, b, a)
    top:SetPoint("TOPLEFT", parent, "TOPLEFT", -t, t)
    top:SetPoint("TOPRIGHT", parent, "TOPRIGHT", t, t)
    top:SetHeight(t)

    local bottom = parent:CreateTexture(nil, drawLayer)
    bottom:SetColorTexture(r, g, b, a)
    bottom:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", -t, -t)
    bottom:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", t, -t)
    bottom:SetHeight(t)

    local left = parent:CreateTexture(nil, drawLayer)
    left:SetColorTexture(r, g, b, a)
    left:SetPoint("TOPLEFT", parent, "TOPLEFT", -t, 0)
    left:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", -t, 0)
    left:SetWidth(t)

    local right = parent:CreateTexture(nil, drawLayer)
    right:SetColorTexture(r, g, b, a)
    right:SetPoint("TOPRIGHT", parent, "TOPRIGHT", t, 0)
    right:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", t, 0)
    right:SetWidth(t)

    border.textures = { top, bottom, left, right }

    function border:SetColor(nr, ng, nb, na)
        for _, tex in ipairs(self.textures) do
            tex:SetColorTexture(nr, ng, nb, na or 1)
        end
    end

    function border:SetShown(shown)
        for _, tex in ipairs(self.textures) do
            tex:SetShown(shown)
        end
    end

    return border
end

-- Helper: create an inset solid border strictly INSIDE a frame's bounds (never leaks outside)
local function CreateInsetBorder(parent, r, g, b, a, thickness, layer)
    local t = thickness or 3
    local drawLayer = layer or "ARTWORK"

    local top = parent:CreateTexture(nil, drawLayer)
    top:SetColorTexture(r, g, b, a)
    top:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    top:SetHeight(t)

    local bottom = parent:CreateTexture(nil, drawLayer)
    bottom:SetColorTexture(r, g, b, a)
    bottom:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    bottom:SetHeight(t)

    local left = parent:CreateTexture(nil, drawLayer)
    left:SetColorTexture(r, g, b, a)
    left:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -t)
    left:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, t)
    left:SetWidth(t)

    local right = parent:CreateTexture(nil, drawLayer)
    right:SetColorTexture(r, g, b, a)
    right:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, -t)
    right:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, t)
    right:SetWidth(t)

    return { top, bottom, left, right }
end

-- Helper: create a smooth repeating alpha pulse animation on a frame
local function AttachAlphaPulse(frame, minAlpha, duration)
    local ag = frame:CreateAnimationGroup()
    ag:SetLooping("REPEAT")

    local fadeOut = ag:CreateAnimation("Alpha")
    fadeOut:SetFromAlpha(1.0)
    fadeOut:SetToAlpha(minAlpha or 0.45)
    fadeOut:SetDuration(duration or 0.55)
    fadeOut:SetSmoothing("IN_OUT")
    fadeOut:SetOrder(1)

    local fadeIn = ag:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(minAlpha or 0.45)
    fadeIn:SetToAlpha(1.0)
    fadeIn:SetDuration(duration or 0.55)
    fadeIn:SetSmoothing("IN_OUT")
    fadeIn:SetOrder(2)

    return ag
end

-- Helper: configure a standard aura cooldown widget
local function CreateAuraCooldown(name, parent, anchorTarget)
    local cd = CreateFrame("Cooldown", name, parent, "CooldownFrameTemplate")
    cd:SetAllPoints(anchorTarget or parent)
    cd:SetReverse(true)
    cd:SetDrawEdge(true)
    cd:SetDrawBling(false)
    cd:SetHideCountdownNumbers(false)
    if cd.SetUseAuraDisplayTime then
        cd:SetUseAuraDisplayTime(true)
    end
    return cd
end

-- Helper: create 3 segmented glowing pip bars for Preview/Unlock mode
local function CreatePreviewPipBar(parent, count)
    local container = CreateFrame("Frame", nil, parent)
    container:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, -4)
    container:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", 0, -4)
    container:SetFrameLevel(parent:GetFrameLevel() + 2)

    local pips = {}
    for i = 1, count do
        local pip = CreateFrame("Frame", nil, container)

        local bg = pip:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(pip)
        bg:SetColorTexture(0.08, 0.08, 0.11, 0.90)
        pip.bg = bg

        pip.border = CreateBorder(pip, 1.0, 0.82, 0.15, 1.0, 1, "BORDER")

        local fill = pip:CreateTexture(nil, "ARTWORK")
        fill:SetAllPoints(pip)
        fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        fill:SetVertexColor(1.0, 0.90, 0.28, 1.0)
        pip.fill = fill

        local shine = pip:CreateTexture(nil, "OVERLAY")
        shine:SetPoint("TOPLEFT", pip, "TOPLEFT", 0, 0)
        shine:SetPoint("TOPRIGHT", pip, "TOPRIGHT", 0, 0)
        shine:SetHeight(2)
        shine:SetColorTexture(1, 0.96, 0.75, 0.45)
        pip.shine = shine

        local maxGlow = pip:CreateTexture(nil, "OVERLAY")
        maxGlow:SetAllPoints(pip)
        maxGlow:SetBlendMode("ADD")
        maxGlow:SetColorTexture(1.0, 0.85, 0.2, 0.35)
        pip.maxGlow = maxGlow

        pips[i] = pip
    end

    container.pips = pips
    container.count = count

    function container:UpdateLayout(iconSize)
        local pipHeight = math.max(6, math.floor(iconSize * 0.16))
        local gap = (iconSize < 42) and 2 or 3
        local totalGap = gap * (self.count - 1)
        local pipWidth = (iconSize - totalGap) / self.count

        self:SetHeight(pipHeight)
        for i, pip in ipairs(self.pips) do
            pip:ClearAllPoints()
            pip:SetSize(pipWidth, pipHeight)
            if i == 1 then
                pip:SetPoint("LEFT", self, "LEFT", 0, 0)
            else
                pip:SetPoint("LEFT", self.pips[i - 1], "RIGHT", gap, 0)
            end
            pip.shine:SetHeight(math.max(1, math.floor(pipHeight * 0.25)))
        end
    end

    return container
end

-- Create the pulsing crimson NO SEAL warning layer strictly INSIDE sealFrame
-- When a Seal buff is active, the opaque Blizzard AuraSlot covers 100% of this layer automatically
local function CreateNoSealLayer(parent)
    local layer = CreateFrame("Frame", nil, parent)
    layer:SetAllPoints(parent)
    layer:SetFrameLevel(parent:GetFrameLevel() + 1)

    local bg = layer:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(layer)
    bg:SetColorTexture(0.18, 0.02, 0.02, 0.94)

    local icon = layer:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(layer)
    icon:SetTexture(SW.TEXTURES.NO_SEAL)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon:SetDesaturated(true)
    icon:SetVertexColor(1, 0.32, 0.32, 0.85)

    -- Pulsing inner red glow + inset red border (never extends outside sealFrame)
    local pulseFrame = CreateFrame("Frame", nil, layer)
    pulseFrame:SetAllPoints(layer)
    pulseFrame:SetFrameLevel(layer:GetFrameLevel() + 1)

    local redWash = pulseFrame:CreateTexture(nil, "ARTWORK")
    redWash:SetAllPoints(pulseFrame)
    redWash:SetBlendMode("ADD")
    redWash:SetColorTexture(0.95, 0.12, 0.12, 0.28)

    CreateInsetBorder(pulseFrame, 1.0, 0.16, 0.16, 1.0, 3, "OVERLAY")
    layer.pulseAnim = AttachAlphaPulse(pulseFrame, 0.35, 0.50)

    local textFrame = CreateFrame("Frame", nil, layer)
    textFrame:SetAllPoints(layer)
    textFrame:SetFrameLevel(layer:GetFrameLevel() + 2)

    local alertText = textFrame:CreateFontString(nil, "OVERLAY")
    alertText:SetFont(STANDARD_TEXT_FONT, 13, "OUTLINE")
    alertText:SetPoint("CENTER", textFrame, "CENTER", 0, 0)
    alertText:SetJustifyH("CENTER")
    alertText:SetTextColor(1, 0.25, 0.25, 1)
    alertText:SetText(L.ALERT_NO_SEAL)
    layer.alertText = alertText

    function layer:UpdateLayout(size)
        local alertFontSize = math.max(9, math.floor(size * 0.22))
        self.alertText:SetFont(STANDARD_TEXT_FONT, alertFontSize, "OUTLINE")
    end

    function layer:SetActive(active)
        if active then
            if not self:IsShown() then
                self:Show()
            end
            if not self.pulseAnim:IsPlaying() then
                self.pulseAnim:Play()
            end
        else
            if self.pulseAnim:IsPlaying() then
                self.pulseAnim:Stop()
            end
            self:Hide()
        end
    end

    layer:Hide()
    return layer
end

-- Create the interactive preview layer shown ONLY during Unlock or /seal test
local function CreatePreviewLayer(parent, frameName, textureID, withPipsAndGlow)
    local layer = CreateFrame("Frame", nil, parent)
    layer:SetAllPoints(parent)
    layer:SetFrameLevel(parent:GetFrameLevel() + 8)

    local bg = layer:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(layer)
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.90)

    local icon = layer:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(layer)
    icon:SetTexture(textureID)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    layer.icon = icon

    layer.border = CreateBorder(layer, 0, 0, 0, 0.95, 2, "BORDER")
    layer.cooldown = CreateAuraCooldown(frameName .. "PreviewCooldown", layer, icon)

    if withPipsAndGlow then
        local glow = CreateFrame("Frame", nil, layer)
        glow:SetAllPoints(layer)
        glow:SetFrameLevel(layer.cooldown:GetFrameLevel() + 1)

        local halo = glow:CreateTexture(nil, "ARTWORK")
        halo:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        halo:SetBlendMode("ADD")
        halo:SetVertexColor(1.0, 0.82, 0.12, 1)
        halo:SetPoint("CENTER", glow, "CENTER", 0, 0)
        glow.halo = halo

        glow.border = CreateBorder(glow, 1.0, 0.82, 0.12, 1, 2, "ARTWORK")
        glow.anim = AttachAlphaPulse(glow, 0.45, 0.55)
        layer.goldGlow = glow

        layer.pipBar = CreatePreviewPipBar(layer, SW.MAX_ECHO_STACKS)
    end

    function layer:UpdateLayout(size)
        if self.goldGlow then
            local haloSize = math.floor(size * 1.72)
            self.goldGlow.halo:SetSize(haloSize, haloSize)
        end
        if self.pipBar then
            self.pipBar:UpdateLayout(size)
        end
    end

    function layer:ShowPreview(duration, remaining, showGlow)
        local startTime = GetTime() - (duration - remaining)
        self.cooldown:SetCooldown(startTime, duration)
        if self.goldGlow then
            local active = showGlow and true or false
            self.goldGlow:SetShown(active)
            if active then
                if not self.goldGlow.anim:IsPlaying() then
                    self.goldGlow.anim:Play()
                end
            elseif self.goldGlow.anim:IsPlaying() then
                self.goldGlow.anim:Stop()
            end
        end
        self:Show()
    end

    function layer:HidePreview()
        self.cooldown:Clear()
        if self.goldGlow and self.goldGlow.anim:IsPlaying() then
            self.goldGlow.anim:Stop()
        end
        self:Hide()
    end

    layer:Hide()
    return layer
end

-- Create one outer icon anchor frame (handles dragging, resizing, positioning, unlock chrome)
local function CreateIconFrame(frameName, posKey, unlockLabelText)
    local frame = CreateFrame("Frame", frameName, UIParent)
    frame:SetSize(SW.DEFAULTS.iconSize, SW.DEFAULTS.iconSize)
    frame:SetClampedToScreen(true)
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true)
    frame:EnableMouse(false)

    -- Live AuraContainer holder (showing/hiding this regular Frame is always combat-safe)
    local liveHolder = CreateFrame("Frame", nil, frame)
    liveHolder:SetAllPoints(frame)
    liveHolder:SetFrameLevel(frame:GetFrameLevel() + 4)
    frame.liveHolder = liveHolder

    -- Unlock chrome stays strictly above everything
    local unlockOverlay = CreateFrame("Frame", nil, frame)
    unlockOverlay:SetAllPoints(frame)
    unlockOverlay:SetFrameLevel(frame:GetFrameLevel() + 14)
    frame.unlockOverlay = unlockOverlay

    local unlockLabel = unlockOverlay:CreateFontString(nil, "OVERLAY")
    unlockLabel:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    unlockLabel:SetPoint("BOTTOM", frame, "TOP", 0, 5)
    unlockLabel:SetTextColor(0.96, 0.55, 0.73, 1)
    unlockLabel:SetText(unlockLabelText)
    unlockLabel:Hide()
    frame.unlockLabel = unlockLabel

    -- Corner resize grip (visible only while unlocked)
    local resizeGrip = CreateFrame("Button", nil, unlockOverlay)
    resizeGrip:SetSize(16, 16)
    resizeGrip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -2)
    resizeGrip:SetFrameLevel(unlockOverlay:GetFrameLevel() + 2)
    resizeGrip:Hide()

    local gripTex = resizeGrip:CreateTexture(nil, "OVERLAY")
    gripTex:SetAllPoints(resizeGrip)
    gripTex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    resizeGrip:SetNormalTexture(gripTex)

    local gripHi = resizeGrip:CreateTexture(nil, "HIGHLIGHT")
    gripHi:SetAllPoints(resizeGrip)
    gripHi:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    resizeGrip:SetHighlightTexture(gripHi)

    local resizing = false
    local startCursorX, startCursorY, startSize

    local function StopResizing(grip)
        if not resizing then
            return
        end
        resizing = false
        grip:SetScript("OnUpdate", nil)
        if SW.NotifyLayoutSettings then
            SW.NotifyLayoutSettings()
        end
    end

    resizeGrip:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or not SW.unlocked then
            return
        end
        resizing = true
        local scale = UIParent:GetEffectiveScale()
        local cx, cy = GetCursorPosition()
        startCursorX = cx / scale
        startCursorY = cy / scale
        startSize = SW.db.iconSize
        self:SetScript("OnUpdate", function()
            if not resizing or not SW.unlocked then
                StopResizing(self)
                return
            end
            local curScale = UIParent:GetEffectiveScale()
            local nx, ny = GetCursorPosition()
            local dx = (nx / curScale) - startCursorX
            local dy = startCursorY - (ny / curScale)
            local delta = (dx + dy) * 0.5
            local newSize = math.floor(SW.Clamp(startSize + delta, SW.MIN_ICON_SIZE, SW.MAX_ICON_SIZE) + 0.5)
            if newSize ~= SW.db.iconSize then
                SW.SetIconSize(newSize)
            end
        end)
    end)

    resizeGrip:SetScript("OnMouseUp", StopResizing)
    resizeGrip:SetScript("OnHide", StopResizing)
    frame.resizeGrip = resizeGrip

    -- Dragging while unlocked
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        if SW.unlocked then
            self:StartMoving()
        end
    end)

    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local cx, cy = self:GetCenter()
        local ux, uy = UIParent:GetCenter()
        if cx and cy and ux and uy then
            local x = math.floor(SW.Clamp((cx - ux) + 0.5, SW.POS_X_MIN, SW.POS_X_MAX))
            local y = math.floor(SW.Clamp((cy - uy) + 0.5, SW.POS_Y_MIN, SW.POS_Y_MAX))
            SW.db[posKey] = {
                point = "CENTER",
                relativePoint = "CENTER",
                x = x,
                y = y,
            }
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "CENTER", x, y)
            if SW.NotifyLayoutSettings then
                SW.NotifyLayoutSettings()
            end
        end
    end)

    -- Right-click while unlocked locks immediately
    frame:SetScript("OnMouseUp", function(_, button)
        if SW.unlocked and button == "RightButton" then
            SW.SetUnlocked(false)
        end
    end)

    -- Mouse wheel while unlocked adjusts icon size in 2px increments
    frame:EnableMouseWheel(false)
    frame:SetScript("OnMouseWheel", function(_, delta)
        if not SW.unlocked then
            return
        end
        SW.SetIconSize(SW.db.iconSize + (delta > 0 and 2 or -2))
        if SW.NotifyLayoutSettings then
            SW.NotifyLayoutSettings()
        end
    end)

    frame:SetScript("OnEnter", function(self)
        if not SW.unlocked then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(string.format(L.TOOLTIP_ICON_TITLE, unlockLabelText), 0.96, 0.55, 0.73)
        GameTooltip:AddLine(L.TOOLTIP_ICON_DRAG, 1, 1, 1)
        GameTooltip:AddLine(string.format(L.TOOLTIP_ICON_RESIZE, SW.db.iconSize), 1, 1, 1)
        GameTooltip:AddLine(L.TOOLTIP_ICON_LOCK, 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    frame.posKey = posKey

    function frame:ApplySize(size)
        self:SetSize(size, size)
        if self.noSealLayer then
            self.noSealLayer:UpdateLayout(size)
        end
        if self.previewLayer then
            self.previewLayer:UpdateLayout(size)
        end
    end

    function frame:ApplyPosition()
        local pos = SW.db[self.posKey] or SW.DEFAULTS[self.posKey]
        self:ClearAllPoints()
        self:SetPoint(pos.point or "CENTER", UIParent, pos.relativePoint or "CENTER", pos.x or 0, pos.y or 0)
    end

    function frame:SetUnlockVisuals(unlocked)
        if not unlocked then
            StopResizing(self.resizeGrip)
            self:StopMovingOrSizing()
        end
        self:SetFrameStrata(unlocked and "DIALOG" or "MEDIUM")
        self:EnableMouse(unlocked)
        self:EnableMouseWheel(unlocked)
        self.unlockLabel:SetShown(unlocked)
        self.resizeGrip:SetShown(unlocked)
    end

    frame:Hide()
    return frame
end

-- Apply pip bar height, 1/3 & 2/3 dividers, and halo/pipGlow dimensions
local function ApplyLiveEchoWidgetGeometry(iconSize)
    local pipHeight = math.max(6, math.floor(iconSize * 0.16))
    local divWidth = (iconSize < 42) and 2 or 3

    local pipW = SW.liveEchoPipWidgets
    if pipW then
        pcall(function()
            pipW.pipHolder:SetHeight(pipHeight)
            pipW.shine:SetHeight(math.max(1, math.floor(pipHeight * 0.25)))
            local third = iconSize / 3
            pipW.div1:SetWidth(divWidth)
            pipW.div1:ClearAllPoints()
            pipW.div1:SetPoint("TOP", pipW.pipOverlay, "TOPLEFT", third, 0)
            pipW.div1:SetPoint("BOTTOM", pipW.pipOverlay, "BOTTOMLEFT", third, 0)
            pipW.div2:SetWidth(divWidth)
            pipW.div2:ClearAllPoints()
            pipW.div2:SetPoint("TOP", pipW.pipOverlay, "TOPLEFT", third * 2, 0)
            pipW.div2:SetPoint("BOTTOM", pipW.pipOverlay, "BOTTOMLEFT", third * 2, 0)
        end)
    end

    local glowW = SW.liveEchoGlowWidgets
    if glowW then
        pcall(function()
            local haloSize = math.floor(iconSize * 1.72)
            glowW.halo:SetSize(haloSize, haloSize)
            glowW.pipGlow:SetHeight(pipHeight)
        end)
    end
end

-- Helper: update live AuraContainer child dimensions (pip height, dividers, glow halo) safely out of combat
function SW.UpdateLiveAuraLayout(size)
    local iconSize = size or (SW.db and SW.db.iconSize) or SW.DEFAULTS.iconSize
    if SW.AreAurasRestricted and SW.AreAurasRestricted() then
        SW.pendingAuraLayoutRefresh = true
        return
    end
    SW.pendingAuraLayoutRefresh = false
    ApplyLiveEchoWidgetGeometry(iconSize)
end

-- Build Blizzard's native CustomAuraContainerTemplate slots for combat-safe Seal & Echo tracking
function SW.InitAuraContainers(sealIncludeIDs, echoIncludeIDs)
    if SW.sealAuraContainer then
        return true
    end

    local initialSize = (SW.db and SW.db.iconSize) or SW.DEFAULTS.iconSize
    local interpImmediate = (Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate) or nil
    local ok, err = pcall(function()
        -- 1. Active Seal AuraContainer (slot covers noSealLayer when a Seal is active)
        local sealHolder = SW.sealFrame.liveHolder
        local sealContainer = CreateFrame("AuraContainer", "SealWatchSealAuraContainer", sealHolder, "CustomAuraContainerTemplate")
        sealContainer:SetAllPoints(sealHolder)
        sealContainer:SetEditModePreviewEnabled(false)
        sealContainer:SetUnit("player")

        sealContainer:AddAuraSlot("seal", "HELPFUL", {
            candidateFilters = {
                includeSpellIDs = sealIncludeIDs,
            },
            initializeFrame = function(auraFrame)
                -- Anchor directly to sealHolder so CustomAuraContainer's 0x0 flow layout never affects slot size
                auraFrame:SetAllPoints(sealHolder)
                pcall(auraFrame.EnableMouse, auraFrame, false)

                -- Fully opaque background ensures zero bleed from noSealLayer underneath
                local bg = auraFrame:CreateTexture(nil, "BACKGROUND")
                bg:SetAllPoints(auraFrame)
                bg:SetColorTexture(0.05, 0.05, 0.05, 1.0)

                local icon = auraFrame:CreateTexture(nil, "ARTWORK")
                icon:SetAllPoints(auraFrame)
                icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

                CreateBorder(auraFrame, 0, 0, 0, 0.95, 2, "BORDER")

                local cooldown = CreateAuraCooldown("SealWatchLiveSealCooldown", auraFrame, icon)

                auraFrame:SetIcon(icon)
                auraFrame:SetDurationCooldown(cooldown)
            end,
        })

        sealContainer:SetEnabled(true)
        SW.sealAuraContainer = sealContainer

        -- 2. Echo Stacks AuraContainer ("echo" for icon/timer/3-pip bar, "echoGlow" for 3-stack golden glow)
        local echoHolder = SW.echoFrame.liveHolder
        local echoContainer = CreateFrame("AuraContainer", "SealWatchEchoAuraContainer", echoHolder, "CustomAuraContainerTemplate")
        echoContainer:SetAllPoints(echoHolder)
        echoContainer:SetEditModePreviewEnabled(false)
        echoContainer:SetUnit("player")

        echoContainer:AddAuraSlot("echo", "HELPFUL", {
            candidateFilters = {
                includeSpellIDs = echoIncludeIDs,
            },
            initializeFrame = function(auraFrame)
                auraFrame:SetAllPoints(echoHolder)
                pcall(auraFrame.EnableMouse, auraFrame, false)
                auraFrame:SetFrameLevel(echoContainer:GetFrameLevel() + 1)

                local bg = auraFrame:CreateTexture(nil, "BACKGROUND")
                bg:SetAllPoints(auraFrame)
                bg:SetColorTexture(0.05, 0.05, 0.05, 0.92)

                local icon = auraFrame:CreateTexture(nil, "ARTWORK")
                icon:SetAllPoints(auraFrame)
                icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

                CreateBorder(auraFrame, 0, 0, 0, 0.95, 2, "BORDER")

                local cooldown = CreateAuraCooldown("SealWatchLiveEchoCooldown", auraFrame, icon)

                -- 3-segment golden pip bar directly underneath the Echo icon
                local pipHolder = CreateFrame("Frame", nil, auraFrame)
                pipHolder:SetPoint("TOPLEFT", auraFrame, "BOTTOMLEFT", 0, -4)
                pipHolder:SetPoint("TOPRIGHT", auraFrame, "BOTTOMRIGHT", 0, -4)
                pipHolder:SetFrameLevel(auraFrame:GetFrameLevel() + 2)

                local pipBg = pipHolder:CreateTexture(nil, "BACKGROUND")
                pipBg:SetAllPoints(pipHolder)
                pipBg:SetColorTexture(0.08, 0.08, 0.11, 0.92)

                CreateBorder(pipHolder, 0, 0, 0, 0.95, 1, "BORDER")

                local pipBar = CreateFrame("StatusBar", nil, pipHolder)
                pipBar:SetAllPoints(pipHolder)
                pipBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
                pipBar:SetStatusBarColor(1.0, 0.76, 0.16, 1.0)
                pipBar:SetMinMaxValues(0, SW.MAX_ECHO_STACKS)

                local pipOverlay = CreateFrame("Frame", nil, pipHolder)
                pipOverlay:SetAllPoints(pipHolder)
                pipOverlay:SetFrameLevel(pipBar:GetFrameLevel() + 2)

                local shine = pipOverlay:CreateTexture(nil, "ARTWORK")
                shine:SetPoint("TOPLEFT", pipOverlay, "TOPLEFT", 0, 0)
                shine:SetPoint("TOPRIGHT", pipOverlay, "TOPRIGHT", 0, 0)
                shine:SetColorTexture(1, 0.96, 0.75, 0.32)

                local div1 = pipOverlay:CreateTexture(nil, "OVERLAY")
                div1:SetColorTexture(0.02, 0.02, 0.03, 1.0)

                local div2 = pipOverlay:CreateTexture(nil, "OVERLAY")
                div2:SetColorTexture(0.02, 0.02, 0.03, 1.0)

                SW.liveEchoPipWidgets = {
                    pipHolder = pipHolder,
                    pipOverlay = pipOverlay,
                    shine = shine,
                    div1 = div1,
                    div2 = div2,
                }
                -- Apply geometry immediately inside initializeFrame so mid-combat /reload renders dividers correctly
                ApplyLiveEchoWidgetGeometry(initialSize)

                auraFrame:SetIcon(icon)
                auraFrame:SetDurationCooldown(cooldown)
                auraFrame:SetApplicationBar(pipBar, {
                    minApplications = 0,
                    maxApplications = SW.MAX_ECHO_STACKS,
                    interpolation = interpImmediate,
                })
            end,
        })

        -- Dedicated 3-stack threshold glow slot: SetApplicationBar hides glowBar whenever stacks < 3
        echoContainer:AddAuraSlot("echoGlow", "HELPFUL", {
            candidateFilters = {
                includeSpellIDs = echoIncludeIDs,
            },
            initializeFrame = function(auraFrame)
                auraFrame:SetAllPoints(echoHolder)
                pcall(auraFrame.EnableMouse, auraFrame, false)
                auraFrame:SetFrameLevel(echoContainer:GetFrameLevel() + 5)

                local glowBar = CreateFrame("StatusBar", nil, auraFrame)
                glowBar:SetAllPoints(auraFrame)
                glowBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
                glowBar:SetStatusBarColor(0, 0, 0, 0)
                glowBar:SetMinMaxValues(SW.MAX_ECHO_STACKS, SW.MAX_ECHO_STACKS + 1)

                local glowVisual = CreateFrame("Frame", nil, glowBar)
                glowVisual:SetAllPoints(glowBar)

                local halo = glowVisual:CreateTexture(nil, "ARTWORK")
                halo:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
                halo:SetBlendMode("ADD")
                halo:SetVertexColor(1.0, 0.82, 0.12, 1.0)
                halo:SetPoint("CENTER", glowVisual, "CENTER", 0, 0)

                CreateBorder(glowVisual, 1.0, 0.85, 0.15, 1.0, 2, "ARTWORK")

                -- Bright golden shimmer & border on the 3 pip bars once max stacks are reached
                local pipGlow = CreateFrame("Frame", nil, glowVisual)
                pipGlow:SetPoint("TOPLEFT", glowVisual, "BOTTOMLEFT", 0, -4)
                pipGlow:SetPoint("TOPRIGHT", glowVisual, "BOTTOMRIGHT", 0, -4)

                local pipShimmer = pipGlow:CreateTexture(nil, "ARTWORK")
                pipShimmer:SetAllPoints(pipGlow)
                pipShimmer:SetBlendMode("ADD")
                pipShimmer:SetColorTexture(1.0, 0.88, 0.24, 0.36)

                CreateBorder(pipGlow, 1.0, 0.85, 0.15, 1.0, 1, "OVERLAY")

                SW.liveEchoGlowWidgets = {
                    halo = halo,
                    pipGlow = pipGlow,
                }
                ApplyLiveEchoWidgetGeometry(initialSize)

                -- Register the pulse animation on auraFrame via Blizzard's native AddAuraShownAnimation so
                -- Blizzard starts/stops it cleanly on aura lifecycle while glowBar gates visibility to >= 3 stacks
                local ag = AttachAlphaPulse(auraFrame, 0.45, 0.55)
                auraFrame:AddAuraShownAnimation(ag)

                auraFrame:SetApplicationBar(glowBar, {
                    minApplications = SW.MAX_ECHO_STACKS,
                    maxApplications = SW.MAX_ECHO_STACKS + 1,
                    interpolation = interpImmediate,
                })
            end,
        })

        echoContainer:SetAuraSlotEnabled("echoGlow", SW.db.glowAtMaxStacks and true or false)
        echoContainer:SetEnabled(true)
        SW.echoAuraContainer = echoContainer
    end)

    if not ok then
        SW.auraContainerError = tostring(err)
        return false
    end

    SW.auraContainerReady = true
    SW.UpdateLiveAuraLayout(SW.db.iconSize)
    return true
end

-- Update candidate spell ID filter maps on live AuraContainers (safe out of combat)
function SW.UpdateAuraContainerFilters(sealIncludeIDs, echoIncludeIDs)
    if SW.sealAuraContainer then
        pcall(SW.sealAuraContainer.SetAuraSlotCandidateFilters, SW.sealAuraContainer, "seal", {
            includeSpellIDs = sealIncludeIDs,
        })
    end
    if SW.echoAuraContainer then
        pcall(SW.echoAuraContainer.SetAuraSlotCandidateFilters, SW.echoAuraContainer, "echo", {
            includeSpellIDs = echoIncludeIDs,
        })
        pcall(SW.echoAuraContainer.SetAuraSlotCandidateFilters, SW.echoAuraContainer, "echoGlow", {
            includeSpellIDs = echoIncludeIDs,
        })
    end
end

function SW.SetEchoGlowEnabled(enabled)
    if SW.echoAuraContainer then
        pcall(SW.echoAuraContainer.SetAuraSlotEnabled, SW.echoAuraContainer, "echoGlow", enabled and true or false)
    end
end

-- Helper: size a button to fit localized text with generous padding
local function FitButtonWidth(btn, minWidth)
    local textWidth = btn:GetFontString() and btn:GetFontString():GetStringWidth() or 0
    local width = math.max(minWidth or 92, math.ceil(textWidth) + 24)
    btn:SetSize(width, 22)
    return width
end

local function CreateUnlockBar()
    local bar = CreateFrame("Frame", "SealWatchUnlockBar", UIParent)
    bar:SetHeight(64)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -90)
    bar:SetClampedToScreen(true)
    bar:SetFrameStrata("DIALOG")
    bar:SetMovable(true)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", bar.StartMoving)
    bar:SetScript("OnDragStop", bar.StopMovingOrSizing)

    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(bar)
    bg:SetColorTexture(0.08, 0.08, 0.12, 0.92)

    bar.border = CreateBorder(bar, 0.96, 0.55, 0.73, 0.9, 1, "BORDER")

    local text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("TOP", bar, "TOP", 0, -9)
    text:SetText(L.UNLOCK_BAR_TITLE)

    local lockBtn = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    lockBtn:SetText(L.BTN_LOCK_ICONS)
    lockBtn:SetScript("OnClick", function()
        SW.SetUnlocked(false)
    end)

    local alignBtn = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    alignBtn:SetText(L.BTN_ALIGN_ICONS)
    alignBtn:SetScript("OnClick", function()
        SW.AlignIconsToSeal()
    end)
    alignBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L.TOOLTIP_ALIGN_TITLE, 0.96, 0.55, 0.73)
        GameTooltip:AddLine(L.TOOLTIP_ALIGN_LINE1, 1, 1, 1)
        GameTooltip:AddLine(L.TOOLTIP_ALIGN_LINE2, 1, 1, 1)
        GameTooltip:Show()
    end)
    alignBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local resetBtn = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    resetBtn:SetText(L.BTN_RESET)
    resetBtn:SetScript("OnClick", function()
        SW.ResetLayout()
    end)

    local optsBtn = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    optsBtn:SetText(L.BTN_SETTINGS)
    optsBtn:SetScript("OnClick", function()
        SW.SetUnlocked(false, true)
        SW.OpenOptions()
    end)

    -- Dynamic horizontal layout so localized button labels never clip or overlap
    local buttons = { lockBtn, alignBtn, resetBtn, optsBtn }
    local gap = 8
    local padX = 16
    local totalBtnWidth = 0
    for i, btn in ipairs(buttons) do
        local w = FitButtonWidth(btn, 88)
        totalBtnWidth = totalBtnWidth + w
        if i > 1 then
            totalBtnWidth = totalBtnWidth + gap
        end
    end

    local titleWidth = (text:GetStringWidth() or 320) + (padX * 2)
    local barWidth = math.max(totalBtnWidth + (padX * 2), titleWidth, 420)
    bar:SetWidth(barWidth)

    local startX = -totalBtnWidth * 0.5
    local cursorX = startX
    for _, btn in ipairs(buttons) do
        local w = btn:GetWidth()
        btn:SetPoint("BOTTOMLEFT", bar, "BOTTOM", cursorX, 8)
        cursorX = cursorX + w + gap
    end

    bar:Hide()
    return bar
end

function SW.CreateUI()
    if SW.sealFrame then
        return
    end

    SW.sealFrame = CreateIconFrame("SealWatchSealFrame", "sealPos", L.LABEL_ACTIVE_SEAL)
    SW.sealFrame.noSealLayer = CreateNoSealLayer(SW.sealFrame)
    SW.sealFrame.previewLayer = CreatePreviewLayer(SW.sealFrame, "SealWatchSealFrame", SW.TEXTURES.PREVIEW_SEAL, false)

    SW.echoFrame = CreateIconFrame("SealWatchEchoFrame", "echoPos", L.LABEL_ECHO_STACKS)
    SW.echoFrame.previewLayer = CreatePreviewLayer(SW.echoFrame, "SealWatchEchoFrame", SW.TEXTURES.PREVIEW_ECHO, true)

    SW.unlockBar = CreateUnlockBar()

    SW.ApplyAllLayout()
end

function SW.ApplyAllLayout()
    if not SW.sealFrame or not SW.echoFrame then
        return
    end
    local size = SW.Clamp(SW.db.iconSize or SW.DEFAULTS.iconSize, SW.MIN_ICON_SIZE, SW.MAX_ICON_SIZE)
    SW.db.iconSize = size

    SW.sealFrame:ApplySize(size)
    SW.echoFrame:ApplySize(size)
    SW.sealFrame:ApplyPosition()
    SW.echoFrame:ApplyPosition()
    SW.UpdateLiveAuraLayout(size)
end

function SW.SetIconSize(size)
    local clamped = math.floor(SW.Clamp(tonumber(size) or SW.DEFAULTS.iconSize, SW.MIN_ICON_SIZE, SW.MAX_ICON_SIZE) + 0.5)
    SW.db.iconSize = clamped
    SW.ApplyAllLayout()
end

function SW.AlignIconsToSeal()
    local sealPos = SW.db.sealPos or SW.DEFAULTS.sealPos
    local sx = sealPos.x or SW.DEFAULTS.sealPos.x
    local sy = sealPos.y or SW.DEFAULTS.sealPos.y

    if math.abs(sx) < 1 then
        sx = -math.max(SW.db.iconSize or SW.DEFAULTS.iconSize, 64)
        SW.db.sealPos = {
            point = "CENTER",
            relativePoint = "CENTER",
            x = sx,
            y = sy,
        }
    end

    SW.db.echoPos = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = -sx,
        y = sy,
    }

    SW.ApplyAllLayout()
    if SW.NotifyLayoutSettings then
        SW.NotifyLayoutSettings()
    end
    SW.Print(string.format(L.ICONS_ALIGNED, math.abs(sx), sy))
end

function SW.ResetLayout()
    SW.db.iconSize = SW.DEFAULTS.iconSize
    SW.db.sealPos = SW.CopyDefaults(SW.DEFAULTS.sealPos, {})
    SW.db.echoPos = SW.CopyDefaults(SW.DEFAULTS.echoPos, {})
    SW.ApplyAllLayout()
    if SW.NotifyLayoutSettings then
        SW.NotifyLayoutSettings()
    end
    SW.Print(L.LAYOUT_RESET)
end
