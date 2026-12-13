-- ================================================================
-- Title: core/json.lua (DGSell)
-- Purpose: JSON encoding and safe reading/writing of the files in DGSell-data.
-- Author: Kaydow7, with Claude, Dragon's Gate Mudlet project
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 222-339.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] JSON files in DGSell-data (0.16.0). Written by DGSell: sorted keys, two-space indents, so they read
-- [PSEUDO] and compare well. Read with Mudlet's yajl. A file that won't read is never overwritten.
-- ----------------------------------------------------------------

--- JSON text for one string.
local function jsonString(text)
    local escapes = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
    return '"' .. string.gsub(tostring(text), '[%c"\\]', function(char)
        return escapes[char] or string.format("\\u%04x", string.byte(char))
    end) .. '"'
end

--- JSON text for a value: tables with [1] are arrays, other tables are objects with sorted keys.
---@param value any
---@param indent string|nil current indent
---@return string json
local function jsonEncode(value, indent)
    indent = indent or ""
    local kind = type(value)
    if kind == "string" then return jsonString(value) end
    if kind == "number" then return value == math.floor(value) and string.format("%d", value) or string.format("%.14g", value) end
    if kind == "boolean" then return tostring(value) end
    if kind ~= "table" then return "null" end
    local inner = indent .. "  "
    local parts = {}
    if value[1] ~= nil then
        for _, item in ipairs(value) do parts[#parts + 1] = jsonEncode(item, inner) end
        -- [PSEUDO] Short lists of plain values stay on one line: ["dag", "dagger"]
        local line = "[" .. table.concat(parts, ", ") .. "]"
        if #line <= 80 and not string.find(line, "\n") then return line end
        return "[\n" .. inner .. table.concat(parts, ",\n" .. inner) .. "\n" .. indent .. "]"
    end
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = tostring(key) end
    if #keys == 0 then return "{}" end
    table.sort(keys)
    for _, key in ipairs(keys) do parts[#parts + 1] = jsonString(key) .. ": " .. jsonEncode(value[key], inner) end
    return "{\n" .. inner .. table.concat(parts, ",\n" .. inner) .. "\n" .. indent .. "}"
end
DGSell.jsonEncode = jsonEncode

--- Parse JSON text with Mudlet's yajl.
---@return any value, string|nil problem
local function jsonDecode(text)
    if type(yajl) ~= "table" or type(yajl.to_value) ~= "function" then return nil, "no JSON reader (yajl) in this Mudlet" end
    local isOk, value = pcall(yajl.to_value, text)
    if not isOk or type(value) ~= "table" then return nil, tostring(isOk and "not a JSON object" or value) end
    return value
end

--- Read DGSell-data/<fileName>. Missing: returns nil, "missing". Unreadable: returns nil, "broken", and the file is
--- marked so DGSell never overwrites it (fix or remove it, then dgsell reload).
---@param fileName string
---@return table|nil value, string|nil status
function P.readJson(fileName)
    local handle = io.open(P.dataFolder() .. "/" .. fileName, "r")
    if not handle then return nil, "missing" end
    local text = handle:read("*a")
    handle:close()
    local value, problem = jsonDecode(text)
    if not value then
        DGSell.state.brokenFiles[fileName] = problem or "unreadable"
        P.say(string.format("Can't read DGSell-data/%s (%s). It is left as it is and won't be saved over; fix or remove it, "
            .. "then type dgsell reload.", fileName, tostring(problem)))
        return nil, "broken"
    end
    DGSell.state.brokenFiles[fileName] = nil
    return value
end

--- Write DGSell-data/<fileName> safely: a temporary file first, then it replaces the old one,
--- so a crash mid-save can't leave half a file. Skipped for a file that failed to read.
---@param fileName string
---@param value table
---@return boolean isSaved
function P.writeJson(fileName, value)
    if DGSell.state.brokenFiles[fileName] then
        P.debugLog("not saving " .. fileName .. ": it couldn't be read")
        return false
    end
    local filePath = P.dataFolder() .. "/" .. fileName
    local handle = io.open(filePath .. ".tmp", "w")
    if not handle then
        P.say("Could not save " .. fileName .. ".")
        return false
    end
    handle:write(jsonEncode(value), "\n")
    handle:close()
    -- [PSEUDO] Windows won't rename over an existing file, so the old one goes first
    if not os.rename(filePath .. ".tmp", filePath) then
        os.remove(filePath)
        if not os.rename(filePath .. ".tmp", filePath) then
            P.say("Could not save " .. fileName .. " (the new copy is " .. fileName .. ".tmp).")
            return false
        end
    end
    return true
end

--- Add one JSON object as a line to DGSell-data/<fileName> (JSON Lines: sales.jsonl, appraisals.jsonl).
function P.appendJsonLine(fileName, value)
    local handle = io.open(P.dataFolder() .. "/" .. fileName, "a")
    if not handle then return P.say("Could not save " .. fileName .. ".") end
    handle:write((string.gsub(jsonEncode(value), "\n%s*", " ")), "\n")
    handle:close()
end

--- Each JSON line of DGSell-data/<fileName> (lines that don't read are skipped).
function P.readJsonLines(fileName)
    local rows = {}
    for _, text in ipairs(P.readLines(P.dataFolder() .. "/" .. fileName)) do
        local value = jsonDecode(text)
        if value then rows[#rows + 1] = value end
    end
    return rows
end
-- [PSEUDO] END PROGRAM
