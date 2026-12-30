-- Title: Reroller Mudlet mock
-- Purpose: Replay game traffic without a connected profile.
-- Author: Kaydow7
-- Notes: Shared mock adapted for LuaJIT and PCRE2.
-- [PSEUDO] BEGIN PROGRAM
unpack = unpack or table.unpack
loadstring = loadstring or load

Mock = { sent = {}, echoed = {}, timers = {}, nextTimerId = 0, handlers = {}, home = os.getenv("MOCK_HOME") or "/tmp/mockhome" }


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
  local chunk = assert(loadstring(source, "@" .. path))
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
-- [PSEUDO] Geyser widgets: each new() returns an object that records its name, visibility and label text
Mock.widgets = {}
local function widgetClass()
  return { new = function(_, constraints)
    local widget = { name = constraints and constraints.name or "widget", isShown = true, text = "", style = "" }
    function widget.show(self) self.isShown = true end
    function widget.hide(self) self.isShown = false end
    function widget.move() end
    function widget.resize(self, w, h) self.width, self.height = w, h end
    function widget.delete(self) Mock.widgets[self.name] = nil end
    function widget.setDockPosition(self, position) self.dock = position end
    function widget.setClickCallback(self, callback) self.click = callback end
    function widget.setAction(self, callback) self.enter = callback end
    function widget.getText(self) return self.text end
    function widget.print(self, value) self.text = value end
    function widget.clear(self) self.text = "" end
    function widget.selectText(self) Mock.selection = self.name end
    function widget.echo(self, text, color) self.text, self.textColor = text, color end
    function widget.setStyleSheet(self, style) self.style = style end
    Mock.widgets[widget.name] = widget
    return widget
  end }
end
Geyser = { UserWindow = widgetClass(), Label = widgetClass(), MiniConsole = widgetClass(), ScrollBox = widgetClass() }
function printCmdLine(text) Mock.commandLine = text end
function calcFontSize(size) return math.ceil(size * 0.6), math.ceil(size * 1.4) end
Geyser.CommandLine = widgetClass()
function getModules() return {} end
function playSoundFile() Mock.sound = true end
local ffi = require("ffi")
ffi.cdef[[
  size_t *pcre2_get_ovector_pointer_8(void *);
  void *pcre2_compile_8(const char *, size_t, uint32_t, int *, size_t *, void *);
  void *pcre2_match_data_create_from_pattern_8(const void *, void *);
  int pcre2_match_8(const void *, const char *, size_t, size_t, uint32_t, void *, void *);
  void pcre2_code_free_8(void *);
  void pcre2_match_data_free_8(void *);
]]
local pcre = ffi.load(os.getenv("PCRE2_LIBRARY") or "pcre2-8")
-- [PSEUDO] Use the actual PCRE2 captures, including optional alias arguments.
function Mock.capture(pattern, text)
  local code = assert(pcre.pcre2_compile_8(pattern, #pattern, 0, ffi.new("int[1]"), ffi.new("size_t[1]"), nil))
  local data = pcre.pcre2_match_data_create_from_pattern_8(code, nil)
  local count = pcre.pcre2_match_8(code, text, #text, 0, 0, data, nil)
  local vector = pcre.pcre2_get_ovector_pointer_8(data)
  local output = {}
  for i = 0, count-1 do output[i+1] = text:sub(tonumber(vector[i*2])+1, tonumber(vector[i*2+1])) end
  pcre.pcre2_match_data_free_8(data)
  pcre.pcre2_code_free_8(code)
  if count > 0 then return output end
end

function Mock.dispatch(items, value)
  local copy = {}
  for id, item in pairs(items) do copy[id] = item end
  for id, item in pairs(copy) do
    matches = Mock.capture(item.pattern, value)
    if matches and items[id] then
      local callback = item.fn or item.func
      callback()
      return true
    end
  end
  return false
end

function Mock.line(value)
  line = value
  return Mock.dispatch(Mock.triggers, value)
end

function Mock.command(value)
  return Mock.dispatch(Mock.aliases, value)
end

function Mock.count(items)
  local size = 0
  for _ in pairs(items) do size = size+1 end
  return size
end

function Mock.test(name, fn)
  local ok, problem = pcall(fn)
  if not ok then
    print("FAIL "..name.." "..tostring(problem))
    Mock.failed = (Mock.failed or 0)+1
  else
    Mock.passed = (Mock.passed or 0)+1
  end
end

function Mock.finish()
  print(string.format("%d passed, %d failed", Mock.passed or 0, Mock.failed or 0))
  if Mock.failed then os.exit(1) end
end
-- [PSEUDO] END PROGRAM
