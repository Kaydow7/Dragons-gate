-- ================================================================
-- Title: test_dgsell_askonce.lua
-- Purpose: Replay test: a keyword you give with "dgsell keyword" is used for every look-alike in the same run.
-- Author: Claude (for Kaydow7), Dragon's Gate Mudlet project
-- Notes: Usage: texlua tests/test_dgsell_askonce.lua tests/mudlet_mock.lua src/manifest.lua
--        From Kaydow7's log (2026-12-06): two short carbide daggers in a chest, every guess turned down earlier.
--        DGSell asked for the keyword, sold the first dagger with it, then asked again for the second.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
dofile(arg[1])
-- [PSEUDO] A keyword list where "dagger" was turned down for this item before the run
os.execute("mkdir -p " .. Mock.home .. "/DGSell-data")
local keywordFile = io.open(Mock.home .. "/DGSell-data/keywords.txt", "w")
keywordFile:write("not | short carbide dagger | dagger, carbide, short\n")
keywordFile:close()
Mock.loadScript(arg[2])
Mock.onLine = function(text) Mock.fireLineTriggers(text) end
local failures, passes = 0, 0
local function check(label, condition, detail)
  if condition then passes = passes + 1; print("PASS  " .. label)
  else failures = failures + 1; print("FAIL  " .. label .. (detail ~= nil and ("  -> " .. tostring(detail)) or "")) end
end
local function lastSent() return Mock.sent[#Mock.sent] end
local function settle() Mock.advance(0.5) end
local function gap() Mock.advance(1.5) end
local function asks() return DGSell.state.keywordAsk and DGSell.state.keywordAsk.name or nil end

local function inventory(extraCarried)
  local rows = { "  An open handmade steelwood chest [12.0 lbs]" }
  for _, row in ipairs(extraCarried or {}) do rows[#rows + 1] = row end
  Mock.lines("Items equipped:\n\n  A gold trimmed bronze shield [5.0 lbs] (shield arm)\n\nItems carried:\n\n"
    .. table.concat(rows, "\n") .. "\n\nYou have 10 silver pieces and 0 gold pieces.\n\nYour inventory totals 30.0 lbs.")
end

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
inventory()
DGSell.handleCommand("live on")
check("every guess starts turned down", DGSell.state.keywords.nots["short carbide dagger"] ~= nil)

print("-- look inside the chest and tick both daggers")
local chestIndex = 1
DGSell.toggleOpen(chestIndex)
gap()
Mock.lines("Inside the open handmade steelwood chest you see a short carbide dagger and a short carbide dagger.")
gap()
local chest = DGSell.state.items[chestIndex]
check("two daggers inside", chest.contents and #chest.contents == 2, chest.contents and #chest.contents)
DGSell.toggleChild(chestIndex, 1)
DGSell.toggleChild(chestIndex, 2)
DGSell.askConfirm("haggle")
DGSell.startRun()
gap()
check("asks for the first dagger's keyword", asks() == "a short carbide dagger", asks())

print("-- you answer 'dagger'; the first dagger sells")
DGSell.handleCommand("keyword dagger")
gap()
check("gets it with 'dagger'", lastSent() == "get dagger from chest", lastSent())
Mock.lines("You remove the short carbide dagger from your open handmade steelwood chest.")
settle(); gap()
check("re-reads the inventory", lastSent() == "inventory", lastSent())
inventory({ "  A short carbide dagger [0.5 lbs]" })
gap()
check("haggles it as 'dagger'", lastSent() == "shop haggle sell dagger confirm", lastSent())
Mock.lines("You step forward and speak with the proprietor...")
Mock.lines("After an unsuccessful bargaining session, the merchant hands you 43sp for the short carbide dagger.")
Mock.lines("[8 sec. delay]")
settle(); Mock.advance(9); gap()

print("-- the second dagger uses the word you gave, without asking")
check("doesn't ask again", asks() == nil, asks())
check("gets the second one with 'dagger'", lastSent() == "get dagger from chest", lastSent())
local record = Mock.keywordRecord("short carbide dagger")
check("keywords.json: short carbide dagger answers to 'dagger'", Mock.joined(record.keywords) == "dagger", Mock.dataText("keywords.json"))
check("and no longer turns 'dagger' down", Mock.joined(record.turnedDown) == "carbide, short", Mock.dataText("keywords.json"))
check("the old keywords.txt was converted and kept", Mock.dataText("keywords.txt"):find("not | short carbide dagger", 1, true) ~= nil)

print(string.format("\n%d passed, %d failed", passes, failures))
-- [PSEUDO] END PROGRAM
