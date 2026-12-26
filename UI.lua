--[[
    WoE (WoW Edit Mode) - World of Warcraft 3.3.5a (WotLK)
    UI.lua - Minimap Button, Interface Options Panel, Game Menu Button, Export/Import Dialog, Popups

    Copyright (c) 2026 palozhen. All rights reserved.
    Discord:  palozhen
    Telegram: @palozhen_0
]]

local WoE = WoE

local optionsPanel = nil
local optLayoutDD = nil
local optControls = {}
local minimapBtn = nil
local minimapMenu = nil
local shareDialog = nil
local gameMenuBtn = nil
local uiInitialized = false

local SOLID_BACKDROP = {
    bgFile   = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    tile     = false,
    edgeSize = 1,
    insets   = { left = 0, right = 0, top = 0, bottom = 0 },
}

local function ApplyDarkBackdrop(frame, br, bg, bb, ba, er, eg, eb, ea)
    frame:SetBackdrop(SOLID_BACKDROP)
    frame:SetBackdropColor(br or 0.06, bg or 0.08, bb or 0.12, ba or 0.96)
    frame:SetBackdropBorderColor(er or 0.2, eg or 0.72, eb or 1, ea or 1)
end

-- ============================================================================
-- Static Popup Dialogs (WoW 3.3.5a Safe)
-- ============================================================================
StaticPopupDialogs["WOE_CONFIRM_RESET"] = {
    text = "Reset the active WoE layout (%s) back to default Blizzard positions?",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        WoE.ResetActiveLayout()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["WOE_NEW_LAYOUT"] = {
    text = "Enter a name for the new WoE layout (copies current layout):",
    button1 = CREATE or "Create",
    button2 = CANCEL,
    hasEditBox = true,
    maxLetters = 40,
    OnShow = function(self)
        local eb = _G[self:GetName() .. "EditBox"]
        if eb then
            eb:SetText(WoE.MakeUniqueLayoutName("My Layout"))
            eb:HighlightText()
            eb:SetFocus()
        end
    end,
    OnAccept = function(self)
        local eb = _G[self:GetName() .. "EditBox"]
        local name = eb and eb:GetText() or ""
        WoE.CreateLayout(name, WoE.GetActiveLayoutName())
    end,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        local eb = _G[parent:GetName() .. "EditBox"]
        local name = eb and eb:GetText() or ""
        WoE.CreateLayout(name, WoE.GetActiveLayoutName())
        parent:Hide()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["WOE_RENAME_LAYOUT"] = {
    text = "Enter a new name for layout '%s':",
    button1 = ACCEPT or "Rename",
    button2 = CANCEL,
    hasEditBox = true,
    maxLetters = 40,
    OnShow = function(self)
        local eb = _G[self:GetName() .. "EditBox"]
        if eb then
            eb:SetText(WoE.GetActiveLayoutName())
            eb:HighlightText()
            eb:SetFocus()
        end
    end,
    OnAccept = function(self)
        local eb = _G[self:GetName() .. "EditBox"]
        local name = eb and eb:GetText() or ""
        WoE.RenameLayout(WoE.GetActiveLayoutName(), name)
    end,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        local eb = _G[parent:GetName() .. "EditBox"]
        local name = eb and eb:GetText() or ""
        WoE.RenameLayout(WoE.GetActiveLayoutName(), name)
        parent:Hide()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["WOE_DELETE_LAYOUT"] = {
    text = "Delete WoE layout '%s'? This cannot be undone.",
    button1 = DELETE or "Delete",
    button2 = CANCEL,
    OnAccept = function()
        WoE.DeleteLayout(WoE.GetActiveLayoutName())
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

-- ============================================================================
-- Export / Import Dialog
-- ============================================================================
local function CreateShareDialog()
    local f = CreateFrame("Frame", "WoE_ShareDialog", UIParent)
    f:SetSize(480, 340)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(50)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ApplyDarkBackdrop(f, 0.06, 0.08, 0.12, 0.98, 0.2, 0.78, 1, 1)
    f:Hide()

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -12)
    f.title = title

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetPoint("TOPRIGHT", -4, -4)

    local desc = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", 16, -36)
    desc:SetWidth(440)
    desc:SetJustifyH("LEFT")
    f.desc = desc

    -- Optional layout name input (for Import mode)
    local nameLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nameLabel:SetPoint("TOPLEFT", 16, -60)
    nameLabel:SetText("Save As Layout Name (optional):")
    f.nameLabel = nameLabel

    local nameBox = CreateFrame("EditBox", "WoE_ShareNameBox", f, "InputBoxTemplate")
    nameBox:SetSize(220, 22)
    nameBox:SetPoint("LEFT", nameLabel, "RIGHT", 10, 0)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(40)
    f.nameBox = nameBox

    -- Export scope toggle buttons (for Export mode)
    local btnExpOne = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnExpOne:SetSize(120, 22)
    btnExpOne:SetPoint("TOPLEFT", 16, -58)
    btnExpOne:SetText("Active Layout")
    btnExpOne:SetScript("OnClick", function()
        WoE.OpenExportDialog("layout")
    end)
    f.btnExpOne = btnExpOne

    local btnExpAll = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btnExpAll:SetSize(120, 22)
    btnExpAll:SetPoint("LEFT", btnExpOne, "RIGHT", 8, 0)
    btnExpAll:SetText("All Layouts")
    btnExpAll:SetScript("OnClick", function()
        WoE.OpenExportDialog("all")
    end)
    f.btnExpAll = btnExpAll

    -- Scrollable EditBox container
    local bg = CreateFrame("Frame", nil, f)
    bg:SetPoint("TOPLEFT", 16, -88)
    bg:SetPoint("BOTTOMRIGHT", -16, 62)
    ApplyDarkBackdrop(bg, 0.03, 0.04, 0.07, 1, 0.35, 0.42, 0.52, 1)

    local scroll = CreateFrame("ScrollFrame", "WoE_ShareScroll", bg, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -28, 6)

    local editBox = CreateFrame("EditBox", "WoE_ShareEditBox", scroll)
    editBox:SetMultiLine(true)
    editBox:SetFontObject(ChatFontNormal)
    editBox:SetWidth(406)
    editBox:SetHeight(240)
    editBox:SetAutoFocus(false)
    editBox:SetScript("OnEscapePressed", function() f:Hide() end)
    editBox:SetScript("OnTextChanged", function(self)
        if scroll.UpdateScrollChildRect then
            scroll:UpdateScrollChildRect()
        end
    end)
    scroll:SetScrollChild(editBox)
    f.editBox = editBox

    -- Status line
    local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 16, 40)
    status:SetWidth(448)
    status:SetJustifyH("LEFT")
    f.status = status

    -- Bottom action buttons
    local actionBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    actionBtn:SetSize(130, 24)
    actionBtn:SetPoint("BOTTOMLEFT", 16, 12)
    f.actionBtn = actionBtn

    local doneBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    doneBtn:SetSize(100, 24)
    doneBtn:SetPoint("BOTTOMRIGHT", -16, 12)
    doneBtn:SetText("Close")
    doneBtn:SetScript("OnClick", function() f:Hide() end)

    shareDialog = f
end

function WoE.OpenExportDialog(scope)
    if not shareDialog then CreateShareDialog() end
    local text, err
    if scope == "all" then
        text = WoE.ExportAllLayouts()
        shareDialog.title:SetText("|cff00ccffWoE|r — Export All Layouts")
    else
        text, err = WoE.ExportLayout(WoE.GetActiveLayoutName())
        shareDialog.title:SetText("|cff00ccffWoE|r — Export Layout: " .. WoE.GetActiveLayoutName())
    end
    shareDialog.desc:SetText("Press Ctrl+C to copy this string and share it on Discord or Telegram.")
    shareDialog.nameLabel:Hide()
    shareDialog.nameBox:Hide()
    shareDialog.btnExpOne:Show()
    shareDialog.btnExpAll:Show()

    shareDialog.editBox:SetText(text or ("Error: " .. tostring(err)))
    shareDialog.editBox:HighlightText()
    shareDialog.editBox:SetFocus()
    shareDialog.status:SetText(string.format("|cff88ddffLength: %d chars  •  %s|r", #(text or ""), WoE.COPYRIGHT))

    shareDialog.actionBtn:SetText("Select All")
    shareDialog.actionBtn:SetScript("OnClick", function()
        shareDialog.editBox:HighlightText()
        shareDialog.editBox:SetFocus()
    end)
    shareDialog:Show()
end

function WoE.OpenImportDialog()
    if not shareDialog then CreateShareDialog() end
    shareDialog.title:SetText("|cff00ccffWoE|r — Import Layout String")
    shareDialog.desc:SetText("Paste a WoE export string (!WoE1!L!... or !WoE1!A!...) below and click Import.")
    shareDialog.nameLabel:Show()
    shareDialog.nameBox:Show()
    shareDialog.nameBox:SetText("")
    shareDialog.btnExpOne:Hide()
    shareDialog.btnExpAll:Hide()

    shareDialog.editBox:SetText("")
    shareDialog.editBox:SetFocus()
    shareDialog.status:SetText("|cffaaaaaaReady to import. Checksum is verified automatically.|r")

    shareDialog.actionBtn:SetText("Import Now")
    shareDialog.actionBtn:SetScript("OnClick", function()
        local raw = shareDialog.editBox:GetText() or ""
        local customName = shareDialog.nameBox:GetText() or ""
        local ok, msg = WoE.ImportString(raw, customName)
        if ok then
            shareDialog.status:SetText("|cff00ff88Success: " .. msg .. "|r")
            WoE.Print("|cff00ff88" .. msg .. "|r")
        else
            shareDialog.status:SetText("|cffff5555Error: " .. msg .. "|r")
        end
    end)
    shareDialog:Show()
end

-- ============================================================================
-- Minimap Button (Draggable around Minimap rim)
-- ============================================================================
local function UpdateMinimapPosition()
    if not minimapBtn or not Minimap then return end
    local angle = math.rad(WoE.db and WoE.db.minimap and WoE.db.minimap.angle or 215)
    local radius = 80
    local x = math.cos(angle) * radius
    local y = math.sin(angle) * radius
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

function WoE.UpdateMinimapButtonVisibility()
    if not minimapBtn then return end
    if WoE.db.minimap.hide then
        minimapBtn:Hide()
    else
        minimapBtn:Show()
        UpdateMinimapPosition()
    end
end

local function InitMinimapMenu(self, level)
    level = level or 1
    if level == 1 then
        local info = UIDropDownMenu_CreateInfo()
        info.text = "|cff00ccffWoE (WoW Edit Mode)|r"
        info.isTitle = true
        info.notCheckable = true
        UIDropDownMenu_AddButton(info, level)

        info = UIDropDownMenu_CreateInfo()
        info.text = WoE.inEditMode and "|cffffaa44Exit Edit Mode|r" or "|cff00ff88Enter Edit Mode|r"
        info.notCheckable = true
        info.func = function() WoE.ToggleEditMode() end
        UIDropDownMenu_AddButton(info, level)

        info = UIDropDownMenu_CreateInfo()
        info.text = "Switch Layout (" .. WoE.GetActiveLayoutName() .. ")"
        info.hasArrow = true
        info.value = "LAYOUTS"
        info.notCheckable = true
        UIDropDownMenu_AddButton(info, level)

        local l = WoE.GetActiveLayout()
        info = UIDropDownMenu_CreateInfo()
        info.text = "Group Bottom Bar"
        info.checked = l.groupBottomBar
        info.func = function() WoE.SetBottomGroupMode(not l.groupBottomBar) end
        UIDropDownMenu_AddButton(info, level)

        info = UIDropDownMenu_CreateInfo()
        info.text = "Hide Bar Art & Gryphons"
        info.checked = l.hideBarArt
        info.func = function()
            local newVal = not l.hideBarArt
            l.hideBarArt = newVal
            l.hideGryphons = newVal
            l.hideStancePetArt = newVal
            WoE.ApplyBarArtwork()
            WoE.RefreshAllUI()
        end
        UIDropDownMenu_AddButton(info, level)

        info = UIDropDownMenu_CreateInfo()
        info.text = "Export Active Layout"
        info.notCheckable = true
        info.func = function() WoE.OpenExportDialog("layout") end
        UIDropDownMenu_AddButton(info, level)

        info = UIDropDownMenu_CreateInfo()
        info.text = "Import Layout..."
        info.notCheckable = true
        info.func = function() WoE.OpenImportDialog() end
        UIDropDownMenu_AddButton(info, level)

        info = UIDropDownMenu_CreateInfo()
        info.text = "Open Settings"
        info.notCheckable = true
        info.func = function() WoE.OpenOptions() end
        UIDropDownMenu_AddButton(info, level)
    elseif level == 2 and UIDROPDOWNMENU_MENU_VALUE == "LAYOUTS" then
        local active = WoE.GetActiveLayoutName()
        for _, name in ipairs(WoE.GetLayoutNames()) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = name
            info.checked = (name == active)
            info.func = function()
                WoE.SwitchLayout(name)
                CloseDropDownMenus()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end
end

local function CreateMinimapButton()
    local btn = CreateFrame("Button", "WoE_MinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexture("Interface\\Icons\\Trade_Engineering")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = icon

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local isDragging = false
    btn:SetScript("OnDragStart", function()
        isDragging = true
        btn:SetScript("OnUpdate", function()
            if not isDragging then return end
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale() or 1
            cx = cx / scale
            cy = cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            if angle < 0 then angle = angle + 360 end
            WoE.db.minimap.angle = angle
            UpdateMinimapPosition()
        end)
    end)
    btn:SetScript("OnDragStop", function()
        isDragging = false
        btn:SetScript("OnUpdate", nil)
    end)

    minimapMenu = CreateFrame("Frame", "WoE_MinimapDropDown", UIParent, "UIDropDownMenuTemplate")
    UIDropDownMenu_Initialize(minimapMenu, InitMinimapMenu, "MENU")

    btn:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            ToggleDropDownMenu(1, nil, minimapMenu, self, 0, 0)
        elseif IsShiftKeyDown() then
            WoE.OpenOptions()
        else
            WoE.ToggleEditMode()
        end
    end)

    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("|cff00ccff" .. WoE.TITLE .. "|r  v" .. WoE.VERSION)
        GameTooltip:AddLine("Active Layout: |cff00ff88" .. WoE.GetActiveLayoutName() .. "|r", 0.9, 0.9, 0.9)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Left-Click: Toggle Edit Mode", 1, 0.85, 0.25)
        GameTooltip:AddLine("Right-Click: Quick Menu / Layouts", 1, 0.85, 0.25)
        GameTooltip:AddLine("Shift + Click: Open Settings", 1, 0.85, 0.25)
        GameTooltip:AddLine("Drag: Move Icon", 0.75, 0.75, 0.75)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(WoE.COPYRIGHT, 0.65, 0.65, 0.65)
        GameTooltip:AddLine("Discord: " .. WoE.DISCORD .. "  |  Telegram: " .. WoE.TELEGRAM, 0.5, 0.8, 1)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    minimapBtn = btn
    WoE.UpdateMinimapButtonVisibility()
end

-- ============================================================================
-- Game Menu ("ESC") Button
-- ============================================================================
function WoE.UpdateGameMenuButton()
    if not GameMenuFrame then return end
    if not WoE.db.showGameMenuButton then
        if gameMenuBtn then gameMenuBtn:Hide() end
        return
    end
    if not gameMenuBtn then
        local btn = CreateFrame("Button", "GameMenuButtonWoE", GameMenuFrame, "GameMenuButtonTemplate")
        btn:SetText("|cff00ccffWoE Edit Mode|r")
        btn:SetScript("OnClick", function()
            if GameMenuFrame then HideUIPanel(GameMenuFrame) end
            WoE.SetEditMode(true)
        end)

        -- Anchor cleanly above Continue button and slightly expand GameMenuFrame
        local anchorBtn = GameMenuButtonContinue
        if anchorBtn then
            local p, rel, rp, x, y = anchorBtn:GetPoint(1)
            if rel then
                btn:SetSize(anchorBtn:GetWidth() or 144, anchorBtn:GetHeight() or 21)
                btn:ClearAllPoints()
                btn:SetPoint(p or "TOP", rel, rp or "BOTTOM", x or 0, y or -16)
                anchorBtn:ClearAllPoints()
                anchorBtn:SetPoint("TOP", btn, "BOTTOM", 0, -4)
                GameMenuFrame:SetHeight((GameMenuFrame:GetHeight() or 240) + 26)
            else
                btn:SetPoint("BOTTOM", GameMenuFrame, "BOTTOM", 0, 14)
            end
        else
            btn:SetPoint("BOTTOM", GameMenuFrame, "BOTTOM", 0, 14)
        end
        gameMenuBtn = btn
    end
    gameMenuBtn:Show()
end

-- ============================================================================
-- Interface Options -> AddOns -> WoE Panel
-- ============================================================================
local function CreateCheck(parent, name, labelText, x, y, onClick)
    local chk = CreateFrame("CheckButton", name, parent, "InterfaceOptionsCheckButtonTemplate")
    chk:SetPoint("TOPLEFT", x, y)
    local txt = _G[name .. "Text"]
    if txt then txt:SetText(labelText) end
    chk:SetScript("OnClick", function(self)
        onClick(self:GetChecked() and true or false)
    end)
    return chk
end

local function CreateOptionsPanel()
    local panel = CreateFrame("Frame", "WoE_OptionsPanel", UIParent)
    panel.name = "WoE (Edit Mode)"

    -- Title
    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("|cff00ccffWoE|r — WoW Edit Mode  |cffaaaaaa v" .. WoE.VERSION .. "|r")

    local subtitle = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    subtitle:SetText("Move, group/ungroup, scale & hide bar artwork like Retail / Forever Edit Mode.")

    -- Primary Enter Edit Mode button
    local enterBtn = CreateFrame("Button", "WoE_OptEnterBtn", panel, "UIPanelButtonTemplate")
    enterBtn:SetSize(150, 28)
    enterBtn:SetPoint("TOPRIGHT", -20, -16)
    enterBtn:SetText("Enter Edit Mode")
    enterBtn:SetScript("OnClick", function()
        if InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown() then
            InterfaceOptionsFrame:Hide()
        end
        WoE.SetEditMode(true)
    end)
    optControls.enterBtn = enterBtn

    -- ---- Section 1: Layouts ----
    local secLayout = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    secLayout:SetPoint("TOPLEFT", 16, -62)
    secLayout:SetText("Layouts (Multiple Profiles)")

    optLayoutDD = CreateFrame("Frame", "WoE_OptLayoutDD", panel, "UIDropDownMenuTemplate")
    optLayoutDD:SetPoint("TOPLEFT", 2, -80)
    UIDropDownMenu_SetWidth(optLayoutDD, 180)
    UIDropDownMenu_Initialize(optLayoutDD, function(self, level)
        local active = WoE.GetActiveLayoutName()
        for _, name in ipairs(WoE.GetLayoutNames()) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = name
            info.value = name
            info.checked = (name == active)
            info.func = function()
                WoE.SwitchLayout(name)
                UIDropDownMenu_SetText(optLayoutDD, name)
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    local btnNew = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnNew:SetSize(74, 22); btnNew:SetPoint("LEFT", optLayoutDD, "RIGHT", -8, 2); btnNew:SetText("New")
    btnNew:SetScript("OnClick", function() StaticPopup_Show("WOE_NEW_LAYOUT") end)

    local btnDup = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnDup:SetSize(78, 22); btnDup:SetPoint("LEFT", btnNew, "RIGHT", 4, 0); btnDup:SetText("Duplicate")
    btnDup:SetScript("OnClick", function() WoE.DuplicateLayout(WoE.GetActiveLayoutName()) end)

    local btnRen = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnRen:SetSize(74, 22); btnRen:SetPoint("LEFT", btnDup, "RIGHT", 4, 0); btnRen:SetText("Rename")
    btnRen:SetScript("OnClick", function() StaticPopup_Show("WOE_RENAME_LAYOUT", WoE.GetActiveLayoutName()) end)

    local btnDel = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnDel:SetSize(70, 22); btnDel:SetPoint("LEFT", btnRen, "RIGHT", 4, 0); btnDel:SetText("Delete")
    btnDel:SetScript("OnClick", function() StaticPopup_Show("WOE_DELETE_LAYOUT", WoE.GetActiveLayoutName()) end)

    local btnReset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnReset:SetSize(130, 22); btnReset:SetPoint("TOPLEFT", 18, -114); btnReset:SetText("Reset Layout")
    btnReset:SetScript("OnClick", function() StaticPopup_Show("WOE_CONFIRM_RESET", WoE.GetActiveLayoutName()) end)

    local btnSnapClassic = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnSnapClassic:SetSize(180, 22); btnSnapClassic:SetPoint("LEFT", btnReset, "RIGHT", 8, 0); btnSnapClassic:SetText("Snap Bottom Bar Classic")
    btnSnapClassic:SetScript("OnClick", function() WoE.SnapBottomBarToClassic() end)

    -- ---- Section 2: Group & Artwork Options ----
    local secArt = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    secArt:SetPoint("TOPLEFT", 16, -150)
    secArt:SetText("Bottom Bar Grouping & Background Artwork")

    optControls.chkGroupBar = CreateCheck(panel, "WoE_OptChkGroupBar",
        "Group Bottom Bar (move action bar, bags, micro menu & XP/Rep together)", 16, -168,
        function(val) WoE.SetBottomGroupMode(val) end)

    optControls.chkGroupParty = CreateCheck(panel, "WoE_OptChkGroupParty",
        "Group Party Frames (move Party 1-4 together as one group)", 16, -194,
        function(val) WoE.SetPartyGroupMode(val) end)

    optControls.chkHideArt = CreateCheck(panel, "WoE_OptChkHideArt",
        "Hide Bottom Bar Background Art (bar textures, bonus/XP/rep backgrounds)", 16, -220,
        function(val)
            WoE.GetActiveLayout().hideBarArt = val
            WoE.ApplyBarArtwork()
            WoE.RefreshEditModeUI()
        end)

    optControls.chkHideGryphons = CreateCheck(panel, "WoE_OptChkHideGryphons",
        "Hide Gryphons (Left & Right End Caps)", 16, -246,
        function(val)
            WoE.GetActiveLayout().hideGryphons = val
            WoE.ApplyBarArtwork()
        end)

    optControls.chkHideStanceArt = CreateCheck(panel, "WoE_OptChkHideStanceArt",
        "Hide Stance / Pet / Possess Bar Backgrounds", 16, -272,
        function(val)
            WoE.GetActiveLayout().hideStancePetArt = val
            WoE.ApplyBarArtwork()
        end)

    optControls.chkHidePage = CreateCheck(panel, "WoE_OptChkHidePage",
        "Hide Action Bar Page Up/Down Buttons & Page Number", 16, -298,
        function(val)
            WoE.GetActiveLayout().hidePageButtons = val
            WoE.ApplyBarArtwork()
        end)

    -- ---- Section 3: Grid & General ----
    local secGrid = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    secGrid:SetPoint("TOPLEFT", 16, -334)
    secGrid:SetText("Grid & Interface Integration")

    optControls.chkGrid = CreateCheck(panel, "WoE_OptChkGrid", "Show Alignment Grid", 16, -352,
        function(val)
            WoE.db.grid.show = val
            WoE.UpdateGridVisibility()
            WoE.RefreshEditModeUI()
        end)

    optControls.chkSnap = CreateCheck(panel, "WoE_OptChkSnap", "Snap to Grid", 190, -352,
        function(val)
            WoE.db.grid.snap = val
            WoE.RefreshEditModeUI()
        end)

    optControls.chkSnapCenter = CreateCheck(panel, "WoE_OptChkSnapCtr", "Snap to Center", 320, -352,
        function(val)
            WoE.db.grid.snapCenter = val
        end)

    local gridSlider = CreateFrame("Slider", "WoE_OptGridSlider", panel, "OptionsSliderTemplate")
    gridSlider:SetWidth(200)
    gridSlider:SetHeight(16)
    gridSlider:SetPoint("TOPLEFT", 22, -396)
    gridSlider:SetMinMaxValues(16, 64)
    gridSlider:SetValueStep(8)
    _G[gridSlider:GetName() .. "Low"]:SetText("16px")
    _G[gridSlider:GetName() .. "High"]:SetText("64px")
    gridSlider:SetScript("OnValueChanged", function(self, value)
        if not WoE.db then return end
        local v = math.floor(value + 0.5)
        WoE.db.grid.size = v
        _G[self:GetName() .. "Text"]:SetText("Grid Size: " .. v .. " px")
        if WoE.inEditMode then WoE.UpdateGridVisibility() end
    end)
    optControls.gridSlider = gridSlider

    optControls.chkMinimap = CreateCheck(panel, "WoE_OptChkMinimap", "Show Minimap Button", 250, -384,
        function(val)
            WoE.db.minimap.hide = not val
            WoE.UpdateMinimapButtonVisibility()
        end)

    optControls.chkGameMenu = CreateCheck(panel, "WoE_OptChkGameMenu", "Show Button in ESC Menu", 250, -408,
        function(val)
            WoE.db.showGameMenuButton = val
            WoE.UpdateGameMenuButton()
        end)

    -- ---- Section 4: Export / Import ----
    local secShare = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    secShare:SetPoint("TOPLEFT", 16, -442)
    secShare:SetText("Share Layouts (Export & Import)")

    local btnExpOne = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnExpOne:SetSize(150, 24); btnExpOne:SetPoint("TOPLEFT", 18, -462); btnExpOne:SetText("Export Active Layout")
    btnExpOne:SetScript("OnClick", function() WoE.OpenExportDialog("layout") end)

    local btnExpAll = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnExpAll:SetSize(140, 24); btnExpAll:SetPoint("LEFT", btnExpOne, "RIGHT", 8, 0); btnExpAll:SetText("Export All Layouts")
    btnExpAll:SetScript("OnClick", function() WoE.OpenExportDialog("all") end)

    local btnImp = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    btnImp:SetSize(140, 24); btnImp:SetPoint("LEFT", btnExpAll, "RIGHT", 8, 0); btnImp:SetText("Import String...")
    btnImp:SetScript("OnClick", function() WoE.OpenImportDialog() end)

    -- ---- Copyright / Credits Card ----
    local creditCard = CreateFrame("Frame", nil, panel)
    creditCard:SetSize(560, 46)
    creditCard:SetPoint("BOTTOMLEFT", 16, 16)
    ApplyDarkBackdrop(creditCard, 0.06, 0.09, 0.14, 0.9, 0.18, 0.65, 0.92, 0.9)

    local cred1 = creditCard:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cred1:SetPoint("TOPLEFT", 12, -9)
    cred1:SetText("|cff00ccff" .. WoE.TITLE .. "|r v" .. WoE.VERSION .. "  —  " .. WoE.COPYRIGHT)

    local cred2 = creditCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cred2:SetPoint("BOTTOMLEFT", 12, 9)
    cred2:SetText("Discord: |cff7289da" .. WoE.DISCORD .. "|r     |     Telegram: |cff26a5e4" .. WoE.TELEGRAM .. "|r     |     Slash: |cffffcc00/woe|r")

    panel:SetScript("OnShow", function()
        WoE.RefreshOptionsUI()
    end)

    InterfaceOptions_AddCategory(panel)
    optionsPanel = panel
end

function WoE.RefreshOptionsUI()
    if not optionsPanel or not WoE.db then return end
    local l = WoE.GetActiveLayout()

    if optLayoutDD then
        UIDropDownMenu_SetText(optLayoutDD, WoE.GetActiveLayoutName())
    end
    if optControls.enterBtn then
        optControls.enterBtn:SetText(WoE.inEditMode and "Exit Edit Mode" or "Enter Edit Mode")
    end
    if optControls.chkGroupBar then optControls.chkGroupBar:SetChecked(l.groupBottomBar) end
    if optControls.chkGroupParty then optControls.chkGroupParty:SetChecked(l.groupPartyFrames) end
    if optControls.chkHideArt then optControls.chkHideArt:SetChecked(l.hideBarArt) end
    if optControls.chkHideGryphons then optControls.chkHideGryphons:SetChecked(l.hideGryphons) end
    if optControls.chkHideStanceArt then optControls.chkHideStanceArt:SetChecked(l.hideStancePetArt) end
    if optControls.chkHidePage then optControls.chkHidePage:SetChecked(l.hidePageButtons) end
    if optControls.chkGrid then optControls.chkGrid:SetChecked(WoE.db.grid.show) end
    if optControls.chkSnap then optControls.chkSnap:SetChecked(WoE.db.grid.snap) end
    if optControls.chkSnapCenter then optControls.chkSnapCenter:SetChecked(WoE.db.grid.snapCenter) end
    if optControls.gridSlider then
        optControls.gridSlider:SetValue(WoE.db.grid.size or 32)
        _G[optControls.gridSlider:GetName() .. "Text"]:SetText("Grid Size: " .. tostring(WoE.db.grid.size or 32) .. " px")
    end
    if optControls.chkMinimap then optControls.chkMinimap:SetChecked(not WoE.db.minimap.hide) end
    if optControls.chkGameMenu then optControls.chkGameMenu:SetChecked(WoE.db.showGameMenuButton) end
end

function WoE.OpenOptions()
    if not optionsPanel then CreateOptionsPanel() end
    -- Classic WotLK 3.3.5a quirk: call twice so Blizzard opens the exact subcategory first time
    InterfaceOptionsFrame_OpenToCategory(optionsPanel)
    InterfaceOptionsFrame_OpenToCategory(optionsPanel)
    WoE.RefreshOptionsUI()
end

function WoE.RefreshAllUI()
    WoE.RefreshOptionsUI()
    if WoE.RefreshEditModeUI then WoE.RefreshEditModeUI() end
    WoE.UpdateMinimapButtonVisibility()
end

function WoE.InitUI()
    if uiInitialized then return end
    CreateOptionsPanel()
    CreateMinimapButton()
    CreateShareDialog()
    WoE.UpdateGameMenuButton()
    uiInitialized = true
end
