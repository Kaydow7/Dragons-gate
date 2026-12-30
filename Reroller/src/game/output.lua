-- ================================================================
-- Title: Reroller / game/output
-- Purpose: Recognize the two stat rows and verified character prompts from rr3.
-- Author: Kaydow7
-- Notes: Mudlet, Lua 5.1. Load in manifest order.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local P = Reroller._p
local firstRow = [=[^\s*(\w+)\s+(\w+)\s+(\w+)\s+(\w+)\s+(\w+)\s+(\w+)\s*$]=]
local lastRow = [=[^\s*(\w+)\s+(\w+)\s+(\w+)\s+(\w+)\s+(\w+)\s*$]=]
local prompt = [=[Step [0-9]+ of [0-9]+|^\s*[0-9]+\.\s+|Surprise me|Option Y|Option Q|Create this character|Can we sign you up for the merc guild|Are you sure we can sign you up|Would you like the quick version tour|Are you sure\? This means you will not be given the option|First name \?|Last name \?]=]

-- [PSEUDO] Accept complete rows only. Other five/six-word lines are common in the game.
local function readRow(count)
  local row = {}
  for index = 1, count do
    local value = matches[index + 1]
    if P.rank[value] == nil then return nil end
    row[index] = value
  end
  return row
end

function P.clearTriggers()
  for _, id in ipairs(P.triggers or {}) do killTrigger(id) end
  P.triggers = {}
end

---@param run table
function P.watchStats(run)
  P.clearTriggers()
  P.triggers[1] = tempRegexTrigger(firstRow, function()
    if P.run ~= run or run.isCreating then return end
    local row = readRow(6)
    if row then run.firstRow = row end
  end)
  P.triggers[2] = tempRegexTrigger(lastRow, function()
    if P.run ~= run or run.isCreating or not run.firstRow then return end
    local tail = readRow(5)
    if not tail then return end
    local stats = run.firstRow
    run.firstRow = nil
    for i, value in ipairs(tail) do stats[i+6] = value end
    P.checkRoll(run, stats)
  end)
end

local function finishIfReady(run)
  if run.isLastSent and run.isDeitySent then P.stop("Choices complete") end
end

-- [PSEUDO] Never send a number until the heading and every ordered entry agree.
local function deityMenu(run, text)
  if text:find("Step 9 of 10 · Deity", 1, true) then
    run.nextChoice = not run.isDeitySent and 1 or nil
    return true
  end
  if text:match("Step %d+ of %d+") then run.nextChoice = nil; return false end
  local expected = run.nextChoice
  if not expected then return false end
  local number, name = P.trim(text):match("^(%d+)%.%s*(.*)$")
  if not number then return false end
  if tonumber(number) ~= expected or P.trim(name) ~= P.deities[expected] then
    P.stop("Deity list changed. Choose manually.")
  elseif expected < #P.deities then
    run.nextChoice = expected + 1
  else
    run.nextChoice, run.isDeitySent = nil, true
    send(tostring(run.deity))
    finishIfReady(run)
  end
  return true
end

local answers = {
  {"surprise me", "1"}, {"option y", "y"}, {"option q", "q"},
  {"create this character", "y"}, {"can we sign you up for the merc guild", "y"},
  {"are you sure we can sign you up", "y"}, {"would you like the quick version tour", "y"},
  {"are you sure? this means you will not be given the option", "y"},
}

---@param run table
function P.watchCreation(run)
  P.clearTriggers()
  P.triggers[1] = tempRegexTrigger(prompt, function()
    if P.run ~= run or not P.isDev or not run.isCreating then return end
    local text = tostring(line or "")
    if deityMenu(run, text) then return end
    local lower = text:lower()
    for _, pair in ipairs(answers) do
      if lower:find(pair[1], 1, true) then send(pair[2]); return end
    end
    if text:find("First name ?", 1, true) then
      send(run.firstName)
    elseif text:find("Last name ?", 1, true) and not run.isLastSent then
      run.isLastSent = true
      send(run.lastName)
      finishIfReady(run)
    end
  end)
end
-- [PSEUDO] END PROGRAM
