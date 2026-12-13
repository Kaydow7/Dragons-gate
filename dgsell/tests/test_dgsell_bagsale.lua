-- DGSell 0.11.0: selling a bag empties it first.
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
local function sentSince(mark) return table.concat(Mock.sentSince(mark), " / ") end
local function itemIndex(name)
  for index, item in ipairs(DGSell.state.items) do if item.name == name then return index end end
end

local function inventory(extraCarried, fillers)
  local rows = { "  An open faded bronze coffer [8.4 lbs]" }
  for _, row in ipairs(extraCarried or {}) do rows[#rows + 1] = row end
  for i = 1, (fillers or 0) do rows[#rows + 1] = string.format("  A grey pebble number %d [0.1 lbs]", i) end
  Mock.lines("Items equipped:\n\n  A gold trimmed bronze shield [5.0 lbs] (shield arm)\n\nItems carried:\n\n"
    .. table.concat(rows, "\n") .. "\n\nYou have 10 silver pieces and 0 gold pieces.\n\nYour inventory totals 30.0 lbs.")
end
local coffer = "Inside the open faded bronze coffer you see some silver coins, a long bronze dagger, some stale bread, a closed canvas sack, and a jagged quartz rock."

-- [PSEUDO] Setup: Academy Pawn has refused the bread before; you want to keep canvas sacks
Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
inventory()
DGSell.state.refusals["Academy Pawn"] = { ["stale bread"] = "won't buy it" }
DGSell.handleCommand("live on")

print("-- tick the coffer and sell: it looks inside first")
DGSell.toggle(itemIndex("An open faded bronze coffer"))
check("the coffer can be ticked", DGSell.state.items[1].isChecked)
DGSell.askConfirm("sell")
check("confirm explains bags are emptied first", tostring(DGSell.state.confirm.note):find("Bags are emptied first", 1, true) ~= nil)
local mark = #Mock.sent
DGSell.startRun()
check("looks inside the coffer first (hidden)", lastSent() == "l in coffer" and Mock.echoFlags[#Mock.sent] == false, lastSent())
Mock.lines(coffer)
gap()
check("coins come out first (no space needed)", lastSent() == "get coins from coffer", lastSent())
Mock.lines("You remove 12 silver coins from your open faded bronze coffer.")
settle(); gap()
check("then the dagger", lastSent() == "get dagger from coffer", lastSent())
Mock.lines("You remove the long bronze dagger from your open faded bronze coffer.")
settle(); gap()
check("re-reads the inventory", lastSent() == "inventory", lastSent())
inventory({ "  A long bronze dagger [0.2 lbs]" })
gap()
check("sells the dagger", lastSent() == "shop sell dagger confirm", lastSent())
Mock.lines("The merchant hands you 5sp for the long bronze dagger.")
settle(); gap()
check("bread (refused here before) is NOT taken out", not sentSince(mark):find("bread", 1, true))
check("the canvas sack (a bag inside) comes out and is kept", lastSent() == "get sack from coffer", lastSent())
Mock.lines("You remove the closed canvas sack from your open faded bronze coffer.")
settle(); gap()
check("then the rock", lastSent() == "get rock from coffer", lastSent())
Mock.lines("You remove the jagged quartz rock from your open faded bronze coffer.")
settle(); gap()
inventory({ "  A closed canvas sack [0.5 lbs]", "  A jagged quartz rock [0.2 lbs]" })
gap()
check("sells the rock", lastSent() == "shop sell rock confirm", lastSent())
Mock.lines("That's not worth anything to me.  If you don't want it, perhaps you should give it away.")
settle(); gap()
check("worthless rock goes back in the coffer (sold with it)", lastSent() == "put rock in coffer", lastSent())
Mock.lines("You place the jagged quartz rock within your open faded bronze coffer.")
settle(); gap()
check("re-reads before selling the coffer", lastSent() == "inventory", lastSent())
inventory({ "  A closed canvas sack [0.5 lbs]" })
gap()
check("sells the coffer itself", lastSent() == "shop sell coffer confirm", lastSent())
Mock.lines("The merchant hands you 30sp for the open faded bronze coffer.")
settle(); gap()
check("run done", DGSell.state.run == false, DGSell.state.message)
check("the sack was kept, never sold", not sentSince(mark):find("sell sack", 1, true))

print("-- no room: asks 'sell anyway?'")
DGSell.state.refusals = {}
inventory(nil, 28)
DGSell.checkAll(false)
DGSell.toggle(itemIndex("An open faded bronze coffer"))
check("30 of 30 items: no free space", DGSell.carryCount() == 30, DGSell.carryCount())
DGSell.askConfirm("sell")
mark = #Mock.sent
DGSell.startRun()
Mock.lines("Inside the open faded bronze coffer you see a long bronze dagger, and a jagged quartz rock.")
gap()
check("asks instead of taking anything out", DGSell.state.run and DGSell.state.run.prompt ~= nil
  and DGSell.state.run.prompt.text == "There is no room to sell the items in the faded bronze coffer. Sell it anyway?",
  DGSell.state.run and DGSell.state.run.prompt and DGSell.state.run.prompt.text)
check("nothing taken out yet", not sentSince(mark):find("get ", 1, true), sentSince(mark))
DGSell.handleCommand("yes")
check("yes: re-reads, then sells the coffer as it is", lastSent() == "inventory", lastSent())
inventory(nil, 28)
gap()
check("sells the coffer", lastSent() == "shop sell coffer confirm", lastSent())
Mock.lines("The merchant hands you 30sp for the open faded bronze coffer.")
settle(); gap()
check("no leftover question (you already said yes)", DGSell.state.run == false, DGSell.state.message)

print("-- no room, answer no: nothing is sold")
inventory(nil, 28)
DGSell.checkAll(false)
DGSell.toggle(itemIndex("An open faded bronze coffer"))
DGSell.askConfirm("sell")
mark = #Mock.sent
DGSell.startRun()
Mock.lines("Inside the open faded bronze coffer you see a long bronze dagger.")
gap()
DGSell.answerPrompt(false)
gap()
check("no: the coffer is kept, nothing sold", not sentSince(mark):find("sell", 1, true) and DGSell.state.run == false, sentSince(mark))

print("-- room for one: items come out and sell one at a time")
inventory(nil, 27)
DGSell.checkAll(false)
DGSell.toggle(itemIndex("An open faded bronze coffer"))
DGSell.askConfirm("sell"); DGSell.startRun()
Mock.lines("Inside the open faded bronze coffer you see a long bronze dagger, and a jagged quartz rock.")
gap()
check("1 free space: takes the dagger out", lastSent() == "get dagger from coffer", lastSent())
Mock.lines("You remove the long bronze dagger from your open faded bronze coffer.")
settle(); gap()
inventory({ "  A long bronze dagger [0.2 lbs]" }, 27)
gap()
Mock.lines("The merchant hands you 5sp for the long bronze dagger.")
settle(); gap()
check("after selling it, the space is free again: takes the rock", lastSent() == "get rock from coffer", lastSent())
DGSell.stop("test")

print("-- something that won't come out: asks before selling the bag")
inventory()
DGSell.checkAll(false)
DGSell.toggle(itemIndex("An open faded bronze coffer"))
DGSell.askConfirm("sell"); DGSell.startRun()
Mock.lines("Inside the open faded bronze coffer you see a small brass key.")
gap()
check("tries to take the key out", lastSent() == "get key from coffer", lastSent())
Mock.lines("I don't see any \"key\" in there!")
settle(); gap()
for _ = 1, 3 do
  if lastSent():find("^get ") then Mock.lines("I don't see any \"x\" in there!"); settle(); gap() end
end
check("out of guesses for the key: asks you", DGSell.state.keywordAsk ~= false and DGSell.state.keywordAsk ~= nil)
DGSell.handleCommand("skip")
gap()
inventory()
gap()
check("asks: 1 thing couldn't be taken out", DGSell.state.run and DGSell.state.run.prompt
  and DGSell.state.run.prompt.text == "1 thing couldn't be taken out of the faded bronze coffer. Sell it anyway?",
  DGSell.state.run and DGSell.state.run.prompt and DGSell.state.run.prompt.text)
DGSell.handleCommand("no")
gap()
check("no: coffer kept", DGSell.state.run == false and DGSell.state.items[itemIndex("An open faded bronze coffer")].isSold ~= true)

print(string.format("\n%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
