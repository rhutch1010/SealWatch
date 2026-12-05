local _, SW = ...
local L = SW.L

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

local function HandleLauncherClick(buttonName)
    if buttonName == "RightButton" then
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
end

local function ShowLauncherTooltip(owner, includeDrag)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:AddLine(SW.ADDON_NAME, 0.96, 0.55, 0.73)
    GameTooltip:AddLine(L.MINIMAP_TIP_LEFT, 1, 1, 1)
    GameTooltip:AddLine(L.MINIMAP_TIP_RIGHT, 1, 1, 1)
    GameTooltip:AddLine(L.MINIMAP_TIP_SHIFT, 1, 1, 1)
    if includeDrag then
        GameTooltip:AddLine(L.MINIMAP_TIP_DRAG, 0.7, 0.7, 0.7)
    end
    GameTooltip:Show()
end

-- Global AddonCompartmentFrame callbacks (declared in SealWatch.toc)
function SealWatch_OnAddonCompartmentClick(_, buttonName)
    HandleLauncherClick(buttonName)
end

function SealWatch_OnAddonCompartmentEnter(_, button)
    ShowLauncherTooltip(button, false)
end

function SealWatch_OnAddonCompartmentLeave()
    GameTooltip:Hide()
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

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("CENTER", btn, "CENTER", 0, 0)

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

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)

    btn:SetScript("OnMouseDown", function(self)
        self.icon:SetPoint("CENTER", self, "CENTER", 1, -1)
    end)
    btn:SetScript("OnMouseUp", function(self)
        self.icon:SetPoint("CENTER", self, "CENTER", 0, 0)
    end)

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

    btn:SetScript("OnClick", function(_, button)
        HandleLauncherClick(button)
    end)

    btn:SetScript("OnEnter", function(self)
        if isDragging then
            return
        end
        ShowLauncherTooltip(self, true)
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    SW.minimapButton = btn
    SW.UpdateMinimapButton()
end
