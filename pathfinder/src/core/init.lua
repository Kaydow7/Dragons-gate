-- ================================================================
-- Title: src/core/init.lua (Pathfinder)
-- Purpose: Pathfinder: walk to a room number, a saved shortcut or a room name with "/walk", using Mudlet's own
--          map and pathfinder, and keep room shortcuts in a small window.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet 4.11+: UserWindow, function links; input boxes need 4.10+, else the command line is used).
--        Standalone: needs only a Mudlet map that has the rooms (any mapper's), and GMCP Room.Info for where you are.
--        Starts in DRY-RUN every load: a walk only prints the route until "/walk live on". The step limit is on
--        at every load too. Kill switch: "/walk stop". Saved data: <profile>/Pathfinder-data/ (settings.json,
--        shortcuts.json), outside the package, so updates keep it.
--        Taken from DGMapper 0.6.1 (same author): route planning, the step-by-step walk, its stops and the
--        shortcut rules. Pathfinder never needs DGMapper and never changes the map.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

Pathfinder = Pathfinder or {}
Pathfinder._p = {}
local P = Pathfinder._p
Pathfinder.version = "0.1.1"
Pathfinder.packageName = "Pathfinder"
Pathfinder.windowName = "PathfinderWindow"

-- [PSEUDO] Settings that are saved (settings.json), with their ranges
P.settingRules = {
    stepTimeout = { min = 5, max = 30, step = 1, default = 10 },     -- seconds a step may take
    maxSteps = { min = 20, max = 300, step = 10, default = 120 },    -- longest walk while the limit is on
    stepGap = { min = 0, max = 2, step = 0.1, default = 0.4 },       -- pause after arriving
    fontSize = { min = 8, max = 20, step = 1, default = 12 },        -- window text size
}
Pathfinder.config = Pathfinder.config or {}
for key, rule in pairs(P.settingRules) do
    if Pathfinder.config[key] == nil then Pathfinder.config[key] = rule.default end
end
Pathfinder.config.delayPadding = Pathfinder.config.delayPadding or 0.3
-- [PSEUDO] The two safety switches start safe on every load and are never saved
Pathfinder.config.isLive = false
Pathfinder.config.isLimitOn = true

local defaultState = {
    roomId = false, roomName = "", walk = false, handlerIds = {}, shortcuts = {}, brokenFiles = {},
    page = "shortcuts", ask = false, form = {}, notice = false, isWindowShown = false,
}
Pathfinder.state = Pathfinder.state or {}
for key, value in pairs(defaultState) do
    if Pathfinder.state[key] == nil then Pathfinder.state[key] = value end
end

-- [PSEUDO] Direction words: what the game takes, the long form for routes, and every word that moves you
P.directionLong = {
    n = "north", ne = "northeast", e = "east", se = "southeast", s = "south", sw = "southwest",
    w = "west", nw = "northwest", u = "up", up = "up", d = "down", down = "down", ["in"] = "in", out = "out",
}
P.isMovementWord = {}
for short, long in pairs(P.directionLong) do
    P.isMovementWord[short] = true
    P.isMovementWord[long] = true
end

--- One message from Pathfinder in the main window.
---@param message string
function P.say(message)
    cecho("<uiAccent>[Pathfinder]<reset> ")
    echo(tostring(message) .. "\n")
end

--- <profile>/Pathfinder-data, made when missing.
---@return string folderPath
function P.dataFolder()
    local folderPath = getMudletHomeDir() .. "/Pathfinder-data"
    if lfs and lfs.attributes and not lfs.attributes(folderPath) and lfs.mkdir then lfs.mkdir(folderPath) end
    return folderPath
end

--- Lower case, spaces trimmed.
---@param text string|nil
---@return string
function P.trim(text)
    return (string.gsub(string.gsub(tostring(text or ""), "^%s+", ""), "%s+$", ""))
end

--- Keep a number inside a setting's range, rounded to its step.
---@param rule table
---@param value number
---@return number
function P.clamp(rule, value)
    local stepped = math.floor(value / rule.step + 0.5) * rule.step
    return math.max(rule.min, math.min(rule.max, stepped))
end
-- [PSEUDO] END PROGRAM
