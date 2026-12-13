-- ================================================================
-- Title: test_dgsell_0170.lua
-- Purpose: Replay test for DGSell 0.17.0: Normal / Condense copies, prices and totals, the best offer at another shop,
--          weights remembered in keywords.json for items inside bags.
-- Author: Claude (for Kaydow7), Dragon's Gate Mudlet project
-- Notes: Usage: texlua tests/test_dgsell_0170.lua tests/mudlet_mock.lua src/manifest.lua
--        Layout agreed on the design canvas (2026-12-08): "a long bronze dagger x3" with the count on the item.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
dofile(arg[1])
local folder = Mock.home .. "/DGSell-data"
os.execute("mkdir -p '" .. folder .. "'")
-- [PSEUDO] Offers at two shops: Southgate Smithy pays more for the long bronze dagger
local offers = io.open(folder .. "/appraisals.jsonl", "w")
offers:write('{ "date": "2026-12-08 10:00", "item": "long bronze dagger", "offer": "36sp", "shop": "Academy Pawn" }\n')
offers:write('{ "date": "2026-12-08 10:01", "item": "short carbide dagger", "offer": "44sp", "shop": "Academy Pawn" }\n')
offers:write('{ "date": "2026-12-08 10:02", "item": "quiver of birch arrows", "offer": "12sp", "shop": "Academy Pawn" }\n')
offers:write('{ "date": "2026-12-08 11:00", "item": "long bronze dagger", "offer": "52sp", "shop": "Southgate Smithy" }\n')
offers:write('{ "date": "2026-12-08 11:01", "item": "short carbide dagger", "offer": "40sp", "shop": "Southgate Smithy" }\n')
offers:close()
Mock.loadScript(arg[2])
Mock.onLine = function(text) Mock.fireLineTriggers(text) end
local failures, passes = 0, 0
local function check(label, condition, detail)
  if condition then passes = passes + 1; print("PASS  " .. label)
  else failures = failures + 1; print("FAIL  " .. label .. (detail ~= nil and ("  -> " .. tostring(detail)) or "")) end
end
local drawn = {}
function cechoLink(consoleName, text, action, hint) drawn[#drawn + 1] = { console = consoleName, text = text, action = action, hint = hint } end
local realCecho = cecho
function cecho(consoleName, text)
  drawn[#drawn + 1] = { console = consoleName, text = text or consoleName }
  realCecho(consoleName, text)
end
local function draw() drawn = {}; DGSell.render() end
local function find(text)
  for position, entry in ipairs(drawn) do
    if string.find(entry.text, text, 1, true) then return entry, position end
  end
  return nil
end
--- The text drawn right after an entry (the grey part of a row: weight, tags, offers).
local function after(entry)
  for position, item in ipairs(drawn) do if item == entry then return drawn[position + 1] and drawn[position + 1].text or "" end end
  return ""
end
local function countOf(text)
  local count = 0
  for _, entry in ipairs(drawn) do if string.find(entry.text, text, 1, true) then count = count + 1 end end
  return count
end

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
DGSell.handleCommand("nosell add gold signet ring")
local carried = "  An open faded bronze coffer [6.0 lbs]\n  A short carbide dagger [0.5 lbs]\n"
for _ = 1, 3 do carried = carried .. "  A long bronze dagger [0.2 lbs]\n" end
carried = carried .. "  A gold signet ring [0.1 lbs]\n  A short carbide dagger [0.5 lbs]\n"
Mock.lines("Items equipped:\n\n  A gold trimmed bronze shield [5.0 lbs] (shield arm)\n\nItems carried:\n\n" .. carried
  .. "\nYou have 10 silver pieces and 0 gold pieces.\n\nYour inventory totals 13.2 lbs.")
local coffer = DGSell.state.items[1]
coffer.contents = { { name = "a long bronze dagger" }, { name = "a quiver of birch arrows" }, { name = "a long bronze dagger" },
  { name = "a long bronze dagger" } }
coffer.isOpen = true

print("-- weights remembered in keywords.json")
local record = Mock.keywordRecord("long bronze dagger")
check("one dagger's weight saved", record.weight == 0.2, Mock.dataText("keywords.json"))
check("not a bag's weight (it changes with what's inside)", Mock.keywordRecord("faded bronze coffer").weight == nil)

print("-- Normal: every copy on its own line, no count")
check("starts as Normal", DGSell.state.condense == "off")
draw()
check("3 carried dagger rows + 3 in the coffer", countOf("long bronze dagger") == 6, countOf("long bronze dagger"))
check("no x count", find(" x1") == nil and find(" x3") == nil)
local single = find("A long bronze dagger")
check("single row: offer here and the better offer elsewhere", after(single):find("offer 36sp", 1, true)
  and after(single):find("(best 52sp at Southgate Smithy)", 1, true), after(single))
local carbide = find("A short carbide dagger")
check("no best note when this shop pays more", not after(carbide):find("best", 1, true), after(carbide))
local inBag = find("a long bronze dagger")
check("a dagger in the coffer shows the weight from the inventory", after(inBag):find("0.2 lbs", 1, true), after(inBag))
local arrows = find("a quiver of birch arrows")
check("arrows never seen outside a bag: no weight", not after(arrows):find("lbs", 1, true), after(arrows))
local shopTotal = (find("Offers at this shop for everything sellable:") or {}).text or ""
check("total for everything sellable here: 3 + 3 daggers, 2 carbide, arrows = 3gp+16sp (ring is no-sell)",
  shopTotal:find("3gp+16sp", 1, true) and shopTotal:find("(9 appraised)", 1, true), shopTotal)

print("-- Condense: copies on one line, in the list and in each bag")
DGSell.handleCommand("condense on")
check("saved", Mock.data("settings.json").condense == "items")
draw()
local group = find("A long bronze dagger x3")
check("carried daggers: one line, x3", group ~= nil and countOf("A long bronze dagger") == 1)
check("with total weight and offer x3 = total", after(group):find("0.6 lbs", 1, true) and after(group):find("offer 36sp x3 = <white>1gp+8sp", 1, true), after(group))
check("and the better offer elsewhere", after(group):find("(best 52sp at Southgate Smithy)", 1, true), after(group))
check("two carbide daggers: x2 = 88sp", find("A short carbide dagger x2") and after(find("A short carbide dagger x2")):find("x2 = <white>88sp", 1, true))
check("single items get x1", find("A gold signet ring x1") ~= nil)
check("bags get no count", find("faded bronze coffer x") == nil and find("An open faded bronze coffer") ~= nil)
local bagGroup = find("a long bronze dagger x3")
check("in the coffer: its own x3, counted apart from the carried ones", bagGroup ~= nil and countOf("a long bronze dagger") == 1)
check("weight in the bag from keywords.json: 0.6 lbs", after(bagGroup):find("0.6 lbs", 1, true), after(bagGroup))
check("arrows x1, no weight", find("a quiver of birch arrows x1") and not after(find("a quiver of birch arrows x1")):find("lbs", 1, true))

print("-- ticking a condensed line ticks every copy")
group.action()
local ticked = 0
for _, item in ipairs(DGSell.state.items) do if item.isChecked then ticked = ticked + 1 end end
check("3 carried daggers ticked", ticked == 3, ticked)
draw()
bagGroup = find("a long bronze dagger x3")
bagGroup.action()
local tickedInBag = 0
for _, child in ipairs(coffer.contents) do if child.isChecked then tickedInBag = tickedInBag + 1 end end
check("3 daggers in the coffer ticked", tickedInBag == 3, tickedInBag)
draw()
check("[Sell 6]: the run sells all six, wherever they are", find("[Sell 6]") ~= nil, (find("[Sell") or {}).text)
check("offers for the ticked items: 6 x 36sp = 2gp+16sp", find("offers: ") and find("offers: ").text:find("2gp+16sp", 1, true), (find("offers: ") or {}).text)
local partial = find("A long bronze dagger x3")
DGSell.state.items[3].isChecked = false
draw()
check("some ticked shows [~]", find("[~] A long bronze dagger x3") ~= nil)
find("[~] A long bronze dagger x3").action()
check("clicking [~] ticks them all", DGSell.state.items[3].isChecked == true)
draw()
find("[x] A long bronze dagger x3").action()
check("clicking [x] unticks them all", not DGSell.state.items[3].isChecked and not DGSell.state.items[4].isChecked)
check("the no-sell ring isn't ticked by anything", not DGSell.state.items[6].isChecked)

print("-- the options screen")
DGSell.handleCommand("options")
local function optionsDrawn(text)
  for _, entry in ipairs(drawn) do
    if entry.console == "DGSellOptText_list" and string.find(entry.text, text, 1, true) then return entry end
  end
end
drawn = {}
DGSell.renderOptions()
check("[Condense] is the current choice", optionsDrawn("<black:white>[Condense]") ~= nil)
check("[Condense all] is greyed and not clickable", optionsDrawn("[Condense all]") and optionsDrawn("[Condense all]").action == nil)
check("the explanations sit on their own lines", optionsDrawn("Condense: dagger x5; each bag counts its own items") ~= nil
  and optionsDrawn("Condense all: one count per item, wherever it is (coming later)") ~= nil)
optionsDrawn("[Normal]").action()
check("[Normal] is a draft until Save", DGSell.state.condense == "items" and DGSell.state.options.draft.condense == "off")
DGSell.saveOptions(true)
check("saved: Normal", DGSell.state.condense == "off" and Mock.data("settings.json").condense == "off")

print("-- money")
check("formatSilver", DGSell.formatSilver(36) == "36sp" and DGSell.formatSilver(180) == "1gp+80sp" and DGSell.formatSilver(400) == "4gp")

print(string.format("\n%d passed, %d failed", passes, failures))
-- [PSEUDO] END PROGRAM
