-- ================================================================
-- Title: test_dgsell_0197.lua
-- Purpose: Replay test for DGSell 0.19.0 (Kaydow7, 2026-12-29): a container's keyword is always its container
--          word ("box" for "polished gold box"), never turned down; the word you type is tried first; no hidden
--          bag appraisal after the look that follows an unlock; the shop's greeting is part of a hidden appraisal.
-- Author: Kaydow7
-- Notes: Usage: texlua tests/test_dgsell_0197.lua tests/mudlet_mock.lua src/manifest.lua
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
local P = DGSell._p

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")

print("-- the container word")
check("box for polished gold box", P.containerNoun("a polished gold box") == "box")
check("also without open/closed (as listed inside a bag)", P.keywordCandidates("a polished gold box")[1] == "box")
check("carry-all", P.containerNoun("a closed multicolored patched cotton carry-all") == "carry-all")
check("not for a dagger", P.containerNoun("a long bronze dagger") == nil)
P.confirmKeyword("polished gold box", "gold", true, "you typed it")
P.rejectKeyword("polished gold box", "box")
check("box is never turned down", not P.isRejected("polished gold box", "box"))
local candidates = P.keywordCandidates("a polished gold box")
check("box first, then the word you gave", candidates[1] == "box" and candidates[2] == "gold", table.concat(candidates, ","))
check("the word you type goes first", P.withWordFirst(candidates, "gold")[1] == "gold")

print("-- no hidden appraisal after an unlock's look")
DGSell.state.knownShops["Academy Pawn"] = true
DGSell.state.isAppraiseBags = true
DGSell.handleCommand("live on")
Mock.lines("Items equipped:\n\nItems carried:\n\n  A closed polished gold box [2.0 lbs]\n\nYou have 418 silver pieces and 0 gold pieces.\n\nYour inventory totals 2.0 lbs.")
DGSell.state.items[1].isLocked = true
DGSell.askUnlock(1)
check("unlocks", lastSent() == "shop unlock box", lastSent())
Mock.lines("The locksmith accepts your 3sp, pulls out a set of expensive looking locksmithing tools and unlocks the closed polished gold box with a small 'click' sound.  The item is then returned to you.")
Mock.advance(2)
check("opens it", lastSent() == "open box", lastSent())
Mock.lines("You open the polished gold box.")
Mock.lines("Inside the polished gold box you see a rusty iron key.")
local before = #Mock.sent
Mock.advance(3)
local isAppraised = false
for at = before + 1, #Mock.sent do if Mock.sent[at]:find("appraise", 1, true) then isAppraised = true end end
check("no shop appraise after it", not isAppraised, table.concat(Mock.sentSince(before), " | "))

print("-- the greeting belongs to a hidden appraisal")
DGSell.state.bagAppraise = { name = "an open polished gold box", timerId = false }
check("greeting taken (hidden)", P.onBagAppraiseLine("You step forward and speak with the proprietor...") == true)
DGSell.state.bagAppraise = false

print(string.format("\n%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
-- [PSEUDO] END PROGRAM
