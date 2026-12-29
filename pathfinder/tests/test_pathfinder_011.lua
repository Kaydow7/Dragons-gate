-- ================================================================
-- Title: test_pathfinder_011.lua
-- Purpose: Replay test for Pathfinder 0.1.1: /walk targets, dry-run and LIVE walks with every stop, shortcuts,
--          the step limit, the window's pages and buttons.
-- Author: Kaydow7
-- Notes: Usage: texlua tests/test_pathfinder_011.lua tests/mudlet_mock.lua src/manifest.lua
--        Game lines: "[N sec. delay]" (observed in game output); the combat line is DGMapper's (TODO: confirm).
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
dofile(arg[1])
local failures, passes = 0, 0
local function check(label, condition, detail)
  if condition then passes = passes + 1; print("PASS  " .. label)
  else failures = failures + 1; print("FAIL  " .. label .. (detail ~= nil and ("  -> " .. tostring(detail)) or "")) end
end
local function said() return Mock.echoSince(0) end
local function clearSaid() Mock.echoed = {} end
local function sentList(from) return table.concat(Mock.sentSince(from), ", ") end

-- [PSEUDO] The fake map: 100 Square -n-> 101 North Road -n-> 103 Gate -go gate-> 104 Yard -e-> 105 Bank
Mock.areas = { [1] = "Training Grounds", [2] = "Spur" }
Mock.map = {
  [100] = { name = "Square", area = 1, exits = { n = 101, e = 102 } },
  [101] = { name = "North Road", area = 1, exits = { s = 100, n = 103 } },
  [102] = { name = "East Road", area = 1, exits = { w = 100 } },
  [103] = { name = "Gate", area = 1, exits = { s = 101 }, special = { ["go gate"] = 104 } },
  [104] = { name = "Yard", area = 2, exits = { e = 105 }, special = { ["go gate"] = 103 } },
  [105] = { name = "Bank", area = 2, exits = { w = 104 } },
  [106] = { name = "Bank", area = 2, exits = {} },
  [200] = { name = "Faraway", area = 2, exits = {} },
}

Mock.loadScript(arg[2])
print("-- start")
check("loads, version 0.1.1", Pathfinder and Pathfinder.version == "0.1.1", Pathfinder and Pathfinder.version)
check("dry-run and limit on at load", Pathfinder.config.isLive == false and Pathfinder.config.isLimitOn == true)
check("three handlers + uninstall", Mock.handlers["gmcp.Room.Info"] and Mock.handlers["sysDataSendRequest"] and Mock.handlers["gmcp.Room.WrongDir"] and true)

print("-- targets")
local id, label = Pathfinder.resolveTarget("105")
check("number is a room", id == 105, label)
id, label = Pathfinder.resolveTarget("north road")
check("exact room name, any case", id == 101, label)
id, label = Pathfinder.resolveTarget("Bank")
check("two rooms with one name: refused, numbers listed", id == nil and label:find("105, 106", 1, true), label)
id, label = Pathfinder.resolveTarget("nowhere")
check("unknown target explained", id == nil and label:find("No room number, shortcut or room", 1, true), label)

print("-- shortcuts")
clearSaid()
Pathfinder.handleCommand("mark home")
check("mark before the room is known: refused", said():find("isn't known yet", 1, true), said())
Mock.enterRoom(100)
check("room from GMCP", Pathfinder.state.roomId == 100)
Pathfinder.handleCommand("mark home")
check("mark home saves room 100", Pathfinder.state.shortcuts[1] and Pathfinder.state.shortcuts[1].room == 100)
check("shortcuts.json written", (Mock.data("shortcuts.json").shortcuts or {})[1] and Mock.data("shortcuts.json").shortcuts[1].name == "home")
Pathfinder.handleCommand("mark Vault 105")
check("mark with a room number, name lower-cased", Pathfinder.state.shortcuts[2] and Pathfinder.state.shortcuts[2].name == "vault")
for _, bad in ipairs({ "north", "go", "123", "a", "has space", "home", "stop" }) do
  local isAdded, message = Pathfinder.addShortcut(bad, 101)
  check("name refused: " .. bad, not isAdded, message)
end
local isAdded, message = Pathfinder.addShortcut("far", 999)
check("room not on the map refused", not isAdded and message:find("isn't on the map", 1, true), message)
id = Pathfinder.resolveTarget("VAULT")
check("shortcut resolves (any case)", id == 105)
Pathfinder.handleCommand("rename vault money")
check("rename", Pathfinder.resolveTarget("money") == 105 and not Pathfinder.resolveTarget("vault"))
clearSaid(); Pathfinder.handleCommand("here")
check("/walk here names the room and its shortcut", said():find("Room 100 Square (Training Grounds). Shortcuts here: home", 1, true), said())
clearSaid(); Pathfinder.handleCommand("list")
check("/walk list", said():find("2 shortcuts", 1, true) and said():find("money", 1, true), said())

print("-- dry-run")
local mark = #Mock.sent
clearSaid(); Pathfinder.handleCommand("money")
check("dry-run sends nothing", #Mock.sent == mark, sentList(mark))
check("dry-run prints the route with the gate", said():find("north, north, go gate, east", 1, true), said())
clearSaid(); Pathfinder.handleCommand("200")
check("no path refused", said():find("no path from 100 to 200", 1, true), said())
clearSaid(); Pathfinder.handleCommand("100")
check("already there refused", said():find("already in room 100", 1, true), said())

print("-- LIVE walk")
Pathfinder.handleCommand("live on")
check("live on", Pathfinder.config.isLive)
mark = #Mock.sent
Pathfinder.handleCommand("money")
check("first step sent", Mock.sent[mark + 1] == "north", sentList(mark))
Mock.enterRoom(101)
check("waits for the pause before the next step", #Mock.sent == mark + 1)
Mock.advance(0.5)
check("second step after the pause", Mock.sent[mark + 2] == "north", sentList(mark))
Mock.enterRoom(103); Mock.advance(0.5)
check("special exit sent as typed", Mock.sent[mark + 3] == "go gate", sentList(mark))
Mock.enterRoom(104)
Mock.fireRegex("sec\\. delay", "[3 sec. delay]", { "3" })
Mock.advance(0.5)
check("a delay holds the next step", #Mock.sent == mark + 3, sentList(mark))
Mock.advance(3.5)
check("after the delay: east", Mock.sent[mark + 4] == "east", sentList(mark))
clearSaid(); Mock.enterRoom(105)
check("arrived, walk over", not Pathfinder.state.walk and said():find("Arrived at 105", 1, true), said())

print("-- stops")
Mock.enterRoom(100)
mark = #Mock.sent
Pathfinder.handleCommand("103")
Mock.enterRoom(102)
check("wrong room stops", not Pathfinder.state.walk)
Mock.enterRoom(100)
Pathfinder.handleCommand("103")
clearSaid(); Mock.advance(Pathfinder.config.stepTimeout + 1)
check("timeout stops", not Pathfinder.state.walk and said():find("no new room within", 1, true), said())
Pathfinder.handleCommand("103")
clearSaid(); raiseEvent("gmcp.Room.WrongDir")
check("game refusing the direction stops", not Pathfinder.state.walk and said():find("refused", 1, true), said())
Pathfinder.handleCommand("103")
send("east", true)
check("another move sent stops", not Pathfinder.state.walk)
Pathfinder.handleCommand("103")
Mock.fireRegex("combat", "You cannot do that while in combat!")
check("combat line stops", not Pathfinder.state.walk)
Pathfinder.handleCommand("103")
Pathfinder.handleCommand("stop")
check("/walk stop", not Pathfinder.state.walk)
Pathfinder.handleCommand("103")
Pathfinder.handleCommand("live off")
check("live off stops the walk", not Pathfinder.state.walk and not Pathfinder.config.isLive)
check("no timers left behind", next(Mock.timers) == nil)

print("-- step limit and other walkers")
Pathfinder.handleCommand("live on")
Pathfinder.config.maxSteps = 2
mark = #Mock.sent
clearSaid(); Pathfinder.handleCommand("money")
check("over the limit refused", #Mock.sent == mark and said():find("over your limit of 2", 1, true), said())
Pathfinder.handleCommand("limit off")
Pathfinder.handleCommand("money")
check("limit off: walks", Pathfinder.state.walk and Mock.sent[mark + 1] == "north")
Pathfinder.handleCommand("stop")
Pathfinder.handleCommand("limit on")
Pathfinder.config.maxSteps = 120
DGMapper = { state = { walk = { targetId = 1 } } }
clearSaid(); Pathfinder.handleCommand("103")
check("refused while DGMapper walks", not Pathfinder.state.walk and said():find("DGMapper is walking", 1, true), said())
DGMapper = nil
Pathfinder.handleCommand("live off")

print("-- window")
local isOk, problem = pcall(Pathfinder.showWindow, "shortcuts")
check("shortcuts page draws", isOk, problem)
local function link(text)
  for index = #Mock.links, 1, -1 do if tostring(Mock.links[index].text):find(text, 1, true) then return Mock.links[index] end end
end
check("[Walk] and [Remove] links", link("[Walk]") and link("[Remove]"))
check("[Add current room] link", link("[Add current room]"))
link("[Remove]").action()
check("[Remove] asks first", Pathfinder.state.ask and Pathfinder.state.ask.kind == "remove")
local removing = Pathfinder.state.ask.name
link("[Yes]").action()
check("[Yes] removes it", not Pathfinder.resolveTarget(removing) or removing == "money" and Pathfinder.resolveTarget("money") == nil)
link("[Walking]").action()
check("walking page", Pathfinder.state.page == "walking" and link("[Step timeout]") == nil and link("[DRY-RUN]"))
link("[live]").action()
check("LIVE asks first", Pathfinder.state.ask and Pathfinder.state.ask.kind == "live" and not Pathfinder.config.isLive)
link("[Yes]").action()
check("[Yes] turns LIVE on", Pathfinder.config.isLive)
link("[off]").action()
check("limit off asks first", Pathfinder.state.ask and Pathfinder.state.ask.kind == "limit" and Pathfinder.config.isLimitOn)
link("[Yes]").action()
check("[Yes] turns the limit off", not Pathfinder.config.isLimitOn)
local before = Pathfinder.config.fontSize
link("[+]").action()
check("stepper saves (text size, the last [+])", Mock.data("settings.json").fontSize == before + 1, Mock.dataText("settings.json"))
Pathfinder.handleCommand("live off"); Pathfinder.handleCommand("limit on")
Geyser.CommandLine = Geyser.Label
isOk, problem = pcall(Pathfinder.showWindow, "shortcuts")
check("draws with input boxes too (Mudlet 4.10+)", isOk, problem)
link("[Add current room]").action()
check("[Add current room] opens the name box", Pathfinder.state.form.isAddingCurrent)

print("-- saved data")
Pathfinder.state.shortcuts = {}
Mock.loadScript("src/game/shortcuts.lua")
Pathfinder._p.loadShortcuts()
check("shortcuts read back from the file", Pathfinder._p.findShortcut("home") ~= nil)
local handle = io.open(Mock.home .. "/Pathfinder-data/shortcuts.json", "w"); handle:write("{ broken"); handle:close()
Pathfinder._p.loadShortcuts()
isAdded = Pathfinder.addShortcut("newone", 101)
check("broken file: nothing saved over it", not isAdded and Mock.dataText("shortcuts.json") == "{ broken")

print(string.format("== %d passed, %d failed", passes, failures))
-- [PSEUDO] END PROGRAM
