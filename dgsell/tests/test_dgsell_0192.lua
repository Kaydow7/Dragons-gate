-- ================================================================
-- Title: test_dgsell_0192.lua
-- Purpose: Replay test for DGSell 0.19.0 haggling: the 2-gold minimum, haggle results in sales.jsonl, the run
--          summary against this shop's offers, and [Sell them] for items not haggled.
-- Author: Kaydow7
-- Notes: Usage: texlua tests/test_dgsell_0192.lua tests/mudlet_mock.lua src/manifest.lua
--        Game lines from Kaydow7's log (2026-12-18): "After an unsuccessful bargaining session, the merchant hands
--        you 2gp+49sp for ...", "That's not worth enough to make up for my time haggling.  I'll buy it at the normal
--        price if you wish." The success line was typed by hand ("After a successful bargaining session, ...").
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
local function readAll(name)
  local handle = io.open(Mock.home .. "/DGSell-data/" .. name)
  local body = handle and handle:read("*a") or ""
  if handle then handle:close() end
  return body
end
local function settle() Mock.advance(0.5) end
local function gap() Mock.advance(1.5) end
local function find(part)
  for index, item in ipairs(DGSell.state.items) do if item.name:find(part, 1, true) then return index, item end end
end
local function inventory()
  Mock.lines("Items equipped:\n\nItems carried:\n\n  A wooden torch [1.0 lbs]\n  A steel tipped leather torture whip [2.0 lbs]\n"
    .. "  A long bronze dagger [1.5 lbs]\n\nYou have 40 silver pieces and 1 gold pieces.\n\nYour inventory totals 4.5 lbs.")
end
local P = DGSell._p

print("-- reading the replies")
local kind, name, paid, haggle = DGSell.classifyReply("After an unsuccessful bargaining session, the merchant hands you 2gp+49sp for the open delicate leopardskin sack.")
check("failed haggle is a sale, marked failed", kind == "sold" and paid == "2gp+49sp" and haggle == "failed", tostring(kind) .. " " .. tostring(haggle))
kind, name, paid, haggle = DGSell.classifyReply("After a successful bargaining session, the merchant hands you 2gp+75sp for the open crafted lionskin bag.")
check("successful haggle is a sale, marked won", kind == "sold" and haggle == "won", tostring(haggle))
kind, name, paid, haggle = DGSell.classifyReply("The merchant hands you 2sp for the jagged quartz rock.")
check("plain sale has no haggle mark", kind == "sold" and haggle == nil)
check("under 2 gold line is tooCheap", DGSell.classifyReply("That's not worth enough to make up for my time haggling.  I'll buy it at the normal price if you wish.") == "tooCheap")

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
DGSell.handleCommand("live on")
inventory()
P.recordAppraisal("wooden torch", "14sp")
P.recordAppraisal("long bronze dagger", "2gp+50sp")

print("-- a haggle run skips what's known to be under 2 gold here")
DGSell.checkAll(false)
for _, part in ipairs({ "torch", "whip", "dagger" }) do DGSell.toggle((find(part))) end
DGSell.askConfirm("haggle"); DGSell.startRun()
local _, torch = find("torch")
check("torch (offer 14sp) not haggled", torch.result == "under 2 gold here; not haggled", torch.result)
check("dagger haggled first", lastSent() == "shop haggle sell dagger confirm", lastSent())
Mock.lines("After a successful bargaining session, the merchant hands you 2gp+75sp for the long bronze dagger.")
settle(); gap()
check("then the whip", lastSent() == "shop haggle sell whip confirm", lastSent())
Mock.lines("You step forward and speak with the proprietor...")
Mock.lines("That's not worth enough to make up for my time haggling.  I'll buy it at the normal price if you wish.")
settle(); gap()
check("run finished", DGSell.state.run == false)
local _, whip = find("whip")
check("whip kept, marked under 2 gold", whip and not whip.isSold and (whip.result or ""):find("under 2 gold to haggle", 1, true) ~= nil, whip and whip.result)
check("summary compares with this shop's offers", DGSell.state.message:find("Haggling paid 2gp+75sp for 1 item this shop offered 2gp+50sp for (+10%).", 1, true) ~= nil, DGSell.state.message)
local link
for _, each in ipairs(Mock.links) do if each.text:find("[Sell them]", 1, true) then link = each end end
check("[Sell them] offered", link ~= nil)
local sales = readAll("sales.jsonl")
check("sales.jsonl keeps haggle won + offer", sales:find('"haggle": "won"', 1, true) ~= nil and sales:find('"offerSilver": 250', 1, true) ~= nil, sales)

print("-- [Sell them] ticks only those and asks to sell")
inventory()
for _, part in ipairs({ "torch", "whip", "dagger" }) do local _, item = find(part); if item then item.isChecked = true end end
link.action()
local _, torchNow = find("torch")
local _, whipNow = find("whip")
check("asks to sell (normal price)", DGSell.state.confirm and DGSell.state.confirm.kind == "sell")
check("torch and whip ticked, nothing else", torchNow.isChecked and whipNow.isChecked and P.checkedCount() == 2, P.checkedCount())
DGSell.state.confirm = false

print("-- the shop's answer is remembered: the whip isn't haggled again here")
DGSell.checkAll(false); DGSell.toggle((find("whip")))
DGSell.askConfirm("haggle"); DGSell.startRun()
check("nothing haggled, says why", DGSell.state.run == false and DGSell.state.message == "Nothing haggled: 1 under 2 gold here.", DGSell.state.message)

print(string.format("\n%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
-- [PSEUDO] END PROGRAM
