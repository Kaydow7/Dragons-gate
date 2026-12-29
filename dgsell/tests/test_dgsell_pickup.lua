-- ================================================================
-- Title: test_dgsell_pickup.lua
-- Purpose: Replay test for DGSell 0.14.0: your own "get" commands teach keywords; the two-line top bar.
-- Author: Kaydow7
-- Notes: Usage: texlua tests/test_dgsell_pickup.lua tests/mudlet_mock.lua src/manifest.lua
--        Game lines from Kaydow7's log (2026-12-07): "get 2 mouse" / "get mouse" -> "You pick up a dead grey mouse."
--        and "get dagger from chest" -> "You remove the short carbide dagger from your open handmade steelwood chest."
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
local function keywordFile() return Mock.dataText("keywords.json") end
local function keywordsOf(name) return Mock.joined(Mock.keywordRecord(name).keywords) end
--- You type a command: Mudlet sends it and raises sysDataSendRequest (the mock's send does both).
local function youType(command) send(command) end

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
Mock.lines("Items equipped:\n\n  A gold trimmed bronze shield [5.0 lbs] (shield arm)\n\nItems carried:\n\n"
  .. "  An open handmade steelwood chest [12.0 lbs]\n  A crisp red apple [0.1 lbs]\n"
  .. "\nYou have 10 silver pieces and 0 gold pieces.\n\nYour inventory totals 17.1 lbs.")

print("-- picking up off the ground")
youType("get 2 mouse")
Mock.lines("You pick up a dead grey mouse.")
check("'get 2 mouse' teaches: dead grey mouse answers to 'mouse'", keywordsOf("dead grey mouse") == "mouse", keywordFile())
check("and says where it came from", (Mock.keywordRecord("dead grey mouse").learned or {}).mouse
  and Mock.keywordRecord("dead grey mouse").learned.mouse.from == "your get", keywordFile())
youType("get mouse")
Mock.lines("You pick up a dead grey mouse.")
check("learning it again doesn't add it twice", keywordsOf("dead grey mouse") == "mouse", keywordFile())

print("-- a get that missed is not learned as the next item's word")
youType("get sword")
youType("get dag")
Mock.lines("You pick up a long bronze dagger.")
check("long bronze dagger answers to 'dag'", keywordsOf("long bronze dagger") == "dag", keywordFile())
check("'sword' learned for nothing", keywordFile():find("sword", 1, true) == nil, keywordFile())

print("-- taking something out of a bag")
youType("get carbide from chest")
Mock.lines("You remove the short carbide dagger from your open handmade steelwood chest.")
check("short carbide dagger answers to 'carbide'", keywordsOf("short carbide dagger") == "carbide", keywordFile())

print("-- things not learned")
youType("get all")
Mock.lines("You pick up a rusty iron key.")
check("'get all' teaches nothing", (Mock.keywordRecord("rusty iron key") or {}).keywords == nil, keywordFile())
youType("get coins")
Mock.lines("You pick up 23 silver coins.")
check("coins aren't added", keywordFile():find("silver coins", 1, true) == nil)
youType("get mouse")
Mock.lines("You pick up a long bronze dagger.")
check("a word that isn't in the name isn't learned ('mouse' for a dagger)", keywordsOf("long bronze dagger") == "dag", keywordFile())
youType("get dagger")
Mock.lines("You pick up a long bronze dagger.")
check("a longer form replaces the short one ('dag' -> 'dagger')", keywordsOf("long bronze dagger") == "dagger", keywordFile())
youType("get dag")
Mock.lines("You pick up a long bronze dagger.")
check("and a shorter form afterwards adds nothing", keywordsOf("long bronze dagger") == "dagger", keywordFile())
Mock.advance(20)
youType("get key")
Mock.advance(20)
Mock.lines("You pick up a rusty iron key.")
check("a get with no reply for 15+ seconds is forgotten", (Mock.keywordRecord("rusty iron key") or {}).keywords == nil, keywordFile())

print("-- the top bar")
local links = {}
function cechoLink(_, text, action, hint) links[#links + 1] = { text = text, action = action, hint = hint } end
local function linkWith(text)
  for _, entry in ipairs(links) do if string.find(entry.text, text, 1, true) then return entry end end
  return nil
end
DGSell.render()
check("no [Update] when no update is waiting", linkWith("[Update") == nil)
check("[Font Size: N v]", linkWith("[Font Size: ") ~= nil)
check("no [Drop] link with nothing ticked", linkWith("[Drop") == nil)
DGSell.toggle(2)
links = {}
DGSell.render()
check("[Drop 1] once something is ticked", linkWith("[Drop 1]") ~= nil)
local dropCount = 0
for _, entry in ipairs(links) do if string.find(entry.text, "[Drop", 1, true) then dropCount = dropCount + 1 end end
check("only one [Drop] button", dropCount == 1, dropCount)
DGSell.state.availableVersion = "9.9.9"
links = {}
DGSell.render()
local update = linkWith("[Update to 9.9.9]")
check("[Update to 9.9.9] in yellow when one is waiting", update ~= nil and string.find(update.text, "^<yellow>") ~= nil)

print(string.format("\n%d passed, %d failed", passes, failures))
-- [PSEUDO] END PROGRAM
