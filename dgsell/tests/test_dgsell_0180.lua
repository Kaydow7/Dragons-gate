-- ================================================================
-- Title: test_dgsell_0180.lua
-- Purpose: Replay test for DGSell 0.18.0: the menu bar ([Settings] -> [Options] / [Lists and keywords], [Help],
--          [Close]), the Lists and keywords page, and no-sell entries made of a keyword plus an optional full name.
-- Author: Claude (for Kaydow7), Dragon's Gate Mudlet project
-- Notes: Usage: texlua tests/test_dgsell_0180.lua tests/mudlet_mock.lua src/manifest.lua
--        Agreed on the design canvas (2026-12-09). Item names from Kaydow7's log ("You remove the double-edged
--        copper war blade from your open large leather backpack.").
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
dofile(arg[1])
-- [PSEUDO] Geyser.CommandLine (Mudlet 4.10+): remembers its action and text; getCmdLine reads the text
Mock.cmdLines = {}
Geyser.CommandLine = { new = function(_, constraints)
  local widget = { name = constraints.name, isShown = true }
  function widget.show(self) self.isShown = true end
  function widget.hide(self) self.isShown = false end
  function widget.move() end
  function widget.resize() end
  function widget.setStyleSheet() end
  function widget.setAction(self, action) self.action = action end
  function widget.print(self, text) Mock.cmdLines[self.name] = text end
  function widget.clear(self) Mock.cmdLines[self.name] = "" end
  Mock.widgets[widget.name] = widget
  return widget
end }
function getCmdLine(name) return Mock.cmdLines[name] or "" end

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
local function find(text, console)
  for position, entry in ipairs(drawn) do
    if (not console or entry.console == console) and string.find(entry.text, text, 1, true) then return entry, position end
  end
  return nil
end
local function click(text, console)
  local entry = find(text, console)
  if not entry or not entry.action then return false end
  drawn = {}
  entry.action()
  return true
end

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
local carried = "  A heavy iron war axe [8.0 lbs]\n  A double-edged copper war blade [6.0 lbs]\n"
  .. "  An ebony handled silver war hammer [7.0 lbs]\n  A long bronze dagger [0.2 lbs]\n"
Mock.lines("Items equipped:\n\nItems carried:\n\n" .. carried
  .. "\nYou have 10 silver pieces and 0 gold pieces.\n\nYour inventory totals 21.2 lbs.")

print("-- the list: menu bar first, Font Size without v")
drawn = {}
DGSell.render()
local first = drawn[1] or {}
check("[Settings] is the first thing drawn", tostring(first.text):find("[Settings]", 1, true), first.text)
check("[Help] and [Close] grey on the list", find("<dim_grey>[Help]  [Close]") ~= nil)
local sizeText = (find("[Font Size: ") or {}).text or ""
check("[Font Size: N] has no v", sizeText:find("%[Font Size: %d+%]") ~= nil, sizeText)
check("[Settings] opens its menu", click("[Settings]") and DGSell.state.isSettingsMenuOpen)
DGSell.render()
check("menu shows [Options] and [Lists and keywords]", find("[Options]<reset>") and find("[Lists and keywords]"))

print("-- [Lists and keywords] opens its own settings page")
click("[Lists and keywords]")
local options = DGSell.state.options
check("settings screen open on the lists page", options and options.page == "lists", options and options.page)
check("menu bar panel with [Settings] lit", find("<black:white>[Settings]", "DGSellOptText_menu") ~= nil)
check("[Lists and keywords] lit in the open menu", find("<black:white>[Lists and keywords]", "DGSellOptText_menu") ~= nil)
check("head title names the page", Mock.widgets.DGSellOptTitle_head.text:find("Lists and keywords", 1, true), Mock.widgets.DGSellOptTitle_head.text)
check("options-page panels hidden", Mock.widgets.DGSellOpt_selling == nil or not Mock.widgets.DGSellOpt_selling.isShown)
check("menu bar has a bottom border only", Mock.widgets.DGSellOpt_menu.style:find("border-bottom: 1px solid white", 1, true))
check("no-sell list panel shows the backpack default", find("backpack", "DGSellOptText_nosell") ~= nil)

print("-- [Help] and [Close]")
check("[Help] works here", click("[Help]", "DGSellOptText_menu") and options.isHelpOpen)
check("help panel shown", Mock.widgets.DGSellOpt_help and Mock.widgets.DGSellOpt_help.isShown)
check("help explains the appraise check", find("shop appraise 2 war", "DGSellOptText_help") ~= nil)
check("[Close] on the menu bar closes it", click("[Close]", "DGSellOptText_menu") and not options.isHelpOpen)
check("help panel hidden", not Mock.widgets.DGSellOpt_help.isShown)

print("-- [Add]: two input boxes, keyword then full name")
check("[Add] opens the form", click("[Add]", "DGSellOptText_lists") and options.isAddOpen)
local keywordBox, nameBox = Mock.widgets.DGSellNoSellKeyword, Mock.widgets.DGSellNoSellName
check("two input boxes", keywordBox and nameBox and keywordBox.isShown)
check("asks for the keyword first", find("Type the keyword first.", "DGSellOptText_nosellAdd") ~= nil)
keywordBox.action("war")
check("keyword alone: yellow warning naming the carried war items",
  find("<yellow>Every item that answers to", "DGSellOptText_nosellAdd")
  and find("war axe, double-edged copper war blade, ebony handled silver war hammer", "DGSellOptText_nosellAdd"))
nameBox.action("a heavy iron war axe")
check("with a name: only the axe, and what still sells after a check",
  find("Only the heavy iron war axe.", "DGSellOptText_nosellAdd")
  and find("Still sells, after an appraise check: double-edged copper war blade, ebony handled silver war hammer", "DGSellOptText_nosellAdd"))
Mock.cmdLines.DGSellNoSellName = "long bronze dagger"
nameBox.action("long bronze dagger")
check("a name with no word starting with the keyword is refused", find("<red>No word in", "DGSellOptText_nosellAdd") ~= nil)
Mock.cmdLines.DGSellNoSellKeyword, Mock.cmdLines.DGSellNoSellName = "war", "heavy iron war axe"
check("[Add] adds it", click("[Add]", "DGSellOptText_nosellAdd") and options.isAddOk, options.addResult)
local saved = Mock.data("no-sell.json")
check("no-sell.json: the axe, with its keyword", saved.items["heavy iron war axe"] and saved.keywords["heavy iron war axe"] == "war",
  Mock.dataText("no-sell.json"))
local record = Mock.keywordRecord("heavy iron war axe")
check("keywords.json: war saved for the axe, typed by you", record.keywords and record.keywords[1] == "war"
  and record.learned.war.from == "you typed it", Mock.dataText("keywords.json"))
check("boxes cleared", Mock.cmdLines.DGSellNoSellKeyword == "" and Mock.cmdLines.DGSellNoSellName == "")
check("list row: war = heavy iron war axe, only this item",
  find("<gray> = heavy iron war axe<reset><gray>   only this item", "DGSellOptText_nosell") ~= nil)
check("adding it twice says so", (function()
  Mock.cmdLines.DGSellNoSellKeyword, Mock.cmdLines.DGSellNoSellName = "war", "heavy iron war axe"
  click("[Add]", "DGSellOptText_nosellAdd")
  return options.addResult == "Already on the list."
end)(), options.addResult)

print("-- what it keeps")
check("the axe is no-sell", DGSell.keywords.isNoSell("a heavy iron war axe"))
check("the war blade still sells", not DGSell.keywords.isNoSell("a double-edged copper war blade"))
check("the war hammer still sells", not DGSell.keywords.isNoSell("an ebony handled silver war hammer"))

print("-- typing it")
DGSell.handleCommand("nosell add hammer")
check("keyword alone covers every hammer", DGSell.keywords.isNoSell("an ebony handled silver war hammer"))
DGSell.handleCommand("nosell add blade = a double-edged copper war blade")
check("keyword = name from the command", Mock.data("no-sell.json").keywords["double-edged copper war blade"] == "blade")
local before = Mock.dataText("no-sell.json")
DGSell.handleCommand("nosell add sword = a long bronze dagger")
check("a bad keyword is refused, nothing saved", Mock.dataText("no-sell.json") == before)
check("[Remove] takes a row off", (function()
  DGSell.renderOptions()
  click("[Remove]", "DGSellOptText_nosell")
  return not Mock.data("no-sell.json").items.backpack
end)(), Mock.dataText("no-sell.json"))

print("-- [Options] in the menu switches page; Save covers both")
click("[Options]", "DGSellOptText_menu")
check("options page", options.page == "options" and Mock.widgets.DGSellOpt_selling.isShown)
check("lists-page panels hidden", not Mock.widgets.DGSellOpt_nosell.isShown and not Mock.widgets.DGSellOpt_nosellAdd.isShown)
check("[Help] grey on the options page", find("<dim_grey>[Help]", "DGSellOptText_menu") ~= nil)
DGSell.handleCommand("lists")
check("dgsell lists opens the lists page", DGSell.state.options.page == "lists")

print("-- no RGB colour codes (cecho prints them as text)")
DGSell.render()
DGSell.renderOptions()
local isRgbFound = false
for _, entry in ipairs(drawn) do if tostring(entry.text):find("<%d+,%d+,%d+>") then isRgbFound = true end end
check("only named colours", not isRgbFound)

print(string.format("%d passed, %d failed", passes, failures))
-- [PSEUDO] END PROGRAM
