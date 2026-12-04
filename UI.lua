local _, SW = ...

local MIN_ICON_SIZE = 28
local MAX_ICON_SIZE = 128

SW.MIN_ICON_SIZE = MIN_ICON_SIZE
SW.MAX_ICON_SIZE = MAX_ICON_SIZE

-- Helper: create a crisp 1px-style solid border around a frame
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

-- Helper: create a zero-taint animated pulsing glow overlay
local function CreatePulseGlow(parent, r, g, b)
    local glow = CreateFrame("Frame", nil, parent)
    glow:SetAllPoints(parent)
    glow:SetFrameLevel(parent:GetFrameLevel() + 4)

    -- Outer additive halo using standard Blizzard action button border glow
    local halo = glow:CreateTexture(nil, "OVERLAY")
    halo:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    halo:SetBlendMode("ADD")
    halo:SetVertexColor(r, g, b, 1)
    halo:SetPoint("CENTER", glow, "CENTER", 0, 0)
    glow.halo = halo

    -- Crisp glowing inner/outer border
    glow.border = CreateBorder(glow, r, g, b, 1, 2, "OVERLAY")

    -- Smooth repeating pulse animation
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
        -- ActionButton-Border texture has transparent padding; ~1.7x aligns tightly with the icon edge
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

-- Create one icon tracker widget (used for both Seal and Echo Stacks)
local function CreateIconFrame(frameName, posKey, unlockLabelText)
    local frame = CreateFrame("Frame", frameName, UIParent)
    frame:SetSize(SW.DEFAULTS.iconSize, SW.DEFAULTS.iconSize)
    frame:SetClampedToScreen(true)
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true)
    frame:EnableMouse(false)

    -- Background behind icon
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(frame)
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.85)
    frame.bg = bg

    -- Main spell icon (cropped to remove default WoW bevel)
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(frame)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    frame.icon = icon

    -- Subtle dark border
    frame.baseBorder = CreateBorder(frame, 0, 0, 0, 0.9, 2, "BORDER")

    -- Default WoW Cooldown swipe + built-in remaining duration countdown numbers
    local cooldown = CreateFrame("Cooldown", frameName .. "Cooldown", frame, "CooldownFrameTemplate")
    cooldown:SetAllPoints(icon)
    cooldown:SetReverse(true)
    cooldown:SetDrawEdge(true)
    cooldown:SetDrawBling(false)
    cooldown:SetHideCountdownNumbers(false)
    frame.cooldown = cooldown

    -- Overlay frame above cooldown so stack counts & warning text stay crisp and never get dimmed by the swipe
    local textOverlay = CreateFrame("Frame", nil, frame)
    textOverlay:SetAllPoints(frame)
    textOverlay:SetFrameLevel(cooldown:GetFrameLevel() + 3)
    frame.textOverlay = textOverlay

    -- Stack count text (bottom-right, scales with icon size)
    local stackText = textOverlay:CreateFontString(nil, "OVERLAY")
    stackText:SetFont(STANDARD_TEXT_FONT, 20, "OUTLINE")
    stackText:SetPoint("BOTTOMRIGHT", textOverlay, "BOTTOMRIGHT", -3, 2)
    stackText:SetJustifyH("RIGHT")
    stackText:SetTextColor(1, 1, 1, 1)
    stackText:Hide()
    frame.stackText = stackText

    -- Center alert text (used for "NO SEAL" warning)
    local alertText = textOverlay:CreateFontString(nil, "OVERLAY")
    alertText:SetFont(STANDARD_TEXT_FONT, 13, "OUTLINE")
    alertText:SetPoint("CENTER", textOverlay, "CENTER", 0, 0)
    alertText:SetJustifyH("CENTER")
    alertText:SetTextColor(1, 0.25, 0.25, 1)
    alertText:Hide()
    frame.alertText = alertText

    -- Golden 3-stack glow (used on Echo icon)
    frame.goldGlow = CreatePulseGlow(frame, 1.0, 0.82, 0.12)

    -- Red warning glow (used on Seal icon when missing Seal in combat)
    frame.redGlow = CreatePulseGlow(frame, 1.0, 0.15, 0.15)

    -- Unlock mode label above icon
    local unlockLabel = textOverlay:CreateFontString(nil, "OVERLAY")
    unlockLabel:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    unlockLabel:SetPoint("BOTTOM", frame, "TOP", 0, 5)
    unlockLabel:SetTextColor(0.96, 0.55, 0.73, 1) -- Paladin pink
    unlockLabel:SetText(unlockLabelText)
    unlockLabel:Hide()
    frame.unlockLabel = unlockLabel

    -- Unlock mode corner resize grip (bottom-right)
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
            if not resizing then
                return
            end
            local curScale = UIParent:GetEffectiveScale()
            local nx, ny = GetCursorPosition()
            local dx = (nx / curScale) - startCursorX
            local dy = startCursorY - (ny / curScale)
            local delta = (dx + dy) * 0.5
            local newSize = math.floor(SW.Clamp(startSize + delta, MIN_ICON_SIZE, MAX_ICON_SIZE) + 0.5)
            if newSize ~= SW.db.iconSize then
                SW.SetIconSize(newSize)
            end
        end)
    end)

    resizeGrip:SetScript("OnMouseUp", function(self)
        if not resizing then
            return
        end
        resizing = false
        self:SetScript("OnUpdate", nil)
        if SW.RefreshOptionsPanel then
            SW.RefreshOptionsPanel()
        end
    end)

    resizeGrip:SetScript("OnHide", function(self)
        if resizing then
            resizing = false
            self:SetScript("OnUpdate", nil)
        end
    end)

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
            local x = math.floor((cx - ux) + 0.5)
            local y = math.floor((cy - uy) + 0.5)
            SW.db[posKey] = {
                point = "CENTER",
                relativePoint = "CENTER",
                x = x,
                y = y,
            }
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "CENTER", x, y)
        end
    end)

    -- Right-click while unlocked to lock immediately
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
        if SW.RefreshOptionsPanel then
            SW.RefreshOptionsPanel()
        end
    end)

    -- Tooltip hint while unlocked
    frame:SetScript("OnEnter", function(self)
        if not SW.unlocked then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("SealWatch - " .. unlockLabelText, 0.96, 0.55, 0.73)
        GameTooltip:AddLine("Left-drag: Move icon", 1, 1, 1)
        GameTooltip:AddLine("Drag corner / Scroll wheel: Resize (" .. SW.db.iconSize .. "px)", 1, 1, 1)
        GameTooltip:AddLine("Right-click: Lock", 0.7, 0.7, 0.7)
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
        self:SetFrameStrata(unlocked and "DIALOG" or "MEDIUM")
        self:EnableMouse(unlocked)
        self:EnableMouseWheel(unlocked)
        self.unlockLabel:SetShown(unlocked)
        self.resizeGrip:SetShown(unlocked)
    end

    frame:Hide()
    return frame
end

-- Apply aura duration to Cooldown frame safely (12.0 DurationObject first, numeric fallback)
function SW.ApplyAuraCooldown(cooldown, aura)
    if not aura then
        cooldown:Clear()
        return
    end

    if aura.auraInstanceID and C_UnitAuras and C_UnitAuras.GetAuraDuration and cooldown.SetCooldownFromDurationObject then
        local ok, durationObj = pcall(C_UnitAuras.GetAuraDuration, "player", aura.auraInstanceID)
        if ok and durationObj then
            local setOk = pcall(cooldown.SetCooldownFromDurationObject, cooldown, durationObj)
            if setOk then
                return
            end
        end
    end

    local duration = aura.duration
    local expirationTime = aura.expirationTime
    if not SW.IsSecret(duration) and not SW.IsSecret(expirationTime)
        and type(duration) == "number" and type(expirationTime) == "number"
        and duration > 0 and expirationTime > 0 then
        cooldown:SetCooldown(expirationTime - duration, duration)
    else
        cooldown:Clear()
    end
end

local function CreateUnlockBar()
    local bar = CreateFrame("Frame", "SealWatchUnlockBar", UIParent)
    bar:SetSize(440, 62)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -90)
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
    text:SetPoint("TOP", bar, "TOP", 0, -8)
    text:SetText("|cffF48CBASealWatch Unlocked|r - Drag icons to move, corner/scroll to resize")

    local lockBtn = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    lockBtn:SetSize(96, 22)
    lockBtn:SetPoint("BOTTOM", bar, "BOTTOM", -156, 8)
    lockBtn:SetText("Lock Icons")
    lockBtn:SetScript("OnClick", function()
        SW.SetUnlocked(false)
    end)

    local alignBtn = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    alignBtn:SetSize(96, 22)
    alignBtn:SetPoint("BOTTOM", bar, "BOTTOM", -52, 8)
    alignBtn:SetText("Align Icons")
    alignBtn:SetScript("OnClick", function()
        SW.AlignIconsToSeal()
    end)
    alignBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Align Icons", 0.96, 0.55, 0.73)
        GameTooltip:AddLine("Matches Echo Stacks height and mirrors its", 1, 1, 1)
        GameTooltip:AddLine("distance from center using Active Seal.", 1, 1, 1)
        GameTooltip:Show()
    end)
    alignBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local resetBtn = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    resetBtn:SetSize(96, 22)
    resetBtn:SetPoint("BOTTOM", bar, "BOTTOM", 52, 8)
    resetBtn:SetText("Reset")
    resetBtn:SetScript("OnClick", function()
        SW.ResetLayout()
    end)

    local optsBtn = CreateFrame("Button", nil, bar, "UIPanelButtonTemplate")
    optsBtn:SetSize(96, 22)
    optsBtn:SetPoint("BOTTOM", bar, "BOTTOM", 156, 8)
    optsBtn:SetText("Settings")
    optsBtn:SetScript("OnClick", function()
        SW.SetUnlocked(false)
        SW.OpenOptions()
    end)

    bar:Hide()
    return bar
end

function SW.CreateUI()
    if SW.sealFrame then
        return
    end

    SW.sealFrame = CreateIconFrame("SealWatchSealFrame", "sealPos", "Active Seal")
    SW.echoFrame = CreateIconFrame("SealWatchEchoFrame", "echoPos", "Echo Stacks")
    SW.unlockBar = CreateUnlockBar()

    SW.ApplyAllLayout()
end

function SW.ApplyAllLayout()
    if not SW.sealFrame or not SW.echoFrame then
        return
    end
    local size = SW.Clamp(SW.db.iconSize or SW.DEFAULTS.iconSize, MIN_ICON_SIZE, MAX_ICON_SIZE)
    SW.db.iconSize = size

    SW.sealFrame:ApplySize(size)
    SW.echoFrame:ApplySize(size)
    SW.sealFrame:ApplyPosition()
    SW.echoFrame:ApplyPosition()
end

function SW.SetIconSize(size)
    local clamped = math.floor(SW.Clamp(tonumber(size) or SW.DEFAULTS.iconSize, MIN_ICON_SIZE, MAX_ICON_SIZE) + 0.5)
    SW.db.iconSize = clamped
    SW.ApplyAllLayout()
end

function SW.AlignIconsToSeal()
    local sealPos = SW.db.sealPos or SW.DEFAULTS.sealPos
    local sx = sealPos.x or SW.DEFAULTS.sealPos.x
    local sy = sealPos.y or SW.DEFAULTS.sealPos.y

    -- If Active Seal is dead-center horizontally, give a sensible symmetric offset so icons don't overlap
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
    SW.Print(string.format("Aligned Echo Stacks horizontally with Active Seal (distance: %d px, Y: %d).", math.abs(sx), sy))
end

function SW.ResetLayout()
    SW.db.iconSize = SW.DEFAULTS.iconSize
    SW.db.sealPos = SW.CopyDefaults(SW.DEFAULTS.sealPos, {})
    SW.db.echoPos = SW.CopyDefaults(SW.DEFAULTS.echoPos, {})
    SW.ApplyAllLayout()
    if SW.RefreshOptionsPanel then
        SW.RefreshOptionsPanel()
    end
    SW.Print("Positions and size reset to defaults.")
end
