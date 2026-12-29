-- ================================================================
-- Title: test_dgsell_0191.lua
-- Purpose: Replay test for DGSell 0.19.0's other container commands: .getall / [Get all], .getcoin / [Get coins],
--          .strip / .search.
-- Author: Kaydow7
-- Notes: Usage: texlua tests/test_dgsell_0191.lua tests/mudlet_mock.lua src/manifest.lua
--        Game lines from Kaydow7's own logs: "You remove ... from your ...",
--        'I don't see any "coin" in there!', "You strip ... body.", "You find its ...", "[N sec. delay]",
--        'I see no "..." in the room!', "No room in your inventory for that!".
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
    .. "\nYou have 40 silver pieces and 1 gold pieces.\n\nYour inventory totals 20.0 lbs.")
end
local function find(part)
  for index, item in ipairs(DGSell.state.items) do if item.name:find(part, 1, true) then return index, item end end
end

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
DGSell.handleCommand("nosell add ring = gold signet ring")
inventory("  An open leather purse [0.5 lbs]\n  An open canvas sack [1.0 lbs]\n  A closed tiny pouch [0.2 lbs]\n")
local _, purse = find("purse")
local _, sack = find("sack")
purse.contents = { { name = "some silver coins" }, { name = "some gold coins" } }
sack.contents = { { name = "a dead grey mouse" }, { name = "a gold signet ring" } }
purse.isOpen, sack.isOpen = true, true

print("-- .getall <bag>")
check(".getall sack starts a get run", Mock.typeCommand(".getall sack") and DGSell.state.run and DGSell.state.run.kind == "get",
  DGSell.state.message)
check("the mouse is ticked, your no-sell ring isn't", sack.contents[1].isChecked == true and not sack.contents[2].isChecked)
DGSell.stop("test")
Mock.advance(5)
sack.contents[1].isChecked = false
check("an unknown word says so", (function() DGSell.getAllWord("crate"); return DGSell.state.run == false end)())

print("-- .getcoin")
local sentBefore = #Mock.sent
check(".getcoin runs", Mock.typeCommand(".getcoin") and DGSell.state.containerJob and DGSell.state.containerJob.kind == "coins")
check("first bag with coins", lastSent() == "get coin from purse", lastSent())
Mock.lines("You remove some silver coins from your leather purse.")
Mock.lines("[2 sec. delay]")
Mock.advance(1.5)
check("waits out the game's delay", lastSent() == "get coin from purse" and #Mock.sentSince(sentBefore) == 1, #Mock.sentSince(sentBefore))
Mock.advance(3)
check("then the next coins", #Mock.sentSince(sentBefore) == 2 and lastSent() == "get coin from purse", lastSent())
Mock.lines("You remove some gold coins from your leather purse.")
Mock.advance(2)
check("sack holds no coins: skipped; the pouch needs fresh numbers first", lastSent() == "inventory", lastSent())
inventory("  An open leather purse [0.5 lbs]\n  An open canvas sack [1.0 lbs]\n  A closed tiny pouch [0.2 lbs]\n")
check("closed pouch: opened first", lastSent() == "open pouch", lastSent())
Mock.lines("You open the tiny pouch.")
Mock.lines("Inside the tiny pouch you see some copper coins.")
Mock.advance(3)
check("then coins from the pouch", lastSent() == "get coin from pouch", lastSent())
Mock.lines('I don\'t see any "coin" in there!')
Mock.advance(2)
check("done, with a summary", DGSell.state.containerJob == false
  and tostring(DGSell.state.message):find("took coins 2 times from 1 bag", 1, true), DGSell.state.message)
check("inventory to be re-read (money changed)", DGSell.state.isInventoryStale == true)

print("-- .strip <target>")
Mock.advance(30)
sentBefore = #Mock.sent
check(".search corpse strips it", Mock.typeCommand(".search corpse") and lastSent() == "strip corpse", lastSent())
Mock.lines("You strip the orc's body.")
Mock.lines("You find its rusty iron key.")
Mock.lines("You find its long bronze dagger.")
Mock.lines("[3 sec. delay]")
Mock.advance(2)
check("waits for the strip's delay", lastSent() == "strip corpse", lastSent())
Mock.advance(4)
check("then picks up the first thing", lastSent() == "get key", lastSent())
Mock.lines("You pick up a rusty iron key.")
Mock.advance(2)
check("the word is learned from the strip", (Mock.keywordRecord("rusty iron key").learned or {}).key
  and Mock.keywordRecord("rusty iron key").learned.key.from == "strip", Mock.dataText("keywords.json"))
check("next item", lastSent() == "get dagger", lastSent())
Mock.lines('I see no "dagger" in the room!')
Mock.advance(2)
local _ = nil
for _ = 1, 8 do
  if DGSell.state.containerJob then
    Mock.lines('I see no "' .. tostring(lastSent()):match("^get (.+)$") .. '" in the room!')
    Mock.advance(2)
  end
end
check("gives up on it after its words run out", DGSell.state.containerJob == false
  and tostring(DGSell.state.message):find("picked up 1 of 2", 1, true), DGSell.state.message)

print("-- strip: full inventory stops it")
DGSell.strip("corpse")
Mock.lines("You strip the orc's body.")
Mock.lines("You find its crisp red apple.")
Mock.lines("[1 sec. delay]")
Mock.advance(2)
Mock.lines("No room in your inventory for that!")
check("stops, says why", DGSell.state.containerJob == false
  and tostring(DGSell.state.message):find("inventory is full", 1, true), DGSell.state.message)

print("-- dgsell stop stops a job")
DGSell.getCoins()
Mock.advance(3)
DGSell.handleCommand("stop")
check("stopped", DGSell.state.containerJob == false)

print(string.format("%d passed, %d failed", passes, failures))
-- [PSEUDO] END PROGRAM
