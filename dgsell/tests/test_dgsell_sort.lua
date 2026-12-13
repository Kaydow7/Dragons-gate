-- ================================================================
-- Title: test_dgsell_sort.lua
-- Purpose: Replay test for DGSell sorting (0.13.0; backpack first and grey no-sell bags 0.13.2): bags first, then A-Z, drawn only.
-- Author: Claude (for Kaydow7), Dragon's Gate Mudlet project
-- Notes: Usage: texlua tests/test_dgsell_sort.lua tests/mudlet_mock.lua src/manifest.lua
--        Checks that sorting changes the drawing order only: every row keeps the same "would send" target
--        ("2 dagger", "2 sack"), and clicking a row still ticks the item it shows.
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

-- [PSEUDO] Record the window's links (the mock's cechoLink draws nothing)
local links = {}
function cechoLink(_, text, action, hint) links[#links + 1] = { text = text, action = action, hint = hint } end
local function draw()
  links = {}
  DGSell.render()
end
--- Item rows in drawing order: links whose text holds a tick box and an item name.
local function rows()
  local found = {}
  for _, entry in ipairs(links) do
    local name = string.match(entry.text, "%[[ x%-]%] (.-)<reset>$")
    if name then found[#found + 1] = { name = name, hint = entry.hint, action = entry.action } end
  end
  return found
end
local function names(list)
  local parts = {}
  for _, row in ipairs(list) do parts[#parts + 1] = row.name end
  return table.concat(parts, " | ")
end
--- name#copy -> hint, so look-alike rows are compared copy by copy.
local function hintsByName(list)
  local seen, result = {}, {}
  for _, row in ipairs(list) do
    seen[row.name] = (seen[row.name] or 0) + 1
    result[row.name .. "#" .. seen[row.name]] = row.hint
  end
  return result
end

Mock.lines("[Academy Pawn]")
DGSell.handleCommand("")
Mock.lines("Items equipped:\n\n  A long bronze dagger [0.2 lbs] (wielded)\n\nItems carried:\n\n"
  .. "  A long bronze dagger [0.2 lbs]\n"
  .. "  A closed canvas sack [1.0 lbs]\n"
  .. "  A crisp red apple [0.1 lbs]\n"
  .. "  An open worn leather backpack [2.0 lbs]\n"
  .. "  An open faded bronze coffer [8.4 lbs]\n"
  .. "  A long bronze dagger [0.2 lbs]\n"
  .. "  A closed brown sack [1.0 lbs]\n"
  .. "\nYou have 10 silver pieces and 0 gold pieces.\n\nYour inventory totals 11.1 lbs.")
check("inventory read in game order", #DGSell.state.items == 7 and DGSell.state.items[1].name == "A long bronze dagger",
  #DGSell.state.items)

print("-- sort on by default")
check("sort is on by default", DGSell.state.isSorted == true)
draw()
local sorted = rows()
check("bags first A-Z, then items A-Z (look-alikes keep game order)",
  names(sorted) == "A closed brown sack | A closed canvas sack | An open faded bronze coffer"
    .. " | A crisp red apple | A long bronze dagger | A long bronze dagger", names(sorted))
--- Position of the first window link whose text holds <text>, and that link.
local function linkAt(text)
  for position, entry in ipairs(links) do
    if string.find(entry.text, text, 1, true) then return position, entry end
  end
  return nil
end
local backpackAt, backpackLink = linkAt("worn leather backpack")
local brownAt = linkAt("closed brown sack")
local appleAt = linkAt("crisp red apple")
check("backpack drawn before the other bags", backpackAt and brownAt and backpackAt < brownAt, tostring(backpackAt) .. " vs " .. tostring(brownAt))
check("backpack (no-sell by default) drawn grey", backpackLink and string.find(backpackLink.text, "^<gray>") ~= nil,
  backpackLink and backpackLink.text)
check("its name still opens it", backpackLink and string.find(backpackLink.hint, "no-sell", 1, true) ~= nil, backpackLink and backpackLink.hint)
check("a sellable bag stays white", (select(2, linkAt("[ ] A closed brown sack")) or {}).text:find("^<white>") ~= nil)
local isButtonShown = false
for _, entry in ipairs(links) do if string.find(entry.text, "[Sort: bags, A-Z]", 1, true) then isButtonShown = true end end
check("[Sort: bags, A-Z] button shown", isButtonShown)

print("-- the game's order with sort off")
DGSell.handleCommand("sort off")
draw()
local unsorted = rows()
local backpackOff = linkAt("worn leather backpack")
check("sort off: the no-sell backpack still comes first (0.15.0)", backpackOff and backpackOff < linkAt("crisp red apple"))
check("sort off draws the game's order",
  names(unsorted) == "A long bronze dagger | A closed canvas sack | A crisp red apple | An open faded bronze coffer"
    .. " | A long bronze dagger | A closed brown sack", names(unsorted))
check("setting saved as off", Mock.data("settings.json").sort == false, Mock.dataText("settings.json"))

print("-- every row sends the same target either way")
local before, after = hintsByName(unsorted), hintsByName(sorted)
local isSame, differences = true, {}
for key, hint in pairs(before) do
  if after[key] ~= hint then isSame = false; differences[#differences + 1] = key .. ": " .. tostring(hint) .. " vs " .. tostring(after[key]) end
end
check("same 'would send' target for every row", isSame, table.concat(differences, "; "))
check("second carried dagger is still '3 dagger' (worn one counts first)", before["A long bronze dagger#2"] ~= nil
  and before["A long bronze dagger#2"]:find("would send: 3 dagger", 1, true) ~= nil, before["A long bronze dagger#2"])
check("brown sack is still '2 sack'", tostring(after["A closed brown sack#1"]):find("would send: 2 sack", 1, true) ~= nil,
  after["A closed brown sack#1"])

print("-- clicking a sorted row ticks that item")
DGSell.handleCommand("sort on")
draw()
local apple = rows()[4]
apple.action()
check("clicked the apple row: the apple is ticked, nothing else",
  DGSell.state.items[3].isChecked == true and not DGSell.state.items[1].isChecked and not DGSell.state.items[6].isChecked,
  apple.name)
DGSell.checkAll(false)

print("-- inside a bag: bags first, then A-Z, same targets")
local coffer
for _, item in ipairs(DGSell.state.items) do if item.name == "An open faded bronze coffer" then coffer = item end end
coffer.contents = {
  { name = "a long bronze dagger" }, { name = "some stale bread" }, { name = "a closed tiny pouch" },
  { name = "a long bronze dagger" },
}
coffer.isOpen = true
draw()
local sortedInside = {}
for _, row in ipairs(rows()) do
  if row.name == "a long bronze dagger" or row.name == "some stale bread" or row.name == "a closed tiny pouch" then
    sortedInside[#sortedInside + 1] = row
  end
end
check("bag contents: the pouch first, then A-Z",
  names(sortedInside) == "a closed tiny pouch | a long bronze dagger | a long bronze dagger | some stale bread",
  names(sortedInside))
DGSell.handleCommand("sort off")
draw()
local unsortedInside = {}
for _, row in ipairs(rows()) do
  if row.name == "a long bronze dagger" or row.name == "some stale bread" or row.name == "a closed tiny pouch" then
    unsortedInside[#unsortedInside + 1] = row
  end
end
check("bag contents in game order with sort off",
  names(unsortedInside) == "a long bronze dagger | some stale bread | a closed tiny pouch | a long bronze dagger",
  names(unsortedInside))
local insideBefore, insideAfter = hintsByName(unsortedInside), hintsByName(sortedInside)
local isInsideSame = true
for key, hint in pairs(insideBefore) do if insideAfter[key] ~= hint then isInsideSame = false end end
check("same 'get ... from coffer' target for every bag row", isInsideSame)
check("second dagger in the coffer is still '2 dagger'",
  tostring(insideBefore["a long bronze dagger#2"]):find("get 2 dagger from coffer", 1, true) ~= nil,
  insideBefore["a long bronze dagger#2"])

print("-- a sorted click inside the bag ticks that child")
DGSell.handleCommand("sort on")
draw()
for _, row in ipairs(rows()) do if row.name == "some stale bread" then row.action() end end
check("clicked bread: bread (child 2) ticked only", coffer.contents[2].isChecked == true and not coffer.contents[1].isChecked
  and not coffer.contents[4].isChecked)

print("-- status command")
local mark = #Mock.echoed
DGSell.handleCommand("sort")
check("'dgsell sort' reports the setting", Mock.echoSince(mark):find("Sort is on", 1, true) ~= nil)

print(string.format("\n%d passed, %d failed", passes, failures))
-- [PSEUDO] END PROGRAM
