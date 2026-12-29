-- Minimal Mudlet stand-in for replaying game lines through a package script (texlua / Lua 5.3).
-- Copied from DGSell's tests/mudlet_mock.lua (2026-12-27); Pathfinder additions at the end: colours, a fake map, GMCP rooms.
unpack = unpack or table.unpack
loadstring = loadstring or load

Mock = { sent = {}, echoed = {}, timers = {}, nextTimerId = 0, handlers = {}, home = os.getenv("MOCK_HOME") or "/tmp/mockhome" }
os.execute("mkdir -p " .. Mock.home)

local function record(text) Mock.echoed[#Mock.echoed + 1] = tostring(text) end
function echo(a, b) record(b or a) end
function cecho(a, b) record(b or a) end
function decho(a, b) record(b or a) end
function hecho(a, b) record(b or a) end
function debugc() end
function display() end
function getMudletHomeDir() return Mock.home end
function getOS() return "mac" end
function getPackages() return { "getDB" } end
function getLineNumber() return 0 end
function getColumnNumber() return 0 end
function getLines() return { "" } end
function getCurrentLine() return "" end
function selectSection() return false end
function deselect() end
function moveCursor() return false end
function resetFormat() end
function setBold() end
function setUnderline() end
function setHexFgColor() end
function setHexBgColor() end
function gagLine() end
function installPackage() end
function uninstallPackage() end
function raiseEvent(name, ...)
  for _, handler in pairs(Mock.handlers[name] or {}) do handler(name, ...) end
end
function registerAnonymousEventHandler(name, fn)
  Mock.handlers[name] = Mock.handlers[name] or {}
  local id = #Mock.handlers[name] + 1 + 1000 * (#Mock.sent + 1)
  Mock.handlers[name][id] = fn
  return id
end
function killAnonymousEventHandler(id)
  for _, list in pairs(Mock.handlers) do list[id] = nil end
  return true
end
function tempTimer(seconds, fn)
  Mock.nextTimerId = Mock.nextTimerId + 1
  Mock.timers[Mock.nextTimerId] = { seconds = seconds, fn = fn }
  return Mock.nextTimerId
end
function killTimer(id) Mock.timers[id] = nil; return true end
function send(command)
  Mock.sent[#Mock.sent + 1] = command
  raiseEvent("sysDataSendRequest", command)
  return true
end
function sendAll(...) for _, c in ipairs({ ... }) do send(c) end end
gmcp = {}

--- Fire every pending timer once (simulates time passing past all waits).
function Mock.fireTimers()
  local pending = Mock.timers
  Mock.timers = {}
  for _, timer in pairs(pending) do timer.fn() end
end

-- [PSEUDO] Tiny JSON for yajl.to_string / yajl.to_value
local function encode(value, indent)
  local kind = type(value)
  if kind == "table" then
    local isArray = #value > 0 or next(value) == nil
    local parts = {}
    if isArray and #value > 0 then
      for _, item in ipairs(value) do parts[#parts + 1] = encode(item) end
      return "[" .. table.concat(parts, ",") .. "]"
    end
    if next(value) == nil then return "{}" end
    local keys = {}
    for key in pairs(value) do keys[#keys + 1] = tostring(key) end
    table.sort(keys)
    for _, key in ipairs(keys) do
      local item = value[key]
      if item == nil then item = value[tonumber(key)] end
      parts[#parts + 1] = string.format("%q", key) .. ":" .. encode(item)
    end
    return "{" .. table.concat(parts, ",") .. "}"
  elseif kind == "string" then
    return '"' .. value:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
  elseif kind == "number" then
    return tostring(value)
  elseif kind == "boolean" then
    return tostring(value)
  end
  return "null"
end
local function decode(text)
  local position = 1
  local function skip() position = text:find("[^%s]", position) or #text + 1 end
  local parseValue
  local function parseString()
    local out = {}
    position = position + 1
    while true do
      local c = text:sub(position, position)
      if c == "" then error("unterminated string") end
      if c == '"' then position = position + 1; break end
      if c == "\\" then
        local n = text:sub(position + 1, position + 1)
        if n == "u" then
          out[#out + 1] = utf8.char(tonumber(text:sub(position + 2, position + 5), 16))
          position = position + 6
        else
          out[#out + 1] = ({ n = "\n", t = "\t", r = "\r", b = "\b", f = "\f" })[n] or n
          position = position + 2
        end
      else
        out[#out + 1] = c
        position = position + 1
      end
    end
    return table.concat(out)
  end
  parseValue = function()
    skip()
    local c = text:sub(position, position)
    if c == "{" then
      local result = {}
      position = position + 1
      skip()
      if text:sub(position, position) == "}" then position = position + 1; return result end
      while true do
        skip()
        if text:sub(position, position) ~= '"' then error("expected a key at " .. position) end
        local key = parseString()
        skip(); position = position + 1
        result[key] = parseValue()
        skip()
        local d = text:sub(position, position); position = position + 1
        if d == "}" then return result end
        if d ~= "," then error("expected , or } at " .. position) end
      end
    elseif c == "[" then
      local result = {}
      position = position + 1
      skip()
      if text:sub(position, position) == "]" then position = position + 1; return result end
      while true do
        result[#result + 1] = parseValue()
        skip()
        local d = text:sub(position, position); position = position + 1
        if d == "]" then return result end
        if d ~= "," then error("expected , or ] at " .. position) end
      end
    elseif c == '"' then
      return parseString()
    elseif text:sub(position, position + 3) == "true" then position = position + 4; return true
    elseif text:sub(position, position + 4) == "false" then position = position + 5; return false
    elseif text:sub(position, position + 3) == "null" then position = position + 4; return nil
    end
    local number = text:match("^-?[%d%.eE+-]+", position)
    if not number then error("unexpected text at " .. position) end
    position = position + #number
    return tonumber(number)
  end
  return parseValue()
end
yajl = { to_string = function(v) return encode(v) end, to_value = function(t) return decode(t) end }

--- Load one script body (Lua source text) into the mock. Given src/manifest.lua, load every file it lists,
--- in order, each as its own chunk (as Mudlet runs each script item), so a local never leaks between files.
function Mock.loadScript(path)
  if path:match("manifest%.lua$") then
    local folder = path:match("^(.*)/[^/]*$") or "."
    for _, relativePath in ipairs(dofile(path)) do Mock.loadScript(folder .. "/" .. relativePath) end
    return
  end
  local handle = assert(io.open(path, "r"))
  local source = handle:read("*a")
  handle:close()
  local chunk = assert(load(source, "@" .. path))
  chunk()
end

--- Feed game output lines.
function Mock.lines(block)
  for rawLine in (block .. "\n"):gmatch("(.-)\n") do
    if Mock.onLine then Mock.onLine(rawLine) end
  end
end

--- Commands sent since the given index.
function Mock.sentSince(index)
  local out = {}
  for at = index + 1, #Mock.sent do out[#out + 1] = Mock.sent[at] end
  return out
end

function Mock.echoSince(index)
  local out = {}
  for at = index + 1, #Mock.echoed do out[#out + 1] = Mock.echoed[at] end
  return table.concat(out)
end

-- [PSEUDO] Extra stand-ins used by DGSell
Mock.triggers = {}
Mock.nextTriggerId = 0
function tempRegexTrigger(pattern, fn)
  Mock.nextTriggerId = Mock.nextTriggerId + 1
  Mock.triggers[Mock.nextTriggerId] = { pattern = pattern, fn = fn }
  return Mock.nextTriggerId
end
function killTrigger(id) Mock.triggers[id] = nil; return true end
Mock.links = {}
function cechoLink(a, b, c)
  if type(b) == "string" then Mock.links[#Mock.links + 1] = { text = b, action = c }
  else Mock.links[#Mock.links + 1] = { text = a, action = b } end
end
-- [PSEUDO] Aliases and packages (0.19.0): Mock.aliases[id] = { pattern, func }; Mock.packages = installed names
Mock.aliases, Mock.packages = {}, {}
local aliasCount = 0
function tempAlias(pattern, func) aliasCount = aliasCount + 1; Mock.aliases[aliasCount] = { pattern = pattern, func = func }; return aliasCount end
function killAlias(id) Mock.aliases[id] = nil; return true end
function getPackages() return Mock.packages end
--- Run the first alias whose pattern matches the typed text, like Mudlet would (matches[2] = first capture).
--- Handles the few regex forms DGSell uses: \\s \\S \\. (?:a|b) and an optional "(?:\\s+\\S+)?".
local function luaPatterns(regex)
  local out = { regex }
  local function expand(list, find, options)
    local result = {}
    for _, pattern in ipairs(list) do
      local at = pattern:find(find, 1, true)
      if at then
        for _, option in ipairs(options) do result[#result + 1] = pattern:sub(1, at - 1) .. option .. pattern:sub(at + #find) end
      else
        result[#result + 1] = pattern
      end
    end
    return result
  end
  out = expand(out, "(?:strip|search)", { "strip", "search" })
  out = expand(out, "(?:\\s+\\S+)?", { "\\s+\\S+", "" })
  for index, pattern in ipairs(out) do
    pattern = pattern:gsub("%%", "%%%%"):gsub("%.", "%%."):gsub("\\%%%.", "%%."):gsub("\\s", "%%s"):gsub("\\S", "%%S")
    out[index] = pattern
  end
  return out
end
function Mock.typeCommand(text)
  for _, alias in pairs(Mock.aliases) do
    for _, pattern in ipairs(luaPatterns(alias.pattern)) do
      local captures = { text:match(pattern) }
      if captures[1] ~= nil then
        matches = { text }
        if pattern:find("%(") then for i, c in ipairs(captures) do matches[i + 1] = c end end
        alias.func()
        return true
      end
    end
  end
  return false
end
function clearWindow() end
-- [PSEUDO] Geyser widgets: each new() returns an object that records its name, visibility and label text
Mock.widgets = {}
local function widgetClass()
  return { new = function(_, constraints)
    local widget = { name = constraints and constraints.name or "widget", isShown = true, text = "", style = "" }
    function widget.show(self) self.isShown = true end
    function widget.hide(self) self.isShown = false end
    function widget.move() end
    function widget.resize() end
    function widget.echo(self, text) self.text = text end
    function widget.setStyleSheet(self, style) self.style = style end
    Mock.widgets[widget.name] = widget
    return widget
  end }
end
Geyser = { UserWindow = widgetClass(), Label = widgetClass(), MiniConsole = widgetClass(), ScrollBox = widgetClass() }
function printCmdLine(text) Mock.commandLine = text end
function calcFontSize(size) return math.ceil(size * 0.6), math.ceil(size * 1.4) end
lfs = {
  attributes = function(path) local h = io.open(path .. "/.probe", "w"); if h then h:close(); os.remove(path .. "/.probe"); return {} end return nil end,
  mkdir = function(path) os.execute("mkdir -p '" .. path .. "'"); return true end,
}

--- Run every catch-all temp trigger for one line (Mudlet's "line" global is set first).
function Mock.fireLineTriggers(rawLine)
  line = rawLine
  local ids = {}
  for id in pairs(Mock.triggers) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local trigger = Mock.triggers[id]
    if trigger and trigger.pattern == "^" then trigger.fn() end
  end
end

--- Fire timers due within <limit> seconds, shortest first, skipping any killed meanwhile.
function Mock.advance(limit)
  for _ = 1, 200 do
    local bestId, bestSeconds = nil, nil
    for id, timer in pairs(Mock.timers) do
      if timer.seconds <= limit and (not bestSeconds or timer.seconds < bestSeconds or (timer.seconds == bestSeconds and id < bestId)) then
        bestId, bestSeconds = id, timer.seconds
      end
    end
    if not bestId then return end
    local timer = Mock.timers[bestId]
    Mock.timers[bestId] = nil
    timer.fn()
  end
end

function getFontSize() return 10 end
function setFont(_, font) Mock.font = font; return true end
function setFontSize(_, size) Mock.fontSize = size; return true end

-- [PSEUDO] Gagging: count deleted lines and whether each send was echoed
Mock.deleted = 0
function deleteLine() Mock.deleted = Mock.deleted + 1 end
Mock.echoFlags = {}
local realSend = send
function send(command, isShown)
  Mock.echoFlags[#Mock.sent + 1] = isShown
  return realSend(command)
end

-- [PSEUDO] Pathfinder additions (2026-12-27)
color_table = color_table or {}
function setBackgroundColor() return true end

--- Read Pathfinder-data/<name> as text ("" when missing) or as JSON ({} when missing).
function Mock.dataText(name)
  local handle = io.open(Mock.home .. "/Pathfinder-data/" .. name)
  if not handle then return "" end
  local text = handle:read("*a")
  handle:close()
  return text
end
function Mock.data(name)
  local text = Mock.dataText(name)
  if text == "" then return {} end
  return yajl.to_value(text)
end

-- [PSEUDO] A fake Mudlet map: Mock.map[id] = { name, area, exits = { n = id, ... }, special = { ["go gate"] = id } }
Mock.map, Mock.areas = {}, {}
function roomExists(id) return Mock.map[tonumber(id) or -1] ~= nil end
function getRoomName(id) local r = Mock.map[id]; return r and r.name or "" end
function getRoomArea(id) local r = Mock.map[id]; return r and r.area or -1 end
function getRoomAreaName(areaId) return Mock.areas[areaId] or "" end
function searchRoom(text, isCaseSensitive, isExact)
  local out = {}
  for id, room in pairs(Mock.map) do
    local a, b = room.name, text
    if not isCaseSensitive then a, b = a:lower(), b:lower() end
    if (isExact and a == b) or (not isExact and a:find(b, 1, true)) then out[id] = room.name end
  end
  return out
end
--- Breadth-first search, like Mudlet's getPath with equal weights: sets speedWalkDir and speedWalkPath.
function getPath(fromId, toId)
  speedWalkDir, speedWalkPath = {}, {}
  if not Mock.map[fromId] or not Mock.map[toId] then return false end
  local previous, queue, at = { [fromId] = false }, { fromId }, 1
  while queue[at] do
    local id = queue[at]; at = at + 1
    if id == toId then break end
    local room = Mock.map[id]
    local links = {}
    for dir, target in pairs(room.exits or {}) do links[#links + 1] = { dir, target } end
    for cmd, target in pairs(room.special or {}) do links[#links + 1] = { cmd, target } end
    table.sort(links, function(a, b) return a[1] < b[1] end)
    for _, link in ipairs(links) do
      if previous[link[2]] == nil and Mock.map[link[2]] then previous[link[2]] = { id, link[1] }; queue[#queue + 1] = link[2] end
    end
  end
  if previous[toId] == nil then return false end
  local dirs, path, id = {}, {}, toId
  while previous[id] do table.insert(dirs, 1, previous[id][2]); table.insert(path, 1, tostring(id)); id = previous[id][1] end
  speedWalkDir, speedWalkPath = dirs, path
  return true
end
--- The game reports a new room (GMCP Room.Info).
function Mock.enterRoom(id)
  local room = Mock.map[id]
  gmcp.Room = gmcp.Room or {}
  gmcp.Room.Info = { num = id, name = room and room.name or ("Room " .. id) }
  raiseEvent("gmcp.Room.Info")
end
--- Run the temp regex trigger whose pattern contains a piece, with Mudlet's matches/line set.
function Mock.fireRegex(piece, text, captures)
  for id, trigger in pairs(Mock.triggers) do
    if trigger.pattern:find(piece, 1, true) then
      line = text
      matches = { text }
      for index, value in ipairs(captures or {}) do matches[index + 1] = value end
      trigger.fn()
      return true
    end
  end
  return false
end
