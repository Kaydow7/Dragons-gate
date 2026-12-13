-- ================================================================
-- Title: test_dgsell_0150.lua
-- Purpose: Replay test for DGSell 0.15.0: no-sell items on top, [Unlock] at a shop, the options screen.
-- Author: Claude (for Kaydow7), Dragon's Gate Mudlet project
-- Notes: Usage: texlua tests/test_dgsell_0150.lua tests/mudlet_mock.lua src/manifest.lua
--        Locksmith line from Kaydow7's log (2026-12-07), command "shop unlock <container>" (his words).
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
local function gap() Mock.advance(1.5) end

-- [PSEUDO] Record what is drawn: links (with the console they went to) and plain text, in order
local drawn = {}
function cechoLink(consoleName, text, action, hint) drawn[#drawn + 1] = { console = consoleName, text = text, action = action, hint = hint } end
local realCecho = cecho
function cecho(consoleName, text)
  drawn[#drawn + 1] = { console = consoleName, text = text or consoleName }
  realCecho(consoleName, text)
end
local function draw() drawn = {}; DGSell.render() end
local function firstAt(text, console)
  for position, entry in ipairs(drawn) do
    if string.find(entry.text, text, 1, true) and (not console or entry.console == console) then return position, entry end
  end
  return nil
end
local function settings()
  local handle = io.open(Mock.home .. "/DGSell-data/settings.json")
  if not handle then return "" end
  local text = handle:read("*a")
  handle:close()
  return text
end

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
DGSell.handleCommand("nosell add gold signet ring")
Mock.lines("Items equipped:\n\n  A gold trimmed bronze shield [5.0 lbs] (shield arm)\n\nItems carried:\n\n"
  .. "  A crisp red apple [0.1 lbs]\n"
  .. "  A gold signet ring [0.1 lbs]\n"
  .. "  A closed blood-stained gold box [2.0 lbs]\n"
  .. "  An open worn leather backpack [2.0 lbs]\n"
  .. "\nYou have 10 silver pieces and 0 gold pieces.\n\nYour inventory totals 9.2 lbs.")

print("-- no-sell items on top, grey, '(no sell)' and weight only")
draw()
local backpackAt = firstAt("worn leather backpack")
local ringAt, ring = firstAt("gold signet ring")
local boxAt = firstAt("blood-stained gold box")
local appleAt = firstAt("crisp red apple")
check("sort on: backpack, then the ring, then the other bags and items",
  backpackAt < ringAt and ringAt < boxAt and boxAt < appleAt, table.concat({ backpackAt, ringAt, boxAt, appleAt }, ","))
check("the ring is grey with '(no sell)' and its weight",
  ring and ring.text:find("^<gray>") and ring.text:find("(no sell)", 1, true) and ring.text:find("0.1 lbs", 1, true), ring and ring.text)
check("no reason shown in the row", ring and not ring.text:find("no-sell:", 1, true), ring and ring.text)
DGSell.handleCommand("sort off")
draw()
ringAt, backpackAt, appleAt, boxAt = firstAt("gold signet ring"), firstAt("worn leather backpack"), firstAt("crisp red apple"), firstAt("blood-stained gold box")
check("sort off: no-sell items still first, in game order (ring, then backpack)",
  ringAt < backpackAt and backpackAt < appleAt and appleAt < boxAt, table.concat({ ringAt, backpackAt, appleAt, boxAt }, ","))
DGSell.handleCommand("sort on")

print("-- inside a bag, no-sell items first too")
local backpackIndex
for index, item in ipairs(DGSell.state.items) do if item.name:find("backpack") then backpackIndex = index end end
local backpack = DGSell.state.items[backpackIndex]
backpack.contents = { { name = "a crisp red apple" }, { name = "a gold signet ring" } }
backpack.isOpen = true
draw()
local childRingAt, childRing = firstAt("a gold signet ring")
local childAppleAt = firstAt("a crisp red apple")
check("the ring is listed before the apple inside the backpack", childRingAt and childAppleAt and childRingAt < childAppleAt)
check("child row says just '(no sell)'", childRing and childRing.text:find("(no sell)", 1, true) and not childRing.text:find("no-sell:", 1, true),
  childRing and childRing.text)
backpack.isOpen = false

print("-- a locked bag at a shop")
local boxIndex
for index, item in ipairs(DGSell.state.items) do if item.name:find("gold box") then boxIndex = index end end
DGSell.lookInside(boxIndex, true)
check("open & look sends 'open box'", lastSent() == "open box", lastSent())
Mock.lines("It's locked.")
local box = DGSell.state.items[boxIndex]
check("the box is marked locked", box.isLocked == true)
draw()
local _, unlockButton = firstAt("[Unlock]")
check("[Unlock] shown under the box", unlockButton ~= nil and unlockButton.action ~= nil)
unlockButton.action()
check("asks first", DGSell.state.unlockAsk and DGSell.state.unlockAsk.name == box.name)
draw()
check("the question names the cost", firstAt("locksmith charges silver") ~= nil)
local sentBefore = #Mock.sent
DGSell.unlock()
check("dry run sends nothing", #Mock.sent == sentBefore and DGSell.state.message:find("would send 'shop unlock box'", 1, true) ~= nil,
  DGSell.state.message)
DGSell.handleCommand("live on")
DGSell.askUnlock(boxIndex)
DGSell.unlock()
check("live: sends 'shop unlock box'", lastSent() == "shop unlock box", lastSent())
Mock.lines("You step forward and speak with the proprietor...")
Mock.lines("The locksmith accepts your 3sp, pulls out a set of expensive looking locksmithing tools and unlocks the closed blood-stained gold box with a small 'click' sound.  The item is then returned to you.")
check("unlocked, with the cost noted", box.isLocked == false and tostring(box.note2):find("3sp", 1, true) ~= nil, box.note2)
gap()
check("then opens it to look inside", lastSent() == "open box", lastSent())
Mock.lines("You open the blood-stained gold box.")
gap()
check("and looks inside", lastSent() == "l in box", lastSent())
Mock.lines("Inside the blood-stained gold box you see a rusty iron key.")
check("contents read", box.contents and #box.contents == 1)
DGSell.handleCommand("live off")

print("-- the locksmith never answers")
box.isLocked = true
DGSell.handleCommand("live on")
DGSell.askUnlock(boxIndex)
DGSell.unlock()
Mock.advance(20)
check("gives up with a note", DGSell.state.unlock == false and tostring(box.note2):find("only works at a shop", 1, true) ~= nil, box.note2)
DGSell.handleCommand("live off")

print("-- the options screen")
draw()
local _, optionsButton = firstAt("[Options]")
check("[Options] on the top line", optionsButton ~= nil)
drawn = {}
optionsButton.action()
check("opens over the list", DGSell.state.options and Mock.widgets.DGSellOptionsCover and Mock.widgets.DGSellOptionsCover.isShown)
check("one bordered panel per section", Mock.widgets.DGSellOpt_selling and Mock.widgets.DGSellOpt_selling.style:find("border: 1px solid white", 1, true))
check("panel titles", Mock.widgets.DGSellOptTitle_debug and Mock.widgets.DGSellOptTitle_debug.text:find("Debug", 1, true))
check("the head panel names the version",
  Mock.widgets.DGSellOptTitle_head and Mock.widgets.DGSellOptTitle_head.text:find(DGSell.version, 1, true), Mock.widgets.DGSellOptTitle_head and Mock.widgets.DGSellOptTitle_head.text)
local _, gameOrder = firstAt("[Game order]", "DGSellOptText_list")
check("sort switch shown, current choice filled", firstAt("<black:white>[Backpack, bags, A-Z]", "DGSellOptText_list") ~= nil)
drawn = {}
gameOrder.action()
check("a change is only a draft", DGSell.state.isSorted == true and DGSell.state.options.draft.isSorted == false)
check("'Unsaved changes' shown", firstAt("Unsaved changes", "DGSellOptText_save") ~= nil)
DGSell.exitOptions()
check("exit with unsaved changes asks first", DGSell.state.options and DGSell.state.options.isAskingExit == true)
drawn = {}
DGSell.renderOptions()
check("[Save & exit] [Discard] [Keep editing] offered", firstAt("[Discard]", "DGSellOptText_head") ~= nil
  and firstAt("[Keep editing]", "DGSellOptText_head") ~= nil)
local _, discard = firstAt("[Discard]", "DGSellOptText_head")
discard.action()
check("discard: nothing changed, back to the list", DGSell.state.options == false and DGSell.state.isSorted == true
  and not Mock.widgets.DGSellOptionsCover.isShown)

DGSell.handleCommand("options")
DGSell.setOption("isSorted", false)
for _ = 1, 200 do DGSell.stepOption("gapSeconds", 0.1) end
check("delay stops at 10 s", DGSell.state.options.draft.gapSeconds == 10, DGSell.state.options.draft.gapSeconds)
for _ = 1, 200 do DGSell.stepOption("gapSeconds", -0.1) end
check("and at 0.3 s", math.abs(DGSell.state.options.draft.gapSeconds - 0.3) < 0.001, DGSell.state.options.draft.gapSeconds)
DGSell.stepOption("gapSeconds", 0.2)
DGSell.setOption("isLearnGets", false)
DGSell.stepOption("fontSize", 2)
DGSell.saveOptions(true)
check("save & exit applies the draft", DGSell.state.isSorted == false and DGSell.state.isLearnGets == false
  and math.abs(DGSell.config.gapSeconds - 0.5) < 0.001 and DGSell.state.fontSize == 12, tostring(DGSell.config.gapSeconds) .. " " .. tostring(DGSell.state.fontSize))
local saved = Mock.data("settings.json")
check("and writes settings.json", saved.sort == false and saved.learnGets == false and saved.delay == 0.5, settings())
check("back to the list", DGSell.state.options == false and not Mock.widgets.DGSellOptionsCover.isShown)
send("get mouse")
Mock.lines("You pick up a dead grey mouse.")
local keywordHandle = io.open(Mock.home .. "/DGSell-data/keywords.json")
local keywordText = keywordHandle and keywordHandle:read("*a") or ""
if keywordHandle then keywordHandle:close() end
check("learning from your gets is off now", not keywordText:find("dead grey mouse", 1, true))

print("-- live mode from the options switches at once, after Yes")
DGSell.handleCommand("options")
DGSell.setLiveFromOptions(true)
check("asks before going live", DGSell.state.options.isAskingLive == true and DGSell.config.isLive == false)
DGSell.setLiveFromOptions(true, true)
check("live after Yes, without Save", DGSell.config.isLive == true and DGSell.state.options.isAskingLive == false)
DGSell.setLiveFromOptions(false)
check("back to dry-run at once", DGSell.config.isLive == false)
DGSell.exitOptions()
check("nothing unsaved, so Exit just leaves", DGSell.state.options == false)

print(string.format("\n%d passed, %d failed", passes, failures))
-- [PSEUDO] END PROGRAM
