-- ================================================================
-- Title: discordService.lua
-- Purpose: Isolate the GMCP snapshot, Mudlet Discord API and invite action.
-- Author: Kc and project contributors
-- Notes: Only fields owned by the editor are changed. Mudlet owns the app ID and icons.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local model = (...).model
local service = {}

--- Accumulate partial updates locally without changing Mudlet's merge rules.
function service.read(previous, event)
    local external = type(gmcp) == "table" and gmcp.External
    local raw = type(external) == "table" and external.Discord
    local merged = previous or {Info = {}, Status = {}}
    if type(raw) ~= "table" then return nil, "Waiting for Discord data from the game.", merged end
    merged = model.copy(merged)
    local function update(section, keys)
        local incoming = raw[section]
        if type(incoming) ~= "table" then return false end
        for _, key in ipairs(keys) do
            if incoming[key] ~= nil then merged[section][key] = incoming[key] end
        end
        return true
    end
    if event ~= "gmcp.External.Discord.Status" then
        update("Info", {"inviteurl", "applicationid"})
    end
    if event ~= "gmcp.External.Discord.Info" then
        if not update("Status", {"game", "details", "state", "starttime", "endtime", "partysize", "partymax"}) then
            return nil, "Waiting for a valid Discord status.", merged
        end
    end
    local game, problem = model.readGame({External = {Discord = merged}})
    if not game then
        -- [PSEUDO] Info can arrive before Status, and Status may arrive in parts.
        -- Keep valid pieces until the other keys arrive. Ignore malformed changes.
        if merged.Status.details == nil or merged.Status.state == nil then
            return nil, problem, merged
        end
        return nil, problem, {Info = merged.Info, Status = previous and previous.Status or {}}
    end
    return game, nil, merged
end

function service.invite(url)
    if not model.inviteIsValid(url) then return nil, "No valid Discord invite is available." end
    local ok, result = pcall(openUrl, url)
    if not ok or result == false then return nil, "Mudlet could not open the invite." end
    return true, "Requested the Discord invite."
end

local function readCurrent()
    local details, activity = getDiscordDetail(), getDiscordState()
    local size, maximum = getDiscordParty()
    local startTime, endTime = getDiscordTimeStamps()
    if type(details) ~= "string" or type(activity) ~= "string" or type(size) ~= "number"
        or type(maximum) ~= "number" or type(startTime) ~= "number" or type(endTime) ~= "number" then
        return nil
    end
    return {details = details, activity = activity, partySize = size, partyMax = maximum,
        startTime = startTime, endTime = endTime}
end

local function timer(snapshot)
    if snapshot.endTime > 0 then
        return setDiscordRemainingEndTime(snapshot.endTime)
    end
    return setDiscordElapsedStartTime(snapshot.startTime)
end

--- Clear only editor-managed fields. A denied field must not bring the others back.
---@return string Status for the stopped editor.
function service.clear()
    local failed = {}
    local function clearField(name, setter, ...)
        local ok, accepted = pcall(setter, ...)
        if not ok or accepted ~= true then failed[#failed + 1] = name end
    end
    -- [PSEUDO] Mudlet can substitute its own Details text. Zero removes both clocks.
    clearField("details", setDiscordDetail, "")
    clearField("activity", setDiscordState, "")
    clearField("party", setDiscordParty, 0, 0)
    clearField("timer", setDiscordElapsedStartTime, 0)
    if #failed > 0 then
        return "Stopped. Editor cleared. Mudlet could not clear " .. table.concat(failed, ", ") .. "."
    end
    return "Stopped and cleared"
end

--- Apply changed fields only. Undo already successful writes if a later one fails.
function service.apply(target)
    local ok, before = pcall(readCurrent)
    if not ok or not before then
        return nil, "Discord unavailable. Check Mudlet's Discord settings and Lua API access."
    end
    local changes = {}
    if target.details ~= before.details then
        changes[#changes + 1] = function(s) return setDiscordDetail(s.details) end
    end
    if target.activity ~= before.activity then
        changes[#changes + 1] = function(s) return setDiscordState(s.activity) end
    end
    if target.partySize ~= before.partySize or target.partyMax ~= before.partyMax then
        changes[#changes + 1] = function(s) return setDiscordParty(s.partySize, s.partyMax) end
    end
    if target.startTime ~= before.startTime or target.endTime ~= before.endTime then
        changes[#changes + 1] = timer
    end
    for i, write in ipairs(changes) do
        local success, accepted = pcall(write, target)
        if not success or accepted ~= true then
            local restored = true
            for j = i - 1, 1, -1 do
                local ran, reverted = pcall(changes[j], before)
                if not ran or reverted ~= true then restored = false end
            end
            if not restored then return nil, "Some fields changed. Check Discord and apply again." end
            return nil, "Mudlet rejected the update. Check your Discord settings."
        end
    end
    return true, "Applied in Mudlet."
end
return service
-- [PSEUDO] END PROGRAM
