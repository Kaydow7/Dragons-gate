-- ================================================================
-- Title: test_dgsell_0194.lua
-- Purpose: Replay test for DGSell 0.19.0's not-a-bag list: things that open and close but hold nothing
--          (journal, book) are never treated as bags; dgsell notbag add / remove / list.
-- Author: Kaydow7
-- Notes: Usage: texlua tests/test_dgsell_0194.lua tests/mudlet_mock.lua src/manifest.lua
--        "open thick leather bound journal" is from Kaydow7's item list.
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
local function readAll(name)
  local handle = io.open(Mock.home .. "/DGSell-data/" .. name)
  local body = handle and handle:read("*a") or ""
  if handle then handle:close() end
  return body
end
local P = DGSell._p

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
check("first run: journal and book are listed", DGSell.state.notBags["journal"] and DGSell.state.notBags["book"])
check("saved in not-bags.json", readAll("not-bags.json"):find('"journal"', 1, true) ~= nil)
check("a journal is not a bag", not P.isContainerName("an open thick leather bound journal"))
check("closed too", not P.isContainerName("a closed thick leather bound journal"))
check("a sack still is", P.isContainerName("an open canvas sack"))
check("whole words only (notebook is not book)", P.isContainerName("an open notebook satchel"))

print("-- dgsell notbag add / list / remove")
DGSell.handleCommand("notbag add locket")
check("added a word", DGSell.state.notBags["locket"] == "added by you" and not P.isContainerName("a closed silver locket"))
DGSell.handleCommand("notbag add closed carved wooden puzzle box")
check("a full name covers just that item", not P.isContainerName("a closed carved wooden puzzle box")
  and P.isContainerName("a closed carved wooden box"))
DGSell.handleCommand("notbag")
local rows = P.notBagRows()
check("listed in order", rows[1].key == "book" and #rows == 4, #rows)
local lockIndex
for index, row in ipairs(rows) do if row.key == "locket" then lockIndex = index end end
DGSell.handleCommand("notbag remove " .. lockIndex)
check("removed", DGSell.state.notBags["locket"] == nil and P.isContainerName("a closed silver locket"))
DGSell.handleCommand("reload")
check("kept after reload", DGSell.state.notBags["carved wooden puzzle box"] ~= nil and DGSell.state.notBags["locket"] == nil)

print("-- no-sell: a one-word entry covers the whole word, even with a shorter learned keyword")
DGSell.handleCommand("nosell add scythe")
P.confirmKeyword("oak shafted bronze scythe", "scy", true, "test")
check("scythe covers the oak shafted bronze scythe (learned as scy)", P.personalNoSell("an oak shafted bronze scythe") ~= nil)
check("but not a word it only starts", P.personalNoSell("a scytheblade") == nil)

print("-- the list and Open all leave a journal alone")
DGSell.state.isAppraiseBags = false
Mock.lines("Items equipped:\n\nItems carried:\n\n  A closed thick leather bound journal [0.1 lbs]\n  A closed tiny pouch [0.2 lbs]\n"
  .. "\nYou have 40 silver pieces and 1 gold pieces.\n\nYour inventory totals 0.3 lbs.")
local before = #Mock.sent
DGSell.openAll()
Mock.advance(1.5)
local sentJournal = false
for at = before + 1, #Mock.sent do if Mock.sent[at]:find("journal", 1, true) then sentJournal = true end end
check("Open all opens the pouch", Mock.sent[#Mock.sent] == "open pouch", Mock.sent[#Mock.sent])
check("and never the journal", not sentJournal)
DGSell.stopOpenAll("test")

print(string.format("\n%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
-- [PSEUDO] END PROGRAM
