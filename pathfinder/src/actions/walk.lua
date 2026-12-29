-- ================================================================
-- Title: src/actions/walk.lua (Pathfinder)
-- Purpose: Plan a route with Mudlet's pathfinder and walk it one step at a time, checking every arrival.
-- Author: Kaydow7
-- Notes: From DGMapper 0.6.1's walk (same rules). Route: getPath(from, to) over the Mudlet map, fewest steps,
--        special exits ("go gate") included. DRY-RUN prints the route and sends nothing. LIVE sends one step,
--        waits for GMCP Room.Info, and goes on only when you are in the room the route expects.
--        Stops: wrong room, no new room within the step timeout, the game refuses the direction (Room.WrongDir),
--        any other move sent meanwhile, "/walk stop", and these game lines:
--          "[N sec. delay]" waits N seconds (+0.3) before the next step (observed in game output);
--          "You cannot do that while in combat!" and "* Type-ahead queue full.  Command not processed." stop
--          the walk (TODO: from DGMapper's design, not yet seen in Kaydow7's logs).
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = Pathfinder._p

--- What "/walk <text>" points at: a room number, a shortcut, or one room with exactly that name.
---@param text string
---@return number|nil roomId, string label or problem
function Pathfinder.resolveTarget(text)
    local wanted = P.trim(text)
    if wanted == "" then return nil, "Walk where? /walk <room number | shortcut | room name>" end
    local number = tonumber(wanted)
    if number then return number, "room " .. number end
    local shortcut = P.findShortcut(wanted)
    if shortcut then return shortcut.room, "shortcut " .. shortcut.name end
    local ids = P.roomsNamed(wanted)
    if #ids == 1 then return ids[1], "'" .. wanted .. "'" end
    if #ids > 1 then
        local shown = {}
        for index = 1, math.min(#ids, 6) do shown[index] = tostring(ids[index]) end
        return nil, string.format("%d rooms are called '%s' (%s%s). Use the number, or save a shortcut.",
            #ids, wanted, table.concat(shown, ", "), #ids > 6 and ", ..." or "")
    end
    return nil, "No room number, shortcut or room called '" .. wanted .. "'. '/walk list' shows your shortcuts."
end

--- The steps from one room to another, or nil when Mudlet's map has no path.
---@param fromId number
---@param toId number
---@return table|nil steps { { cmd = "north", to = 123 }, ... }
function P.planRoute(fromId, toId)
    if not getPath(fromId, toId) then return nil end
    local steps = {}
    for index, direction in ipairs(speedWalkDir) do
        local word = P.directionLong[direction] or tostring(direction)
        steps[index] = { cmd = string.lower(word), to = tonumber(speedWalkPath[index]) }
    end
    return steps
end

--- Remove a walk's timers and temporary triggers.
local function clearWalkHooks(walk)
    for _, key in ipairs({ "timeoutId", "nextId", "holdId" }) do
        if walk[key] then killTimer(walk[key]); walk[key] = false end
    end
    for _, triggerId in pairs(walk.triggerIds or {}) do killTrigger(triggerId) end
    walk.triggerIds = {}
end

--- Stop the walk and say why. A step already sent can't be taken back; nothing more is sent.
---@param reason string
function Pathfinder.stopWalk(reason)
    local walk = Pathfinder.state.walk
    if not walk then return end
    clearWalkHooks(walk)
    Pathfinder.state.walk = false
    P.say(string.format("Walk to %d stopped after %d of %d steps: %s", walk.targetId, walk.index - 1, #walk.steps, reason))
    P.refreshWindow()
end

--- The walk reached its target.
local function finishWalk(walk)
    clearWalkHooks(walk)
    Pathfinder.state.walk = false
    P.say(string.format("Arrived at %d %s (%d steps).", walk.targetId, (P.roomLabel(walk.targetId)), #walk.steps))
    P.refreshWindow()
end

--- Send the next step.
function Pathfinder.walkSendStep()
    local walk = Pathfinder.state.walk
    if not walk then return end
    walk.nextId = false
    local step = walk.steps[walk.index]
    if not step then return finishWalk(walk) end
    walk.expectedSend, walk.isSendSeen, walk.isWaiting, walk.isArrived = step.cmd, false, true, false
    send(step.cmd, true)
    walk.timeoutId = tempTimer(Pathfinder.config.stepTimeout, function()
        Pathfinder.stopWalk("no new room within " .. Pathfinder.config.stepTimeout .. " s after '" .. step.cmd .. "'")
    end)
end

--- Go on after arriving, unless a "[N sec. delay]" is still running.
function Pathfinder.walkContinue()
    local walk = Pathfinder.state.walk
    if not walk or walk.holdId or not walk.isArrived then return end
    walk.isArrived = false
    Pathfinder.walkSendStep()
end

--- A new room arrived during a walk: the expected one goes on, any other stops the walk.
---@param roomId number
function Pathfinder.walkOnRoom(roomId)
    local walk = Pathfinder.state.walk
    if not walk or not walk.isWaiting then return end
    local step = walk.steps[walk.index]
    if roomId ~= step.to then
        return Pathfinder.stopWalk(string.format("'%s' led to room %d, expected %d", step.cmd, roomId, step.to))
    end
    if walk.timeoutId then killTimer(walk.timeoutId); walk.timeoutId = false end
    walk.isWaiting, walk.isArrived = false, true
    walk.index = walk.index + 1
    if walk.index > #walk.steps then return finishWalk(walk) end
    walk.nextId = tempTimer(Pathfinder.config.stepGap, function() Pathfinder.walkContinue() end)
    P.refreshWindow()
end

--- Is another package (DGMapper) walking right now?
local function otherWalker()
    if type(DGMapper) == "table" and type(DGMapper.state) == "table" and DGMapper.state.walk then return "DGMapper" end
    return nil
end

--- Walk to a room: DRY-RUN prints the route; LIVE sends it step by step.
---@param targetId number
---@param label string|nil how it was asked for ("shortcut bank")
---@return boolean isStarted
function Pathfinder.walkTo(targetId, label)
    local state, config = Pathfinder.state, Pathfinder.config
    local fromId = state.roomId
    local function refuse(message) P.say("Not walking: " .. message); state.notice = "Not walking: " .. message; P.refreshWindow(); return false end
    if state.walk then
        if targetId == fromId then Pathfinder.stopWalk("you chose the room you stand in"); return false end
        Pathfinder.stopWalk("a new walk replaced it")
    end
    local other = otherWalker()
    if other then return refuse(other .. " is walking. Stop that walk first.") end
    if not fromId then return refuse("your room isn't known yet (move or LOOK once).") end
    if not P.isOnMap(fromId) then return refuse("your room " .. fromId .. " isn't on the map.") end
    if not P.isOnMap(targetId) then return refuse("room " .. tostring(targetId) .. " isn't on the map.") end
    if targetId == fromId then return refuse("you're already in room " .. targetId .. ".") end
    local steps = P.planRoute(fromId, targetId)
    if not steps or #steps == 0 then return refuse(string.format("the map has no path from %d to %d.", fromId, targetId)) end
    if config.isLimitOn and #steps > config.maxSteps then
        return refuse(string.format("%d steps is over your limit of %d (Walking tab, or '/walk limit off').", #steps, config.maxSteps))
    end
    local commands = {}
    for index, step in ipairs(steps) do commands[index] = step.cmd end
    local targetName = P.roomLabel(targetId)
    if not config.isLive then
        P.say(string.format("Route to %d %s (%s), %d steps: %s", targetId, targetName, label or "", #steps, table.concat(commands, ", ")))
        P.say("[dry-run] route shown, nothing sent. To walk for real: /walk live on")
        state.notice = string.format("Dry-run: %d steps to %d %s. Nothing sent.", #steps, targetId, targetName)
        P.refreshWindow()
        return false
    end
    -- [PSEUDO] LIVE: listen for delays and for lines that must stop the walk, then send step 1
    local walk = {
        targetId = targetId, steps = steps, index = 1, isWaiting = false, isArrived = false,
        expectedSend = false, isSendSeen = false, timeoutId = false, nextId = false, holdId = false, triggerIds = {},
    }
    walk.triggerIds.delay = tempRegexTrigger([==[^(?:You\b.*?\s+)?\[(\d+) sec\. delay\]$]==], function()
        local current = Pathfinder.state.walk
        if not current then return end
        if current.holdId then killTimer(current.holdId) end
        current.holdId = tempTimer((tonumber(matches[2]) or 0) + Pathfinder.config.delayPadding, function()
            current.holdId = false
            Pathfinder.walkContinue()
        end)
    end)
    walk.triggerIds.stop = tempRegexTrigger([==[^(?:You cannot do that while in combat!|\* Type-ahead queue full\.\s+Command not processed\.)$]==],
        function() Pathfinder.stopWalk("the game said: " .. tostring(line)) end)
    state.walk = walk
    state.notice = false
    P.say(string.format("Walking to %d %s: %d steps. '/walk stop' to stop.", targetId, targetName, #steps))
    Pathfinder.walkSendStep()
    P.refreshWindow()
    return true
end
-- [PSEUDO] END PROGRAM
