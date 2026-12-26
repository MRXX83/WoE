--[[
    WoE (WoW Edit Mode) - World of Warcraft 3.3.5a (WotLK)
    Core.lua - Namespace, Defaults, SavedVariables, Layout Manager, Slash Commands

    Copyright (c) 2026 palozhen. All rights reserved.
    Discord:  palozhen
    Telegram: @palozhen_0
]]

WoE = WoE or {}
local WoE = WoE

WoE.ADDON_NAME = "WoE"
WoE.TITLE      = "WoE (WoW Edit Mode)"
WoE.VERSION    = "1.2.0"
WoE.AUTHOR     = "palozhen"
WoE.COPYRIGHT  = "Copyright (c) 2026 palozhen. All rights reserved."
WoE.DISCORD    = "palozhen"
WoE.TELEGRAM   = "@palozhen_0"

-- Valid anchor points
WoE.VALID_POINTS = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true,
    LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

-- Elements that belong to the Bottom Bar cluster (Group vs Individual)
WoE.BOTTOM_GROUP_IDS = {
    "mainBar",
    "xpBar",
    "repBar",
    "bagBar",
    "microMenu",
    "multiBarBottomLeft",
    "multiBarBottomRight",
}

WoE.PARTY_IDS = {
    "party1",
    "party2",
    "party3",
    "party4",
}

-- Deep copy helper (Lua 5.1)
function WoE.DeepCopy(src, seen)
    if type(src) ~= "table" then return src end
    seen = seen or {}
    if seen[src] then return seen[src] end
    local copy = {}
    seen[src] = copy
    for k, v in pairs(src) do
        copy[WoE.DeepCopy(k, seen)] = WoE.DeepCopy(v, seen)
    end
    return copy
end

-- Merge missing keys from defaults into target
function WoE.MergeDefaults(target, defaults)
    if type(target) ~= "table" then target = {} end
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then
                target[k] = WoE.DeepCopy(v)
            else
                WoE.MergeDefaults(target[k], v)
            end
        elseif target[k] == nil then
            target[k] = v
        end
    end
    return target
end

function WoE.Clamp(val, minVal, maxVal)
    val = tonumber(val) or minVal
    if val < minVal then return minVal end
    if val > maxVal then return maxVal end
    return val
end

function WoE.Round(num, decimals)
    local mult = 10 ^ (decimals or 0)
    if num >= 0 then
        return math.floor(num * mult + 0.5) / mult
    else
        return math.ceil(num * mult - 0.5) / mult
    end
end

function WoE.Trim(str)
    if type(str) ~= "string" then return "" end
    return (string.gsub(str, "^%s*(.-)%s*$", "%1"))
end

function WoE.Print(msg)
    local chat = DEFAULT_CHAT_FRAME
    if chat and chat.AddMessage then
        chat:AddMessage("|cff00ccff[WoE]|r " .. tostring(msg))
    end
end

function WoE.PlayClick()
    if PlaySound then
        pcall(PlaySound, "igMainMenuOptionCheckBoxOn")
    end
end

-- Classic Blizzard-matching default element layout
function WoE.GetDefaultElements()
    return {
        -- Bottom bar master group (relative to UIParent)
        bottomGroup = {
            point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 0,
            scale = 1.0, alpha = 1.0, hidden = false,
        },

        -- Bottom cluster members (when grouped = true, coordinates are relative to bottomGroup)
        mainBar = {
            point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 8, y = 4,
            scale = 1.0, alpha = 1.0, hidden = false, grouped = true,
        },
        xpBar = {
            point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 46,
            scale = 1.0, alpha = 1.0, hidden = false, grouped = true,
        },
        repBar = {
            point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 59,
            scale = 1.0, alpha = 1.0, hidden = false, grouped = true,
        },
        microMenu = {
            point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 550, y = 4,
            scale = 1.0, alpha = 1.0, hidden = false, grouped = true,
        },
        bagBar = {
            point = "BOTTOMRIGHT", relPoint = "BOTTOMRIGHT", x = -8, y = 4,
            scale = 1.0, alpha = 1.0, hidden = false, grouped = true,
        },
        multiBarBottomLeft = {
            point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 8, y = 66,
            scale = 1.0, alpha = 1.0, hidden = false, grouped = true,
        },
        multiBarBottomRight = {
            point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 518, y = 66,
            scale = 1.0, alpha = 1.0, hidden = false, grouped = true,
        },

        -- Side & Secondary Action Bars
        multiBarRight = {
            point = "RIGHT", relPoint = "RIGHT", x = -4, y = 0,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        multiBarLeft = {
            point = "RIGHT", relPoint = "RIGHT", x = -48, y = 0,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        stanceBar = {
            point = "BOTTOM", relPoint = "BOTTOM", x = -220, y = 114,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        petBar = {
            point = "BOTTOM", relPoint = "BOTTOM", x = 180, y = 114,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        possessBar = {
            point = "BOTTOM", relPoint = "BOTTOM", x = -220, y = 152,
            scale = 1.0, alpha = 1.0, hidden = false,
        },

        -- Unit Frames
        playerFrame = {
            point = "TOPLEFT", relPoint = "TOPLEFT", x = 20, y = -20,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        petFrame = {
            point = "TOPLEFT", relPoint = "TOPLEFT", x = 88, y = -98,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        targetFrame = {
            point = "TOPLEFT", relPoint = "TOPLEFT", x = 265, y = -20,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        targetToT = {
            point = "TOPLEFT", relPoint = "TOPLEFT", x = 408, y = -76,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        focusFrame = {
            point = "TOPLEFT", relPoint = "TOPLEFT", x = 265, y = -135,
            scale = 1.0, alpha = 1.0, hidden = false,
        },

        -- Party Frames (Group + Individual)
        partyGroup = {
            point = "TOPLEFT", relPoint = "TOPLEFT", x = 20, y = -180,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        party1 = {
            point = "TOPLEFT", relPoint = "TOPLEFT", x = 0, y = 0,
            scale = 1.0, alpha = 1.0, hidden = false, grouped = true,
        },
        party2 = {
            point = "TOPLEFT", relPoint = "TOPLEFT", x = 0, y = -68,
            scale = 1.0, alpha = 1.0, hidden = false, grouped = true,
        },
        party3 = {
            point = "TOPLEFT", relPoint = "TOPLEFT", x = 0, y = -136,
            scale = 1.0, alpha = 1.0, hidden = false, grouped = true,
        },
        party4 = {
            point = "TOPLEFT", relPoint = "TOPLEFT", x = 0, y = -204,
            scale = 1.0, alpha = 1.0, hidden = false, grouped = true,
        },

        -- Cast Bars
        playerCastBar = {
            point = "BOTTOM", relPoint = "BOTTOM", x = 0, y = 165,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        targetCastBar = {
            point = "TOP", relPoint = "TOP", x = -110, y = -165,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        focusCastBar = {
            point = "TOP", relPoint = "TOP", x = 140, y = -165,
            scale = 1.0, alpha = 1.0, hidden = false,
        },

        -- Misc HUD
        minimap = {
            point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -10, y = -10,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        buffFrame = {
            point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -205, y = -15,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        watchFrame = {
            point = "TOPRIGHT", relPoint = "TOPRIGHT", x = -30, y = -215,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        tooltip = {
            point = "BOTTOMRIGHT", relPoint = "BOTTOMRIGHT", x = -24, y = 110,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        mirrorTimer = {
            point = "TOP", relPoint = "TOP", x = 0, y = -96,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
        chatFrame = {
            point = "BOTTOMLEFT", relPoint = "BOTTOMLEFT", x = 32, y = 40,
            scale = 1.0, alpha = 1.0, hidden = false,
        },
    }
end

function WoE.CreateDefaultLayoutTable()
    return {
        groupBottomBar   = true,
        groupPartyFrames = true,
        hideBarArt       = true,
        hideGryphons     = true,
        hideStancePetArt = true,
        hidePageButtons  = false,
        elements         = WoE.GetDefaultElements(),
    }
end

function WoE.CreateMinimalPresetLayout()
    local layout = WoE.CreateDefaultLayoutTable()
    layout.groupBottomBar   = false
    layout.groupPartyFrames = true
    layout.hideBarArt       = true
    layout.hideGryphons     = true
    layout.hideStancePetArt = true
    layout.hidePageButtons  = true

    local e = layout.elements
    e.mainBar.grouped = false
    e.mainBar.point = "BOTTOM"; e.mainBar.relPoint = "BOTTOM"; e.mainBar.x = 0; e.mainBar.y = 22
    e.multiBarBottomLeft.grouped = false
    e.multiBarBottomLeft.point = "BOTTOM"; e.multiBarBottomLeft.relPoint = "BOTTOM"; e.multiBarBottomLeft.x = 0; e.multiBarBottomLeft.y = 66
    e.multiBarBottomRight.grouped = false
    e.multiBarBottomRight.point = "BOTTOM"; e.multiBarBottomRight.relPoint = "BOTTOM"; e.multiBarBottomRight.x = 0; e.multiBarBottomRight.y = 110
    e.xpBar.grouped = false
    e.xpBar.point = "BOTTOM"; e.xpBar.relPoint = "BOTTOM"; e.xpBar.x = 0; e.xpBar.y = 4; e.xpBar.scale = 0.85
    e.repBar.grouped = false
    e.repBar.point = "BOTTOM"; e.repBar.relPoint = "BOTTOM"; e.repBar.x = 0; e.repBar.y = 12; e.repBar.scale = 0.85
    e.microMenu.grouped = false
    e.microMenu.point = "BOTTOMRIGHT"; e.microMenu.relPoint = "BOTTOMRIGHT"; e.microMenu.x = -20; e.microMenu.y = 10; e.microMenu.scale = 0.85
    e.bagBar.grouped = false
    e.bagBar.point = "BOTTOMRIGHT"; e.bagBar.relPoint = "BOTTOMRIGHT"; e.bagBar.x = -20; e.bagBar.y = 48; e.bagBar.scale = 0.85
    e.playerFrame.point = "CENTER"; e.playerFrame.relPoint = "CENTER"; e.playerFrame.x = -220; e.playerFrame.y = -150
    e.targetFrame.point = "CENTER"; e.targetFrame.relPoint = "CENTER"; e.targetFrame.x = 220; e.targetFrame.y = -150
    e.focusFrame.point  = "CENTER"; e.focusFrame.relPoint  = "CENTER"; e.focusFrame.x  = -310; e.focusFrame.y  = -60; e.focusFrame.scale = 0.85
    e.playerCastBar.point = "BOTTOM"; e.playerCastBar.relPoint = "BOTTOM"; e.playerCastBar.x = 0; e.playerCastBar.y = 175
    e.stanceBar.point = "BOTTOM"; e.stanceBar.relPoint = "BOTTOM"; e.stanceBar.x = -260; e.stanceBar.y = 152
    e.petBar.point    = "BOTTOM"; e.petBar.relPoint    = "BOTTOM"; e.petBar.x    = 260;  e.petBar.y    = 152
    return layout
end

WoE.DEFAULT_DB = {
    version = 2,
    activeLayout = "Default",
    showWelcome = true,
    showGameMenuButton = true,
    grid = {
        show = true,
        snap = true,
        size = 32,
        snapCenter = true,
    },
    minimap = {
        hide = false,
        angle = 215,
    },
    layouts = {},
}

-- Pending combat deferral flags
WoE.pendingApply = false
WoE.inEditMode   = false

-- Active layout helpers
function WoE.EnsureDB()
    if type(WoE_DB) ~= "table" then
        WoE_DB = {}
    end
    WoE.MergeDefaults(WoE_DB, WoE.DEFAULT_DB)

    if type(WoE_DB.layouts) ~= "table" then
        WoE_DB.layouts = {}
    end
    if not next(WoE_DB.layouts) then
        WoE_DB.layouts["Default"] = WoE.CreateDefaultLayoutTable()
        WoE_DB.layouts["Clean Minimal"] = WoE.CreateMinimalPresetLayout()
    end

    -- One-time migration (v1 -> v2): hide the static Blizzard bottom stone bar & gryphons by default
    if (WoE_DB.version or 1) < 2 then
        for _, layout in pairs(WoE_DB.layouts) do
            if type(layout) == "table" then
                layout.hideBarArt = true
                layout.hideGryphons = true
                layout.hideStancePetArt = true
            end
        end
        WoE_DB.version = 2
    end

    -- Ensure every layout has all default keys/elements
    local defLayout = WoE.CreateDefaultLayoutTable()
    for name, layout in pairs(WoE_DB.layouts) do
        if type(layout) == "table" then
            WoE.MergeDefaults(layout, defLayout)
        else
            WoE_DB.layouts[name] = WoE.CreateDefaultLayoutTable()
        end
    end

    if not WoE_DB.activeLayout or not WoE_DB.layouts[WoE_DB.activeLayout] then
        if WoE_DB.layouts["Default"] then
            WoE_DB.activeLayout = "Default"
        else
            local first = next(WoE_DB.layouts)
            WoE_DB.activeLayout = first
        end
    end

    WoE.db = WoE_DB
end

function WoE.GetActiveLayoutName()
    return WoE.db and WoE.db.activeLayout or "Default"
end

function WoE.GetActiveLayout()
    local name = WoE.GetActiveLayoutName()
    if not WoE.db.layouts[name] then
        WoE.db.layouts[name] = WoE.CreateDefaultLayoutTable()
    end
    return WoE.db.layouts[name]
end

function WoE.GetLayoutNames()
    local names = {}
    if WoE.db and WoE.db.layouts then
        for name in pairs(WoE.db.layouts) do
            table.insert(names, name)
        end
    end
    table.sort(names, function(a, b)
        return string.lower(a) < string.lower(b)
    end)
    return names
end

function WoE.SanitizeLayout(raw)
    if type(raw) ~= "table" then return nil end
    local clean = WoE.CreateDefaultLayoutTable()
    clean.groupBottomBar   = (raw.groupBottomBar ~= false)
    clean.groupPartyFrames = (raw.groupPartyFrames ~= false)
    clean.hideBarArt       = (raw.hideBarArt == true)
    clean.hideGryphons     = (raw.hideGryphons == true)
    clean.hideStancePetArt = (raw.hideStancePetArt == true)
    clean.hidePageButtons  = (raw.hidePageButtons == true)

    if type(raw.elements) == "table" then
        for id, def in pairs(clean.elements) do
            local r = raw.elements[id]
            if type(r) == "table" then
                if WoE.VALID_POINTS[r.point] then def.point = r.point end
                if WoE.VALID_POINTS[r.relPoint] then def.relPoint = r.relPoint end
                if type(r.x) == "number" then def.x = WoE.Clamp(WoE.Round(r.x, 1), -4000, 4000) end
                if type(r.y) == "number" then def.y = WoE.Clamp(WoE.Round(r.y, 1), -4000, 4000) end
                if type(r.scale) == "number" then def.scale = WoE.Clamp(WoE.Round(r.scale, 2), 0.4, 2.5) end
                if type(r.alpha) == "number" then def.alpha = WoE.Clamp(WoE.Round(r.alpha, 2), 0.1, 1.0) end
                if r.hidden ~= nil then def.hidden = (r.hidden == true) end
                if def.grouped ~= nil and r.grouped ~= nil then
                    def.grouped = (r.grouped == true)
                end
            end
        end
    end
    return clean
end

function WoE.SwitchLayout(name)
    if not name or not WoE.db.layouts[name] then
        WoE.Print("|cffff5555Layout not found:|r " .. tostring(name))
        return false
    end
    WoE.db.activeLayout = name
    WoE.ApplyLayout()
    if WoE.RefreshAllUI then WoE.RefreshAllUI() end
    WoE.Print("Switched to layout: |cff00ff88" .. name .. "|r")
    return true
end

function WoE.CreateLayout(name, copyFromName)
    name = WoE.Trim(name)
    if name == "" then
        WoE.Print("|cffff5555Layout name cannot be empty.|r")
        return false
    end
    if WoE.db.layouts[name] then
        WoE.Print("|cffff5555Layout already exists:|r " .. name)
        return false
    end
    if copyFromName and WoE.db.layouts[copyFromName] then
        WoE.db.layouts[name] = WoE.DeepCopy(WoE.db.layouts[copyFromName])
    else
        WoE.db.layouts[name] = WoE.CreateDefaultLayoutTable()
    end
    WoE.db.activeLayout = name
    WoE.ApplyLayout()
    if WoE.RefreshAllUI then WoE.RefreshAllUI() end
    WoE.Print("Created layout: |cff00ff88" .. name .. "|r")
    return true
end

function WoE.DuplicateLayout(srcName, newName)
    srcName = srcName or WoE.GetActiveLayoutName()
    if not newName or WoE.Trim(newName) == "" then
        local base = srcName .. " Copy"
        newName = base
        local idx = 2
        while WoE.db.layouts[newName] do
            newName = base .. " " .. idx
            idx = idx + 1
        end
    end
    return WoE.CreateLayout(newName, srcName)
end

function WoE.RenameLayout(oldName, newName)
    oldName = oldName or WoE.GetActiveLayoutName()
    newName = WoE.Trim(newName)
    if newName == "" then
        WoE.Print("|cffff5555New layout name cannot be empty.|r")
        return false
    end
    if not WoE.db.layouts[oldName] then
        WoE.Print("|cffff5555Layout not found:|r " .. tostring(oldName))
        return false
    end
    if oldName == newName then return true end
    if WoE.db.layouts[newName] then
        WoE.Print("|cffff5555A layout with that name already exists:|r " .. newName)
        return false
    end
    WoE.db.layouts[newName] = WoE.db.layouts[oldName]
    WoE.db.layouts[oldName] = nil
    if WoE.db.activeLayout == oldName then
        WoE.db.activeLayout = newName
    end
    if WoE.RefreshAllUI then WoE.RefreshAllUI() end
    WoE.Print("Renamed layout |cffffcc00" .. oldName .. "|r -> |cff00ff88" .. newName .. "|r")
    return true
end

function WoE.DeleteLayout(name)
    name = name or WoE.GetActiveLayoutName()
    local names = WoE.GetLayoutNames()
    if #names <= 1 then
        WoE.Print("|cffff5555Cannot delete the last remaining layout.|r")
        return false
    end
    if not WoE.db.layouts[name] then
        WoE.Print("|cffff5555Layout not found:|r " .. tostring(name))
        return false
    end
    WoE.db.layouts[name] = nil
    if WoE.db.activeLayout == name then
        local remaining = WoE.GetLayoutNames()
        WoE.db.activeLayout = remaining[1]
    end
    WoE.ApplyLayout()
    if WoE.RefreshAllUI then WoE.RefreshAllUI() end
    WoE.Print("Deleted layout: |cffffaa55" .. name .. "|r (active: |cff00ff88" .. WoE.db.activeLayout .. "|r)")
    return true
end

function WoE.MakeUniqueLayoutName(baseName)
    baseName = WoE.Trim(baseName or "Imported Layout")
    if baseName == "" then baseName = "Imported Layout" end
    if not WoE.db.layouts[baseName] then return baseName end
    local i = 2
    while WoE.db.layouts[baseName .. " " .. i] do
        i = i + 1
    end
    return baseName .. " " .. i
end

-- Slash commands
local function HandleSlash(msg)
    msg = WoE.Trim(msg or "")
    local cmd, arg = string.match(msg, "^(%S+)%s*(.*)$")
    cmd = string.lower(cmd or "")
    arg = WoE.Trim(arg or "")

    if cmd == "" or cmd == "edit" or cmd == "toggle" then
        if WoE.ToggleEditMode then WoE.ToggleEditMode() end
    elseif cmd == "config" or cmd == "options" or cmd == "opt" or cmd == "settings" then
        if WoE.OpenOptions then WoE.OpenOptions() end
    elseif cmd == "layout" then
        if arg == "" then
            WoE.Print("Active layout: |cff00ff88" .. WoE.GetActiveLayoutName() .. "|r")
            WoE.Print("Available: " .. table.concat(WoE.GetLayoutNames(), ", "))
        else
            WoE.SwitchLayout(arg)
        end
    elseif cmd == "new" then
        WoE.CreateLayout(arg ~= "" and arg or WoE.MakeUniqueLayoutName("Custom Layout"), WoE.GetActiveLayoutName())
    elseif cmd == "export" then
        if WoE.OpenExportDialog then WoE.OpenExportDialog("layout") end
    elseif cmd == "import" then
        if WoE.OpenImportDialog then WoE.OpenImportDialog() end
    elseif cmd == "hideart" then
        local layout = WoE.GetActiveLayout()
        local newVal = not layout.hideBarArt
        layout.hideBarArt = newVal
        layout.hideGryphons = newVal
        layout.hideStancePetArt = newVal
        WoE.ApplyBarArtwork()
        if WoE.RefreshAllUI then WoE.RefreshAllUI() end
        WoE.Print("Bottom bar background art: " .. (newVal and "|cffff8855Hidden|r" or "|cff00ff88Visible|r"))
    elseif cmd == "group" then
        if WoE.SetBottomGroupMode then
            local layout = WoE.GetActiveLayout()
            WoE.SetBottomGroupMode(not layout.groupBottomBar)
        end
    elseif cmd == "reset" then
        if WoE.ResetActiveLayout then WoE.ResetActiveLayout() end
    elseif cmd == "minimap" then
        WoE.db.minimap.hide = not WoE.db.minimap.hide
        if WoE.UpdateMinimapButtonVisibility then WoE.UpdateMinimapButtonVisibility() end
        WoE.Print("Minimap button: " .. (WoE.db.minimap.hide and "Hidden" or "Visible"))
    elseif cmd == "version" or cmd == "ver" or cmd == "update" then
        WoE.Print("Installed version: |cff00ff88v" .. WoE.VERSION .. "|r")
        if WoE.latestSeenVersion then
            WoE.Print("Newer version seen: |cffffcc00v" .. WoE.latestSeenVersion .. "|r — run |cffffcc00Update_WoE.bat|r to update.")
        else
            WoE.Print("To update from your configured source, run |cffffcc00Update_WoE.bat|r inside the WoE folder.")
        end
    else
        WoE.Print("|cff00ccff" .. WoE.TITLE .. " v" .. WoE.VERSION .. "|r")
        WoE.Print("  /woe — Toggle Edit Mode")
        WoE.Print("  /woe config — Open Settings Panel")
        WoE.Print("  /woe layout <name> — Switch layout")
        WoE.Print("  /woe group — Toggle Bottom Bar Group/Individual mode")
        WoE.Print("  /woe hideart — Toggle bottom bar background & gryphons")
        WoE.Print("  /woe export | /woe import — Share or load layouts")
        WoE.Print("  /woe minimap — Toggle minimap button")
        WoE.Print("  /woe reset — Reset active layout to Blizzard defaults")
        WoE.Print("|cff888888" .. WoE.COPYRIGHT .. " | Discord: " .. WoE.DISCORD .. " | Telegram: " .. WoE.TELEGRAM .. "|r")
    end
end

-- Version comparison & addon-channel update notifier (WoW 3.3.5a safe; no HTTP allowed in Lua sandbox)
local function CompareVersions(a, b)
    if type(a) ~= "string" or type(b) ~= "string" then return 0 end
    local a1, a2, a3 = string.match(a, "^(%d+)%.(%d+)%.?(%d*)")
    local b1, b2, b3 = string.match(b, "^(%d+)%.(%d+)%.?(%d*)")
    if not a1 or not b1 then return 0 end
    local pa = { tonumber(a1) or 0, tonumber(a2) or 0, tonumber(a3) or 0 }
    local pb = { tonumber(b1) or 0, tonumber(b2) or 0, tonumber(b3) or 0 }
    for i = 1, 3 do
        if pa[i] > pb[i] then return 1 end
        if pa[i] < pb[i] then return -1 end
    end
    return 0
end

local alertedNewVersion = false
WoE.latestSeenVersion = nil

local function BroadcastVersion()
    if not SendAddonMessage then return end
    if IsInGuild and IsInGuild() then
        pcall(SendAddonMessage, "WoE_VER", WoE.VERSION, "GUILD")
    end
    if GetNumRaidMembers and GetNumRaidMembers() > 0 then
        pcall(SendAddonMessage, "WoE_VER", WoE.VERSION, "RAID")
    elseif GetNumPartyMembers and GetNumPartyMembers() > 0 then
        pcall(SendAddonMessage, "WoE_VER", WoE.VERSION, "PARTY")
    end
end

-- Event frame bootstrap
local eventFrame = CreateFrame("Frame", "WoE_EventFrame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
eventFrame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
eventFrame:RegisterEvent("UPDATE_SHAPESHIFT_FORMS")
eventFrame:RegisterEvent("PET_BAR_UPDATE")
eventFrame:RegisterEvent("UPDATE_EXHAUSTION")
eventFrame:RegisterEvent("UPDATE_FACTION")
eventFrame:RegisterEvent("PLAYER_LEVEL_UP")
eventFrame:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
eventFrame:RegisterEvent("UNIT_ENTERED_VEHICLE")
eventFrame:RegisterEvent("UNIT_EXITED_VEHICLE")
eventFrame:RegisterEvent("PARTY_MEMBERS_CHANGED")
eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
eventFrame:RegisterEvent("PLAYER_FOCUS_CHANGED")
eventFrame:RegisterEvent("UNIT_LEVEL")
eventFrame:RegisterEvent("CHARACTER_POINTS_CHANGED")
eventFrame:RegisterEvent("PLAYER_TALENT_UPDATE")
eventFrame:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
eventFrame:RegisterEvent("UPDATE_LFG_TYPES")
eventFrame:RegisterEvent("CHAT_MSG_ADDON")

local delayedApplyTimer = nil

function WoE.ScheduleDelayedApply(delay)
    delay = tonumber(delay) or 0.25
    if not delayedApplyTimer or delay < delayedApplyTimer then
        delayedApplyTimer = delay
    end
end

eventFrame:SetScript("OnUpdate", function(self, elapsed)
    if delayedApplyTimer then
        delayedApplyTimer = delayedApplyTimer - elapsed
        if delayedApplyTimer <= 0 then
            delayedApplyTimer = nil
            if not InCombatLockdown() then
                if WoE.ApplyLayout then WoE.ApplyLayout() end
            else
                WoE.pendingApply = true
            end
        end
    end
end)

eventFrame:SetScript("OnEvent", function(self, event, arg1, arg2, arg3, arg4)
    if event == "CHAT_MSG_ADDON" then
        if arg1 == "WoE_VER" and type(arg2) == "string" and arg4 ~= UnitName("player") then
            if CompareVersions(arg2, WoE.VERSION) > 0 then
                if not WoE.latestSeenVersion or CompareVersions(arg2, WoE.latestSeenVersion) > 0 then
                    WoE.latestSeenVersion = arg2
                end
                if not alertedNewVersion then
                    alertedNewVersion = true
                    WoE.Print("|cffffcc00A newer version of WoE is available: v" .. arg2 .. "|r (you have v" .. WoE.VERSION .. "). Run |cff00ff88Update_WoE.bat|r to update.")
                end
            end
        end
        return
    elseif event == "ADDON_LOADED" then
        if arg1 == WoE.ADDON_NAME or arg1 == "WoE" then
            WoE.EnsureDB()
            SLASH_WOE1 = "/woe"
            SLASH_WOE2 = "/editmode"
            SlashCmdList["WOE"] = HandleSlash
        end
    elseif event == "PLAYER_LOGIN" then
        WoE.EnsureDB()
        if WoE.InitElements then WoE.InitElements() end
        if WoE.InitEditMode then WoE.InitEditMode() end
        if WoE.InitUI then WoE.InitUI() end
        if WoE.ApplyLayout then WoE.ApplyLayout() end
        delayedApplyTimer = 0.8

        if WoE.db.showWelcome then
            WoE.Print("Loaded v" .. WoE.VERSION .. " — Type |cffffcc00/woe|r or click the minimap icon to enter Edit Mode.")
            WoE.Print("|cffaaaaaa" .. WoE.COPYRIGHT .. " | Discord: " .. WoE.DISCORD .. " | Telegram: " .. WoE.TELEGRAM .. "|r")
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        delayedApplyTimer = 0.5
        if WoE.ApplyBarArtwork then WoE.ApplyBarArtwork() end
        BroadcastVersion()
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- Entering combat: cleanly exit Edit Mode so protected frames stay safe
        if WoE.inEditMode and WoE.SetEditMode then
            WoE.SetEditMode(false, true)
            WoE.Print("|cffffaa00Entered combat — Edit Mode closed automatically.|r")
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if WoE.pendingApply then
            WoE.pendingApply = false
            if WoE.ApplyLayout then WoE.ApplyLayout() end
        end
        if WoE.ApplyBarArtwork then WoE.ApplyBarArtwork() end
    elseif event == "PLAYER_TARGET_CHANGED" then
        if not InCombatLockdown() and WoE.ApplyElement then
            WoE.ApplyElement("targetFrame")
            WoE.ApplyElement("targetToT")
            WoE.ApplyElement("targetCastBar")
        elseif InCombatLockdown() then
            WoE.pendingApply = true
        end
    elseif event == "PLAYER_FOCUS_CHANGED" then
        if not InCombatLockdown() and WoE.ApplyElement then
            WoE.ApplyElement("focusFrame")
            WoE.ApplyElement("focusCastBar")
        elseif InCombatLockdown() then
            WoE.pendingApply = true
        end
    elseif event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE" then
        if arg1 == "player" then
            WoE.ScheduleDelayedApply(0.35)
        end
    elseif event == "PLAYER_LEVEL_UP"
        or (event == "UNIT_LEVEL" and arg1 == "player")
        or event == "CHARACTER_POINTS_CHANGED"
        or event == "PLAYER_TALENT_UPDATE"
        or event == "ACTIVE_TALENT_GROUP_CHANGED"
        or event == "UPDATE_LFG_TYPES" then
        if WoE.ApplyBarArtwork then WoE.ApplyBarArtwork() end
        if not InCombatLockdown() then
            if WoE.RelayoutStripButtons then WoE.RelayoutStripButtons() end
            if WoE.ReapplyUnlockedPositions then WoE.ReapplyUnlockedPositions() end
            WoE.ScheduleDelayedApply(0.25)
        else
            WoE.pendingApply = true
        end
    elseif event == "UPDATE_BONUS_ACTIONBAR"
        or event == "UPDATE_SHAPESHIFT_FORM"
        or event == "UPDATE_SHAPESHIFT_FORMS"
        or event == "PET_BAR_UPDATE"
        or event == "UPDATE_EXHAUSTION"
        or event == "UPDATE_FACTION"
        or event == "ACTIONBAR_PAGE_CHANGED"
        or event == "PARTY_MEMBERS_CHANGED" then
        if WoE.ApplyBarArtwork then WoE.ApplyBarArtwork() end
        if not InCombatLockdown() then
            if WoE.RelayoutStripButtons then WoE.RelayoutStripButtons() end
            if WoE.ReapplyUnlockedPositions then WoE.ReapplyUnlockedPositions() end
        else
            WoE.pendingApply = true
        end
    end
end)
