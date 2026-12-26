--[[
    WoE (WoW Edit Mode) - World of Warcraft 3.3.5a (WotLK)
    EditMode.lua - Retail-style Interactive Edit Mode, Grid, Snapping, Movers, Toolbar, Inspector

    Copyright (c) 2026 palozhen. All rights reserved.
    Discord:  palozhen
    Telegram: @palozhen_0
]]

local WoE = WoE

WoE.MOVERS = {}
local selectedId = nil
local editInitialized = false

local gridFrame = nil
local gridLines = {}
local snapLineX = nil
local snapLineY = nil
local toolbar = nil
local inspector = nil
local toolbarDropDown = nil

-- Clean solid backdrop helper (3.3.5a native SetBackdrop)
local SOLID_BACKDROP = {
    bgFile   = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile     = false,
    edgeSize = 1,
    insets   = { left = 0, right = 0, top = 0, bottom = 0 },
}

local function ApplyStyledBackdrop(frame, br, bg, bb, ba, er, eg, eb, ea)
    frame:SetBackdrop(SOLID_BACKDROP)
    frame:SetBackdropColor(br, bg, bb, ba)
    frame:SetBackdropBorderColor(er, eg, eb, ea)
end

-- Create a clean flat button matching Retail Edit Mode dark style
local function CreateFlatButton(parent, name, width, height, text, bgR, bgG, bgB)
    local btn = CreateFrame("Button", name, parent)
    btn:SetSize(width, height)
    ApplyStyledBackdrop(btn, bgR or 0.14, bgG or 0.17, bgB or 0.22, 0.95, 0.35, 0.42, 0.52, 1)

    local fs = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER", 0, 0)
    fs:SetText(text or "")
    btn.label = fs

    btn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(0.2, 0.8, 1, 1)
        self:SetBackdropColor((bgR or 0.14) + 0.08, (bgG or 0.17) + 0.08, (bgB or 0.22) + 0.08, 1)
    end)
    btn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.35, 0.42, 0.52, 1)
        self:SetBackdropColor(bgR or 0.14, bgG or 0.17, bgB or 0.22, 0.95)
    end)
    return btn
end

-- ============================================================================
-- Alignment Grid + Center Snap Guides
-- ============================================================================
local function BuildGrid()
    if not gridFrame then
        gridFrame = CreateFrame("Frame", "WoE_GridFrame", UIParent)
        gridFrame:SetAllPoints(UIParent)
        gridFrame:SetFrameStrata("BACKGROUND")
        gridFrame:SetFrameLevel(0)
        gridFrame:EnableMouse(false)
        gridFrame:Hide()

        snapLineX = gridFrame:CreateTexture(nil, "OVERLAY")
        snapLineX:SetTexture(0.2, 0.9, 1.0, 0.9)
        snapLineX:SetWidth(2)
        snapLineX:Hide()

        snapLineY = gridFrame:CreateTexture(nil, "OVERLAY")
        snapLineY:SetTexture(0.2, 0.9, 1.0, 0.9)
        snapLineY:SetHeight(2)
        snapLineY:Hide()
    end

    -- Hide previous lines
    for _, line in ipairs(gridLines) do
        line:Hide()
    end

    local size = WoE.Clamp(WoE.db and WoE.db.grid and WoE.db.grid.size or 32, 8, 128)
    local w = UIParent:GetWidth() or 1280
    local h = UIParent:GetHeight() or 720
    local cx = w / 2
    local cy = h / 2

    local idx = 0
    local function GetLine()
        idx = idx + 1
        local tex = gridLines[idx]
        if not tex then
            tex = gridFrame:CreateTexture(nil, "BACKGROUND")
            gridLines[idx] = tex
        end
        tex:Show()
        return tex
    end

    -- Vertical lines expanding outward from center
    local offset = 0
    while offset <= cx do
        local isCenter = (offset == 0)
        local r, g, b, a = isCenter and 0.15 or 1, isCenter and 0.85 or 1, isCenter and 1 or 1, isCenter and 0.55 or 0.11
        local thickness = isCenter and 2 or 1

        local l1 = GetLine()
        l1:SetTexture(r, g, b, a)
        l1:SetWidth(thickness)
        l1:SetHeight(h)
        l1:ClearAllPoints()
        l1:SetPoint("CENTER", gridFrame, "CENTER", offset, 0)

        if offset > 0 then
            local l2 = GetLine()
            l2:SetTexture(r, g, b, a)
            l2:SetWidth(thickness)
            l2:SetHeight(h)
            l2:ClearAllPoints()
            l2:SetPoint("CENTER", gridFrame, "CENTER", -offset, 0)
        end
        offset = offset + size
    end

    -- Horizontal lines expanding outward from center
    offset = 0
    while offset <= cy do
        local isCenter = (offset == 0)
        local r, g, b, a = isCenter and 0.15 or 1, isCenter and 0.85 or 1, isCenter and 1 or 1, isCenter and 0.55 or 0.11
        local thickness = isCenter and 2 or 1

        local l1 = GetLine()
        l1:SetTexture(r, g, b, a)
        l1:SetWidth(w)
        l1:SetHeight(thickness)
        l1:ClearAllPoints()
        l1:SetPoint("CENTER", gridFrame, "CENTER", 0, offset)

        if offset > 0 then
            local l2 = GetLine()
            l2:SetTexture(r, g, b, a)
            l2:SetWidth(w)
            l2:SetHeight(thickness)
            l2:ClearAllPoints()
            l2:SetPoint("CENTER", gridFrame, "CENTER", 0, -offset)
        end
        offset = offset + size
    end
end

function WoE.UpdateGridVisibility()
    if not gridFrame then BuildGrid() end
    if WoE.inEditMode and WoE.db.grid.show then
        BuildGrid()
        gridFrame:Show()
    else
        gridFrame:Hide()
        if snapLineX then snapLineX:Hide() end
        if snapLineY then snapLineY:Hide() end
    end
end

local function HideSnapGuides()
    if snapLineX then snapLineX:Hide() end
    if snapLineY then snapLineY:Hide() end
end

-- ============================================================================
-- Visual Styling & Positioning for Mover Overlays
-- ============================================================================
local function GetMoverColors(def, cfg, isSelected)
    if isSelected then
        return 0.95, 0.72, 0.10, 0.32, 1.0, 0.84, 0.25, 1.0
    elseif cfg and cfg.hidden then
        return 0.80, 0.16, 0.16, 0.26, 1.0, 0.38, 0.38, 0.95
    elseif def.isGroup then
        return 0.05, 0.55, 0.95, 0.22, 0.20, 0.82, 1.0, 0.95
    else
        return 0.06, 0.65, 0.50, 0.22, 0.20, 0.92, 0.68, 0.92
    end
end

local function UpdateMoverAppearance(mover)
    local id = mover.woeId
    local def = WoE.ELEMENT_MAP[id]
    local layout = WoE.GetActiveLayout()
    local cfg = layout.elements[id]
    if not def or not cfg then return end

    local isSel = (selectedId == id)
    local br, bg, bb, ba, er, eg, eb, ea = GetMoverColors(def, cfg, isSel)
    ApplyStyledBackdrop(mover, br, bg, bb, ba, er, eg, eb, ea)

    local tag = ""
    if cfg.hidden then tag = " |cffff6666(HIDDEN)|r" end
    if def.isGroup then tag = tag .. " |cff88ddff[GROUP]|r" end

    mover.titleText:SetText(def.name .. tag)
    if isSel then
        mover.coordText:SetText(string.format("%s  (%.0f, %.0f)  %.0f%%", cfg.point or "CENTER", cfg.x or 0, cfg.y or 0, (cfg.scale or 1) * 100))
        mover.coordText:Show()
    else
        mover.coordText:Hide()
    end
end

-- Place mover overlay exactly on top of its real element frame (or calculated tooltip pos)
local function SyncMoverGeometry(mover)
    local id = mover.woeId
    local def = WoE.ELEMENT_MAP[id]
    local layout = WoE.GetActiveLayout()
    local cfg = layout.elements[id]
    if not def or not cfg then return end

    local scale = WoE.Clamp(cfg.scale or 1, 0.4, 2.5)
    local w = def.width or 140
    local h = def.height or 40

    if id == "tooltip" then
        mover:SetScale(scale)
        mover:SetSize(w, h)
        mover:ClearAllPoints()
        mover:SetPoint(cfg.point or "BOTTOMRIGHT", UIParent, cfg.relPoint or "BOTTOMRIGHT", cfg.x or -24, cfg.y or 110)
    else
        local target = WoE.GetTargetFrame(id)
        local parent = UIParent
        if def.groupParent and WoE.IsElementGrouped(id) then
            parent = WoE.HOLDERS[def.groupParent] or UIParent
        end
        if target then
            local tw = target:GetWidth()
            local th = target:GetHeight()
            -- Use sensible minimum hit sizes for preview frames (cast bars, party, etc.)
            if tw and tw > 20 and id ~= "xpBar" and id ~= "repBar" then w = math.max(tw, def.width * 0.5) end
            if th and th > 10 and id ~= "xpBar" and id ~= "repBar" then h = math.max(th, def.height * 0.5) end
            if def.isGroup then
                w = def.width
                h = def.height
            end
            mover:SetScale(scale)
            mover:SetSize(w, h)
            mover:ClearAllPoints()
            mover:SetPoint(cfg.point or "CENTER", parent, cfg.relPoint or "CENTER", cfg.x or 0, cfg.y or 0)
        end
    end
end

local function ShouldShowMover(id)
    if not WoE.inEditMode then return false end
    local def = WoE.ELEMENT_MAP[id]
    local layout = WoE.GetActiveLayout()
    if not def then return false end

    if id == "bottomGroup" then
        return layout.groupBottomBar == true
    end
    if id == "partyGroup" then
        return layout.groupPartyFrames == true
    end
    if def.groupParent == "bottomGroup" then
        return not (layout.groupBottomBar and layout.elements[id].grouped ~= false)
    end
    if def.groupParent == "partyGroup" then
        return not (layout.groupPartyFrames and layout.elements[id].grouped ~= false)
    end
    return true
end

function WoE.RefreshMovers()
    for id, mover in pairs(WoE.MOVERS) do
        if ShouldShowMover(id) then
            SyncMoverGeometry(mover)
            UpdateMoverAppearance(mover)
            mover:Show()
        else
            mover:Hide()
        end
    end
end

-- Save mover drag result back into active layout (with optional grid + center snapping)
local function CommitMoverPosition(mover)
    local id = mover.woeId
    local def = WoE.ELEMENT_MAP[id]
    local layout = WoE.GetActiveLayout()
    local cfg = layout.elements[id]
    if not def or not cfg then return end

    local parent = UIParent
    if def.groupParent and WoE.IsElementGrouped(id) then
        parent = WoE.HOLDERS[def.groupParent] or UIParent
    end

    local mScale = mover:GetEffectiveScale() or 1
    local pScale = parent:GetEffectiveScale() or 1
    local mLeft = mover:GetLeft() or 0
    local mBottom = mover:GetBottom() or 0
    local mWidth = mover:GetWidth() or 0
    local mHeight = mover:GetHeight() or 0
    local pLeft = parent:GetLeft() or 0
    local pBottom = parent:GetBottom() or 0
    local pWidth = parent:GetWidth() or 1280
    local pHeight = parent:GetHeight() or 720

    -- Compute CENTER offset relative to parent CENTER (clean, symmetric, Retail-like!)
    local mCenterX = (mLeft + mWidth / 2) * mScale
    local mCenterY = (mBottom + mHeight / 2) * mScale
    local pCenterX = (pLeft + pWidth / 2) * pScale
    local pCenterY = (pBottom + pHeight / 2) * pScale

    local x = (mCenterX - pCenterX) / mScale
    local y = (mCenterY - pCenterY) / mScale

    local snappedX, snappedY = false, false
    if WoE.db.grid.snapCenter then
        local threshold = 10
        if math.abs(x) <= threshold then
            x = 0
            snappedX = true
        end
        if math.abs(y) <= threshold then
            y = 0
            snappedY = true
        end
    end

    if WoE.db.grid.snap then
        local step = WoE.Clamp(WoE.db.grid.size or 32, 8, 128)
        if not snappedX then
            x = math.floor((x / step) + 0.5) * step
        end
        if not snappedY then
            y = math.floor((y / step) + 0.5) * step
        end
    end

    x = WoE.Round(x, 1)
    y = WoE.Round(y, 1)

    cfg.point = "CENTER"
    cfg.relPoint = "CENTER"
    cfg.x = x
    cfg.y = y

    -- Flash center snap guide lines while snapping
    if snapLineX and snapLineY then
        if snappedX and parent == UIParent then
            snapLineX:SetHeight(UIParent:GetHeight() or 720)
            snapLineX:ClearAllPoints()
            snapLineX:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            snapLineX:Show()
        else
            snapLineX:Hide()
        end
        if snappedY and parent == UIParent then
            snapLineY:SetWidth(UIParent:GetWidth() or 1280)
            snapLineY:ClearAllPoints()
            snapLineY:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            snapLineY:Show()
        else
            snapLineY:Hide()
        end
    end

    WoE.ApplyElement(id)
    SyncMoverGeometry(mover)
    UpdateMoverAppearance(mover)
    if selectedId == id then
        WoE.RefreshInspector()
    end
end

-- Select an element and show Inspector popup
function WoE.SelectElement(id)
    if not id or not WoE.ELEMENT_MAP[id] then
        selectedId = nil
        if inspector then inspector:Hide() end
        WoE.RefreshMovers()
        return
    end
    selectedId = id
    WoE.RefreshMovers()
    WoE.RefreshInspector()
    if inspector and WoE.inEditMode then
        inspector:Show()
    end
end

function WoE.NudgeSelected(dx, dy)
    if not selectedId or not WoE.inEditMode then return end
    local layout = WoE.GetActiveLayout()
    local cfg = layout.elements[selectedId]
    if not cfg then return end
    cfg.x = WoE.Round((cfg.x or 0) + dx, 1)
    cfg.y = WoE.Round((cfg.y or 0) + dy, 1)
    WoE.ApplyElement(selectedId)
    WoE.RefreshMovers()
    WoE.RefreshInspector()
end

-- Create mover overlay for a single element
local function CreateMover(def)
    local mover = CreateFrame("Frame", "WoE_Mover_" .. def.id, UIParent)
    mover:SetFrameStrata(def.isGroup and "DIALOG" or "FULLSCREEN")
    mover:SetFrameLevel(def.isGroup and 5 or 10)
    mover:SetMovable(true)
    mover:EnableMouse(true)
    mover:SetClampedToScreen(true)
    mover:RegisterForDrag("LeftButton")
    mover.woeId = def.id
    mover:Hide()

    local title = mover:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("CENTER", mover, "CENTER", 0, 6)
    title:SetTextColor(1, 1, 1, 1)
    title:SetJustifyH("CENTER")
    mover.titleText = title

    local coords = mover:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    coords:SetPoint("TOP", title, "BOTTOM", 0, -2)
    coords:SetTextColor(1, 0.9, 0.45, 1)
    coords:SetJustifyH("CENTER")
    mover.coordText = coords

    mover:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" or button == "RightButton" then
            WoE.SelectElement(self.woeId)
        end
    end)

    mover:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        WoE.SelectElement(self.woeId)
        self.isDragging = true
        self:StartMoving()
    end)

    mover:SetScript("OnDragStop", function(self)
        if not self.isDragging then return end
        self.isDragging = false
        self:StopMovingOrSizing()
        CommitMoverPosition(self)
        HideSnapGuides()
    end)

    mover:SetScript("OnUpdate", function(self)
        if self.isDragging then
            local layout = WoE.GetActiveLayout()
            local cfg = layout.elements[self.woeId]
            local l = self:GetLeft()
            local b = self:GetBottom()
            if l and b and cfg then
                local w = self:GetWidth() or 0
                local h = self:GetHeight() or 0
                local ms = self:GetEffectiveScale() or 1
                local us = UIParent:GetEffectiveScale() or 1
                local cx = ((l + w / 2) * ms - (UIParent:GetWidth() / 2) * us) / ms
                local cy = ((b + h / 2) * ms - (UIParent:GetHeight() / 2) * us) / ms
                self.coordText:SetText(string.format("Drag: (%.0f, %.0f)", cx, cy))
                self.coordText:Show()
            end
        end
    end)

    mover:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("|cff00ccff" .. def.name .. "|r")
        GameTooltip:AddLine("Left-Drag: Move  |  Click: Open Inspector", 0.9, 0.9, 0.9)
        if def.isGroup then
            GameTooltip:AddLine("Moves all attached frames together as one group.", 0.5, 0.85, 1)
        end
        GameTooltip:Show()
    end)
    mover:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    WoE.MOVERS[def.id] = mover
end

-- ============================================================================
-- Selected Element Inspector Popup (Retail Edit Mode Style)
-- ============================================================================
local function CreateInspector()
    local f = CreateFrame("Frame", "WoE_Inspector", UIParent)
    f:SetSize(276, 268)
    f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 145)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(30)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyStyledBackdrop(f, 0.07, 0.09, 0.13, 0.96, 0.25, 0.72, 0.98, 1)
    f:Hide()

    -- Header bar
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetTextColor(1, 0.86, 0.28, 1)
    f.title = title

    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", 12, -26)
    sub:SetTextColor(0.65, 0.75, 0.85, 1)
    f.sub = sub

    local closeBtn = CreateFlatButton(f, nil, 22, 22, "X", 0.35, 0.14, 0.14)
    closeBtn:SetPoint("TOPRIGHT", -8, -8)
    closeBtn:SetScript("OnClick", function()
        WoE.SelectElement(nil)
    end)

    -- Scale Slider
    local scaleLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    scaleLabel:SetPoint("TOPLEFT", 14, -52)
    scaleLabel:SetText("Scale:")
    f.scaleLabel = scaleLabel

    local scaleVal = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    scaleVal:SetPoint("TOPRIGHT", -14, -52)
    scaleVal:SetTextColor(0.3, 0.9, 1, 1)
    f.scaleVal = scaleVal

    local scaleSlider = CreateFrame("Slider", "WoE_InspScaleSlider", f, "OptionsSliderTemplate")
    scaleSlider:SetWidth(246)
    scaleSlider:SetHeight(16)
    scaleSlider:SetPoint("TOPLEFT", 14, -68)
    scaleSlider:SetMinMaxValues(0.4, 2.0)
    scaleSlider:SetValueStep(0.05)
    _G[scaleSlider:GetName() .. "Low"]:SetText("40%")
    _G[scaleSlider:GetName() .. "High"]:SetText("200%")
    _G[scaleSlider:GetName() .. "Text"]:SetText("")
    scaleSlider:SetScript("OnValueChanged", function(self, value)
        if self._updating or not selectedId then return end
        local v = WoE.Round(value, 2)
        WoE.GetActiveLayout().elements[selectedId].scale = v
        f.scaleVal:SetText(string.format("%d%%", math.floor(v * 100 + 0.5)))
        WoE.ApplyElement(selectedId)
        WoE.RefreshMovers()
    end)
    f.scaleSlider = scaleSlider

    -- Alpha Slider
    local alphaLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    alphaLabel:SetPoint("TOPLEFT", 14, -96)
    alphaLabel:SetText("Opacity:")
    f.alphaLabel = alphaLabel

    local alphaVal = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    alphaVal:SetPoint("TOPRIGHT", -14, -96)
    alphaVal:SetTextColor(0.3, 0.9, 1, 1)
    f.alphaVal = alphaVal

    local alphaSlider = CreateFrame("Slider", "WoE_InspAlphaSlider", f, "OptionsSliderTemplate")
    alphaSlider:SetWidth(246)
    alphaSlider:SetHeight(16)
    alphaSlider:SetPoint("TOPLEFT", 14, -112)
    alphaSlider:SetMinMaxValues(0.1, 1.0)
    alphaSlider:SetValueStep(0.05)
    _G[alphaSlider:GetName() .. "Low"]:SetText("10%")
    _G[alphaSlider:GetName() .. "High"]:SetText("100%")
    _G[alphaSlider:GetName() .. "Text"]:SetText("")
    alphaSlider:SetScript("OnValueChanged", function(self, value)
        if self._updating or not selectedId then return end
        local v = WoE.Round(value, 2)
        WoE.GetActiveLayout().elements[selectedId].alpha = v
        f.alphaVal:SetText(string.format("%d%%", math.floor(v * 100 + 0.5)))
        WoE.ApplyElement(selectedId)
        WoE.RefreshMovers()
    end)
    f.alphaSlider = alphaSlider

    -- X / Y position readouts & nudge buttons
    local xyLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    xyLabel:SetPoint("TOPLEFT", 14, -142)
    xyLabel:SetText("Position Offset:")

    local xyVal = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    xyVal:SetPoint("TOPRIGHT", -14, -142)
    xyVal:SetTextColor(0.95, 0.9, 0.5, 1)
    f.xyVal = xyVal

    local btnLeft = CreateFlatButton(f, nil, 44, 22, "< X")
    btnLeft:SetPoint("TOPLEFT", 14, -158)
    btnLeft:SetScript("OnClick", function() WoE.NudgeSelected(IsShiftKeyDown() and -10 or -1, 0) end)

    local btnRight = CreateFlatButton(f, nil, 44, 22, "X >")
    btnRight:SetPoint("LEFT", btnLeft, "RIGHT", 4, 0)
    btnRight:SetScript("OnClick", function() WoE.NudgeSelected(IsShiftKeyDown() and 10 or 1, 0) end)

    local btnUp = CreateFlatButton(f, nil, 44, 22, "Y ^")
    btnUp:SetPoint("LEFT", btnRight, "RIGHT", 6, 0)
    btnUp:SetScript("OnClick", function() WoE.NudgeSelected(0, IsShiftKeyDown() and 10 or 1) end)

    local btnDown = CreateFlatButton(f, nil, 44, 22, "Y v")
    btnDown:SetPoint("LEFT", btnUp, "RIGHT", 4, 0)
    btnDown:SetScript("OnClick", function() WoE.NudgeSelected(0, IsShiftKeyDown() and -10 or -1) end)

    local centerH = CreateFlatButton(f, nil, 56, 22, "Ctr X")
    centerH:SetPoint("LEFT", btnDown, "RIGHT", 6, 0)
    centerH:SetScript("OnClick", function()
        if not selectedId then return end
        local def = WoE.ELEMENT_MAP[selectedId]
        local cfg = WoE.GetActiveLayout().elements[selectedId]
        local mover = WoE.MOVERS[selectedId]
        local curY = cfg.y or 0
        if mover and def then
            local parent = UIParent
            if def.groupParent and WoE.IsElementGrouped(selectedId) then
                parent = WoE.HOLDERS[def.groupParent] or UIParent
            end
            local ms = mover:GetEffectiveScale() or 1
            local ps = parent:GetEffectiveScale() or 1
            local mb = mover:GetBottom()
            local mh = mover:GetHeight() or 0
            local pb = parent:GetBottom()
            local ph = parent:GetHeight() or 720
            if mb and pb then
                curY = WoE.Round((((mb + mh / 2) * ms) - ((pb + ph / 2) * ps)) / ms, 1)
            end
        end
        cfg.point = "CENTER"; cfg.relPoint = "CENTER"; cfg.x = 0; cfg.y = curY
        WoE.ApplyElement(selectedId); WoE.RefreshMovers(); WoE.RefreshInspector()
    end)

    -- Hide Element checkbox
    local hideChk = CreateFrame("CheckButton", "WoE_InspHideChk", f, "UICheckButtonTemplate")
    hideChk:SetPoint("TOPLEFT", 10, -188)
    _G[hideChk:GetName() .. "Text"]:SetText("Hide this element")
    hideChk:SetScript("OnClick", function(self)
        if not selectedId then return end
        WoE.GetActiveLayout().elements[selectedId].hidden = self:GetChecked() and true or false
        WoE.ApplyElement(selectedId)
        WoE.RefreshMovers()
    end)
    f.hideChk = hideChk

    -- Attach to Group checkbox (dynamic)
    local grpChk = CreateFrame("CheckButton", "WoE_InspGroupChk", f, "UICheckButtonTemplate")
    grpChk:SetPoint("TOPLEFT", 138, -188)
    _G[grpChk:GetName() .. "Text"]:SetText("In Group")
    grpChk:SetScript("OnClick", function(self)
        if not selectedId then return end
        WoE.SetElementGrouped(selectedId, self:GetChecked() and true or false)
    end)
    f.grpChk = grpChk

    -- Reset & Close buttons
    local resetBtn = CreateFlatButton(f, nil, 120, 24, "Reset Element", 0.35, 0.22, 0.10)
    resetBtn:SetPoint("BOTTOMLEFT", 14, 14)
    resetBtn:SetScript("OnClick", function()
        if selectedId then
            WoE.ResetElement(selectedId)
        end
    end)

    local snapBtn = CreateFlatButton(f, nil, 120, 24, "Snap Center", 0.12, 0.26, 0.36)
    snapBtn:SetPoint("BOTTOMRIGHT", -14, 14)
    snapBtn:SetScript("OnClick", function()
        if not selectedId then return end
        local cfg = WoE.GetActiveLayout().elements[selectedId]
        cfg.point = "CENTER"; cfg.relPoint = "CENTER"; cfg.x = 0; cfg.y = 0
        WoE.ApplyElement(selectedId); WoE.RefreshMovers(); WoE.RefreshInspector()
    end)

    inspector = f
end

function WoE.RefreshInspector()
    if not inspector then return end
    if not selectedId or not WoE.ELEMENT_MAP[selectedId] then
        inspector:Hide()
        return
    end
    local def = WoE.ELEMENT_MAP[selectedId]
    local cfg = WoE.GetActiveLayout().elements[selectedId]
    if not cfg then return end

    inspector.title:SetText(def.name)
    inspector.sub:SetText(def.category .. (def.isGroup and "  •  Group Container" or ""))

    inspector.scaleSlider._updating = true
    inspector.scaleSlider:SetValue(cfg.scale or 1)
    inspector.scaleSlider._updating = false
    inspector.scaleVal:SetText(string.format("%d%%", math.floor((cfg.scale or 1) * 100 + 0.5)))

    inspector.alphaSlider._updating = true
    inspector.alphaSlider:SetValue(cfg.alpha or 1)
    inspector.alphaSlider._updating = false
    inspector.alphaVal:SetText(string.format("%d%%", math.floor((cfg.alpha or 1) * 100 + 0.5)))

    inspector.xyVal:SetText(string.format("%s  (%.0f, %.0f)", cfg.point or "CENTER", cfg.x or 0, cfg.y or 0))
    inspector.hideChk:SetChecked(cfg.hidden and true or false)

    if def.groupParent then
        inspector.grpChk:Show()
        inspector.grpChk:SetChecked(WoE.IsElementGrouped(selectedId))
    else
        inspector.grpChk:Hide()
    end
end

-- ============================================================================
-- Floating Main Edit Mode Toolbar
-- ============================================================================
local function RefreshToolbarButtons()
    if not toolbar then return end
    local layout = WoE.GetActiveLayout()

    if toolbarDropDown then
        UIDropDownMenu_SetText(toolbarDropDown, WoE.GetActiveLayoutName())
    end

    toolbar.btnGroupBar.label:SetText(layout.groupBottomBar and "|cff00ccffGroup Bar: ON|r" or "|cff00ff88Group Bar: OFF|r")
    toolbar.btnGroupParty.label:SetText(layout.groupPartyFrames and "|cff00ccffParty Grp: ON|r" or "|cff00ff88Party Grp: OFF|r")
    toolbar.btnHideArt.label:SetText(layout.hideBarArt and "|cffffaa44Bar Art: HIDDEN|r" or "|cffddddddBar Art: SHOWN|r")
    toolbar.btnGrid.label:SetText(WoE.db.grid.show and "|cff00ff88Grid: ON|r" or "|cffaaaaaaGrid: OFF|r")
    toolbar.btnSnap.label:SetText(WoE.db.grid.snap and "|cff00ff88Snap: ON|r" or "|cffaaaaaaSnap: OFF|r")
end

local function CreateToolbar()
    local f = CreateFrame("Frame", "WoE_EditToolbar", UIParent)
    f:SetSize(710, 96)
    f:SetPoint("TOP", UIParent, "TOP", 0, -28)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(35)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyStyledBackdrop(f, 0.06, 0.08, 0.12, 0.96, 0.15, 0.72, 1.0, 1)
    f:Hide()

    -- Title
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -10)
    title:SetText("|cff00ccffWoE|r — Edit Mode")

    -- Layout dropdown on top right area
    local layoutLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    layoutLabel:SetPoint("LEFT", title, "RIGHT", 28, 0)
    layoutLabel:SetText("Layout:")

    toolbarDropDown = CreateFrame("Frame", "WoE_ToolbarLayoutDD", f, "UIDropDownMenuTemplate")
    toolbarDropDown:SetPoint("LEFT", layoutLabel, "RIGHT", -8, -2)
    UIDropDownMenu_SetWidth(toolbarDropDown, 145)
    UIDropDownMenu_Initialize(toolbarDropDown, function(self, level)
        local names = WoE.GetLayoutNames()
        local active = WoE.GetActiveLayoutName()
        for _, name in ipairs(names) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = name
            info.value = name
            info.checked = (name == active)
            info.func = function()
                WoE.SwitchLayout(name)
                UIDropDownMenu_SetText(toolbarDropDown, name)
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    -- New & Export quick buttons beside dropdown
    local btnExp = CreateFlatButton(f, nil, 58, 22, "Export", 0.14, 0.24, 0.34)
    btnExp:SetPoint("TOPRIGHT", -132, -10)
    btnExp:SetScript("OnClick", function()
        if WoE.OpenExportDialog then WoE.OpenExportDialog("layout") end
    end)

    local btnImp = CreateFlatButton(f, nil, 58, 22, "Import", 0.14, 0.24, 0.34)
    btnImp:SetPoint("LEFT", btnExp, "RIGHT", 6, 0)
    btnImp:SetScript("OnClick", function()
        if WoE.OpenImportDialog then WoE.OpenImportDialog() end
    end)

    -- Action toggle row
    local btnGroupBar = CreateFlatButton(f, nil, 108, 24, "Group Bar: ON")
    btnGroupBar:SetPoint("TOPLEFT", 14, -42)
    btnGroupBar:SetScript("OnClick", function()
        local l = WoE.GetActiveLayout()
        WoE.SetBottomGroupMode(not l.groupBottomBar)
    end)
    f.btnGroupBar = btnGroupBar

    local btnGroupParty = CreateFlatButton(f, nil, 102, 24, "Party Grp: ON")
    btnGroupParty:SetPoint("LEFT", btnGroupBar, "RIGHT", 6, 0)
    btnGroupParty:SetScript("OnClick", function()
        local l = WoE.GetActiveLayout()
        WoE.SetPartyGroupMode(not l.groupPartyFrames)
    end)
    f.btnGroupParty = btnGroupParty

    local btnHideArt = CreateFlatButton(f, nil, 108, 24, "Bar Art: SHOWN")
    btnHideArt:SetPoint("LEFT", btnGroupParty, "RIGHT", 6, 0)
    btnHideArt:SetScript("OnClick", function()
        local l = WoE.GetActiveLayout()
        local newState = not l.hideBarArt
        l.hideBarArt = newState
        l.hideGryphons = newState
        l.hideStancePetArt = newState
        WoE.ApplyBarArtwork()
        RefreshToolbarButtons()
    end)
    f.btnHideArt = btnHideArt

    local btnGrid = CreateFlatButton(f, nil, 74, 24, "Grid: ON")
    btnGrid:SetPoint("LEFT", btnHideArt, "RIGHT", 6, 0)
    btnGrid:SetScript("OnClick", function()
        WoE.db.grid.show = not WoE.db.grid.show
        WoE.UpdateGridVisibility()
        RefreshToolbarButtons()
    end)
    f.btnGrid = btnGrid

    local btnSnap = CreateFlatButton(f, nil, 74, 24, "Snap: ON")
    btnSnap:SetPoint("LEFT", btnGrid, "RIGHT", 6, 0)
    btnSnap:SetScript("OnClick", function()
        WoE.db.grid.snap = not WoE.db.grid.snap
        RefreshToolbarButtons()
    end)
    f.btnSnap = btnSnap

    local btnReset = CreateFlatButton(f, nil, 74, 24, "Reset All", 0.34, 0.17, 0.12)
    btnReset:SetPoint("LEFT", btnSnap, "RIGHT", 6, 0)
    btnReset:SetScript("OnClick", function()
        StaticPopup_Show("WOE_CONFIRM_RESET", WoE.GetActiveLayoutName())
    end)

    local btnSave = CreateFlatButton(f, nil, 104, 24, "|cff00ff88Save & Exit|r", 0.08, 0.30, 0.22)
    btnSave:SetPoint("LEFT", btnReset, "RIGHT", 8, 0)
    btnSave:SetScript("OnClick", function()
        WoE.SetEditMode(false)
    end)

    -- Copyright footer
    local footer = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    footer:SetPoint("BOTTOMLEFT", 14, 8)
    footer:SetText("Drag boxes to move  •  Click to customize  •  " .. WoE.COPYRIGHT .. "  •  Discord: " .. WoE.DISCORD .. "  •  Telegram: " .. WoE.TELEGRAM)

    toolbar = f
end

-- Keyboard nudge support (safe on WoW 3.3.5a where SetPropagateKeyboardInput does not exist)
local keyFrame = CreateFrame("Frame", "WoE_EditKeyFrame", UIParent)
keyFrame:EnableKeyboard(false)
local supportsKeyPropagate = (keyFrame.SetPropagateKeyboardInput ~= nil)
if supportsKeyPropagate then
    keyFrame:SetPropagateKeyboardInput(true)
    keyFrame:SetScript("OnKeyDown", function(self, key)
        if not WoE.inEditMode or not selectedId then return end
        local step = IsShiftKeyDown() and 10 or 1
        if key == "LEFT" then
            WoE.NudgeSelected(-step, 0)
        elseif key == "RIGHT" then
            WoE.NudgeSelected(step, 0)
        elseif key == "UP" then
            WoE.NudgeSelected(0, step)
        elseif key == "DOWN" then
            WoE.NudgeSelected(0, -step)
        end
    end)
end

-- ============================================================================
-- Enter / Exit Edit Mode
-- ============================================================================
function WoE.SetEditMode(enabled, silent)
    if enabled and InCombatLockdown() then
        WoE.Print("|cffffaa00Cannot open Edit Mode while in combat.|r")
        return
    end
    if not editInitialized then WoE.InitEditMode() end

    WoE.inEditMode = (enabled == true)
    WoE.UpdateGridVisibility()

    if WoE.inEditMode then
        WoE.ApplyLayout()
        WoE.RefreshMovers()
        RefreshToolbarButtons()
        if toolbar then toolbar:Show() end
        if keyFrame and supportsKeyPropagate then
            pcall(keyFrame.EnableKeyboard, keyFrame, true)
        end
        if not silent then
            WoE.Print("Edit Mode |cff00ff88ENABLED|r — Click any box to edit scale, opacity, hide, or group.")
        end
    else
        selectedId = nil
        if toolbar then toolbar:Hide() end
        if inspector then inspector:Hide() end
        HideSnapGuides()
        for _, mover in pairs(WoE.MOVERS) do
            mover:Hide()
        end
        if keyFrame then
            pcall(keyFrame.EnableKeyboard, keyFrame, false)
        end
        if not silent then
            WoE.Print("Edit Mode saved & closed.")
        end
    end

    if WoE.RefreshAllUI then WoE.RefreshAllUI() end
end

function WoE.ToggleEditMode()
    WoE.SetEditMode(not WoE.inEditMode)
end

function WoE.RefreshEditModeUI()
    if not editInitialized then return end
    RefreshToolbarButtons()
    WoE.UpdateGridVisibility()
    if WoE.inEditMode then
        WoE.RefreshMovers()
        WoE.RefreshInspector()
    end
end

function WoE.InitEditMode()
    if editInitialized then return end
    BuildGrid()
    for _, def in ipairs(WoE.ELEMENTS) do
        CreateMover(def)
    end
    CreateToolbar()
    CreateInspector()

    -- Rebuild grid if resolution changes
    local resFrame = CreateFrame("Frame")
    resFrame:RegisterEvent("DISPLAY_SIZE_CHANGED")
    resFrame:RegisterEvent("UI_SCALE_CHANGED")
    resFrame:SetScript("OnEvent", function()
        if WoE.inEditMode then
            WoE.UpdateGridVisibility()
            WoE.RefreshMovers()
        end
    end)

    editInitialized = true
end
