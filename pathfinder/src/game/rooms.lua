-- ================================================================
-- Title: src/game/rooms.lua (Pathfinder)
-- Purpose: Where you are (GMCP Room.Info), what Mudlet's map knows about a room, and what you send.
-- Author: Kaydow7
-- Notes: GMCP fields used (confirmed in play with DGMapper/Sacagawea): Room.Info.num (room number), Room.Info.name,
--        and the Room.WrongDir message when the game refuses a direction.
--        Mudlet map calls: roomExists, getRoomName, getRoomArea, getRoomAreaName, searchRoom.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = Pathfinder._p

--- Is this room number on the Mudlet map?
---@param roomId number|nil
---@return boolean
function P.isOnMap(roomId)
    return roomId ~= nil and roomId ~= false and roomExists(roomId) == true
end

--- Name and zone of a room on the map ("", "" when it isn't).
---@param roomId number
---@return string name, string zone
function P.roomLabel(roomId)
    if not P.isOnMap(roomId) then return "", "" end
    local name = getRoomName(roomId) or ""
    local isOk, zone = pcall(function() return getRoomAreaName(getRoomArea(roomId)) end)
    return tostring(name), (isOk and type(zone) == "string") and zone or ""
end

--- Rooms on the map whose name is exactly the text (any letter case), lowest number first.
---@param text string
---@return table roomIds
function P.roomsNamed(text)
    local ids = {}
    local isOk, results = pcall(searchRoom, text, false, true)
    if isOk and type(results) == "table" then
        for roomId in pairs(results) do
            if tonumber(roomId) then ids[#ids + 1] = tonumber(roomId) end
        end
    end
    table.sort(ids)
    return ids
end

--- GMCP Room.Info: remember the room; a walk checks each arrival.
function P.onRoomInfo()
    local info = gmcp and gmcp.Room and gmcp.Room.Info
    if type(info) ~= "table" then return end
    local roomId = tonumber(info.num)
    if not roomId then return end
    local state = Pathfinder.state
    local isNewRoom = roomId ~= state.roomId
    state.roomId, state.roomName = roomId, tostring(info.name or "")
    if state.walk and isNewRoom then Pathfinder.walkOnRoom(roomId) end
    if isNewRoom then P.refreshWindow() end
end

--- GMCP Room.WrongDir: the game refused a direction. A walk waiting for that step stops.
function P.onWrongDirection()
    local walk = Pathfinder.state.walk
    if walk and walk.isWaiting then Pathfinder.stopWalk("the game refused the step '" .. tostring(walk.expectedSend) .. "'") end
end

--- Every command sent: a walk ignores its own step; any other move (yours, or another walker's) stops it.
---@param command string
function P.onCommandSent(command)
    local walk = Pathfinder.state.walk
    if not walk or type(command) ~= "string" then return end
    local text = string.lower(P.trim(command))
    local isMovement = P.isMovementWord[text] or string.find(text, "^go%s+%S") ~= nil
    if not isMovement then return end
    if walk.expectedSend and text == walk.expectedSend and not walk.isSendSeen then
        walk.isSendSeen = true
    else
        Pathfinder.stopWalk("another move was sent ('" .. text .. "')")
    end
end
-- [PSEUDO] END PROGRAM
