--[[
    WoE (WoW Edit Mode) - World of Warcraft 3.3.5a (WotLK)
    Serialize.lua - Pure Lua 5.1 Safe Serializer, Base64 Encoder/Decoder, Checksum

    No external libraries and NO loadstring() — 100% safe against malformed or untrusted strings.

    Copyright (c) 2026 palozhen. All rights reserved.
    Discord:  palozhen
    Telegram: @palozhen_0
]]

local WoE = WoE

-- ============================================================================
-- Base64 (Pure Lua 5.1, no bit library required)
-- ============================================================================
local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_ENC = {}
local B64_DEC = {}

for i = 1, 64 do
    local ch = string.sub(B64_CHARS, i, i)
    B64_ENC[i - 1] = ch
    B64_DEC[ch] = i - 1
end

local function Base64Encode(data)
    local out = {}
    local len = #data
    local n = 0
    local i = 1
    while i <= len do
        local b1 = string.byte(data, i) or 0
        local b2 = string.byte(data, i + 1)
        local b3 = string.byte(data, i + 2)
        local v = b1 * 65536 + (b2 or 0) * 256 + (b3 or 0)

        local c1 = math.floor(v / 262144) % 64
        local c2 = math.floor(v / 4096) % 64
        local c3 = math.floor(v / 64) % 64
        local c4 = v % 64

        n = n + 1; out[n] = B64_ENC[c1]
        n = n + 1; out[n] = B64_ENC[c2]
        n = n + 1; out[n] = (b2 ~= nil) and B64_ENC[c3] or "="
        n = n + 1; out[n] = (b3 ~= nil) and B64_ENC[c4] or "="

        i = i + 3
    end
    return table.concat(out)
end

local function Base64Decode(data)
    data = string.gsub(data, "[^A-Za-z0-9+/=]", "")
    local len = #data
    if len == 0 or (len % 4) ~= 0 then
        return nil, "Invalid Base64 length."
    end

    local out = {}
    local n = 0
    local i = 1
    while i <= len do
        local ch1 = string.sub(data, i, i)
        local ch2 = string.sub(data, i + 1, i + 1)
        local ch3 = string.sub(data, i + 2, i + 2)
        local ch4 = string.sub(data, i + 3, i + 3)

        local d1 = B64_DEC[ch1]
        local d2 = B64_DEC[ch2]
        local d3 = (ch3 ~= "=") and B64_DEC[ch3] or nil
        local d4 = (ch4 ~= "=") and B64_DEC[ch4] or nil

        if not d1 or not d2 or (ch3 ~= "=" and not d3) or (ch4 ~= "=" and not d4) then
            return nil, "Invalid Base64 character."
        end

        local v = d1 * 262144 + d2 * 4096 + (d3 or 0) * 64 + (d4 or 0)
        local b1 = math.floor(v / 65536) % 256
        n = n + 1; out[n] = string.char(b1)

        if d3 ~= nil then
            local b2 = math.floor(v / 256) % 256
            n = n + 1; out[n] = string.char(b2)
        end
        if d4 ~= nil then
            local b3 = v % 256
            n = n + 1; out[n] = string.char(b3)
        end

        i = i + 4
    end
    return table.concat(out)
end

-- ============================================================================
-- Deterministic Checksum (mod prime, fits cleanly in Lua 5.1 double)
-- ============================================================================
local function ComputeChecksum(str)
    local h = 5381
    for i = 1, #str do
        h = (h * 131 + string.byte(str, i)) % 4294967291
    end
    return string.format("%08X", h)
end

-- ============================================================================
-- Safe Value Serializer (compact JSON-like syntax for tables/primitives)
-- ============================================================================
local function EscapeString(s)
    s = string.gsub(s, "\\", "\\\\")
    s = string.gsub(s, '"', '\\"')
    s = string.gsub(s, "\n", "\\n")
    s = string.gsub(s, "\r", "\\r")
    s = string.gsub(s, "\t", "\\t")
    return '"' .. s .. '"'
end

local function SerializeValue(val, depth)
    depth = depth or 0
    if depth > 12 then return "null" end
    local t = type(val)
    if t == "boolean" then
        return val and "true" or "false"
    elseif t == "number" then
        if val ~= val or val == math.huge or val == -math.huge then
            return "0"
        end
        -- Compact clean number formatting
        if val == math.floor(val) then
            return string.format("%.0f", val)
        else
            return string.format("%.2f", val)
        end
    elseif t == "string" then
        return EscapeString(val)
    elseif t == "table" then
        local keys = {}
        for k in pairs(val) do
            if type(k) == "string" or type(k) == "number" then
                table.insert(keys, k)
            end
        end
        table.sort(keys, function(a, b)
            return tostring(a) < tostring(b)
        end)
        local parts = {}
        for _, k in ipairs(keys) do
            local v = val[k]
            local vt = type(v)
            if vt == "boolean" or vt == "number" or vt == "string" or vt == "table" then
                table.insert(parts, EscapeString(tostring(k)) .. ":" .. SerializeValue(v, depth + 1))
            end
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end

-- ============================================================================
-- Safe Recursive-Descent Parser (no loadstring)
-- ============================================================================
local function SafeParse(str)
    local len = #str
    local pos = 1

    local function SkipWS()
        while pos <= len do
            local b = string.byte(str, pos)
            if b == 32 or b == 9 or b == 10 or b == 13 then
                pos = pos + 1
            else
                break
            end
        end
    end

    local ParseValue

    local function ParseString()
        if string.sub(str, pos, pos) ~= '"' then
            return nil, "Expected quote"
        end
        pos = pos + 1
        local buf = {}
        local n = 0
        while pos <= len do
            local ch = string.sub(str, pos, pos)
            if ch == '"' then
                pos = pos + 1
                return table.concat(buf)
            elseif ch == "\\" then
                pos = pos + 1
                local esc = string.sub(str, pos, pos)
                if esc == "n" then n = n + 1; buf[n] = "\n"
                elseif esc == "r" then n = n + 1; buf[n] = "\r"
                elseif esc == "t" then n = n + 1; buf[n] = "\t"
                elseif esc == '"' or esc == "\\" then n = n + 1; buf[n] = esc
                else n = n + 1; buf[n] = esc end
                pos = pos + 1
            else
                n = n + 1; buf[n] = ch
                pos = pos + 1
            end
        end
        return nil, "Unterminated string"
    end

    local function ParseNumber()
        local s, e = string.find(str, "^%-?%d+%.?%d*", pos)
        if not s then return nil, "Invalid number" end
        local num = tonumber(string.sub(str, s, e))
        if not num then return nil, "Number conversion failed" end
        pos = e + 1
        return num
    end

    local function ParseObject(depth)
        if depth > 12 then return nil, "Nesting too deep" end
        pos = pos + 1 -- skip '{'
        local obj = {}
        SkipWS()
        if string.sub(str, pos, pos) == "}" then
            pos = pos + 1
            return obj
        end
        while pos <= len do
            SkipWS()
            local key, err = ParseString()
            if err then return nil, err end
            SkipWS()
            if string.sub(str, pos, pos) ~= ":" then
                return nil, "Expected ':'"
            end
            pos = pos + 1
            SkipWS()
            local val, verr = ParseValue(depth + 1)
            if verr then return nil, verr end
            obj[key] = val
            SkipWS()
            local sep = string.sub(str, pos, pos)
            if sep == "}" then
                pos = pos + 1
                return obj
            elseif sep == "," then
                pos = pos + 1
            else
                return nil, "Expected ',' or '}'"
            end
        end
        return nil, "Unterminated object"
    end

    ParseValue = function(depth)
        SkipWS()
        local ch = string.sub(str, pos, pos)
        if ch == "{" then
            return ParseObject(depth)
        elseif ch == '"' then
            return ParseString()
        elseif ch == "-" or (ch >= "0" and ch <= "9") then
            return ParseNumber()
        elseif string.sub(str, pos, pos + 3) == "true" then
            pos = pos + 4
            return true
        elseif string.sub(str, pos, pos + 4) == "false" then
            pos = pos + 5
            return false
        elseif string.sub(str, pos, pos + 3) == "null" then
            pos = pos + 4
            return nil
        end
        return nil, "Unexpected token at position " .. tostring(pos)
    end

    local result, err = ParseValue(0)
    if err then return nil, err end
    SkipWS()
    if pos <= len then
        return nil, "Trailing data in payload"
    end
    return result
end

-- ============================================================================
-- Public Export / Import API
-- ============================================================================
function WoE.ExportLayout(layoutName)
    layoutName = layoutName or WoE.GetActiveLayoutName()
    local layout = WoE.db.layouts[layoutName]
    if not layout then
        return nil, "Layout not found."
    end
    local payload = {
        v = 1,
        kind = "L",
        name = layoutName,
        author = WoE.AUTHOR,
        layout = layout,
    }
    local raw = SerializeValue(payload)
    local b64 = Base64Encode(raw)
    local sum = ComputeChecksum(b64)
    return "!WoE1!L!" .. sum .. "!" .. b64
end

function WoE.ExportAllLayouts()
    local payload = {
        v = 1,
        kind = "A",
        active = WoE.GetActiveLayoutName(),
        author = WoE.AUTHOR,
        layouts = WoE.db.layouts,
    }
    local raw = SerializeValue(payload)
    local b64 = Base64Encode(raw)
    local sum = ComputeChecksum(b64)
    return "!WoE1!A!" .. sum .. "!" .. b64
end

-- Validates string and returns (parsedPayload, errMsg)
function WoE.DecodeImportString(input)
    if type(input) ~= "string" then
        return nil, "Empty import string."
    end
    local compact = string.gsub(input, "%s+", "")
    local kind, sum, b64 = string.match(compact, "^!WoE1!([LA])!([0-9A-Fa-f]+)!(.+)$")
    if not kind or not sum or not b64 then
        return nil, "Invalid WoE string format. It must start with !WoE1!L! or !WoE1!A!"
    end
    local expected = ComputeChecksum(b64)
    if string.upper(sum) ~= expected then
        return nil, "Checksum mismatch — the string may be truncated or corrupted."
    end
    local raw, decErr = Base64Decode(b64)
    if not raw then
        return nil, decErr or "Base64 decode failed."
    end
    local data, parseErr = SafeParse(raw)
    if not data or type(data) ~= "table" then
        return nil, parseErr or "Could not parse layout data."
    end
    data.kind = kind
    return data
end

-- Imports decoded string into WoE_DB; optional overrideName for single layout
function WoE.ImportString(input, overrideName)
    local data, err = WoE.DecodeImportString(input)
    if not data then
        return false, err
    end

    if data.kind == "L" then
        local sanitized = WoE.SanitizeLayout(data.layout)
        if not sanitized then
            return false, "No valid layout data found inside string."
        end
        local name = WoE.Trim(overrideName or "")
        if name == "" then
            name = WoE.MakeUniqueLayoutName(data.name or "Imported Layout")
        end
        WoE.db.layouts[name] = sanitized
        WoE.db.activeLayout = name
        WoE.ApplyLayout()
        if WoE.RefreshAllUI then WoE.RefreshAllUI() end
        return true, "Imported layout: " .. name
    elseif data.kind == "A" then
        if type(data.layouts) ~= "table" then
            return false, "No layouts table found inside string."
        end
        local count = 0
        local firstImported = nil
        for name, rawLayout in pairs(data.layouts) do
            local sanitized = WoE.SanitizeLayout(rawLayout)
            if sanitized then
                local cleanName = WoE.Trim(tostring(name))
                if cleanName == "" then cleanName = WoE.MakeUniqueLayoutName("Imported") end
                WoE.db.layouts[cleanName] = sanitized
                if not firstImported then firstImported = cleanName end
                count = count + 1
            end
        end
        if count == 0 then
            return false, "No valid layouts were imported."
        end
        if data.active and WoE.db.layouts[data.active] then
            WoE.db.activeLayout = data.active
        elseif firstImported then
            WoE.db.activeLayout = firstImported
        end
        WoE.ApplyLayout()
        if WoE.RefreshAllUI then WoE.RefreshAllUI() end
        return true, string.format("Imported %d layout(s). Active: %s", count, WoE.db.activeLayout)
    end

    return false, "Unknown import type."
end
