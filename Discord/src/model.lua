-- ================================================================
-- Title: model.lua
-- Purpose: Validate drafts and resolve Discord presence without side effects.
-- Author: Kc and project contributors
-- Notes: Lua 5.1; no Mudlet, network, filesystem or game command dependencies.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local model = {}

function model.copy(input)
    if type(input) ~= "table" then return input end
    local output = {}
    for key, value in pairs(input) do output[key] = model.copy(value) end
    return output
end

local function trim(input)
    return tostring(input or ""):match("^%s*(.-)%s*$")
end

local function integer(input, minimum, maximum)
    local value = tonumber(input)
    if not value or value ~= value or value ~= math.floor(value)
        or value < minimum or value > maximum then return nil end
    return value
end

local function validText(input, inputLabel)
    if type(input) ~= "string" then return nil, inputLabel .. " must be text." end
    local value = trim(input)
    local _, length = value:gsub("[^\128-\191]", "")
    if input:find("%c") or length == 1 or #value > 128 then
        return nil, inputLabel .. " must be blank or at least two characters on one line (128 bytes max)."
    end
    return value
end

--- Copies only known protocol fields. Never changes the live gmcp table.
function model.readGame(inputGmcp)
    local external = type(inputGmcp) == "table" and inputGmcp.External
    local discord = type(external) == "table" and external.Discord
    local status = type(discord) == "table" and discord.Status
    local info = type(discord) == "table" and discord.Info
    if type(status) ~= "table" or type(status.details) ~= "string"
        or type(status.state) ~= "string" then
        return nil, "Waiting for valid gmcp.External.Discord.Status details and state."
    end
    local function optionalNumber(key, maximum)
        if status[key] == nil then return 0 end
        return integer(status[key], 0, maximum)
    end
    local startTime = optionalNumber("starttime", 2147483647)
    local endTime = optionalNumber("endtime", 2147483647)
    local partySize = optionalNumber("partysize", 9999)
    local partyMax = optionalNumber("partymax", 9999)
    if not startTime or not endTime or not partySize or not partyMax or partySize > partyMax then
        return nil, "Game Discord time or party data is malformed."
    end
    return {
        game = type(status.game) == "string" and status.game or "Game name unavailable",
        details = status.details, activity = status.state,
        startTime = startTime, endTime = endTime,
        partySize = partySize, partyMax = partyMax,
        inviteUrl = type(info) == "table" and type(info.inviteurl) == "string" and info.inviteurl or "",
    }
end

function model.newDraft(inputGame)
    local game = inputGame or {}
    return {
        mode = "game", details = game.details or "", activity = game.activity or "",
        timerMode = "game", isRestartRequested = false,
        isPartyEnabled = (game.partyMax or 0) > 0,
        partySize = tostring((game.partyMax or 0) > 0 and game.partySize or 1),
        partyMax = tostring((game.partyMax or 0) > 0 and game.partyMax or 5),
        isCountdownEnabled = false, minutes = "15", isCountdownResetRequested = false,
    }
end

--- Keep the stopped form empty until the user deliberately edits or restores it.
---@return table
function model.clearedDraft()
    local draft = model.newDraft()
    draft.mode, draft.timerMode = "cleared", "off"
    draft.partySize, draft.partyMax, draft.minutes = "", "", ""
    return draft
end

--- Resolves one Apply. Event-driven reapplication uses the resolved result unchanged.
---@param inputDraft table Editable values.
---@param inputGame table|nil Latest server values.
---@param inputPrevious table|nil Previously applied snapshot.
---@param inputNow number Unix seconds.
---@return table|nil, string|nil
function model.resolve(inputDraft, inputGame, inputPrevious, inputNow)
    local draft = model.copy(inputDraft)
    local result, problem
    if draft.mode == "game" then
        if not inputGame then return nil, "No valid game Discord data is available yet." end
        result = model.copy(inputGame)
        draft = model.newDraft(inputGame)
    elseif draft.mode == "custom" then
        local details, activity, partySize, partyMax, minutes
        details, problem = validText(draft.details, "Details")
        if not details then return nil, problem end
        activity, problem = validText(draft.activity, "Activity")
        if not activity then return nil, problem end
        partySize, partyMax = 0, 0
        if draft.isPartyEnabled then
            partySize = integer(draft.partySize, 0, 9999)
            partyMax = integer(draft.partyMax, 1, 9999)
            if not partySize or not partyMax or partySize > partyMax then
                return nil, "Use whole numbers. Maximum must be 1 to 9999 and at least Current."
            end
        end
        result = {
            details = details, activity = activity, partySize = partySize, partyMax = partyMax,
            startTime = 0, endTime = 0,
        }
        draft.details, draft.activity = details, activity
        if draft.isCountdownEnabled then
            minutes = integer(draft.minutes, 1, 10080)
            if not minutes then return nil, "Return time must be 1-10080 whole minutes." end
            local previousForm = inputPrevious and inputPrevious.form
            if previousForm and previousForm.mode == "custom" and previousForm.isCountdownEnabled
                and tonumber(previousForm.minutes) == minutes
                and not draft.isCountdownResetRequested then
                result.endTime = inputPrevious.endTime
            else
                result.endTime = inputNow + minutes * 60
            end
            if result.endTime > 2147483647 then return nil, "Return timestamp is out of range." end
        elseif draft.timerMode == "restart" then
            if inputPrevious and inputPrevious.form.mode == "custom"
                and inputPrevious.form.timerMode == "restart"
                and inputPrevious.startTime > 0 and not draft.isRestartRequested then
                result.startTime = inputPrevious.startTime
            else
                result.startTime = inputNow
            end
        elseif draft.timerMode == "game" then
            result.startTime = inputGame and inputGame.startTime or 0
        end
        draft.isRestartRequested, draft.isCountdownResetRequested = false, false
    else
        return nil, "Select Follow Game or Custom mode."
    end
    result.details, problem = validText(result.details, "Details")
    if not result.details then return nil, problem end
    result.activity, problem = validText(result.activity, "Activity")
    if not result.activity then return nil, problem end
    result.form = draft
    return result
end

function model.inviteIsValid(inputUrl)
    if type(inputUrl) ~= "string" or #inputUrl > 256 then return false end
    return inputUrl:match("^https://discord%.gg/[%w%-]+$") ~= nil
        or inputUrl:match("^https://discord%.com/invite/[%w%-]+$") ~= nil
end

function model.duration(inputSeconds)
    local seconds = math.max(0, math.floor(inputSeconds))
    return string.format("%02d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60)
end
return model
-- [PSEUDO] END PROGRAM
