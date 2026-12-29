-- ================================================================
-- Title: test_dgsell_0195.lua
-- Purpose: Replay test for DGSell 0.19.0 Open all with unlocking (Kaydow7, 2026-12-20: "it should open closed
--          items and unlock them if they don't work"): live, a locked bag is unlocked, then opened and looked in;
--          an unlock nobody answers stops further unlocks in that run; known-locked bags go straight to unlock.
-- Author: Kaydow7
-- Notes: Usage: texlua tests/test_dgsell_0195.lua tests/mudlet_mock.lua src/manifest.lua
--        Game lines from Kaydow7's logs: "It's locked.", "The locksmith accepts your 3sp, ... unlocks the closed
--        blood-stained gold box with a small 'click' sound.", "You open ...", "Inside ... you see ...".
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
local function lastSent() return Mock.sent[#Mock.sent] end
local function inventory(carried)
  Mock.lines("Items equipped:\n\nItems carried:\n\n" .. carried
    .. "\nYou have 418 silver pieces and 0 gold pieces.\n\nYour inventory totals 20.0 lbs.")
end
local function find(part)
  for index, item in ipairs(DGSell.state.items) do if item.name:find(part, 1, true) then return index, item end end
end

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
DGSell.state.isAppraiseBags = false
DGSell.handleCommand("live on")
inventory("  A closed blood-stained gold box [2.0 lbs]\n  A closed dull steelwood coffer [6.6 lbs]\n")

print("-- a locked bag is unlocked, then opened and looked in")
DGSell.handleCommand("open all")
check("opens the box", lastSent() == "open box", lastSent())
Mock.lines("It's locked.")
Mock.advance(2)
check("then unlocks it (no question)", lastSent() == "shop unlock box", lastSent())
Mock.lines("The locksmith accepts your 3sp, pulls out a set of expensive looking locksmithing tools and unlocks the closed blood-stained gold box with a small 'click' sound.  The item is then returned to you.")
Mock.advance(2)
check("then opens it again", lastSent() == "open box", lastSent())
Mock.lines("You open the blood-stained gold box.")
check("and looks inside", lastSent() == "l in box", lastSent())
Mock.lines("Inside the blood-stained gold box you see a rusty iron key.")
Mock.advance(3)
check("reads the inventory (names changed)", lastSent() == "inventory", lastSent())
inventory("  An open blood-stained gold box [2.0 lbs]\n  A closed dull steelwood coffer [6.6 lbs]\n")
check("then the coffer", lastSent() == "open coffer", lastSent())

print("-- an unlock nobody answers: no more unlocks this run")
Mock.lines("It's locked.")
Mock.advance(2)
check("tries to unlock the coffer", lastSent() == "shop unlock coffer", lastSent())
Mock.advance(20)
check("gives up and finishes", DGSell.state.openAll == false and DGSell.state.unlock == false, DGSell.state.message)
local message = tostring(DGSell.state.message)
check("summary: 1 opened, 1 unlocked, 1 still locked and why", message:find("Opened 1 bag (1 unlocked first).", 1, true)
  and message:find("1 still locked", 1, true) and message:find("didn't answer", 1, true), message)

print("-- a bag already known to be locked goes straight to unlock")
local _, coffer = find("coffer")
check("the coffer is marked locked", coffer.isLocked == true)
local beforeKnown = #Mock.sent
DGSell.handleCommand("open all")
Mock.advance(2)
check("unlock first, no open", #Mock.sent == beforeKnown + 1 and lastSent() == "shop unlock coffer",
  table.concat(Mock.sentSince(beforeKnown), " | "))
DGSell.stopOpenAll("test")
Mock.advance(20)

print("-- no silver or gold: no unlocking")
DGSell.state.money = { silver = 0, gold = 0 }
local before = #Mock.sent
DGSell.handleCommand("open all")
Mock.advance(3)
local isUnlockSent = false
for at = before + 1, #Mock.sent do if Mock.sent[at]:find("unlock", 1, true) then isUnlockSent = true end end
check("nothing sent to the locksmith", not isUnlockSent)
check("says why", tostring(DGSell.state.message):find("no silver or gold", 1, true), DGSell.state.message)

print(string.format("\n%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
-- [PSEUDO] END PROGRAM
