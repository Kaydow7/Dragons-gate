-- ================================================================
-- Title: test_dgsell_0193.lua
-- Purpose: Replay test for DGSell 0.19.0 bag prices: bag appraisals kept with their contents, a bag's own price,
--          an item's price worked out from a bag, bag worth (exact / estimate), the 2-gold marks, the hidden
--          appraisal after a look at a shop, and "Your haggles here".
-- Author: Kaydow7
-- Notes: Usage: texlua tests/test_dgsell_0193.lua tests/mudlet_mock.lua src/manifest.lua
--        Game lines from Kaydow7's logs: "The merchant examines your <bag> and makes an initial offer of <money>.",
--        "Inside the <bag> you see ...". Prices are made up to keep the sums easy to follow.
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
local function find(part)
  for index, item in ipairs(DGSell.state.items) do if item.name:find(part, 1, true) then return index, item end end
end
local P = DGSell._p
local shop = "Academy Pawn"

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
Mock.lines("Items equipped:\n\nItems carried:\n\n  An open delicate leopardskin sack [5.0 lbs]\n  A closed darkened pouch [1.0 lbs]\n"
  .. "  An open baggy canvas pouch [0.5 lbs]\n\nYou have 40 silver pieces and 1 gold pieces.\n\nYour inventory totals 6.5 lbs.")
P.recordAppraisal("steel tipped leather torture whip", "1gp+99sp")
P.recordAppraisal("long bronze dagger", "36sp")

print("-- what a bag appraisal tells")
P.recordBagAppraisal("open baggy canvas pouch", "1sp", {})
check("empty bag: its own price", DGSell.state.bagOwn[shop]["baggy canvas pouch"] == 1)
P.recordBagAppraisal("open delicate leopardskin sack", "2gp", { "steel tipped leather torture whip" })
check("everything priced: own = offer - items (200 - 199)", DGSell.state.bagOwn[shop]["delicate leopardskin sack"] == 1)
local contents = { "steel tipped leather torture whip", "long bronze dagger", "long bronze dagger", "red apple" }
P.recordBagAppraisal("open delicate leopardskin sack", "2gp+76sp", contents)
check("one unpriced item: 276 - 1 - 199 - 72 = 4", P.priceHere("red apple") == 4, P.priceHere("red apple"))
check("shown as worked out from a bag", P.offerTag("red apple"):find("~4sp (from a bag)", 1, true) ~= nil, P.offerTag("red apple"))
P.recordAppraisal("red apple", "5sp")
check("a direct appraisal wins", P.priceHere("red apple") == 5)

print("-- a bag's worth here")
local _, sack = find("sack")
sack.contents = { { name = "a steel tipped leather torture whip" }, { name = "a long bronze dagger" },
  { name = "a long bronze dagger" }, { name = "a red apple" } }
local worth = P.bagWorth(sack)
check("same contents: the appraisal, exact", worth.isExact and worth.silver == 276 and worth.bagSilver == 1 and not worth.isGuess)
table.remove(sack.contents)
worth = P.bagWorth(sack)
check("contents changed: estimate = 1 + 199 + 72", not worth.isExact and worth.silver == 272, worth.silver)
local _, closedPouch = find("darkened")
P.recordBagAppraisal("closed darkened pouch", "1gp+86sp", nil)
worth = P.bagWorth(closedPouch)
check("not looked in: its appraisal", worth and worth.isUnlooked and worth.silver == 186)
check("open/closed share one record", P.bagKey("open darkened pouch") == P.bagKey("closed darkened pouch"))

print("-- the 2-gold marks")
check("2gp+76sp can haggle", P.haggleMark(276):find("can haggle", 1, true) ~= nil)
check("1gp+86sp is 14sp short", P.haggleMark(186):find("14sp short of haggling", 1, true) ~= nil)
check("14sp: no mark", P.haggleMark(14) == "")
check("short not claimed while items are unpriced", P.haggleMark(186, false) == "")

print("-- shown in the list")
Mock.echoed = {}
DGSell.render()
local shown = table.concat(Mock.echoed, "")
check("sack: estimate and can haggle", shown:find("here ~<white>2gp+72sp", 1, true) ~= nil and shown:find("can haggle", 1, true) ~= nil)
check("sack detail line", shown:find("estimate: bag 1sp + 3 items, all priced", 1, true) ~= nil)
check("pouch: appraised, 14sp short", shown:find("here <white>1gp+86sp", 1, true) ~= nil and shown:find("14sp short of haggling", 1, true) ~= nil)

print("-- saved and replayed on load")
DGSell.state.derivedPrices, DGSell.state.bagOwn = {}, {}
DGSell.state.appraisals[shop]["red apple"] = nil
local handle = io.open(Mock.home .. "/DGSell-data/appraisals.jsonl")
local body = handle:read("*a"); handle:close()
check("appraisals.jsonl keeps the contents", body:find('"bag": true', 1, true) ~= nil and body:find('"contents": [', 1, true) ~= nil, body:sub(1, 200))
P.loadAppraisals()
check("replayed in order; the latest sack appraisal wins (276 - 199 - 72 - 5 = 0)", DGSell.state.bagOwn[shop]["delicate leopardskin sack"] == 0)
check("apple: its direct offer back (5sp)", P.priceHere("red apple") == 5, P.priceHere("red apple"))

print("-- hidden appraisal after a look, in a known shop")
DGSell.state.isAppraiseBags = true
local before = #Mock.sent
local pouchIndex = find("baggy")
DGSell.state.inventoryReadAt, DGSell.state.isInventoryStale = os.time(), false
DGSell.lookInside(pouchIndex, false)
check("looks in", lastSent() == "l in pouch" or lastSent() == "l in 2 pouch", lastSent())
Mock.lines("Inside the open baggy canvas pouch you see a red apple.")
Mock.advance(1.5)
check("then appraises it, hidden", lastSent():find("^shop appraise ") ~= nil and Mock.echoFlags[#Mock.sent] == false, lastSent())
Mock.lines("The merchant examines your open baggy canvas pouch and makes an initial offer of 6sp.")
check("kept with its contents", DGSell.state.bagAppraisals[shop]["baggy canvas pouch"].offer == 6
  and DGSell.state.bagAppraisals[shop]["baggy canvas pouch"].contents[1] == "red apple")
check("and learns: 6 - 1 = 5 for the apple (matches)", DGSell.state.bagAppraise == false)
DGSell.state.isAppraiseBags = false
DGSell.lookInside(pouchIndex, false)
Mock.lines("Inside the open baggy canvas pouch you see a red apple.")
local sentNow = #Mock.sent
Mock.advance(1.5)
check("setting off: no appraisal", #Mock.sent == sentNow, lastSent())

print("-- this character's haggles here")
P.recordSale("2026-12-18 13:00", shop, "long bronze dagger", "2gp+75sp", "haggle", "dagger", { haggle = "won", offerSilver = 250 })
P.recordSale("2026-12-18 13:01", shop, "sack", "2gp+49sp", "haggle", "sack", { haggle = "failed", offerSilver = 276 })
check("summary", P.haggleSummaryHere() == "Your haggles here: 2 (1 won +10%, 1 failed -10%).", P.haggleSummaryHere())
P.loadHaggleStats()
check("read back from sales.jsonl", P.haggleSummaryHere() == "Your haggles here: 2 (1 won +10%, 1 failed -10%).", P.haggleSummaryHere())

print(string.format("\n%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
-- [PSEUDO] END PROGRAM
