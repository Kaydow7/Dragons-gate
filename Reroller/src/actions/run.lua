-- ================================================================
-- Title: Reroller / actions/run
-- Purpose: Validate the form and issue one reroll per complete result.
-- Author: Kaydow7
-- Notes: Mudlet, Lua 5.1. Load in manifest order.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local P = Reroller._p
---@param reason string
---@param isQuiet boolean
function P.stop(reason, isQuiet)
  local run = P.run
  P.run = nil
  if run and run.timer then killTimer(run.timer) end
  P.clearTriggers()
  P.status = reason or "Stopped"
  P.refresh()
  if not isQuiet then P.message(P.status) end
end

---@param run table
---@param stats table
function P.checkRoll(run, stats)
  if P.run ~= run or run.isCreating then return end
  for i, minimum in ipairs(run.targets) do
    if P.rank[stats[i]] < minimum then
      -- [PSEUDO] Nothing is queued ahead of a confirmed result.
      send("reroll")
      return
    end
  end
  P.clearTriggers()
  local report = {}
  for i, rating in ipairs(stats) do report[i] = P.stats[i] .. " " .. rating end
  P.message("Matched all minimums. " .. table.concat(report, ", "))
  if type(playSoundFile) == "function" and type(getOS) == "function"
      and tostring(getOS()):lower():find("mac", 1, true) then
    pcall(playSoundFile, {name="/System/Library/Sounds/Glass.aiff", volume=80})
  end
  if not run.deity or not P.isDev then return P.stop("Matched") end
  run.isCreating = true
  P.status = "Continuing"
  P.refresh()
  run.timer = tempTimer(0.5, function()
    -- [PSEUDO] An old timer must never resume a cancelled or reloaded run.
    if P.run ~= run or not P.isDev then return end
    run.timer = nil
    P.watchCreation(run)
    send("done")
  end)
end

---@param values table|nil
function P.start(values)
  if P.run or P.isUpdating then return P.message("Busy. Use /rr stop first.") end
  local run = {targets={}}
  values = values or P.readStats()
  if #values ~= #P.stats then return P.message("Enter all 11 minimums, each from 1 to 9.") end
  for i, key in ipairs(P.stats) do
    local value = P.trim(values[i])
    if not value:match("^[1-9]$") then return P.message(key .. " requires one digit from 1 to 9.") end
    run.targets[i] = tonumber(value)
  end
  if P.isDev and P.isContinue then
    if not P.deities[P.deity] then return P.message("Select a deity first.") end
    run.deity = P.deity
    run.firstName, run.lastName = P.readName(1), P.readName(2)
    if run.firstName == "" or run.lastName == "" or
       (run.firstName .. run.lastName):find("[%c]") then
      return P.message("Enter both names on single lines.")
    end
  end
  P.setStats(run.targets)
  P.run, P.status = run, "Rolling"
  P.watchStats(run)
  P.refresh()
  send("reroll")
end
-- [PSEUDO] END PROGRAM
