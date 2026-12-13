-- ================================================================
-- Title: test_dgsell_money.lua
-- Purpose: Replay test for DGSell 0.15.1: money from one character isn't shown for the next.
-- Author: Claude (for Kaydow7), Dragon's Gate Mudlet project
-- Notes: Usage: texlua tests/test_dgsell_money.lua tests/mudlet_mock.lua src/manifest.lua
--        Sample inventories cover the same items, first with money, then without.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
dofile(arg[1])
Mock.loadScript(arg[2])
Mock.onLine = function(text) Mock.fireLineTriggers(text) end
local failures, passes = 0, 0
local function check(label, condition, detail)
  if condition then passes = passes + 1; print("PASS  " .. label)
  else failures = failures + 1; print("FAIL  " .. label .. (detail ~= nil and ("  -> " .. tostring(detail)) or "")) end
end
local function drawnText()
  local mark = #Mock.echoed
  DGSell.render()
  return Mock.echoSince(mark)
end

local items = [[Items equipped:

  A plain walking stick [1.2 lb] (right hand)
  A small wooden cup [0.4 lbs] (left hand)
  A simple cloth cap [0.5 lbs] (on head)
  A simple cotton cloak [1.1 lb] (over shoulders)
  A small glass stud [0.1 lbs] (in left ear)
  A pair of plain cotton pants [0.5 lbs] (legs (pants))
  A simple cotton belt [0.1 lbs] (on belt)
  A plain cotton sash [0.2 lbs] (on belt)

Items carried:

  A light brass chainmail [20.6 lbs]
  An open large leather backpack [33.3 lbs]
  A small linen pouch [0.5 lbs]
  A wooden torch [1.0 lb]
  A small loaf of bread [0.2 lbs]
]]

DGSell.handleCommand("")
Mock.lines(items .. [[
You have 25 silver pieces and 2 gold pieces.
You are carrying a total net worth of 225 silver.

Your inventory totals 60.6 lbs.]])
check("8 worn, 5 carried (\"lb\" and \"(legs (pants))\" read)", #DGSell.state.equipped == 8 and #DGSell.state.items == 5,
  #DGSell.state.equipped .. " / " .. #DGSell.state.items)
check("money read", DGSell.state.money and DGSell.state.money.silver == 25 and DGSell.state.money.gold == 2
  and DGSell.state.money.worth == 225)
check("money shown", drawnText():find("You have 25 silver pieces and 2 gold pieces.", 1, true) ~= nil)

print("-- the other character: no money line")
Mock.lines(items .. [[
Your inventory totals 59.7 lbs.]])
check("no money now", DGSell.state.money == false, DGSell.state.money)
local shown = drawnText()
check("no money shown", not shown:find("silver piece", 1, true) and not shown:find("net worth", 1, true), shown)
check("weight updated", tonumber(DGSell.state.totalLbs) == 59.7, DGSell.state.totalLbs)

print(string.format("\n%d passed, %d failed", passes, failures))
-- [PSEUDO] END PROGRAM
