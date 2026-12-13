-- DGSell 0.8.0 fresh start: empty keyword list, only "backpack" excluded, getDB not loaded.
-- Guessing, the "shop appraise" check, learning from what the merchant names, and the bag flow.
dofile(arg[1])
Mock.loadScript(arg[2])
Mock.onLine = function(text) Mock.fireLineTriggers(text) end

local failures, passes = 0, 0
local function check(label, condition, detail)
  if condition then passes = passes + 1; print("PASS  " .. label)
  else failures = failures + 1; print("FAIL  " .. label .. (detail ~= nil and ("  -> " .. tostring(detail)) or "")) end
end
local function lastSent() return Mock.sent[#Mock.sent] end
local function itemIndex(name)
  for index, item in ipairs(DGSell.state.items) do if item.name == name then return index end end
end
local function settle() Mock.advance(0.5) end
local function gap() Mock.advance(1.5) end
local function readAll(name)
  local handle = io.open(Mock.home .. "/DGSell-data/" .. name)
  local body = handle and handle:read("*a") or ""
  if handle then handle:close() end
  return body
end
local function sentSince(mark) return table.concat(Mock.sentSince(mark), " / ") end

local equipped = [[
Items equipped:

  A gold trimmed bronze shield [5.0 lbs] (shield arm)
  A glossy finished copper close-faced helm [0.5 lbs] (on head)

Items carried:

]]
local footer = "\nYou have 150 silver pieces and 0 gold pieces.\n\nYour inventory totals 99.0 lbs.\n"
local function inventory(carried) Mock.lines(equipped .. carried .. footer) end

print("-- fresh start")
check("getDB is not loaded", MudletProject == nil)
check("no keyword list yet", readAll("keywords.json") == "")
local noSellItems = Mock.data("no-sell.json").items or {}
local noSellCount = 0
for _ in pairs(noSellItems) do noSellCount = noSellCount + 1 end
check("only 'backpack' is excluded", noSellCount == 1 and tostring(noSellItems.backpack):find("default", 1, true) ~= nil,
  readAll("no-sell.json"))
Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
DGSell.handleCommand("bags on")
inventory("  An open large leather backpack [55.5 lbs]\n")
DGSell.toggle(1)
check("the backpack can't be ticked", not DGSell.state.items[1].isChecked)
DGSell.handleCommand("bags off")

print("-- guessing order")
inventory("  A large barrel of water [9.0 lbs]\n  An emerald owl figurine [0.2 lbs]\n")
DGSell.toggle(1); DGSell.toggle(2)
DGSell.askConfirm("sell"); DGSell.startRun(); Mock.advance(1); Mock.advance(1)
check("'barrel of water' guesses a noun (0.16.0: the last noun first)", DGSell.state.items[1].result == "dry-run")
local dryLines = Mock.echoSince(0)
check("dry run shows 'shop sell water confirm'", dryLines:find("shop sell water confirm", 1, true) ~= nil)
check("dry run shows 'shop sell figurine confirm'", dryLines:find("shop sell figurine confirm", 1, true) ~= nil)
DGSell.checkAll(false)

print("-- a guess no other item shares is sold straight away")
DGSell.handleCommand("live on")
inventory("  A jagged quartz rock [0.2 lbs]\n")
DGSell.toggle(1)
DGSell.askConfirm("sell"); DGSell.startRun()
check("sends 'shop sell rock confirm' with no check", lastSent() == "shop sell rock confirm", lastSent())
Mock.lines("The merchant hands you 2sp for the jagged quartz rock.")
settle(); gap()
check("rock sold; no keyword stored (the guess worked)", Mock.keywordRecord("jagged quartz rock").keywords == nil, readAll("keywords.json"))

print("-- parrying dagger listed first, long bronze dagger second, both ticked")
local daggers = "  A simple wooden parrying dagger [0.3 lbs]\n  A long bronze dagger [0.2 lbs]\n"
inventory(daggers)
DGSell.checkAll(false); DGSell.toggle(1); DGSell.toggle(2)
local mark = #Mock.sent
DGSell.askConfirm("haggle"); DGSell.startRun()
check("long dagger first: checks '2 dagger' with appraise (could be either dagger)", lastSent() == "shop appraise 2 dagger", lastSent())
Mock.lines("I don't see what you are referring to.")
settle(); gap()
check("numbered miss -> checks plain 'dagger'", lastSent() == "shop appraise dagger", lastSent())
Mock.lines("The merchant examines your long bronze dagger and makes an initial offer of 5sp.")
settle(); gap()
check("merchant named the long dagger -> sells 'dagger'", lastSent() == "shop haggle sell dagger confirm", lastSent())
check("learned: parrying dagger does NOT answer to 'dagger'",
  Mock.joined(Mock.keywordRecord("simple wooden parrying dagger").turnedDown) == "dagger", readAll("keywords.json"))
Mock.lines("After a successful bargaining session, the merchant hands you 6sp for the long bronze dagger.")
settle(); gap()
check("parrying dagger: no noun left ('parrying', 'wooden' describe it) -> asks you",
  DGSell.state.keywordAsk and DGSell.state.keywordAsk.name == "A simple wooden parrying dagger", sentSince(mark))
DGSell.handleCommand("keyword parrying")
gap()
check("your word is used: sells as 'parrying'", lastSent() == "shop haggle sell parrying confirm", sentSince(mark))
Mock.lines("After an unsuccessful bargaining session, the merchant hands you 1sp for the simple wooden parrying dagger.")
settle(); gap()
local parrying = Mock.keywordRecord("simple wooden parrying dagger")
check("learned: parrying dagger -> parrying, from you", Mock.joined(parrying.keywords) == "parrying"
  and parrying.learned and parrying.learned.parrying and parrying.learned.parrying.from == "you typed it", readAll("keywords.json"))
check("both sold, run done", DGSell.state.run == false and DGSell.state.message:find("2 sold", 1, true) ~= nil, DGSell.state.message)
local sales = Mock.dataLines("sales.jsonl")
local function hasSale(item, paid, silver, mode, keyword)
  for _, sale in ipairs(sales) do
    if sale.item == item and sale.paid == paid and sale.silver == silver and sale.mode == mode and sale.keyword == keyword then return true end
  end
  return false
end
check("sales.jsonl has both with silver", hasSale("long bronze dagger", "6sp", 6, "haggle", "dagger")
  and hasSale("simple wooden parrying dagger", "1sp", 1, "haggle", "parrying"), readAll("sales.jsonl"))
local offers = Mock.dataLines("appraisals.jsonl")
check("an appraisal was saved along the way", offers[1] and offers[1].item == "long bronze dagger" and offers[1].offer == "5sp",
  readAll("appraisals.jsonl"))

print("-- next time: known keywords, no checks needed")
DGSell.handleCommand("reload")
inventory(daggers)
DGSell.checkAll(false); DGSell.toggle(2)
DGSell.askConfirm("sell"); DGSell.startRun()
check("long dagger sells as plain 'dagger' at once (parrying is known not to be one)", lastSent() == "shop sell dagger confirm", lastSent())
DGSell.stop("test")

print("-- other order: long dagger listed first, sell only the parrying dagger (new character, fresh list)")
DGSell.handleCommand("reset keywords")
inventory("  A long bronze dagger [0.2 lbs]\n  A simple wooden parrying dagger [0.3 lbs]\n")
DGSell.checkAll(false); DGSell.toggle(2)
mark = #Mock.sent
DGSell.askConfirm("sell"); DGSell.startRun()
check("checks '2 dagger'", lastSent() == "shop appraise 2 dagger", lastSent())
Mock.lines("I don't see what you are referring to.")
settle(); gap()
Mock.lines("The merchant examines your long bronze dagger and makes an initial offer of 5sp.")
settle(); gap()
check("'2 dagger' missed and 'dagger' is the long one -> no noun left, asks you",
  DGSell.state.keywordAsk and DGSell.state.keywordAsk.name == "A simple wooden parrying dagger", sentSince(mark))
DGSell.handleCommand("keyword parrying")
gap()
check("then sells it as 'parrying'", lastSent() == "shop sell parrying confirm", sentSince(mark))
check("the long dagger was never sold", not sentSince(mark):find("sell dagger", 1, true) and not sentSince(mark):find("sell 2 dagger", 1, true))
Mock.lines("The merchant hands you 1sp for the simple wooden parrying dagger.")
settle(); gap()

print("-- plain misses walk through the guesses")
DGSell.handleCommand("reset keywords")
inventory("  A rusty brass widget [0.1 lbs]\n")
DGSell.checkAll(false); DGSell.toggle(1)
mark = #Mock.sent
DGSell.askConfirm("sell"); DGSell.startRun()
for _ = 1, 2 do
  Mock.lines("I don't see what you are referring to.")
  settle(); gap()
end
check("tries the nouns widget, brass (not 'rusty')", sentSince(mark) == "shop sell widget confirm / shop sell brass confirm", sentSince(mark))
check("both remembered as turned down", Mock.joined(Mock.keywordRecord("rusty brass widget").turnedDown) == "widget, brass", readAll("keywords.json"))
check("out of guesses: asks you for the keyword", DGSell.state.keywordAsk and DGSell.state.keywordAsk.name == "A rusty brass widget")
DGSell.handleCommand("skip")
gap()
check("run ended cleanly after [Skip]", DGSell.state.run == false, DGSell.state.message)

print("-- drop won't guess between look-alikes")
DGSell.handleCommand("reset keywords")
inventory("  A simple wooden parrying dagger [0.3 lbs]\n  A long bronze dagger [0.2 lbs]\n")
DGSell.checkAll(false); DGSell.toggle(2)
mark = #Mock.sent
DGSell.askConfirm("drop"); DGSell.startRun()
gap()
check("nothing dropped while unsure", not sentSince(mark):find("drop", 1, true), sentSince(mark))
check("says why", DGSell.state.items[2].result:find("not sure which item 'dagger' means", 1, true) ~= nil, DGSell.state.items[2].result)

print("-- bag item: out, check, sell or back in")
DGSell.handleCommand("reset keywords")
local bagRows = "  An open handmade steel box [5.2 lbs]\n"
inventory(bagRows)
DGSell.toggleOpen(1)
check("looks in the box", lastSent() == "l in box", lastSent())
Mock.lines("Inside the open handmade steel box you see a vulture winged steel helm.")
DGSell.toggleChild(1, 1)
mark = #Mock.sent
DGSell.askConfirm("sell"); DGSell.startRun()
check("takes the helm out", lastSent() == "get helm from box", lastSent())
Mock.lines("You remove the vulture winged steel helm from your open handmade steel box.")
settle(); gap()
inventory(bagRows .. "  A vulture winged steel helm [0.3 lbs]\n")
gap()
check("close-faced helm is worn: checks '2 helm'", lastSent() == "shop appraise 2 helm", lastSent())
Mock.lines("I don't see what you are referring to.")
settle(); gap()
Mock.lines("The merchant examines your vulture winged steel helm and makes an initial offer of 9sp.")
settle(); gap()
check("plain 'helm' is the vulture helm -> sells 'helm'", lastSent() == "shop sell helm confirm", lastSent())
check("learned: the close-faced helm isn't a 'helm'",
  Mock.joined(Mock.keywordRecord("glossy finished copper close-faced helm").turnedDown) == "helm", readAll("keywords.json"))
Mock.lines("Sorry, not interested.  We don't buy that kind of thing used.")
settle(); gap()
check("refused -> put back with 'helm'", lastSent() == "put helm in box", lastSent())
Mock.lines("You place the vulture winged steel helm within your open handmade steel box.")
settle(); gap()
check("done", DGSell.state.run == false, DGSell.state.message)

print("-- regressions: Get (coins and a nested bag), text size, update")
inventory("  An open rusty gold coffer [6.1 lbs]\n")
DGSell.toggleOpen(1)
check("looks in 'coffer'", lastSent() == "l in coffer", lastSent())
Mock.lines("Inside the open rusty gold coffer you see some silver coins, and a closed canvas sack.")
DGSell.toggleChild(1, 1); DGSell.toggleChild(1, 2)
DGSell.askConfirm("get", DGSell.state.items[1].name); DGSell.startRun()
check("gets the coins", lastSent() == "get coins from coffer", lastSent())
Mock.lines("You remove 12 silver coins from your open rusty gold coffer.")
settle(); gap()
check("then the sack", lastSent() == "get sack from coffer", lastSent())
Mock.lines("You remove the closed canvas sack from your open rusty gold coffer.")
settle(); gap()
check("get run done", DGSell.state.run == false and DGSell.state.message:find("2 of 2 taken out", 1, true) ~= nil, DGSell.state.message)
DGSell.setFontSize(15)
check("text size 15 in Bitstream Vera Sans Mono", Mock.fontSize == 15 and Mock.font == "Bitstream Vera Sans Mono")
local calls = {}
uninstallPackage = function(name) calls[#calls + 1] = "uninstall " .. name; return true end
installPackage = function(location) calls[#calls + 1] = "install " .. location; return true end
-- [PSEUDO] Keep the simulated update inside this test's temporary profile.
local updateFolder = Mock.home .. "/update-fixture"
assert(lfs.mkdir(updateFolder))
for name, data in pairs({["DGSell-version.txt"] = "9.9.9", ["DGSell.mpackage"] = "zip"}) do
  local file = assert(io.open(updateFolder .. "/" .. name, "w"))
  file:write(data, "\n")
  file:close()
end
DGSell.handleCommand("update from " .. updateFolder)
DGSell.handleCommand("update"); Mock.advance(0.2)
check("update reinstalls from the folder", calls[1] == "uninstall DGSell" and calls[2] == "install " .. updateFolder .. "/DGSell.mpackage", table.concat(calls, " / "))

print("-- 0.9.0: space alert, weight from GMCP, colours at the bottom")
local captured = {}
local realCecho = cecho
cecho = function(a, b) captured[#captured + 1] = b or a; realCecho(a, b) end
local function lastLines(n) return table.concat(captured, "", math.max(1, #captured - n)) end
local rows = {}
for i = 1, 26 do rows[#rows + 1] = string.format("  A small grey pebble number %d [0.1 lbs]", i) end
inventory(table.concat(rows, "\n") .. "\n")
local alerts = 0
for _, piece in ipairs(captured) do if piece:find("[Inventory] ALERT", 1, true) then alerts = alerts + 1 end end
check("28 of 30 items (2 worn) -> red alert with 2 spaces", table.concat(captured):find("<red>[Inventory] ALERT *** 2 SPACES LEFT ***<reset>", 1, true) ~= nil)
check("alert printed once, not on every redraw", alerts == 1, alerts)
DGSell.render()
alerts = 0
for _, piece in ipairs(captured) do if piece:find("[Inventory] ALERT", 1, true) then alerts = alerts + 1 end end
check("still once after another redraw", alerts == 1, alerts)
check("items line at the bottom is red (2 of 30 left)", table.concat(captured):find("<red>Carrying 28 of 30 items (2 spaces left)<reset>", 1, true) ~= nil)
check("no GMCP yet: weight from the inventory total, max unknown", table.concat(captured):find("Weight: Current 99.0 lbs", 1, true) ~= nil)
gmcp = { Char = { Vitals = { carry = "133.2", carry_max = "748" } } }
captured = {}
raiseEvent("gmcp.Char.Vitals")
check("GMCP weight shown green (82% left)", table.concat(captured):find("<green>Weight: Current 133.2 of Max 748.0 lbs<reset>", 1, true) ~= nil, table.concat(captured):match("Weight[^\n]*"))
gmcp.Char.Vitals.carry = "400"
captured = {}
raiseEvent("gmcp.Char.Vitals")
check("yellow at half or less left", table.concat(captured):find("<yellow>Weight: Current 400.0 of Max 748.0 lbs", 1, true) ~= nil, table.concat(captured):match("Weight[^\n]*"))
gmcp.Char.Vitals.carry = "600"
captured = {}
raiseEvent("gmcp.Char.Vitals")
check("red at a quarter or less left", table.concat(captured):find("<red>Weight: Current 600.0 of Max 748.0 lbs", 1, true) ~= nil, table.concat(captured):match("Weight[^\n]*"))
captured = {}
raiseEvent("gmcp.Char.Vitals")
check("unchanged GMCP doesn't redraw", #captured == 0, #captured)
inventory("  A small grey pebble [0.1 lbs]\n")
captured = {}
DGSell.render()
check("plenty of room: green items line, no alert", table.concat(captured):find("<green>Carrying 3 of 30 items (27 spaces left)", 1, true) ~= nil
  and not table.concat(captured):find("ALERT", 1, true))
local top = table.concat(captured):find("Academy Pawn", 1, true)
local bottom = table.concat(captured):find("Carrying 3 of 30", 1, true)
check("carry lines come after the item list (bottom)", top and bottom and bottom > top)
cecho = realCecho

print(string.format("\n%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
