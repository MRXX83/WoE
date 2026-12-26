--[[
    WoE (WoW Edit Mode) - World of Warcraft 3.3.5a (WotLK)
    Elements.lua - Element Registry, Holders, Group/Individual Logic, Art Hiding, Hooks

    Copyright (c) 2026 palozhen. All rights reserved.
    Discord:  palozhen
    Telegram: @palozhen_0
]]

local WoE = WoE

local isApplying = false
local initialized = false
local hooksInstalled = false
local lockedFrames = {}
local relayoutingStrips = false

local function IsInVehicleUI()
    return UnitHasVehicleUI and UnitHasVehicleUI("player")
end

-- Lookup tables
WoE.HOLDERS = {}       -- [id] = Frame
WoE.ELEMENT_MAP = {}   -- [id] = def
WoE.ELEMENTS = {}      -- ordered array of defs

-- Texture lists for hiding bottom bar background artwork
local MAIN_BAR_TEXTURES = {
    "MainMenuBarTexture0", "MainMenuBarTexture1", "MainMenuBarTexture2", "MainMenuBarTexture3",
    "MainMenuMaxLevelBar0", "MainMenuMaxLevelBar1", "MainMenuMaxLevelBar2", "MainMenuMaxLevelBar3",
    "BonusActionBarTexture0", "BonusActionBarTexture1",
    "MainMenuXPBarTexture0", "MainMenuXPBarTexture1", "MainMenuXPBarTexture2", "MainMenuXPBarTexture3",
    "ReputationWatchBarTexture0", "ReputationWatchBarTexture1", "ReputationWatchBarTexture2", "ReputationWatchBarTexture3",
    "ReputationXPBarTexture0", "ReputationXPBarTexture1", "ReputationXPBarTexture2", "ReputationXPBarTexture3",
}

local GRYPHON_TEXTURES = {
    "MainMenuBarLeftEndCap",
    "MainMenuBarRightEndCap",
}

local STANCE_PET_TEXTURES = {
    "ShapeshiftBarLeft", "ShapeshiftBarMiddle", "ShapeshiftBarRight",
    "SlidingActionBarTexture0", "SlidingActionBarTexture1",
    "PossessBackground1", "PossessBackground2",
}

local PAGE_BUTTON_FRAMES = {
    "ActionBarUpButton",
    "ActionBarDownButton",
    "MainMenuBarPageNumber",
}

local MICRO_BUTTON_NAMES = {
    "CharacterMicroButton",
    "SpellbookMicroButton",
    "TalentMicroButton",
    "AchievementMicroButton",
    "QuestLogMicroButton",
    "SocialsMicroButton",
    "PVPMicroButton",
    "LFDMicroButton",
    "MainMenuMicroButton",
    "HelpMicroButton",
}

local BAG_BUTTON_NAMES = {
    "KeyRingButton",
    "CharacterBag3Slot",
    "CharacterBag2Slot",
    "CharacterBag1Slot",
    "CharacterBag0Slot",
    "MainMenuBarBackpackButton",
}

-- Utility: get ordered XP bar dividers
local function GetXPDividerNames()
    local list = {}
    for i = 1, 19 do
        table.insert(list, "MainMenuXPBarDiv" .. i)
    end
    return list
end
local XP_DIVIDERS = GetXPDividerNames()

local hookedArtRegions = {}
local applyingArt = false

-- Reusable module-level predicates (avoids allocating closures on every Blizzard bar event)
local function ShouldHideBarArt()
    return WoE.db ~= nil and WoE.GetActiveLayout().hideBarArt == true
end
local function ShouldHideGryphons()
    return WoE.db ~= nil and WoE.GetActiveLayout().hideGryphons == true
end
local function ShouldHideStancePetArt()
    return WoE.db ~= nil and WoE.GetActiveLayout().hideStancePetArt == true
end

local GRYPHON_SKIP_SET = {
    MainMenuBarLeftEndCap = true,
    MainMenuBarRightEndCap = true,
}

-- Safe texture / frame hiding that persists even if Blizzard calls Show() or SetAlpha()
local function LockArtRegion(obj, getShouldHide)
    if not obj or hookedArtRegions[obj] then return end
    hookedArtRegions[obj] = true

    if obj.Show then
        hooksecurefunc(obj, "Show", function(self)
            if not applyingArt and getShouldHide() then
                applyingArt = true
                if self.SetAlpha then pcall(self.SetAlpha, self, 0) end
                if self.Hide then pcall(self.Hide, self) end
                applyingArt = false
            end
        end)
    end
    if obj.SetAlpha then
        hooksecurefunc(obj, "SetAlpha", function(self, alpha)
            if not applyingArt and alpha and alpha > 0 and getShouldHide() then
                applyingArt = true
                pcall(self.SetAlpha, self, 0)
                applyingArt = false
            end
        end)
    end
end

local function SetRegionHidden(name, hidden, forceHideFrame, getShouldHide)
    local obj = _G[name]
    if not obj then return end
    if getShouldHide then
        LockArtRegion(obj, getShouldHide)
    end
    local prev = applyingArt
    applyingArt = true
    if hidden then
        obj:SetAlpha(0)
        if obj.EnableMouse then
            pcall(obj.EnableMouse, obj, false)
        end
        if forceHideFrame and obj.Hide then
            pcall(obj.Hide, obj)
        end
    else
        obj:SetAlpha(1)
        if obj.EnableMouse and (obj:GetObjectType() == "Button") then
            pcall(obj.EnableMouse, obj, true)
        end
        if forceHideFrame and obj.Show then
            -- Do not blindly show bonus textures if not in bonus bar
            if name == "BonusActionBarTexture0" or name == "BonusActionBarTexture1" then
                if GetBonusBarOffset and GetBonusBarOffset() > 0 then
                    pcall(obj.Show, obj)
                end
            else
                pcall(obj.Show, obj)
            end
        end
    end
    applyingArt = prev
end

-- Hide/show every direct Texture region on a Blizzard bar container (catches unnamed art textures too)
local function SetContainerTexturesHidden(frame, hidden, getShouldHide, skipSet)
    if not frame or not frame.GetRegions then return end
    local regions = { frame:GetRegions() }
    local prev = applyingArt
    applyingArt = true
    for _, region in ipairs(regions) do
        if region and region.GetObjectType and region:GetObjectType() == "Texture" then
            local rname = region.GetName and region:GetName()
            if not (skipSet and rname and skipSet[rname]) then
                if getShouldHide then
                    LockArtRegion(region, getShouldHide)
                end
                if hidden then
                    region:SetAlpha(0)
                    region:Hide()
                else
                    region:SetAlpha(1)
                    region:Show()
                end
            end
        end
    end
    applyingArt = prev
end

-- Master element registry (ordered for UI lists)
local function DefineElements()
    WoE.ELEMENTS = {
        -- Bottom Bar Group & Members
        { id = "bottomGroup",         name = "Bottom Bar (Group)",     category = "Action Bars", width = 1024, height = 104, isGroup = true },
        { id = "mainBar",             name = "Action Bar 1 (Main)",    category = "Action Bars", width = 498,  height = 40,  groupParent = "bottomGroup" },
        { id = "multiBarBottomLeft",  name = "Bottom Left Bar",        category = "Action Bars", width = 498,  height = 40,  groupParent = "bottomGroup" },
        { id = "multiBarBottomRight", name = "Bottom Right Bar",       category = "Action Bars", width = 498,  height = 40,  groupParent = "bottomGroup" },
        { id = "bagBar",              name = "Bag Bar",                category = "Action Bars", width = 204,  height = 40,  groupParent = "bottomGroup" },
        { id = "microMenu",           name = "Micro Menu",             category = "Action Bars", width = 256,  height = 38,  groupParent = "bottomGroup" },
        { id = "xpBar",               name = "XP Bar",                 category = "Action Bars", width = 1024, height = 13,  groupParent = "bottomGroup" },
        { id = "repBar",              name = "Reputation Bar",         category = "Action Bars", width = 1024, height = 11,  groupParent = "bottomGroup" },

        -- Side & Utility Action Bars
        { id = "multiBarRight",       name = "Right Action Bar 1",     category = "Action Bars", width = 40,   height = 498 },
        { id = "multiBarLeft",        name = "Right Action Bar 2",     category = "Action Bars", width = 40,   height = 498 },
        { id = "stanceBar",           name = "Stance / Form Bar",      category = "Action Bars", width = 220,  height = 34 },
        { id = "petBar",              name = "Pet Action Bar",         category = "Action Bars", width = 326,  height = 34 },
        { id = "possessBar",          name = "Possess Bar",            category = "Action Bars", width = 76,   height = 34 },

        -- Unit Frames
        { id = "playerFrame",         name = "Player Frame",           category = "Unit Frames", width = 232,  height = 100 },
        { id = "petFrame",            name = "Pet Frame",              category = "Unit Frames", width = 128,  height = 53 },
        { id = "targetFrame",         name = "Target Frame",           category = "Unit Frames", width = 232,  height = 100 },
        { id = "targetToT",           name = "Target of Target",       category = "Unit Frames", width = 93,   height = 45 },
        { id = "focusFrame",          name = "Focus Frame",            category = "Unit Frames", width = 232,  height = 100 },

        -- Party Frames
        { id = "partyGroup",          name = "Party Frames (Group)",   category = "Party Frames", width = 140, height = 266, isGroup = true },
        { id = "party1",              name = "Party Member 1",         category = "Party Frames", width = 140, height = 56, groupParent = "partyGroup" },
        { id = "party2",              name = "Party Member 2",         category = "Party Frames", width = 140, height = 56, groupParent = "partyGroup" },
        { id = "party3",              name = "Party Member 3",         category = "Party Frames", width = 140, height = 56, groupParent = "partyGroup" },
        { id = "party4",              name = "Party Member 4",         category = "Party Frames", width = 140, height = 56, groupParent = "partyGroup" },

        -- Cast Bars
        { id = "playerCastBar",       name = "Player Cast Bar",        category = "Cast Bars",   width = 195,  height = 24 },
        { id = "targetCastBar",       name = "Target Cast Bar",        category = "Cast Bars",   width = 150,  height = 20 },
        { id = "focusCastBar",        name = "Focus Cast Bar",         category = "Cast Bars",   width = 150,  height = 20 },

        -- Misc HUD
        { id = "minimap",             name = "Minimap",                category = "HUD",         width = 192,  height = 192 },
        { id = "buffFrame",           name = "Buffs / Debuffs",        category = "HUD",         width = 240,  height = 96 },
        { id = "watchFrame",          name = "Quest Tracker",          category = "HUD",         width = 220,  height = 240 },
        { id = "tooltip",             name = "Tooltip Anchor",         category = "HUD",         width = 180,  height = 64 },
        { id = "mirrorTimer",         name = "Breath / Fatigue Bar",   category = "HUD",         width = 206,  height = 26 },
        { id = "chatFrame",           name = "Chat Frame",             category = "HUD",         width = 430,  height = 160 },
    }

    WoE.ELEMENT_MAP = {}
    for _, def in ipairs(WoE.ELEMENTS) do
        WoE.ELEMENT_MAP[def.id] = def
    end
end

-- Create invisible holder container frames
local function CreateHolder(id, name, width, height, parent)
    local h = CreateFrame("Frame", name, parent or UIParent)
    h:SetSize(width, height)
    h:SetPoint("BOTTOMLEFT", parent or UIParent, "BOTTOMLEFT", 0, 0)
    h:SetClampedToScreen(false)
    h.woeId = id
    WoE.HOLDERS[id] = h
    return h
end

-- Position ActionButton1..12 and BonusActionButton1..12 cleanly inside WoE_Holder_MainBar
local function LayoutMainBarButtons()
    local holder = WoE.HOLDERS["mainBar"]
    if not holder or InCombatLockdown() or IsInVehicleUI() then return end

    for i = 1, 12 do
        local btn = _G["ActionButton" .. i]
        if btn then
            if btn.SetParent then btn:SetParent(holder) end
            btn:ClearAllPoints()
            if i == 1 then
                btn:SetPoint("LEFT", holder, "LEFT", 0, 0)
            else
                local prev = _G["ActionButton" .. (i - 1)]
                btn:SetPoint("LEFT", prev, "RIGHT", 6, 0)
            end
            btn:SetFrameLevel(holder:GetFrameLevel() + 2)
        end
    end

    if BonusActionBarFrame then
        BonusActionBarFrame:SetParent(holder)
        BonusActionBarFrame:ClearAllPoints()
        BonusActionBarFrame:SetAllPoints(holder)
        BonusActionBarFrame:SetFrameLevel(holder:GetFrameLevel() + 3)
        for i = 1, 12 do
            local bbtn = _G["BonusActionButton" .. i]
            local abtn = _G["ActionButton" .. i]
            if bbtn and abtn then
                bbtn:ClearAllPoints()
                bbtn:SetPoint("CENTER", abtn, "CENTER", 0, 0)
                bbtn:SetFrameLevel(BonusActionBarFrame:GetFrameLevel() + 2)
            end
        end
    end

    -- Anchor page up/down buttons & page number neatly beside button 12
    -- Note: MainMenuBarPageNumber is a FontString in WotLK 3.3.5a (no :SetParent method!)
    local ab12 = _G["ActionButton12"]
    local upBtn = _G["ActionBarUpButton"]
    local dnBtn = _G["ActionBarDownButton"]
    local pgNum = _G["MainMenuBarPageNumber"]
    if ab12 and upBtn and dnBtn then
        if upBtn.SetParent then upBtn:SetParent(holder) end
        if dnBtn.SetParent then dnBtn:SetParent(holder) end
        upBtn:ClearAllPoints()
        upBtn:SetPoint("LEFT", ab12, "RIGHT", -2, 10)
        dnBtn:ClearAllPoints()
        dnBtn:SetPoint("LEFT", ab12, "RIGHT", -2, -10)
        if pgNum then
            if pgNum.SetParent then pgNum:SetParent(holder) end
            pgNum:ClearAllPoints()
            pgNum:SetPoint("LEFT", upBtn, "RIGHT", -4, -10)
        end
    end
end

-- Position Micro Menu buttons cleanly inside WoE_Holder_MicroMenu
local function LayoutMicroMenuButtons()
    local holder = WoE.HOLDERS["microMenu"]
    if not holder or InCombatLockdown() or IsInVehicleUI() then return end

    local prev = nil
    local count = 0
    for _, name in ipairs(MICRO_BUTTON_NAMES) do
        local btn = _G[name]
        if btn then
            if btn.SetParent then btn:SetParent(holder) end
            btn:ClearAllPoints()
            if not prev then
                btn:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 0)
            else
                -- WotLK 3.3.5 micro buttons have horizontal padding built in (-4 aligns tightly)
                btn:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", -4, 0)
            end
            btn:SetFrameLevel(holder:GetFrameLevel() + 2)
            prev = btn
            count = count + 1
        end
    end
    if count > 0 then
        holder:SetWidth(count * 25 + 6)
        holder:SetHeight(38)
    end
end

-- Position Bag buttons cleanly inside WoE_Holder_BagBar
local function LayoutBagButtons()
    local holder = WoE.HOLDERS["bagBar"]
    if not holder or InCombatLockdown() or IsInVehicleUI() then return end

    local prev = nil
    for _, name in ipairs(BAG_BUTTON_NAMES) do
        local btn = _G[name]
        if btn then
            if btn.SetParent then btn:SetParent(holder) end
            btn:ClearAllPoints()
            if not prev then
                btn:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 2)
            else
                if name == "MainMenuBarBackpackButton" then
                    btn:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", 4, -2)
                else
                    btn:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", 3, 0)
                end
            end
            btn:SetFrameLevel(holder:GetFrameLevel() + 2)
            prev = btn
        end
    end
    holder:SetSize(196, 40)
end

-- Safe re-entrant wrapper to re-parent/re-anchor action, micro, and bag strip buttons
function WoE.RelayoutStripButtons()
    if relayoutingStrips or InCombatLockdown() or IsInVehicleUI() then return end
    relayoutingStrips = true
    pcall(LayoutMainBarButtons)
    pcall(LayoutMicroMenuButtons)
    pcall(LayoutBagButtons)
    relayoutingStrips = false
end

-- Return actual Blizzard target frame for elements that map directly to a Blizzard frame
function WoE.GetTargetFrame(id)
    if WoE.HOLDERS[id] then return WoE.HOLDERS[id] end
    if id == "multiBarBottomLeft"  then return MultiBarBottomLeft end
    if id == "multiBarBottomRight" then return MultiBarBottomRight end
    if id == "multiBarRight"       then return MultiBarRight end
    if id == "multiBarLeft"        then return MultiBarLeft end
    if id == "stanceBar"           then return ShapeshiftBarFrame end
    if id == "petBar"              then return PetActionBarFrame end
    if id == "possessBar"          then return PossessBarFrame end
    if id == "playerFrame"         then return PlayerFrame end
    if id == "petFrame"            then return PetFrame end
    if id == "targetFrame"         then return TargetFrame end
    if id == "targetToT"           then return TargetFrameToT end
    if id == "focusFrame"          then return FocusFrame end
    if id == "party1"              then return PartyMemberFrame1 end
    if id == "party2"              then return PartyMemberFrame2 end
    if id == "party3"              then return PartyMemberFrame3 end
    if id == "party4"              then return PartyMemberFrame4 end
    if id == "playerCastBar"       then return CastingBarFrame end
    if id == "targetCastBar"       then return TargetFrameSpellBar end
    if id == "focusCastBar"        then return FocusFrameSpellBar end
    if id == "minimap"             then return MinimapCluster end
    if id == "buffFrame"           then return BuffFrame end
    if id == "watchFrame"          then return WatchFrame end
    if id == "mirrorTimer"         then return MirrorTimer1 end
    if id == "chatFrame"           then return ChatFrame1 end
    return nil
end

-- Check if a groupable element is currently attached to its group
function WoE.IsElementGrouped(id)
    local layout = WoE.GetActiveLayout()
    local def = WoE.ELEMENT_MAP[id]
    if not def or not def.groupParent then return false end
    local cfg = layout.elements[id]
    if not cfg then return false end
    if def.groupParent == "bottomGroup" then
        return layout.groupBottomBar and (cfg.grouped ~= false)
    elseif def.groupParent == "partyGroup" then
        return layout.groupPartyFrames and (cfg.grouped ~= false)
    end
    return false
end

-- Apply hiding/showing of bottom bar artwork, gryphons, stance/pet textures, page buttons
function WoE.ApplyBarArtwork()
    if not WoE.db then return end
    local layout = WoE.GetActiveLayout()

    -- Keep MainMenuBar & MainMenuBarArtFrame mouse-disabled so transparent bar space never steals clicks
    if MainMenuBar and not InCombatLockdown() then
        MainMenuBar:EnableMouse(false)
    end
    if MainMenuBarArtFrame then
        MainMenuBarArtFrame:EnableMouse(false)
    end

    -- Wipe direct texture regions on MainMenuBar, MainMenuBarArtFrame, and MainMenuBarMaxLevelBar
    -- (gryphons are handled separately by GRYPHON_TEXTURES below)
    SetContainerTexturesHidden(MainMenuBar, layout.hideBarArt, ShouldHideBarArt, GRYPHON_SKIP_SET)
    SetContainerTexturesHidden(MainMenuBarArtFrame, layout.hideBarArt, ShouldHideBarArt, GRYPHON_SKIP_SET)
    SetContainerTexturesHidden(MainMenuBarMaxLevelBar, layout.hideBarArt, ShouldHideBarArt)

    if MainMenuBarMaxLevelBar then
        local prev = applyingArt
        applyingArt = true
        if layout.hideBarArt then
            MainMenuBarMaxLevelBar:SetAlpha(0)
            MainMenuBarMaxLevelBar:EnableMouse(false)
            MainMenuBarMaxLevelBar:Hide()
        else
            MainMenuBarMaxLevelBar:SetAlpha(1)
        end
        applyingArt = prev
    end

    for _, name in ipairs(MAIN_BAR_TEXTURES) do
        SetRegionHidden(name, layout.hideBarArt, true, ShouldHideBarArt)
    end
    for _, name in ipairs(XP_DIVIDERS) do
        SetRegionHidden(name, layout.hideBarArt, true, ShouldHideBarArt)
    end
    for _, name in ipairs(GRYPHON_TEXTURES) do
        SetRegionHidden(name, layout.hideGryphons, true, ShouldHideGryphons)
    end
    for _, name in ipairs(STANCE_PET_TEXTURES) do
        SetRegionHidden(name, layout.hideStancePetArt, true, ShouldHideStancePetArt)
    end
    for _, name in ipairs(PAGE_BUTTON_FRAMES) do
        local obj = _G[name]
        if obj then
            if layout.hidePageButtons then
                obj:SetAlpha(0)
                if obj.EnableMouse then pcall(obj.EnableMouse, obj, false) end
            else
                obj:SetAlpha(1)
                if obj.EnableMouse and obj:GetObjectType() == "Button" then
                    pcall(obj.EnableMouse, obj, true)
                end
            end
        end
    end
end

-- Apply a single element's position, scale, alpha, visibility, and group parent
local function ApplyElementInternal(id)
    local layout = WoE.GetActiveLayout()
    local def = WoE.ELEMENT_MAP[id]
    local cfg = layout.elements[id]
    if not def or not cfg then return end

    -- Tooltip uses hook on GameTooltip_SetDefaultAnchor
    if id == "tooltip" then
        if GameTooltip then
            GameTooltip:SetScale(WoE.Clamp(cfg.scale or 1, 0.4, 2.5))
            GameTooltip:SetAlpha(cfg.hidden and 0 or WoE.Clamp(cfg.alpha or 1, 0.1, 1.0))
        end
        return
    end

    local frame = WoE.GetTargetFrame(id)
    if not frame then return end

    -- Prevent Blizzard's position manager and layout-local.txt from fighting us
    frame.ignoreFramePositionManager = true
    if frame.SetMovable and id ~= "xpBar" and id ~= "repBar" then
        pcall(frame.SetMovable, frame, true)
    end
    if frame.SetDontSavePosition then
        pcall(frame.SetDontSavePosition, frame, true)
    end
    if frame.SetUserPlaced and id ~= "xpBar" and id ~= "repBar" and id ~= "mainBar" and id ~= "bagBar" and id ~= "microMenu" then
        pcall(frame.SetUserPlaced, frame, true)
    end

    -- Determine parent anchor (Group container vs UIParent)
    local parent = UIParent
    if def.groupParent and WoE.IsElementGrouped(id) then
        local groupHolder = WoE.HOLDERS[def.groupParent]
        if groupHolder then
            parent = groupHolder
        end
    end

    -- Reparent groupable frames cleanly when switching between Group and Individual
    if def.groupParent == "bottomGroup" then
        if id == "mainBar" or id == "bagBar" or id == "microMenu" then
            frame:SetParent(parent)
        elseif id == "xpBar" and MainMenuExpBar then
            MainMenuExpBar:SetParent(parent)
        elseif id == "repBar" and ReputationWatchBar then
            ReputationWatchBar:SetParent(parent)
        elseif id == "multiBarBottomLeft" or id == "multiBarBottomRight" then
            frame:SetParent(parent)
        end
    elseif def.groupParent == "partyGroup" then
        frame:SetParent(parent)
    end

    local scale = WoE.Clamp(cfg.scale or 1, 0.4, 2.5)
    local alpha = WoE.Clamp(cfg.alpha or 1, 0.1, 1.0)
    local point = WoE.VALID_POINTS[cfg.point] and cfg.point or "CENTER"
    local relPoint = WoE.VALID_POINTS[cfg.relPoint] and cfg.relPoint or point
    local x = tonumber(cfg.x) or 0
    local y = tonumber(cfg.y) or 0

    -- Adjust local scale for frames whose Blizzard parent isn't UIParent / our group holders
    -- (e.g. TargetFrameToT, TargetFrameSpellBar, FocusFrameSpellBar) so effective scale matches mover
    local actualParent = frame.GetParent and frame:GetParent()
    local targetScale = scale
    if actualParent and actualParent ~= UIParent and actualParent ~= parent and (id == "targetToT" or id == "targetCastBar" or id == "focusCastBar") then
        local ps = actualParent.GetScale and actualParent:GetScale() or 1
        if ps and ps > 0.1 then
            targetScale = scale / ps
        end
    end

    frame:SetScale(targetScale)
    frame:ClearAllPoints()
    frame:SetPoint(point, parent, relPoint, x, y)

    -- Special: keep XP / Rep bar status frame aligned inside their holders if used
    if id == "xpBar" and MainMenuExpBar then
        MainMenuExpBar:SetAlpha(cfg.hidden and 0 or alpha)
    elseif id == "repBar" and ReputationWatchBar then
        ReputationWatchBar:SetAlpha(cfg.hidden and 0 or alpha)
    elseif id == "bottomGroup" or id == "partyGroup" then
        -- Groups don't hide Blizzard children directly unless user explicitly hid the group
        frame:SetAlpha(cfg.hidden and 0 or alpha)
    else
        frame:SetAlpha(cfg.hidden and 0 or alpha)
    end

    -- Apply visibility carefully for bag/micro holders
    if id == "bagBar" or id == "microMenu" then
        if cfg.hidden then
            frame:Hide()
        else
            frame:Show()
        end
    end

    -- Keep watchFrame height usable
    if id == "watchFrame" and WatchFrame then
        WatchFrame:SetClampedToScreen(true)
    end

    -- Keep ChatFrame1 unlocked and synced when Blizzard moves/restores chat windows
    if id == "chatFrame" and frame then
        frame:SetClampedToScreen(true)
        if FCF_SetLocked then
            pcall(FCF_SetLocked, frame, 1)
        end
    end

    -- Keep MainBar buttons properly laid out
    if id == "mainBar" then
        frame:SetSize(498, 40)
        if not IsInVehicleUI() then
            if not cfg.hidden then
                frame:Show()
            else
                frame:Hide()
            end
        end
    end
end

function WoE.ApplyElement(id)
    if InCombatLockdown() then
        WoE.pendingApply = true
        return
    end
    if not WoE.db then return end
    local prevApplying = isApplying
    isApplying = true
    pcall(ApplyElementInternal, id)
    isApplying = prevApplying
end

-- Apply all elements, strip buttons, and artwork
function WoE.ApplyLayout()
    if InCombatLockdown() then
        WoE.pendingApply = true
        return
    end
    if not initialized then return end

    -- Re-attach main bar / micro menu / bag bar buttons first if out of vehicle
    WoE.RelayoutStripButtons()

    -- Apply groups first so children inherit clean group parents & positions
    WoE.ApplyElement("bottomGroup")
    WoE.ApplyElement("partyGroup")

    for _, def in ipairs(WoE.ELEMENTS) do
        if not def.isGroup then
            WoE.ApplyElement(def.id)
        end
    end

    WoE.ApplyBarArtwork()

    if WoE.RefreshMovers then
        WoE.RefreshMovers()
    end
end

-- Reapply all managed positions triggered by Blizzard layout refreshes
function WoE.ReapplyUnlockedPositions()
    if isApplying or InCombatLockdown() or not initialized then return end
    local prev = isApplying
    isApplying = true
    WoE.RelayoutStripButtons()
    WoE.ApplyBarArtwork()
    local ids = {
        "bottomGroup", "partyGroup",
        "mainBar", "bagBar", "microMenu",
        "multiBarBottomLeft", "multiBarBottomRight", "multiBarRight", "multiBarLeft",
        "stanceBar", "petBar", "possessBar",
        "playerFrame", "petFrame", "targetFrame", "targetToT", "focusFrame",
        "party1", "party2", "party3", "party4",
        "playerCastBar", "targetCastBar", "focusCastBar",
        "watchFrame", "buffFrame", "xpBar", "repBar", "mirrorTimer", "chatFrame",
    }
    for _, id in ipairs(ids) do
        pcall(ApplyElementInternal, id)
    end
    isApplying = prev
end

-- Convert an element's current visual position from one parent frame to another WITHOUT jumping
local function ConvertFrameCoords(id, fromParent, toParent)
    local frame = WoE.GetTargetFrame(id)
    local layout = WoE.GetActiveLayout()
    local cfg = layout.elements[id]
    if not frame or not cfg or not fromParent or not toParent then return end

    local left = frame:GetLeft()
    local bottom = frame:GetBottom()
    local fScale = frame:GetEffectiveScale() or 1
    local tLeft = toParent:GetLeft() or 0
    local tBottom = toParent:GetBottom() or 0
    local tScale = toParent:GetEffectiveScale() or 1
    -- Account for scale change when moving between a scaled group holder and UIParent
    local newEffScale = tScale * WoE.Clamp(cfg.scale or 1, 0.4, 2.5)
    if newEffScale <= 0 then newEffScale = fScale end

    if left and bottom then
        local worldX = left * fScale
        local worldY = bottom * fScale
        local relX = (worldX - tLeft * tScale) / newEffScale
        local relY = (worldY - tBottom * tScale) / newEffScale

        cfg.point = "BOTTOMLEFT"
        cfg.relPoint = "BOTTOMLEFT"
        cfg.x = WoE.Round(relX, 1)
        cfg.y = WoE.Round(relY, 1)
    end
end

-- Toggle entire Bottom Bar Group vs Individual mode (preserves positions so nothing jumps!)
function WoE.SetBottomGroupMode(enabled)
    if InCombatLockdown() then
        WoE.Print("|cffffaa00Cannot change group mode during combat.|r")
        return
    end
    local layout = WoE.GetActiveLayout()
    enabled = (enabled == true)
    if layout.groupBottomBar == enabled then return end

    local groupHolder = WoE.HOLDERS["bottomGroup"]
    for _, id in ipairs(WoE.BOTTOM_GROUP_IDS) do
        local cfg = layout.elements[id]
        if cfg then
            if not enabled and cfg.grouped ~= false then
                ConvertFrameCoords(id, groupHolder, UIParent)
                cfg.grouped = false
            elseif enabled then
                ConvertFrameCoords(id, UIParent, groupHolder)
                cfg.grouped = true
            end
        end
    end

    layout.groupBottomBar = enabled
    WoE.ApplyLayout()
    if WoE.RefreshAllUI then WoE.RefreshAllUI() end
    WoE.Print("Bottom Bar mode: " .. (enabled and "|cff00ccffGROUPED (Move All Together)|r" or "|cff00ff88INDIVIDUAL (Move Separately)|r"))
end

-- Toggle single groupable element between Grouped and Individual
function WoE.SetElementGrouped(id, grouped)
    if InCombatLockdown() then
        WoE.Print("|cffffaa00Cannot change grouping during combat.|r")
        return
    end
    local def = WoE.ELEMENT_MAP[id]
    local layout = WoE.GetActiveLayout()
    if not def or not def.groupParent or not layout.elements[id] then return end

    local groupHolder = WoE.HOLDERS[def.groupParent]
    grouped = (grouped == true)
    local currentlyGrouped = WoE.IsElementGrouped(id)

    if grouped then
        if def.groupParent == "bottomGroup" then layout.groupBottomBar = true end
        if def.groupParent == "partyGroup" then layout.groupPartyFrames = true end
        if not currentlyGrouped then
            ConvertFrameCoords(id, UIParent, groupHolder)
        end
    else
        if currentlyGrouped then
            ConvertFrameCoords(id, groupHolder, UIParent)
        end
    end

    layout.elements[id].grouped = grouped
    WoE.ApplyLayout()
    if WoE.RefreshAllUI then WoE.RefreshAllUI() end
end

-- Toggle Party Frames Group vs Individual
function WoE.SetPartyGroupMode(enabled)
    if InCombatLockdown() then
        WoE.Print("|cffffaa00Cannot change party group mode during combat.|r")
        return
    end
    local layout = WoE.GetActiveLayout()
    enabled = (enabled == true)
    if layout.groupPartyFrames == enabled then return end

    local groupHolder = WoE.HOLDERS["partyGroup"]
    for _, id in ipairs(WoE.PARTY_IDS) do
        local cfg = layout.elements[id]
        if cfg then
            if not enabled and cfg.grouped ~= false then
                ConvertFrameCoords(id, groupHolder, UIParent)
                cfg.grouped = false
            elseif enabled then
                ConvertFrameCoords(id, UIParent, groupHolder)
                cfg.grouped = true
            end
        end
    end

    layout.groupPartyFrames = enabled
    WoE.ApplyLayout()
    if WoE.RefreshAllUI then WoE.RefreshAllUI() end
    WoE.Print("Party Frames mode: " .. (enabled and "|cff00ccffGROUPED|r" or "|cff00ff88INDIVIDUAL|r"))
end

-- Reset a single element to default coordinates/scale/alpha
function WoE.ResetElement(id)
    if InCombatLockdown() then
        WoE.Print("|cffffaa00Cannot reset frames during combat.|r")
        return
    end
    local defaults = WoE.GetDefaultElements()
    local layout = WoE.GetActiveLayout()
    if not defaults[id] then return end
    layout.elements[id] = WoE.DeepCopy(defaults[id])
    WoE.ApplyElement(id)
    if WoE.RefreshMovers then WoE.RefreshMovers() end
    if WoE.RefreshInspector then WoE.RefreshInspector() end
    if WoE.RefreshAllUI then WoE.RefreshAllUI() end
end

-- Snap all bottom bar elements back into the classic grouped cluster
function WoE.SnapBottomBarToClassic()
    if InCombatLockdown() then return end
    local defaults = WoE.GetDefaultElements()
    local layout = WoE.GetActiveLayout()
    layout.groupBottomBar = true
    layout.elements.bottomGroup = WoE.DeepCopy(defaults.bottomGroup)
    for _, id in ipairs(WoE.BOTTOM_GROUP_IDS) do
        layout.elements[id] = WoE.DeepCopy(defaults[id])
    end
    WoE.ApplyLayout()
    if WoE.RefreshAllUI then WoE.RefreshAllUI() end
    WoE.Print("Snapped Bottom Bar back to Classic Group layout.")
end

-- Reset entire active layout to Blizzard defaults
function WoE.ResetActiveLayout()
    if InCombatLockdown() then
        WoE.Print("|cffffaa00Cannot reset layout during combat.|r")
        return
    end
    local name = WoE.GetActiveLayoutName()
    WoE.db.layouts[name] = WoE.CreateDefaultLayoutTable()
    WoE.ApplyLayout()
    if WoE.RefreshAllUI then WoE.RefreshAllUI() end
    WoE.Print("Layout |cff00ff88" .. name .. "|r reset to defaults.")
end

-- Compare a frame's actual anchor against its saved WoE config and snap back if drifted
local function IsFrameAnchorCorrect(id, frame)
    if not WoE.db or not frame then return true end
    local def = WoE.ELEMENT_MAP[id]
    local cfg = WoE.GetActiveLayout().elements[id]
    if not def or not cfg then return true end

    local expectedParent = UIParent
    if def.groupParent and WoE.IsElementGrouped(id) then
        expectedParent = WoE.HOLDERS[def.groupParent] or UIParent
    end

    local expectedPoint = WoE.VALID_POINTS[cfg.point] and cfg.point or "CENTER"
    local expectedRel = WoE.VALID_POINTS[cfg.relPoint] and cfg.relPoint or expectedPoint
    local expectedX = tonumber(cfg.x) or 0
    local expectedY = tonumber(cfg.y) or 0

    local p, rel, rp, x, y = frame:GetPoint(1)
    if p ~= expectedPoint or rel ~= expectedParent or rp ~= expectedRel then
        return false
    end
    if not x or not y or math.abs(x - expectedX) > 0.5 or math.abs(y - expectedY) > 0.5 then
        return false
    end
    return true
end

-- Prevent Blizzard or other UI refreshes from silently yanking a frame back to its default spot
local function LockElementFrame(id)
    local frame = WoE.GetTargetFrame(id)
    if not frame or lockedFrames[frame] then return end
    lockedFrames[frame] = id

    if frame.SetPoint then
        hooksecurefunc(frame, "SetPoint", function(self)
            if isApplying or not initialized then return end
            if InCombatLockdown() then
                WoE.pendingApply = true
                return
            end
            if not IsFrameAnchorCorrect(id, self) then
                WoE.ApplyElement(id)
            end
        end)
    end

    if frame.HookScript then
        frame:HookScript("OnShow", function(self)
            if isApplying or not initialized then return end
            if InCombatLockdown() then
                WoE.pendingApply = true
                return
            end
            if not IsFrameAnchorCorrect(id, self) then
                WoE.ApplyElement(id)
            end
        end)
    end
end

-- Guard strip buttons so Blizzard's MoveMicroButtons / UpdateMicroButtons cannot steal them
local function LockStripAnchorButton(btnName, holderId, layoutFn, checkParentOnly)
    local btn = _G[btnName]
    if not btn or lockedFrames[btn] then return end
    lockedFrames[btn] = holderId

    if btn.SetPoint and not checkParentOnly then
        hooksecurefunc(btn, "SetPoint", function(self)
            if isApplying or relayoutingStrips or not initialized or IsInVehicleUI() then return end
            if InCombatLockdown() then
                WoE.pendingApply = true
                return
            end
            local holder = WoE.HOLDERS[holderId]
            if not holder then return end
            local _, rel = self:GetPoint(1)
            if self:GetParent() ~= holder or rel ~= holder then
                relayoutingStrips = true
                pcall(layoutFn)
                relayoutingStrips = false
            end
        end)
    end

    if btn.SetParent then
        hooksecurefunc(btn, "SetParent", function(self, newParent)
            if isApplying or relayoutingStrips or not initialized or IsInVehicleUI() then return end
            if InCombatLockdown() then
                WoE.pendingApply = true
                return
            end
            local holder = WoE.HOLDERS[holderId]
            if holder and newParent ~= holder then
                relayoutingStrips = true
                pcall(layoutFn)
                relayoutingStrips = false
            end
        end)
    end
end

-- Safe Blizzard hooks (install once)
local function InstallHooks()
    if hooksInstalled then return end
    hooksInstalled = true

    -- Lock critical unit frames, cast bars, party frames, and XP/Rep bars
    local guardedIds = {
        "playerFrame", "petFrame", "targetFrame", "targetToT", "focusFrame",
        "party1", "party2", "party3", "party4",
        "playerCastBar", "targetCastBar", "focusCastBar",
        "xpBar", "repBar",
        "multiBarBottomLeft", "multiBarBottomRight", "multiBarRight", "multiBarLeft",
        "stanceBar", "petBar", "possessBar",
    }
    for _, id in ipairs(guardedIds) do
        LockElementFrame(id)
    end

    -- Lock action bar, micro menu, and bag bar strip buttons against Blizzard re-parenting/level-up resets
    LockStripAnchorButton("ActionButton1", "mainBar", LayoutMainBarButtons)
    LockStripAnchorButton("CharacterMicroButton", "microMenu", LayoutMicroMenuButtons)
    LockStripAnchorButton("TalentMicroButton", "microMenu", LayoutMicroMenuButtons, true)
    LockStripAnchorButton("LFDMicroButton", "microMenu", LayoutMicroMenuButtons, true)
    LockStripAnchorButton("KeyRingButton", "bagBar", LayoutBagButtons)

    -- Keep frames locked after Blizzard position updates
    if UIParent_ManageFramePositions then
        hooksecurefunc("UIParent_ManageFramePositions", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ReapplyUnlockedPositions()
            end
        end)
    end
    if TargetFrame_Update then
        hooksecurefunc("TargetFrame_Update", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ApplyElement("targetFrame")
                WoE.ApplyElement("targetToT")
                WoE.ApplyElement("targetCastBar")
            end
        end)
    end
    if TargetFrame_ResetUserPlacedPosition then
        hooksecurefunc("TargetFrame_ResetUserPlacedPosition", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ApplyElement("targetFrame")
            end
        end)
    end
    if PlayerFrame_ResetUserPlacedPosition then
        hooksecurefunc("PlayerFrame_ResetUserPlacedPosition", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ApplyElement("playerFrame")
            end
        end)
    end
    if FocusFrame_Update then
        hooksecurefunc("FocusFrame_Update", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ApplyElement("focusFrame")
                WoE.ApplyElement("focusCastBar")
            end
        end)
    end
    if Target_Spellbar_AdjustPosition then
        hooksecurefunc("Target_Spellbar_AdjustPosition", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ApplyElement("targetCastBar")
            end
        end)
    end
    if Focus_Spellbar_AdjustPosition then
        hooksecurefunc("Focus_Spellbar_AdjustPosition", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ApplyElement("focusCastBar")
            end
        end)
    end

    -- Micro Menu & Bar transition hooks (fixes Micro Menu jumping on level up, talent unlock, LFD unlock, vehicles!)
    local microHookNames = {
        "UpdateMicroButtons",
        "MoveMicroButtons",
        "VehicleMenuBar_MoveMicroButtons",
        "UpdateMicroButtonsParent",
        "MainMenuBar_UpdateMicroButtons",
        "UpdateTalentButton",
        "AchievementMicroButton_Update",
    }
    for _, fnName in ipairs(microHookNames) do
        if type(_G[fnName]) == "function" then
            hooksecurefunc(fnName, function()
                if not isApplying and not relayoutingStrips and not InCombatLockdown() and not IsInVehicleUI() then
                    local prev = isApplying
                    isApplying = true
                    WoE.RelayoutStripButtons()
                    pcall(ApplyElementInternal, "microMenu")
                    isApplying = prev
                end
            end)
        end
    end

    if MainMenuBar_ToPlayerArt then
        hooksecurefunc("MainMenuBar_ToPlayerArt", function()
            if not isApplying and not InCombatLockdown() then
                WoE.RelayoutStripButtons()
                WoE.ApplyBarArtwork()
                if WoE.ScheduleDelayedApply then WoE.ScheduleDelayedApply(0.15) end
            end
        end)
    end
    if MainMenuBar_ToVehicleArt then
        hooksecurefunc("MainMenuBar_ToVehicleArt", function()
            WoE.ApplyBarArtwork()
        end)
    end
    if MultiActionBar_Update then
        hooksecurefunc("MultiActionBar_Update", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ApplyElement("multiBarBottomLeft")
                WoE.ApplyElement("multiBarBottomRight")
                WoE.ApplyElement("multiBarRight")
                WoE.ApplyElement("multiBarLeft")
                WoE.ApplyBarArtwork()
            end
        end)
    end
    if MainMenuBar_UpdateExperienceBars then
        hooksecurefunc("MainMenuBar_UpdateExperienceBars", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ApplyElement("xpBar")
                WoE.ApplyElement("repBar")
                WoE.ApplyBarArtwork()
            end
        end)
    end
    if ReputationWatchBar_Update then
        hooksecurefunc("ReputationWatchBar_Update", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ApplyElement("repBar")
                WoE.ApplyBarArtwork()
            end
        end)
    end
    if ShapeshiftBar_Update then
        hooksecurefunc("ShapeshiftBar_Update", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ApplyElement("stanceBar")
                WoE.ApplyBarArtwork()
            end
        end)
    end
    if ShowBonusActionBar then
        hooksecurefunc("ShowBonusActionBar", function()
            if not isApplying and not InCombatLockdown() then
                WoE.RelayoutStripButtons()
                WoE.ApplyBarArtwork()
            end
        end)
    end
    if HideBonusActionBar then
        hooksecurefunc("HideBonusActionBar", function()
            if not isApplying and not InCombatLockdown() then
                WoE.RelayoutStripButtons()
                WoE.ApplyBarArtwork()
            end
        end)
    end
    if PetActionBar_Update then
        hooksecurefunc("PetActionBar_Update", function()
            if not isApplying and not InCombatLockdown() then
                WoE.ApplyElement("petBar")
                WoE.ApplyBarArtwork()
            end
        end)
    end
    if PartyMemberFrame_UpdateArt then
        hooksecurefunc("PartyMemberFrame_UpdateArt", function()
            if not isApplying and not InCombatLockdown() then
                for _, id in ipairs(WoE.PARTY_IDS) do
                    WoE.ApplyElement(id)
                end
            end
        end)
    end
    if FCF_RestorePositionAndDimensions then
        hooksecurefunc("FCF_RestorePositionAndDimensions", function(chatFrame)
            if not isApplying and not InCombatLockdown() and chatFrame == ChatFrame1 then
                WoE.ApplyElement("chatFrame")
            end
        end)
    end
    -- Move GameTooltip default anchor
    if GameTooltip_SetDefaultAnchor then
        hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tooltip, parent)
            if not WoE.db then return end
            local layout = WoE.GetActiveLayout()
            local cfg = layout and layout.elements and layout.elements.tooltip
            if not cfg or not tooltip then return end
            tooltip:ClearAllPoints()
            tooltip:SetPoint(cfg.point or "BOTTOMRIGHT", UIParent, cfg.relPoint or "BOTTOMRIGHT", cfg.x or -24, cfg.y or 110)
            tooltip:SetScale(WoE.Clamp(cfg.scale or 1, 0.4, 2.5))
            tooltip:SetAlpha(cfg.hidden and 0 or WoE.Clamp(cfg.alpha or 1, 0.1, 1.0))
        end)
    end

    -- Follow MainMenuBar visibility for vehicle transitions
    if MainMenuBar then
        MainMenuBar:HookScript("OnHide", function()
            local mainH = WoE.HOLDERS["mainBar"]
            if mainH and not InCombatLockdown() and UnitHasVehicleUI and UnitHasVehicleUI("player") then
                mainH:Hide()
            end
        end)
        MainMenuBar:HookScript("OnShow", function()
            local mainH = WoE.HOLDERS["mainBar"]
            local layout = WoE.GetActiveLayout()
            if mainH and not InCombatLockdown() and not (layout and layout.elements.mainBar.hidden) then
                mainH:Show()
            end
            WoE.ApplyBarArtwork()
        end)
    end
end

-- Initialize all holders and hooks on PLAYER_LOGIN
function WoE.InitElements()
    if initialized then return end
    DefineElements()

    -- Master Bottom Group Holder
    local bottomGroup = CreateHolder("bottomGroup", "WoE_Holder_BottomGroup", 1024, 104, UIParent)
    CreateHolder("mainBar",   "WoE_Holder_MainBar",   498, 40, bottomGroup)
    CreateHolder("microMenu", "WoE_Holder_MicroMenu", 256, 38, bottomGroup)
    CreateHolder("bagBar",    "WoE_Holder_BagBar",    196, 40, bottomGroup)

    -- XP & Rep bar holders point directly to Blizzard frames for cleanest sizing
    if MainMenuExpBar then
        WoE.HOLDERS["xpBar"] = MainMenuExpBar
    end
    if ReputationWatchBar then
        WoE.HOLDERS["repBar"] = ReputationWatchBar
    end

    -- Master Party Group Holder
    CreateHolder("partyGroup", "WoE_Holder_PartyGroup", 140, 266, UIParent)

    -- Build clean button strips inside our holders (pcall-guarded so private-server UI tweaks can't abort init)
    WoE.RelayoutStripButtons()

    -- Disable default dragging clash & keep mouse pass-through on empty bar art
    if MainMenuBar then MainMenuBar:EnableMouse(false) end
    if MainMenuBarArtFrame then MainMenuBarArtFrame:EnableMouse(false) end

    -- Clear WoW default drag handlers on frames we manage only if safe (we keep movers separate!)
    InstallHooks()
    initialized = true
end
