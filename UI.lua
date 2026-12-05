local _, SW = ...
local L = SW.L

-- Helper: create a crisp solid border around a frame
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

-- Helper: create a zero-taint animated pulsing glow overlay positioned BELOW textOverlay
local function CreatePulseGlow(parent, frameLevel, r, g, b)
    local glow = CreateFrame("Frame", nil, parent)
    glow:SetAllPoints(parent)
    glow:SetFrameLevel(frameLevel)

    local halo = glow:CreateTexture(nil, "ARTWORK")
    halo:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    halo:SetBlendMode("ADD")
    halo:SetVertexColor(r, g, b, 1)
    halo:SetPoint("CENTER", glow, "CENTER", 0, 0)
    glow.halo = halo

    glow.border = CreateBorder(glow, r, g, b, 1, 2, "ARTWORK")

    local ag = glow:CreateAnimationGroup()
    ag:SetLooping("REPEAT")

    local fadeOut = ag:CreateAnimation("Alpha")
    fadeOut:SetFromAlpha(1.0)
    fadeOut:SetToAlpha(0.45)
    fadeOut:SetDuration(0.55)
    fadeOut:SetSmoothing("IN_OUT")
    fadeOut:SetOrder(1)

    local fadeIn = ag:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(0.45)
    fadeIn:SetToAlpha(1.0)
    fadeIn:SetDuration(0.55)
    fadeIn:SetSmoothing("IN_OUT")
    fadeIn:SetOrder(2)

    glow.anim = ag

    function glow:UpdateLayout(size)
        local haloSize = math.floor(size * 1.72)
        self.halo:SetSize(haloSize, haloSize)
    end

    function glow:SetActive(active)
        if active then
            if not self:IsShown() then
                self:Show()
            end
            if not self.anim:IsPlaying() then
                self.anim:Play()
            end
        else
            if self.anim:IsPlaying() then
                self.anim:Stop()
            end
            self:Hide()
        end
    end

    glow:Hide()
    return glow
end

-- Helper: create 3 segmented glowing pip bars directly underneath an icon frame
local function CreatePipBar(parent, count)
    local container = CreateFrame("Frame", nil, parent)
    container:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, -4)
    container:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", 0, -4)
    container:SetFrameLevel(parent:GetFrameLevel() + 2)

    local pips = {}
    for i = 1, count do
        local pip = CreateFrame("Frame", nil, container)

        -- Dark recessed slot background
        local bg = pip:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(pip)
        bg:SetColorTexture(0.08, 0.08, 0.11, 0.90)
        pip.bg = bg

        -- Crisp 1px dark outer border
        pip.border = CreateBorder(pip, 0, 0, 0, 0.95, 1, "BORDER")

        -- Lit bar fill
        local fill = pip:CreateTexture(nil, "ARTWORK")
        fill:SetAllPoints(pip)
        fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        fill:SetVertexColor(1.0, 0.72, 0.18, 1.0)
        fill:Hide()
        pip.fill = fill

        -- Subtle top specular shine on lit pips
        local shine = pip:CreateTexture(nil, "OVERLAY")
        shine:SetPoint("TOPLEFT", pip, "TOPLEFT", 0, 0)
        shine:SetPoint("TOPRIGHT", pip, "TOPRIGHT", 0, 0)
        shine:SetHeight(2)
        shine:SetColorTexture(1, 0.96, 0.75, 0.45)
        shine:Hide()
        pip.shine = shine

        -- Extra additive glow at max stacks (3/3)
        local maxGlow = pip:CreateTexture(nil, "OVERLAY")
        maxGlow:SetAllPoints(pip)
        maxGlow:SetBlendMode("ADD")
        maxGlow:SetColorTexture(1.0, 0.85, 0.2, 0.35)
        maxGlow:Hide()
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

    function container:SetStacks(stacks, isMax)
        local n = tonumber(stacks) or 0
        for i, pip in ipairs(self.pips) do
            local active = (i <= n)
            pip.fill:SetShown(active)
            pip.shine:SetShown(active)
            pip.maxGlow:SetShown(active and isMax)
            if active then
                if isMax then
                    pip.fill:SetVertexColor(1.0, 0.90, 0.28, 1.0)
                    pip.border:SetColor(1.0, 0.82, 0.15, 1.0)
                else
                    pip.fill:SetVertexColor(1.0, 0.70, 0.15, 1.0)
                    pip.border:SetColor(0, 0, 0, 0.95)
                end
            else
                pip.border:SetColor(0, 0, 0, 0.95)
            end
        end
    end

    return container
end

-- Create one icon tracker widget (used for both Active Seal and Echo Stacks)
local function CreateIconFrame(frameName, posKey, unlockLabelText)
    local frame = CreateFrame("Frame", frameName, UIParent)
    frame:SetSize(SW.DEFAULTS.iconSize, SW.DEFAULTS.iconSize)
    frame:SetClampedToScreen(true)
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true)
    frame:EnableMouse(false)

    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(frame)
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.85)
    frame.bg = bg

    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(frame)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    frame.icon = icon

    frame.baseBorder = CreateBorder(frame, 0, 0, 0, 0.9, 2, "BORDER")

    -- Default WoW Cooldown swipe + built-in aura timer rounding
    local cooldown = CreateFrame("Cooldown", frameName .. "Cooldown", frame, "CooldownFrameTemplate")
    cooldown:SetAllPoints(icon)
    cooldown:SetReverse(true)
    cooldown:SetDrawEdge(true)
    cooldown:SetDrawBling(false)
    cooldown:SetHideCountdownNumbers(false)
    if cooldown.SetUseAuraDisplayTime then
        cooldown:SetUseAuraDisplayTime(true)
    end
    frame.cooldown = cooldown

    -- Glows live strictly ABOVE cooldown (+1) and strictly BELOW textOverlay (+3)
    local glowLevel = cooldown:GetFrameLevel() + 1
    frame.goldGlow = CreatePulseGlow(frame, glowLevel, 1.0, 0.82, 0.12)
    frame.redGlow = CreatePulseGlow(frame, glowLevel, 1.0, 0.15, 0.15)

    -- Text overlay stays strictly above both cooldown and glows so numbers & warnings remain crisp
    local textOverlay = CreateFrame("Frame", nil, frame)
    textOverlay:SetAllPoints(frame)
    textOverlay:SetFrameLevel(cooldown:GetFrameLevel() + 3)
    frame.textOverlay = textOverlay

    local stackText = textOverlay:CreateFontString(nil, "OVERLAY")
    stackText:SetFont(STANDARD_TEXT_FONT, 20, "OUTLINE")
    stackText:SetPoint("BOTTOMRIGHT", textOverlay, "BOTTOMRIGHT", -3, 2)
    stackText:SetJustifyH("RIGHT")
    stackText:SetTextColor(1, 1, 1, 1)
    stackText:Hide()
    frame.stackText = stackText

    local alertText = textOverlay:CreateFontString(nil, "OVERLAY")
    alertText:SetFont(STANDARD_TEXT_FONT, 13, "OUTLINE")
    alertText:SetPoint("CENTER", textOverlay, "CENTER", 0, 0)
    alertText:SetJustifyH("CENTER")
    alertText:SetTextColor(1, 0.25, 0.25, 1)
    alertText:Hide()
    frame.alertText = alertText

    local unlockLabel = textOverlay:CreateFontString(nil, "OVERLAY")
    unlockLabel:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    unlockLabel:SetPoint("BOTTOM", frame, "TOP", 0, 5)
    unlockLabel:SetTextColor(0.96, 0.55, 0.73, 1)
    unlockLabel:SetText(unlockLabelText)
    unlockLabel:Hide()
    frame.unlockLabel = unlockLabel

    -- Corner resize grip (visible only while unlocked)
    local resizeGrip = CreateFrame("Button", nil, textOverlay)
    resizeGrip:SetSize(16, 16)
    resizeGrip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -2)
    resizeGrip:SetFrameLevel(textOverlay:GetFrameLevel() + 5)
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
        self.goldGlow:UpdateLayout(size)
        self.redGlow:UpdateLayout(size)

        if self.pipBar then
            self.pipBar:UpdateLayout(size)
        end

        local stackFontSize = math.max(12, math.floor(size * 0.38))
        self.stackText:SetFont(STANDARD_TEXT_FONT, stackFontSize, "OUTLINE")

        local alertFontSize = math.max(9, math.floor(size * 0.22))
        self.alertText:SetFont(STANDARD_TEXT_FONT, alertFontSize, "OUTLINE")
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

function SW.ClearAuraCooldown(cooldown)
    cooldown._swLastStart = nil
    cooldown._swLastDuration = nil
    cooldown:Clear()
end

-- Apply aura duration to Cooldown frame safely, avoiding redundant SetCooldown resets
function SW.ApplyAuraCooldown(cooldown, aura)
    if not aura then
        SW.ClearAuraCooldown(cooldown)
        return
    end

    local aurasSecret = C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
    if not aurasSecret and aura.auraInstanceID and C_UnitAuras and C_UnitAuras.GetAuraDuration and cooldown.SetCooldownFromDurationObject then
        local ok, durationObj = pcall(C_UnitAuras.GetAuraDuration, "player", aura.auraInstanceID)
        if ok and durationObj then
            local setOk = pcall(cooldown.SetCooldownFromDurationObject, cooldown, durationObj)
            if setOk then
                cooldown._swLastStart = nil
                cooldown._swLastDuration = nil
                return
            end
        end
    end

    local duration = aura.duration
    local expirationTime = aura.expirationTime
    if not SW.IsSecret(duration) and not SW.IsSecret(expirationTime)
        and type(duration) == "number" and type(expirationTime) == "number"
        and duration > 0 and expirationTime > 0 then
        local startTime = expirationTime - duration
        local prevStart = cooldown._swLastStart
        local prevDur = cooldown._swLastDuration
        if not prevStart or not prevDur or math.abs(prevStart - startTime) > 0.05 or math.abs(prevDur - duration) > 0.05 then
            cooldown._swLastStart = startTime
            cooldown._swLastDuration = duration
            cooldown:SetCooldown(startTime, duration)
        end
    else
        SW.ClearAuraCooldown(cooldown)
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
    SW.echoFrame = CreateIconFrame("SealWatchEchoFrame", "echoPos", L.LABEL_ECHO_STACKS)
    SW.echoFrame.pipBar = CreatePipBar(SW.echoFrame, SW.MAX_ECHO_STACKS)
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
