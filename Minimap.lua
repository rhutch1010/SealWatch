local _, SW = ...

local function UpdateButtonPosition(btn)
    if not btn or not Minimap then
        return
    end
    local angle = (SW.db and SW.db.minimapPos) or SW.DEFAULTS.minimapPos or 220
    local rad = math.rad(angle)
    local radius = (Minimap:GetWidth() / 2) + 5
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function SW.UpdateMinimapButton()
    if not SW.minimapButton then
        return
    end
    if SW.db and SW.db.showMinimapButton then
        UpdateButtonPosition(SW.minimapButton)
        SW.minimapButton:Show()
    else
        SW.minimapButton:Hide()
    end
end

function SW.CreateMinimapButton()
    if SW.minimapButton or not Minimap then
        return
    end

    local btn = CreateFrame("Button", "SealWatchMinimapButton", Minimap)
    btn:SetSize(32, 32)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

    -- Circular dark background
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("CENTER", btn, "CENTER", 0, 0)

    -- Paladin Seal icon
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(SW.TEXTURES.NO_SEAL)
    icon:SetSize(18, 18)
    icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if btn.CreateMaskTexture then
        local mask = btn:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    end
    btn.icon = icon

    -- Standard Blizzard minimap button ring
    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)

    -- Subtle press feedback
    btn:SetScript("OnMouseDown", function(self)
        self.icon:SetPoint("CENTER", self, "CENTER", 1, -1)
    end)
    btn:SetScript("OnMouseUp", function(self)
        self.icon:SetPoint("CENTER", self, "CENTER", 0, 0)
    end)

    -- Dragging around the minimap rim
    local isDragging = false

    btn:SetScript("OnDragStart", function(self)
        isDragging = true
        self:LockHighlight()
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            if mx and my and scale and scale > 0 then
                local angle = math.deg(math.atan2((cy / scale) - my, (cx / scale) - mx))
                SW.db.minimapPos = angle
                UpdateButtonPosition(self)
            end
        end)
    end)

    local function StopDragging(self)
        if not isDragging then
            return
        end
        isDragging = false
        self:UnlockHighlight()
        self:SetScript("OnUpdate", nil)
    end

    btn:SetScript("OnDragStop", StopDragging)
    btn:SetScript("OnHide", StopDragging)

    -- Click actions
    btn:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            SW.SetUnlocked(not SW.unlocked)
        elseif IsShiftKeyDown() then
            if SW.testMode then
                SW.SetTestMode(nil)
            else
                SW.SetTestMode("active")
            end
        else
            SW.OpenOptions()
        end
    end)

    -- Tooltip
    btn:SetScript("OnEnter", function(self)
        if isDragging then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("SealWatch", 0.96, 0.55, 0.73)
        GameTooltip:AddLine("Left-click: Open Settings", 1, 1, 1)
        GameTooltip:AddLine("Right-click: Unlock / Lock Icons", 1, 1, 1)
        GameTooltip:AddLine("Shift + Left-click: Toggle Preview", 1, 1, 1)
        GameTooltip:AddLine("Drag: Move around Minimap", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    SW.minimapButton = btn
    SW.UpdateMinimapButton()
end
