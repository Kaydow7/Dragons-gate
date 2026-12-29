-- ================================================================
-- Title: src/commands.lua (Pathfinder)
-- Purpose: The /walk command: walk somewhere, or manage shortcuts, modes and the window.
-- Author: Kaydow7
-- Notes: The package's alias is ^/walk(?:\s+(.*))?$ -> Pathfinder.handleCommand(matches[2]).
--        A first word that is a /walk word (stop, live, limit, mark, unmark, rename, list, here, gui, help) is that
--        command; anything else is a place: a room number, a shortcut, or one room's exact name.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = Pathfinder._p

local helpLines = {
    { "/walk <room number>", "Walk to that room, e.g. /walk 6241." },
    { "/walk <shortcut>", "Walk to a saved shortcut, e.g. /walk huntingspot." },
    { "/walk <room name>", "Walk to the one room with exactly that name (if several, use the number)." },
    { "/walk stop", "Stop the walk. A step already sent can't be taken back." },
    { "/walk live on|off", "LIVE sends real moves; off (dry-run) only prints the route. Dry-run every load." },
    { "/walk limit on|off", "The step limit (Walking page). Off lets a walk be any length; on again every load." },
    { "/walk mark <name> [room]", "Save a shortcut: this room, or the room number given." },
    { "/walk unmark <name>", "Delete a shortcut." },
    { "/walk rename <old> <new>", "Rename a shortcut." },
    { "/walk list", "List your shortcuts." },
    { "/walk here", "Your room now, and the shortcuts for it." },
    { "/walk gui [off]", "Open (or close) the Pathfinder window." },
    { "/walk help", "This list." },
}

--- Print every command.
local function showHelp()
    P.say("Pathfinder " .. Pathfinder.version .. ": walks with Mudlet's map. Now " .. (Pathfinder.config.isLive and "LIVE" or "DRY-RUN")
        .. ", step limit " .. (Pathfinder.config.isLimitOn and ("on (" .. Pathfinder.config.maxSteps .. ")") or "OFF") .. ".")
    for _, entry in ipairs(helpLines) do
        cecho("<uiAccent>  " .. entry[1] .. "<reset>\n")
        echo("      " .. entry[2] .. "\n")
    end
end

--- Print every shortcut.
local function listShortcuts()
    local shortcuts = Pathfinder.state.shortcuts
    if #shortcuts == 0 then return P.say("No shortcuts yet. '/walk mark <name>' saves the room you're in.") end
    P.say(#shortcuts .. " shortcuts:")
    for _, shortcut in ipairs(shortcuts) do
        local name, zone = P.roomLabel(shortcut.room)
        local where = P.isOnMap(shortcut.room) and (name .. "  " .. zone) or ("not on the map (saved as " .. shortcut.roomName .. ")")
        echo(string.format("  %-20s %-7d %s\n", shortcut.name, shortcut.room, where))
    end
end

--- Print the room you're in.
local function showHere()
    local state = Pathfinder.state
    if not state.roomId then return P.say("Your room isn't known yet: move or LOOK once.") end
    local name, zone = P.roomLabel(state.roomId)
    if name == "" then
        return P.say(string.format("Room %d %s isn't on the map.", state.roomId, state.roomName))
    end
    P.say(string.format("Room %d %s (%s). Shortcuts here: %s", state.roomId, name, zone, P.shortcutNamesFor(state.roomId)))
end

--- Run a /walk command.
---@param inputText string|nil everything after "/walk"
function Pathfinder.handleCommand(inputText)
    local state, config = Pathfinder.state, Pathfinder.config
    local text = P.trim(inputText)
    local verb, rest = string.match(text, "^(%S*)%s*(.-)$")
    verb = string.lower(verb or "")
    local switch = string.lower(rest or "")
    if text == "" or verb == "help" then
        showHelp()
    elseif verb == "stop" then
        if state.walk then Pathfinder.stopWalk("stopped by you") else P.say("No walk is running.") end
    elseif verb == "live" and (switch == "on" or switch == "off") then
        config.isLive = switch == "on"
        if not config.isLive and state.walk then Pathfinder.stopWalk("LIVE was turned off") end
        P.say(config.isLive and "LIVE: walks send real moves. Back to dry-run when the profile loads. '/walk stop' stops a walk."
            or "Dry-run: walks print the route and send nothing.")
    elseif verb == "limit" and (switch == "on" or switch == "off") then
        config.isLimitOn = switch == "on"
        P.say(config.isLimitOn and ("Step limit on: walks over " .. config.maxSteps .. " steps are refused.")
            or "No step limit: a LIVE walk can send any number of moves (until '/walk stop'). On again at the next load.")
    elseif verb == "live" or verb == "limit" then
        P.say("Usage: /walk " .. verb .. " on|off")
    elseif verb == "mark" then
        local name, roomText = string.match(rest, "^(%S+)%s*(%S*)$")
        if not name then return P.say("Usage: /walk mark <name> [room number]") end
        local roomId = tonumber(roomText) or (roomText == "" and state.roomId or nil)
        if not roomId then return P.say(roomText == "" and "Your room isn't known yet: move or LOOK once." or "Usage: /walk mark <name> [room number]") end
        local _, message = Pathfinder.addShortcut(name, roomId)
        P.say(message)
    elseif verb == "unmark" then
        local _, message = Pathfinder.removeShortcut(rest)
        P.say(message)
    elseif verb == "rename" then
        local oldName, newName = string.match(rest, "^(%S+)%s+(%S+)$")
        if not oldName then return P.say("Usage: /walk rename <old> <new>") end
        local _, message = Pathfinder.renameShortcut(oldName, newName)
        P.say(message)
    elseif verb == "list" then
        listShortcuts()
    elseif verb == "here" then
        showHere()
    elseif verb == "gui" then
        if switch == "off" or switch == "close" then Pathfinder.hideWindow() else Pathfinder.showWindow() end
        return
    else
        local targetId, label = Pathfinder.resolveTarget(text)
        if not targetId then
            P.say(label)
            state.notice = label
        else
            Pathfinder.walkTo(targetId, label)
        end
    end
    P.refreshWindow()
end
-- [PSEUDO] END PROGRAM
