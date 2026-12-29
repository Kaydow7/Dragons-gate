-- ================================================================
-- Title: src/game/shortcuts.lua (Pathfinder)
-- Purpose: Room shortcuts: a saved name for a room number ("huntingspot" -> 6241), kept in shortcuts.json.
-- Author: Kaydow7
-- Notes: Room numbers are the game's own (GMCP Room.Info.num), so a shortcut works with any map that has the room.
--        Names: 2-20 letters, digits, - or _, any letter case. Not allowed: directions, "go", Pathfinder's own
--        words (stop, live, limit, list, here, mark, unmark, rename, gui, help, on, off) and numbers only.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = Pathfinder._p
local FILE = "shortcuts.json"

-- [PSEUDO] Words a shortcut can't be called: they mean something else to /walk or to the game
local reserved = { go = true, stop = true, live = true, limit = true, list = true, here = true, mark = true,
    unmark = true, rename = true, gui = true, help = true, on = true, off = true }
for word in pairs(P.isMovementWord) do reserved[word] = true end

--- The shortcut called name (any letter case), or nil.
---@param name string
---@return table|nil shortcut { name, room, roomName, savedAt }
function P.findShortcut(name)
    local wanted = string.lower(P.trim(name))
    for _, shortcut in ipairs(Pathfinder.state.shortcuts) do
        if shortcut.name == wanted then return shortcut end
    end
    return nil
end

--- What's wrong with a new shortcut name (nil when it's fine).
---@param name string
---@return string|nil problem
function P.nameProblem(name)
    local wanted = string.lower(P.trim(name))
    if wanted == "" then return "Type a name first." end
    if not string.find(wanted, "^[a-z0-9_-]+$") or #wanted < 2 or #wanted > 20 then
        return "Names are 2-20 letters, numbers, - or _ (no spaces)."
    end
    if string.find(wanted, "^%d+$") then return "A name can't be only numbers (that's a room number)." end
    if reserved[wanted] then return "'" .. wanted .. "' is a direction or a /walk word; pick another." end
    if P.findShortcut(wanted) then return "'" .. wanted .. "' already exists." end
    return nil
end

--- Shortcuts sorted by name.
local function sortShortcuts()
    table.sort(Pathfinder.state.shortcuts, function(a, b) return a.name < b.name end)
end

--- Read shortcuts.json (a file that won't read is kept as it is and not saved over).
function P.loadShortcuts()
    local saved, status = P.readJson(FILE)
    local list = {}
    if type(saved) == "table" and type(saved.shortcuts) == "table" then
        for _, entry in ipairs(saved.shortcuts) do
            if type(entry) == "table" and type(entry.name) == "string" and tonumber(entry.room) then
                list[#list + 1] = { name = string.lower(entry.name), room = tonumber(entry.room),
                    roomName = tostring(entry.roomName or ""), savedAt = tostring(entry.savedAt or "") }
            end
        end
    end
    Pathfinder.state.shortcuts = list
    Pathfinder.state.isShortcutFileBroken = status == "broken"
    sortShortcuts()
end

--- Write shortcuts.json.
---@return boolean isSaved
local function saveShortcuts()
    return P.writeJson(FILE, { format = "pathfinder-shortcuts", version = 1, shortcuts = Pathfinder.state.shortcuts })
end

--- Save a shortcut for a room on the map.
---@param name string
---@param roomId number
---@return boolean isAdded, string message
function Pathfinder.addShortcut(name, roomId)
    if Pathfinder.state.isShortcutFileBroken then return false, "shortcuts.json can't be read, so nothing can be changed." end
    local problem = P.nameProblem(name)
    if problem then return false, problem end
    roomId = tonumber(roomId)
    if not roomId then return false, "Type a room number." end
    if not P.isOnMap(roomId) then return false, "Room " .. roomId .. " isn't on the map." end
    local roomName = P.roomLabel(roomId)
    local shortcut = { name = string.lower(P.trim(name)), room = roomId, roomName = roomName, savedAt = os.date("%Y-%m-%d %H:%M") }
    table.insert(Pathfinder.state.shortcuts, shortcut)
    sortShortcuts()
    if not saveShortcuts() then return false, "Could not save shortcuts.json." end
    return true, string.format("Saved %s -> %d %s.", shortcut.name, roomId, roomName)
end

--- Delete a shortcut.
---@param name string
---@return boolean isRemoved, string message
function Pathfinder.removeShortcut(name)
    if Pathfinder.state.isShortcutFileBroken then return false, "shortcuts.json can't be read, so nothing can be changed." end
    local shortcut = P.findShortcut(name)
    if not shortcut then return false, "No shortcut '" .. string.lower(P.trim(name)) .. "'." end
    for index, entry in ipairs(Pathfinder.state.shortcuts) do
        if entry == shortcut then table.remove(Pathfinder.state.shortcuts, index); break end
    end
    saveShortcuts()
    return true, "Removed " .. shortcut.name .. "."
end

--- Rename a shortcut.
---@param oldName string
---@param newName string
---@return boolean isRenamed, string message
function Pathfinder.renameShortcut(oldName, newName)
    if Pathfinder.state.isShortcutFileBroken then return false, "shortcuts.json can't be read, so nothing can be changed." end
    local shortcut = P.findShortcut(oldName)
    if not shortcut then return false, "No shortcut '" .. string.lower(P.trim(oldName)) .. "'." end
    local problem = P.nameProblem(newName)
    if problem then return false, problem end
    local oldLabel = shortcut.name
    shortcut.name = string.lower(P.trim(newName))
    sortShortcuts()
    saveShortcuts()
    return true, "Renamed " .. oldLabel .. " to " .. shortcut.name .. "."
end

--- Names of the shortcuts for one room ("a, b" or "none").
---@param roomId number
---@return string names
function P.shortcutNamesFor(roomId)
    local names = {}
    for _, shortcut in ipairs(Pathfinder.state.shortcuts) do
        if shortcut.room == roomId then names[#names + 1] = shortcut.name end
    end
    return #names > 0 and table.concat(names, ", ") or "none"
end
-- [PSEUDO] END PROGRAM
