-- ================================================================
-- Title: test_dgsell_0190.lua
-- Purpose: Replay test for DGSell 0.19.0: the item book (inventory, bag look, look at, appraisal), Open all,
--          the hidden open + look of a bag you pick up, the unlock money check and the .open alias.
-- Author: Kaydow7
-- Notes: Usage: texlua tests/test_dgsell_0190.lua tests/mudlet_mock.lua src/manifest.lua
--        Game lines from Kaydow7's own logs ("You open ...", "It's locked.").
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
dofile(arg[1])
Mock.loadScript(arg[2])
Mock.onLine = function(text) Mock.fireLineTriggers(text) end
-- [PSEUDO] Open all on its own here; the hidden bag appraisals after a look are tested in test_dgsell_0193.lua
DGSell.state.isAppraiseBags = false
local failures, passes = 0, 0
local function check(label, condition, detail)
  if condition then passes = passes + 1; print("PASS  " .. label)
  else failures = failures + 1; print("FAIL  " .. label .. (detail ~= nil and ("  -> " .. tostring(detail)) or "")) end
end
local function lastSent() return Mock.sent[#Mock.sent] end
local P = DGSell._p
local today = os.date("%Y-%m-%d")
local function record(name) return Mock.keywordRecord(name) or {} end
local function inventory(carried)
  Mock.lines("Items equipped:\n\n  A gold trimmed bronze shield [5.0 lbs] (shield arm)\n\nItems carried:\n\n" .. carried
    .. "\nYou have 40 silver pieces and 1 gold pieces.\n\nYour inventory totals 20.0 lbs.")
end

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
local carried = "  A closed canvas sack [1.0 lbs]\n  A closed blood-stained gold box [2.0 lbs]\n  A long bronze dagger [0.2 lbs]\n"
inventory(carried)

print("-- item book: the inventory")
check("dagger: first and last seen today, 1 day", record("long bronze dagger").firstSeen == today
  and record("long bronze dagger").lastSeen == today and record("long bronze dagger").daysSeen == 1, Mock.dataText("keywords.json"))
check("worn items too", record("gold trimmed bronze shield").daysSeen == 1)
inventory(carried)
check("reading it again the same day adds nothing", record("long bronze dagger").daysSeen == 1)

print("-- item book: look at")
send("l at 2 dagger")
Mock.lines("It looks like a long bronze dagger.")
Mock.lines("It is a one-handed sharp weapon")
check("the word you looked with is learned", Mock.joined(record("long bronze dagger").keywords) == "dagger"
  and record("long bronze dagger").learned.dagger.from == "your look", Mock.dataText("keywords.json"))
check("the kind is kept (period or not)", record("long bronze dagger").kind == "one-handed sharp weapon")
send("l at blade")
Mock.lines("It looks like a two-handed sword.")
check("a word that doesn't start the name teaches nothing", record("two-handed sword").keywords == nil)

print("-- item book: appraisals")
P.recordAppraisal("a long bronze dagger", "36sp")
P.recordAppraisal("a long bronze dagger", "40sp")
local price = (record("long bronze dagger").prices or {})["Academy Pawn"] or {}
check("first and latest offer kept per shop", price.first == "36sp" and price.last == "40sp" and price.firstOn == today,
  Mock.dataText("keywords.json"))

print("-- Open all")
DGSell.handleCommand("open all")
check("opens the first closed bag", lastSent() == "open sack", lastSent())
Mock.lines("You open the canvas sack.")
check("then looks inside", lastSent() == "l in sack", lastSent())
Mock.lines("Inside the canvas sack you see a dead grey mouse.")
check("what's inside goes in the item book", record("dead grey mouse").daysSeen == 1)
Mock.advance(3)
check("reads the inventory again (the sack's name changed)", lastSent() == "inventory", lastSent())
inventory("  An open canvas sack [1.0 lbs]\n  A closed blood-stained gold box [2.0 lbs]\n  A long bronze dagger [0.2 lbs]\n")
check("then the next closed bag", lastSent() == "open box", lastSent())
local sentBefore = #Mock.sent
Mock.lines("It's locked.")
Mock.advance(3)
check("dry-run: a locked bag is left alone, nothing paid", #Mock.sentSince(sentBefore) == 0, table.concat(Mock.sentSince(sentBefore), " | "))
check("done, with a summary", DGSell.state.openAll == false and tostring(DGSell.state.message):find("Opened 1 bag.", 1, true)
  and tostring(DGSell.state.message):find("1 still locked", 1, true)
  and tostring(DGSell.state.message):find("not unlocked here: dry-run", 1, true), DGSell.state.message)

print("-- unlock: money check")
local boxIndex
for index, item in ipairs(DGSell.state.items) do if item.name:find("gold box") then boxIndex = index end end
DGSell.config.isLive = true
DGSell.state.money = false
DGSell.state.unlockAsk = { name = DGSell.state.items[boxIndex].name }
sentBefore = #Mock.sent
DGSell.unlock()
check("no silver or gold: says so, sends nothing", #Mock.sentSince(sentBefore) == 0
  and tostring(DGSell.state.message):find("no silver or gold", 1, true), DGSell.state.message)
DGSell.state.money = { silver = 40, gold = 1 }
DGSell.state.unlockAsk = { name = DGSell.state.items[boxIndex].name }
DGSell.unlock()
check("with money: sends the unlock", lastSent() == "shop unlock box", lastSent())
DGSell.stop("test")
DGSell.state.unlock = false
DGSell.config.isLive = false

print("-- picking up a bag")
Mock.advance(30)
sentBefore = #Mock.sent
Mock.lines("You pick up a closed leather satchel.")
Mock.advance(2)
check("reads the inventory to number it", lastSent() == "inventory", lastSent())
inventory("  An open canvas sack [1.0 lbs]\n  A closed blood-stained gold box [2.0 lbs]\n  A long bronze dagger [0.2 lbs]\n"
  .. "  A closed leather satchel [1.0 lbs]\n")
check("opens it", lastSent() == "open satchel", lastSent())
Mock.lines("You open the leather satchel.")
Mock.lines("Inside the leather satchel you see a rusty iron key.")
local satchel
for _, item in ipairs(DGSell.state.items) do if item.name:find("satchel") then satchel = item end end
check("the list knows what's inside", satchel and satchel.contents and satchel.contents[1]
  and satchel.contents[1].name:find("rusty iron key", 1, true), satchel and satchel.contents and #satchel.contents)
Mock.advance(3)
DGSell.state.isLookPickups = false
sentBefore = #Mock.sent
Mock.lines("You pick up a closed wooden crate.")
Mock.advance(3)
check("setting off: nothing sent", #Mock.sentSince(sentBefore) == 0, table.concat(Mock.sentSince(sentBefore), " | "))
P.saveSettings()
check("setting saved as lookPickups", Mock.data("settings.json").lookPickups == false)
DGSell.state.isLookPickups = true

print("-- .open alias")
check(".open runs Open all", Mock.typeCommand(".open") and (DGSell.state.openAll ~= false or lastSent() == "inventory"))
DGSell.stopOpenAll("test")
Mock.packages[1] = "containers"
P.registerContainerAliases()
local count = 0
for _ in pairs(Mock.aliases) do count = count + 1 end
check("older containers package installed: DGSell leaves .open to it", count == 0)

print(string.format("%d passed, %d failed", passes, failures))
-- [PSEUDO] END PROGRAM
