-- DGSell 0.10.0: bags sellable, hidden inventory/look, money, debug/quiet, auto-refresh, delay.
dofile(arg[1])
Mock.loadScript(arg[2])
Mock.onLine = function(text) Mock.fireLineTriggers(text) end

local failures, passes = 0, 0
local function check(label, condition, detail)
  if condition then passes = passes + 1; print("PASS  " .. label)
  else failures = failures + 1; print("FAIL  " .. label .. (detail ~= nil and ("  -> " .. tostring(detail)) or "")) end
end
local function lastSent() return Mock.sent[#Mock.sent] end
local function readAll(name)
  local handle = io.open(Mock.home .. "/DGSell-data/" .. name)
  local body = handle and handle:read("*a") or ""
  if handle then handle:close() end
  return body
end
local function settle() Mock.advance(0.5) end
local function gap() Mock.advance(1.5) end

local inventoryText = [[

Items equipped:

  A glossy finished copper close-faced helm [0.5 lbs] (on head)

Items carried:

  An open large leather backpack [55.5 lbs]
  An open handmade steel box [5.2 lbs]
  A jagged quartz rock [0.2 lbs]

You have 348 silver pieces and 1 gold piece.
You are carrying a total net worth of 448 silver.

Your inventory totals 61.4 lbs.]]
local blockLines = select(2, inventoryText:gsub("\n", "")) + 1

print("-- opening the window reads the inventory by itself, hidden")
Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
check("sent 'inventory' without asking", lastSent() == "inventory", lastSent())
check("the command isn't echoed", Mock.echoFlags[#Mock.sent] == false)
local before = Mock.deleted
Mock.lines(inventoryText)
check("every line of that inventory is hidden (" .. blockLines .. " lines)", Mock.deleted - before == blockLines, Mock.deleted - before)
check("still read: 3 carried, 1 worn", #DGSell.state.items == 3 and #DGSell.state.equipped == 1)

print("-- money under the weight line")
check("money read", DGSell.state.money and DGSell.state.money.silver == 348 and DGSell.state.money.gold == 1 and DGSell.state.money.worth == 448)
local captured = {}
local realCecho = cecho
cecho = function(a, b) captured[#captured + 1] = b or a; realCecho(a, b) end
DGSell.render()
local screen = table.concat(captured)
cecho = realCecho
local weightAt = screen:find("Weight: Current", 1, true)
local moneyAt = screen:find("You have 348 silver pieces and 1 gold piece.", 1, true)
check("money shown, singular 'gold piece'", moneyAt ~= nil)
check("money comes under the weight line", weightAt and moneyAt and moneyAt > weightAt)
check("net worth shown", screen:find("You are carrying a total net worth of 448 silver.", 1, true) ~= nil)

print("-- your own typed inventory is never hidden")
before = Mock.deleted
Mock.lines(inventoryText)
check("nothing hidden when DGSell didn't ask", Mock.deleted == before, Mock.deleted - before)

print("-- bags can be ticked and sold by default (not the backpack)")
DGSell.toggle(2)
check("the steel box can be ticked", DGSell.state.items[2].isChecked)
DGSell.toggle(1)
check("the backpack still can't", not DGSell.state.items[1].isChecked)
check("bag row says it wasn't looked inside", screen:find("(bag: not looked inside)", 1, true) ~= nil)
DGSell.askConfirm("sell")
check("confirm warns the bag goes as it is", DGSell.state.confirm and tostring(DGSell.state.confirm.note):find("Bags are emptied first", 1, true) ~= nil,
  DGSell.state.confirm and DGSell.state.confirm.note)
DGSell.state.confirm = false
DGSell.checkAll(false)

print("-- look inside is hidden too")
DGSell.toggleOpen(2)
check("'l in box' sent without echo", lastSent() == "l in box" and Mock.echoFlags[#Mock.sent] == false)
before = Mock.deleted
Mock.lines("Inside the open handmade steel box you see a long bronze dagger.")
check("its answer is hidden", Mock.deleted - before == 1)
check("and read", #DGSell.state.items[2].contents == 1)

print("-- gag off shows everything")
DGSell.handleCommand("gag off")
DGSell.refresh()
check("inventory echoed when gag is off", Mock.echoFlags[#Mock.sent] == true)
before = Mock.deleted
Mock.lines(inventoryText)
check("nothing hidden", Mock.deleted == before)
DGSell.handleCommand("gag on")

print("-- a run re-reads an old inventory first instead of asking")
DGSell.handleCommand("live on")
DGSell.state.lastCaptureAt, DGSell.state.inventoryReadAt = 0, 0
DGSell.toggle(3)
DGSell.askConfirm("sell"); DGSell.startRun()
check("sends a hidden 'inventory' first", lastSent() == "inventory" and Mock.echoFlags[#Mock.sent] == false, lastSent())
check("not selling yet", DGSell.state.run == false)
Mock.lines(inventoryText)
check("then sells the rock", lastSent() == "shop sell rock confirm", lastSent())
Mock.lines("The merchant hands you 2sp for the jagged quartz rock.")
settle(); gap()

print("-- a surprise stop re-reads the inventory by itself")
Mock.lines(inventoryText)
DGSell.checkAll(false); DGSell.toggle(3)
DGSell.askConfirm("sell"); DGSell.startRun()
Mock.lines("The merchant hands you 2sp for the long bronze dagger.")
settle()
check("wrong item stops the run", DGSell.state.run == false and DGSell.state.message:find("re-reading your inventory", 1, true) ~= nil, DGSell.state.message)
gap()
check("and re-reads (hidden) without asking", lastSent() == "inventory" and Mock.echoFlags[#Mock.sent] == false, lastSent())
Mock.lines(inventoryText)

print("-- moving something yourself: the next run re-reads first (no 'click Refresh')")
Mock.lines("You put the jagged quartz rock in your open handmade steel box.")
Mock.lines("You place the jagged quartz rock within your open handmade steel box.")
DGSell.checkAll(false); DGSell.toggle(3)
DGSell.askConfirm("sell")
check("confirm still offered (no 'click Refresh')", DGSell.state.confirm ~= false)
DGSell.startRun()
check("run re-reads the inventory first", lastSent() == "inventory", lastSent())
Mock.lines(inventoryText)
check("then sells", lastSent() == "shop sell rock confirm", lastSent())
DGSell.stop("test")

print("-- 'dgsell update from' forgives quotes and a package path")
DGSell.handleCommand('update from "/Users/example/Dragons-gate/dgsell/package/DGSell.mpackage"')
check("keeps only the folder", DGSell.state.updateSource == "/Users/example/Dragons-gate/dgsell/package",
  DGSell.state.updateSource)

print("-- debug, debug file, quiet")
local mark = #Mock.echoed
DGSell.handleCommand("debug on")
DGSell.refresh()
check("debug shows what is sent", Mock.echoSince(mark):find("send: inventory  (hidden)", 1, true) ~= nil, Mock.echoSince(mark))
Mock.lines(inventoryText)
DGSell.handleCommand("debug echo off")
mark = #Mock.echoed
DGSell.refresh()
check("debug echo off: nothing on screen", Mock.echoSince(mark):find("send:", 1, true) == nil)
Mock.lines(inventoryText)
DGSell.handleCommand("debug file on")
DGSell.refresh()
Mock.lines(inventoryText)
check("debug.log gets the lines", readAll("debug.log"):find("[debug] send: inventory", 1, true) ~= nil, readAll("debug.log"))
check("debug.log gets normal messages too", readAll("debug.log"):find("[DGSell] Debug on", 1, true) ~= nil)
mark = #Mock.echoed
DGSell.handleCommand("quiet on")
DGSell.handleCommand("status")
check("quiet hides normal messages", Mock.echoSince(mark):find("v" .. DGSell.version, 1, true) == nil)
check("but they still go to debug.log", readAll("debug.log"):find("v" .. DGSell.version, 1, true) ~= nil)
local rows = {}
for i = 1, 28 do rows[#rows + 1] = string.format("  A grey pebble number %d [0.1 lbs]", i) end
mark = #Mock.echoed
Mock.lines("\nItems carried:\n\n" .. table.concat(rows, "\n") .. "\n\nYour inventory totals 9.0 lbs.")
check("the red space alert shows even when quiet", Mock.echoSince(mark):find("[Inventory] ALERT *** 2 SPACES LEFT ***", 1, true) ~= nil)
DGSell.handleCommand("quiet off")
DGSell.handleCommand("debug off")

print("-- delay")
DGSell.handleCommand("delay 2.5")
check("pause set to 2.5s", DGSell.config.gapSeconds == 2.5)
DGSell.handleCommand("delay 99")
check("capped at 10s", DGSell.config.gapSeconds == 10)
DGSell.handleCommand("delay 2.5")
local settings = Mock.data("settings.json")
check("settings saved in settings.json (delay, bags, gag, debug file)", settings.delay == 2.5 and settings.bags == true
  and settings.gag == true and settings.debugFile == true, readAll("settings.json"))
DGSell.config.gapSeconds, DGSell.config.isBagSellAllowed = 1, false
DGSell.handleCommand("reload")
check("settings come back on reload", DGSell.config.gapSeconds == 2.5 and DGSell.config.isBagSellAllowed == true)

print(string.format("\n%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
