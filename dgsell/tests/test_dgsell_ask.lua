-- DGSell 0.12.0: when it can't work out a keyword, it asks you.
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
local function readAll(name)
  local handle = io.open(Mock.home .. "/DGSell-data/" .. name)
  local body = handle and handle:read("*a") or ""
  if handle then handle:close() end
  return body
end
local function inventory(carried)
  Mock.lines("Items carried:\n\n" .. carried .. "\n\nYour inventory totals 9.0 lbs.")
end
local function missUntilAsked()
  for _ = 1, 6 do
    if DGSell.state.keywordAsk then return end
    Mock.lines("I don't see what you are referring to.")
    settle(); gap()
  end
end

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
DGSell.handleCommand("live on")

print("-- your word works: it's used and saved")
inventory("  A rusty brass widget [0.1 lbs]")
DGSell.toggle(1)
DGSell.askConfirm("sell"); DGSell.startRun()
missUntilAsked()
local mark = #Mock.echoed
check("asks you after its guesses run out", DGSell.state.keywordAsk and DGSell.state.keywordAsk.name == "A rusty brass widget")
check("run waits: nothing else sent (last guess was the noun 'brass')", lastSent() == "shop sell brass confirm", lastSent())
gap(); gap()
check("still waiting", lastSent() == "shop sell brass confirm", lastSent())
DGSell.handleCommand("keyword gizmo")
gap()
check("tries your word (even though it isn't in the name)", lastSent() == "shop sell gizmo confirm", lastSent())
Mock.lines("The merchant hands you 3sp for the rusty brass widget.")
settle(); gap()
check("sold; run done", DGSell.state.run == false, DGSell.state.message)
check("your word is saved for next time", Mock.joined(Mock.keywordRecord("rusty brass widget").keywords) == "gizmo", readAll("keywords.json"))

print("-- your word is wrong twice: asked twice, then skipped")
inventory("  A dented tin thingamajig [0.1 lbs]")
DGSell.checkAll(false); DGSell.toggle(1)
DGSell.askConfirm("sell"); DGSell.startRun()
missUntilAsked()
DGSell.handleCommand("kw doohickey")
gap()
check("tries 'doohickey'", lastSent() == "shop sell doohickey confirm", lastSent())
Mock.lines("I don't see what you are referring to.")
settle(); gap()
check("asks a second time", DGSell.state.keywordAsk ~= false and DGSell.state.keywordAsk ~= nil)
DGSell.handleCommand("kw whatsit")
gap()
Mock.lines("I don't see what you are referring to.")
settle(); gap()
check("no third question: skipped, run done", not DGSell.state.keywordAsk and DGSell.state.run == false, DGSell.state.message)
check("wrong words are remembered as turned down", #(Mock.keywordRecord("dented tin thingamajig").turnedDown or {}) > 0, readAll("keywords.json"))

print("-- looking inside a bag asks too")
inventory("  An open battered old trunk [9.0 lbs]")
DGSell.toggleOpen(1)
missUntilAsked()
check("asks for the trunk's keyword", DGSell.state.keywordAsk and DGSell.state.keywordAsk.name:find("trunk", 1, true) ~= nil)
DGSell.handleCommand("keyword chest")
check("looks with your word", lastSent() == "l in chest", lastSent())
Mock.lines("Inside the open battered old trunk you see a coil of rope.")
check("the trunk's contents are read", DGSell.state.items[1].contents and #DGSell.state.items[1].contents == 1)

print("-- dry-run never asks")
DGSell.handleCommand("live off")
inventory("  A rusty brass doodad [0.1 lbs]")
DGSell.handleCommand("reset keywords")
DGSell.state.keywords.nots["rusty brass doodad"] = { "doodad", "brass", "rusty" }
DGSell.checkAll(false); DGSell.toggle(1)
DGSell.askConfirm("sell"); DGSell.startRun(); Mock.advance(1); Mock.advance(1)
check("dry-run notes it would ask", tostring(DGSell.state.items[1].result):find("would ask you for a keyword", 1, true) ~= nil, DGSell.state.items[1].result)
check("no question open", not DGSell.state.keywordAsk)

print("-- stop clears a question")
DGSell.handleCommand("live on")
inventory("  A rusty brass doodad [0.1 lbs]")
DGSell.checkAll(false); DGSell.toggle(1)
DGSell.askConfirm("sell"); DGSell.startRun()
check("asks straight away (every guess already turned down)", DGSell.state.keywordAsk ~= false and DGSell.state.keywordAsk ~= nil)
DGSell.handleCommand("stop")
check("stop clears it", not DGSell.state.keywordAsk and DGSell.state.run == false)

print(string.format("\n%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
