-- ================================================================
-- Title: test_dgsell_0196.lua
-- Purpose: Replay test for DGSell 0.19.0: "Sorry, we don't buy or repair that type of item." (Kaydow7's log,
--          2026-12-28) is a refusal: the run goes straight on to the next item and doesn't put the item back.
-- Author: Kaydow7
-- Notes: Usage: texlua tests/test_dgsell_0196.lua tests/mudlet_mock.lua src/manifest.lua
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
local function settle() Mock.advance(0.5) end
local function gap() Mock.advance(1.5) end
local function inventory(rows)
  Mock.lines("Items equipped:\n\nItems carried:\n\n  An open canvas sack [1.0 lbs]\n" .. rows
    .. "\nYou have 10 silver pieces and 0 gold pieces.\n\nYour inventory totals 9.0 lbs.")
end
local function find(part)
  for index, item in ipairs(DGSell.state.items) do if item.name:find(part, 1, true) then return index, item end end
end

check("the line is a refusal", DGSell.classifyReply("Sorry, we don't buy or repair that type of item.") == "refusedKeep")

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
DGSell.state.isAppraiseBags = false
DGSell.handleCommand("live on")
inventory("  A long bronze dagger [0.2 lbs]\n")
local _, sack = find("sack")
sack.contents = { { name = "a loaf of bread" } }
sack.isOpen = true

print("-- a carried item, then one from a bag")
DGSell.toggle((find("dagger")))
sack.contents[1].isChecked = true
DGSell.askConfirm("haggle"); DGSell.startRun()
check("haggles the dagger first", lastSent() == "shop haggle sell dagger confirm", lastSent())
Mock.lines("You step forward and speak with the proprietor...")
Mock.lines("Sorry, we don't buy or repair that type of item.")
settle(); gap()
local _, dagger = find("dagger")
check("no stop; on to the bread", DGSell.state.run and lastSent() == "get bread from sack", lastSent())
check("dagger: refused here, unticked", dagger.result:find("doesn't buy that type of item", 1, true) and not dagger.isChecked, dagger.result)
Mock.lines("You remove the loaf of bread from your open canvas sack.")
settle(); gap()
inventory("  A long bronze dagger [0.2 lbs]\n  A loaf of bread [0.5 lbs]\n")
gap()
check("haggles the bread", lastSent() == "shop haggle sell bread confirm", lastSent())
local before = #Mock.sent
Mock.lines("You step forward and speak with the proprietor...")
Mock.lines("Sorry, we don't buy or repair that type of item.")
settle(); gap(); gap()
local isPutBack = false
for at = before + 1, #Mock.sent do if Mock.sent[at]:find("^put ") then isPutBack = true end end
check("the bread is NOT put back", not isPutBack, table.concat(Mock.sentSince(before), " | "))
check("run finished normally", DGSell.state.run == false, DGSell.state.message)
check("remembered as refused at this shop", DGSell.state.refusals["Academy Pawn"]["loaf of bread"] ~= nil)

print(string.format("\n%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
-- [PSEUDO] END PROGRAM
