-- ================================================================
-- Title: src/ui/window.lua (Pathfinder)
-- Purpose: Pathfinder's window: Shortcuts and Walking pages.
-- Author: Kaydow7
-- Notes: Buttons use the same code as /walk commands. Changes save immediately.
--        LIVE and disabling the step limit each require confirmation.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = Pathfinder._p
local LINE_WIDTH = 72   -- characters a row may use; the window doesn't wrap

--- Make the window once (a floating Mudlet window; it can be docked like any other).
function P.ensureWindow()
    if Pathfinder.window then return end
    Pathfinder.window = Geyser.UserWindow:new({ name = Pathfinder.windowName, titleText = "Pathfinder",
        docked = false, x = "25%", y = "10%", width = "640px", height = "640px" })
end

--- Open the window on a page ("shortcuts" or "walking").
---@param page string|nil
function Pathfinder.showWindow(page)
    P.ensureWindow()
    if page then Pathfinder.state.page = page end
    Pathfinder.state.isWindowShown = true
    Pathfinder.window:show()
    Pathfinder.render()
end

--- Close the window (settings and shortcuts stay as they are).
function Pathfinder.hideWindow()
    Pathfinder.state.isWindowShown = false
    if Pathfinder.window then Pathfinder.window:hide() end
end

--- Redraw when the window is open.
function P.refreshWindow()
    if Pathfinder.state.isWindowShown then Pathfinder.render() end
end

--- Run something from a button, then redraw.
local function act(fn)
    return function()
        fn()
        Pathfinder.render()
    end
end

--- Show a one-line result in the window (and nothing in the main window).
local function notice(text)
    Pathfinder.state.notice = text
end

-- ----------------------------------------------------------------
-- [PSEUDO] Shortcuts page
-- ----------------------------------------------------------------

--- [Save] on "Add current room": save the room you're in under the typed name.
local function saveCurrent()
    local state = Pathfinder.state
    local isAdded, message = Pathfinder.addShortcut(P.inputText("currentName"), state.roomId)
    state.form.currentResult = message
    state.form.isCurrentError = not isAdded
    if isAdded then
        state.form.isAddingCurrent = false
        P.clearInput("currentName")
        notice(message)
    end
end

--- [Add] on "Add a room": save a shortcut for the typed room number.
local function saveTyped()
    local state = Pathfinder.state
    local isAdded, message = Pathfinder.addShortcut(P.inputText("addName"), P.trim(P.inputText("addRoom")))
    state.form.addResult = message
    state.form.isAddError = not isAdded
    if isAdded then
        P.clearInput("addName")
        P.clearInput("addRoom")
        notice(message)
    end
end

--- The "This room" panel's lines.
local function herePanel(isBoxes)
    local state = Pathfinder.state
    local lines = {}
    local roomId = state.roomId
    if not roomId then
        lines[#lines + 1] = { "<uiMuted>Waiting for your room: move or LOOK once." }
    elseif not P.isOnMap(roomId) then
        lines[#lines + 1] = { string.format("%d  %s  <uiWarn>not on the map", roomId, P.fit(state.roomName, 40)) }
    else
        local name, zone = P.roomLabel(roomId)
        lines[#lines + 1] = { string.format("%d  %s  <uiMuted>%s", roomId, P.fit(name, 40), P.fit(zone, 24)) }
    end
    lines[#lines + 1] = { "<uiMuted>Shortcuts here: " .. (roomId and P.shortcutNamesFor(roomId) or "none") }
    local canAdd = roomId and P.isOnMap(roomId)
    if state.form.isAddingCurrent and isBoxes then
        lines[#lines + 1] = { "Name: " .. string.rep(" ", 22) .. "  ",
            P.button("Save", act(saveCurrent), "Save this room under the name", "primary"), " ",
            P.button("Cancel", act(function() state.form.isAddingCurrent = false; state.form.currentResult = nil end), "Don't save") }
        local result = state.form.currentResult
        lines[#lines + 1] = { result and ((state.form.isCurrentError and "<uiDanger>" or "") .. result)
            or "<uiMuted>Type a name, then [Save] (or press Enter in the box first)." }
    elseif canAdd then
        lines[#lines + 1] = { P.button("Add current room", act(function()
            if not Geyser.CommandLine then
                pcall(printCmdLine, "/walk mark ")
                notice("Type a name after '/walk mark ' on the command line, then press Enter.")
                return
            end
            state.form.isAddingCurrent, state.form.currentResult = true, nil
        end), "Save this room as a shortcut", "primary") }
    else
        lines[#lines + 1] = { P.button("Add current room", nil, nil, "disabled"), "  <uiMuted>your room must be on the map" }
    end
    return lines
end

--- The "Add a room" panel's lines.
local function addPanel(isBoxes)
    local state = Pathfinder.state
    if not isBoxes then
        return {
            { P.button("Add", act(function()
                pcall(printCmdLine, "/walk mark ")
                notice("Type: /walk mark <name> <room number>, then press Enter.")
            end), "Put the command on the command line", "primary"), "  <uiMuted>puts '/walk mark ' on your command line" },
            { "<uiMuted>    Find a room number with Mudlet's map, or your mapper's find command." },
        }
    end
    local result = state.form.addResult
    return {
        { "Name: " .. string.rep(" ", 16) .. "  Room: " .. string.rep(" ", 8) .. "  ",
            P.button("Add", act(saveTyped), "Save this shortcut", "primary") },
        { result and ((state.form.isAddError and "<uiDanger>" or "") .. result) or "<uiMuted>Saves a shortcut for any room on the map." },
        { "<uiMuted>    Press Enter in a box to keep what you typed, then [Add]." },
    }
end

--- One shortcut row (+ its "Remove?" question when asked).
local function shortcutRows(shortcut, lines)
    local state = Pathfinder.state
    local isOnMap = P.isOnMap(shortcut.room)
    local walkButton = isOnMap and P.button("Walk", act(function() Pathfinder.handleCommand(shortcut.name) end),
        "Walk there (uses the Walking settings)") or P.button("Walk", nil, nil, "disabled")
    local removeButton = P.button("Remove", act(function() state.ask = { kind = "remove", name = shortcut.name } end),
        "Delete this shortcut", "danger")
    local hereTag = shortcut.room == state.roomId and "<uiOk>◄ here " or ""
    local room = string.format("%-7s", tostring(shortcut.room))
    local roomWidth = LINE_WIDTH - 16 - 14 - 7 - (shortcut.room == state.roomId and 7 or 0)
    local detail
    if isOnMap then
        local name, zone = P.roomLabel(shortcut.room)
        local nameText = P.fit(name, roomWidth)
        local zoneText = P.fit(zone, math.max(0, roomWidth - #nameText - 2))
        detail = "<uiFg>" .. nameText .. (zoneText ~= "" and ("  <uiMuted>" .. zoneText) or "")
    else
        detail = "<uiWarn>not on the map <uiMuted>" .. P.fit(shortcut.roomName, math.max(0, roomWidth - 14))
    end
    lines[#lines + 1] = { walkButton, " ", removeButton, " ", "<uiFg>" .. P.pad(shortcut.name, 13) .. " <uiMuted>" .. room,
        hereTag, detail }
    if state.ask and state.ask.kind == "remove" and state.ask.name == shortcut.name then
        lines[#lines + 1] = { "    ",
            P.button("Yes", act(function() state.ask = false; local _, message = Pathfinder.removeShortcut(shortcut.name); notice(message) end),
                "Delete it"), " ",
            P.button("No", act(function() state.ask = false end), "Keep it"),
            "  <uiWarn>Remove " .. shortcut.name .. "?" }
    end
end

--- The "Shortcuts" panel's lines.
local function listPanel()
    local state = Pathfinder.state
    local lines = {}
    if state.isShortcutFileBroken then
        lines[#lines + 1] = { "<uiDanger>shortcuts.json can't be read, so nothing can be changed. Fix or remove it." }
    end
    for _, shortcut in ipairs(state.shortcuts) do shortcutRows(shortcut, lines) end
    if #state.shortcuts == 0 then lines[#lines + 1] = { "<uiMuted>No shortcuts yet. Use [Add current room] above." } end
    lines[#lines + 1] = { "" }
    lines[#lines + 1] = { "<uiMuted>    Walk with /walk <name|room number|room name>." }
    lines[#lines + 1] = { "<uiMuted>    Walks follow the Walking page, now ",
        Pathfinder.config.isLive and "<uiLive>LIVE" or "<uiOk>DRY-RUN", "<uiMuted>." }
    lines[#lines + 1] = { "<uiMuted>    Saved for this profile only." }
    if state.notice then lines[#lines + 1] = { "<uiFg>" .. P.fit(state.notice, LINE_WIDTH) } end
    return lines
end

-- ----------------------------------------------------------------
-- [PSEUDO] Walking page
-- ----------------------------------------------------------------

--- A [-][+] line for a saved number.
local function stepperLine(key, unit, label)
    local rule = P.settingRules[key]
    local minus, plus = P.stepper(function(direction) Pathfinder.stepSetting(key, direction); Pathfinder.render() end)
    local value = Pathfinder.config[key]
    local valueText = rule.step < 1 and string.format("%.1f", value) or string.format("%d", value)
    return { minus, plus, string.format("  %s%s  %s (%s-%s)", valueText, unit, label, tostring(rule.min), tostring(rule.max)) }
end

local function modePanel()
    local state, config = Pathfinder.state, Pathfinder.config
    local lines = { { config.isLive and "<uiLive>LIVE" or "<uiOk>DRY-RUN" } }
    lines[#lines + 1] = {
        P.button(config.isLive and "dry-run" or "DRY-RUN", act(function() state.ask = false; Pathfinder.handleCommand("live off") end),
            "Walks only show the route", config.isLive and "muted" or "selected"),
        P.button(config.isLive and "LIVE" or "live", act(function() if not config.isLive then state.ask = { kind = "live" } end end),
            "Walks send real moves", config.isLive and "selected" or "muted"),
        "  Mode (back to dry-run every load)",
    }
    if state.ask and state.ask.kind == "live" then
        lines[#lines + 1] = { P.button("Yes", act(function() state.ask = false; Pathfinder.handleCommand("live on") end), "Turn LIVE on"), " ",
            P.button("No", act(function() state.ask = false end), "Stay in dry-run"), "  <uiWarn>Go live? Walks will send real moves." }
    end
    return lines
end

local function limitsPanel()
    local state, config = Pathfinder.state, Pathfinder.config
    local lines = { stepperLine("stepTimeout", " s", "Step timeout") }
    lines[#lines + 1] = {
        P.button(config.isLimitOn and "ON" or "on", act(function() state.ask = false; Pathfinder.handleCommand("limit on") end),
            "Refuse walks longer than the limit", config.isLimitOn and "selected" or "muted"),
        P.button(config.isLimitOn and "off" or "OFF", act(function() if config.isLimitOn then state.ask = { kind = "limit" } end end),
            "No step limit", config.isLimitOn and "muted" or "selected"),
        config.isLimitOn and "  Step limit (on again every load)" or "  <uiLive>No step limit<uiFg> (on again every load)",
    }
    if state.ask and state.ask.kind == "limit" then
        lines[#lines + 1] = { P.button("Yes", act(function() state.ask = false; Pathfinder.handleCommand("limit off") end), "Turn the limit off"),
            " ", P.button("No", act(function() state.ask = false end), "Keep the limit"),
            "  <uiWarn>No limit? A LIVE walk can send any number of moves." }
    end
    lines[#lines + 1] = stepperLine("maxSteps", "", "Longest walk, steps")
    lines[#lines + 1] = stepperLine("stepGap", " s", "Pause after each step")
    return lines
end

local function nowPanel()
    local state = Pathfinder.state
    local walk = state.walk
    local lines = {}
    if walk then
        lines[#lines + 1] = { P.button("Stop walk", act(function() Pathfinder.handleCommand("stop") end), "Stop this walk", "danger"),
            string.format("  Walking to %d %s, step %d of %d", walk.targetId, P.fit((P.roomLabel(walk.targetId)), 30),
                math.min(walk.index, #walk.steps), #walk.steps) }
    else
        lines[#lines + 1] = { "<uiMuted>No walk running." }
    end
    if state.notice then lines[#lines + 1] = { "<uiFg>" .. P.fit(state.notice, LINE_WIDTH) } end
    return lines
end

local function windowPanel()
    return { stepperLine("fontSize", "", "Text size") }
end

--- Draw the open page.
function Pathfinder.render()
    P.ensureWindow()
    local state = Pathfinder.state
    local page = state.page == "walking" and "walking" or "shortcuts"
    local isBoxes = Geyser.CommandLine ~= nil
    local function menuButton(label, target, hint)
        return P.button(label, act(function() state.page, state.ask = target, false end), hint, page == target and "selected" or "plain")
    end
    local panels = {
        { id = "menu", isBar = true },
        { id = "here", title = "This room" }, { id = "add", title = "Add a room" },
        { id = "list", title = "Shortcuts (" .. #state.shortcuts .. ")" },
        { id = "mode", title = "Mode" }, { id = "now", title = "This walk" }, { id = "limits", title = "Limits" },
        { id = "window", title = "Window" },
    }
    local content = { menu = { {
        menuButton("Shortcuts", "shortcuts", "Your room shortcuts"), "  ",
        menuButton("Walking", "walking", "Mode and limits"), "  ",
        P.button("Help", function() Pathfinder.handleCommand("help") end, "Print every command"), "  ",
        P.button("Close", function() Pathfinder.hideWindow() end, "Close this window"),
    } } }
    if page == "shortcuts" then
        content.here, content.add, content.list = herePanel(isBoxes), addPanel(isBoxes), listPanel()
    else
        content.mode, content.now, content.limits, content.window = modePanel(), nowPanel(), limitsPanel(), windowPanel()
    end
    P.layoutScreen(Pathfinder.window, panels, content)
    -- [PSEUDO] Input boxes sit over the spaces left for them on their line
    local keep = {}
    if page == "shortcuts" and isBoxes then
        if state.form.isAddingCurrent and P.placeInput("here", "currentName", 2, 6, 22, function() saveCurrent(); Pathfinder.render() end) then
            keep.currentName = true
        end
        if P.placeInput("add", "addName", 0, 6, 16) then keep.addName = true end
        if P.placeInput("add", "addRoom", 0, 30, 8) then keep.addRoom = true end
    end
    P.hideInputs(keep)
end
-- [PSEUDO] END PROGRAM
