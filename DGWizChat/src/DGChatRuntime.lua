-- ================================================================
-- Title: DGChat Runtime.lua
-- Purpose: Run the Dragon's Gate chat capture in a window styled after
--          the Dragon's Gate Wizard (2001) Thoughts window.
-- Author: Kaydow7 (extracted from legacy DragonsGateHUD 0.3.111)
-- Credits: the Adapter section and the chat line format are adapted
--          from Dragons Gate HUD contributors (git: wizzydizzy),
--          github.com/wizzydizzy-ctrl/dragons-gate-player-hud v0.3.111,
--          MIT License, Copyright (c) 2026 Dragons Gate HUD contributors.
-- Notes: Lua 5.1 / Mudlet 4.10+. DGWiz Chat 1.5.3. Owns one
--        tempRegexTrigger, one sysDataSendRequest handler (outgoing CONTACT
--        capture), GMCP/resize event handlers, and one Geyser.UserWindow
--        (floats or docks) with an optional command bar. Data:
--        <profile>/DGChatData/ (chat/ logs in the legacy JSONL format,
--        chat-settings.json, chat-sounds-v1/).
--        Display-only: never sends game commands. Do not run alongside
--        the old "chat" package, the legacy HUD chat or DGateChat, or
--        lines are captured twice.
--        Theme: every color and font the window uses lives in the
--        `chrome` and `defaultTheme` tables below; five settings can be
--        changed with "dgchat theme" (bar, background, foreground, font,
--        size). Layout: percent across, fixed pixel bar heights (`layout`).
--        UI names use Hungarian prefixes (win, pnl, lbl, tab, con, cmd).
--        Updates: "dgchat version" / "dgchat update" read DGWizChat.xml
--        from the update path ("dgchat path").
--        Type "dgchat help" for commands.
-- ================================================================
-- ----------------------------------------------------------------
-- ARRIVALS (built in 1.4.0)
-- The game sends "** Name just arrived in the world." and "** Name has
-- left the world." (also "...left the world unexpectedly."). The shared
-- parser already saves these as WORLD entries, so the Arrivals window
-- (winArrivals) is a second view over the saved WORLD entries: time,
-- name and event, arrivals green and departures red. It keeps working
-- across restarts because it reads saved history.
-- TODO, still open from the Wizard:
--   1. "Only Show Arrival of Players in my Highlight List": a names
--      list in chat-settings.json, edited from the Options window.
--   2. Optional: a sound when a listed friend arrives (chat_sounds).
-- ----------------------------------------------------------------

-- [PSEUDO] BEGIN PROGRAM

local namespace = DGChat
local packageName = "DGWizChat"
local dataFolder = "DGChatData"

-- [PSEUDO] Stop a previous instance before rebuilding modules (reload/reinstall)
if type(namespace.shutdown) == "function" then
  pcall(namespace.shutdown)
end
namespace._loaded = {}

local Channels = namespace.require("chat_channels")
local Parser = namespace.require("chat_parser")
local History = namespace.require("chat_history")
local Storage = namespace.require("chat_storage")
local Controller = namespace.require("chat_controller")
local Sounds = namespace.require("chat_sounds")
local ColorStyles = namespace.require("color_styles")

-- ----------------------------------------------------------------
-- Theme. The only place colors and fonts are named.
-- `chrome` is the fixed Wizard window frame (Windows 2000 look).
-- `defaultTheme` holds the five settings "dgchat theme" can change;
-- the user's values are saved in chat-settings.json under "theme"
-- (font size stays in "font_size" so 1.0.0 settings still load).
-- ----------------------------------------------------------------
local chrome = {
  face = "#d4d0c8",          -- window and tab face (clBtnFace)
  tabIdle = "#9a9a9a",       -- face of a tab that is not selected (darker grey)
  tabActive = "#000000",     -- face of the selected tab (black for now)
  tabActiveText = "#ffffff", -- caption of the selected tab
  bevelLight = "#ffffff",    -- raised edge, top and left
  bevelDark = "#404040",     -- raised edge, bottom and right
  titleText = "#ffffff",     -- text on the window bar
  uiText = "#000000",        -- tab captions
  uiFont = "Tahoma, 'MS Sans Serif', Arial, sans-serif",
  muted = "#8c9a91",         -- [HH:MM] time stamps
  accent = "#e0b56c",        -- channels without a color of their own
  commandBorder = "#808080", -- command bar edge
}
local defaultTheme = {
  bar = {"#0a246a", "#a6caf0"}, -- window bar: one color, or two for a fade
  background = "#000000",       -- behind the chat text (Wizard: black)
  foreground = "#ffffff",       -- chat text (Wizard: white)
  font = "Fixedsys",            -- Wizard font; fallbacks below when missing
  size = 12,                    -- points, 8 to 24
}
-- [PSEUDO] Tried in order when the theme font is not installed (Fixedsys
-- [PSEUDO] is a Windows font, so macOS normally needs a fallback)
local fontFallbacks = {"Fixedsys", "Fixedsys Excelsior 3.01", "Fixedsys Excelsior", "Monaco", "Menlo",
  "Courier New", "Courier"}
local categoryColors = {ROOM = "#d7d0bf", OWN = "#79b386", WHISPER = "#d49bc8", MENTAL = "#a6a3e8",
  PSYCIAN = "#c6a3e8", ESP = "#a6a3e8", DRAGON = "#d9a869", SECIAN = "#8fcbd4", CONTACT = "#8bc6b0",
  STAFF = "#e09672", COMBAT = "#e46c62", WORLD = "#9eafc6"}
local maxTabs = 16
-- [PSEUDO] Window layout: positions and widths in percent of the window,
-- [PSEUDO] bar heights in pixels so they keep the Wizard look at any size.
-- [PSEUDO] The chat text takes whatever height is left.
local layout = {
  pad = 1,           -- frame edge, percent of the window width
  edge = 3,          -- frame edge at top and bottom, px
  titleHeight = 22,  -- window bar (character title), px
  tabsHeight = 28,   -- tab strip, px
  barHeight = 26,    -- command bar, when shown, px
  tabMin = 7,        -- narrowest tab, percent of the tab strip
  tabMax = 16,       -- widest tab
}
-- [PSEUDO] Default update file, inside the Mudlet profile folder
local defaultUpdateFile = "/DGWizChat-update/DGWizChat.xml"

-- [PSEUDO] Runtime state shared by the command and API functions
local state = {adapter = nil, chat = nil, sounds = nil, settings = nil, view = nil}

-- ----------------------------------------------------------------
-- Helpers
-- ----------------------------------------------------------------

--- Prints a package message without letting user text become color tags.
---@param inputMessage string Message to print.
local function report(inputMessage)
  -- [PSEUDO] BEGIN FUNCTION
  cecho("\n<gold>[DGChat]<reset> ")
  echo(tostring(inputMessage or "") .. "\n")
  -- [PSEUDO] END FUNCTION
end

--- Deep-copies plain data tables.
---@param inputValue any Value to copy.
---@return any output Detached copy.
local function deepCopy(inputValue)
  -- [PSEUDO] BEGIN FUNCTION
  local output = {}
  if type(inputValue) ~= "table" then
    return inputValue
  end
  for key, value in pairs(inputValue) do
    output[key] = deepCopy(value)
  end
  return output
  -- [PSEUDO] END FUNCTION
end

--- Trims whitespace; returns "" for non-strings.
---@param inputText any
---@return string output
local function trim(inputText)
  -- [PSEUDO] BEGIN FUNCTION
  if type(inputText) ~= "string" then return "" end
  return inputText:match("^%s*(.-)%s*$")
  -- [PSEUDO] END FUNCTION
end

--- Parses ON/OFF words.
---@param inputWord string User word.
---@return boolean|nil output true, false, or nil when not recognized.
local function parseSwitch(inputWord)
  -- [PSEUDO] BEGIN FUNCTION
  local temp = tostring(inputWord or ""):lower()
  if temp == "on" or temp == "true" or temp == "yes" then return true end
  if temp == "off" or temp == "false" or temp == "no" then return false end
  return nil
  -- [PSEUDO] END FUNCTION
end

--- Returns the package data folder path (no trailing slash).
---@return string output
local function dataBase()
  -- [PSEUDO] BEGIN FUNCTION
  local home = tostring(getMudletHomeDir()):gsub("[/\\]+$", "")
  return home .. "/" .. dataFolder
  -- [PSEUDO] END FUNCTION
end

--- Active character's full name from GMCP Char.Status (name + surname).
--- Same fields the legacy HUD read; nil before login.
---@return string|nil output
local function characterName()
  -- [PSEUDO] BEGIN FUNCTION
  local status = type(gmcp) == "table" and type(gmcp.Char) == "table" and gmcp.Char.Status
  local name, surname, output
  if type(status) ~= "table" then return nil end
  name = trim(status.name)
  surname = trim(status.surname)
  output = trim(name .. " " .. surname)
  if output == "" then return nil end
  return output
  -- [PSEUDO] END FUNCTION
end

--- Turns "#rrggbb", "rrggbb" or a Mudlet color name into "#rrggbb".
---@param inputColor any User text.
---@return string|nil output Lower-case hex color, or nil when unknown.
local function parseColor(inputColor)
  -- [PSEUDO] BEGIN FUNCTION
  local temp = trim(inputColor)
  local tempHex = temp:match("^#?(%x%x%x%x%x%x)$")
  local tempNamed
  if tempHex then return "#" .. tempHex:lower() end
  -- [PSEUDO] Mudlet color names, e.g. "navy" or "dark_slate_gray"
  tempNamed = type(color_table) == "table" and color_table[temp:lower()]
  if type(tempNamed) == "table" and tonumber(tempNamed[1]) and tonumber(tempNamed[2]) and tonumber(tempNamed[3]) then
    return string.format("#%02x%02x%02x", tempNamed[1], tempNamed[2], tempNamed[3])
  end
  return nil
  -- [PSEUDO] END FUNCTION
end

--- Splits "#rrggbb" into red, green and blue numbers.
---@param inputHex string A color from parseColor.
---@return number red
---@return number green
---@return number blue
local function hexToRgb(inputHex)
  -- [PSEUDO] BEGIN FUNCTION
  local tempRed, tempGreen, tempBlue = tostring(inputHex):match("^#(%x%x)(%x%x)(%x%x)$")
  if not tempRed then return 255, 255, 255 end
  return tonumber(tempRed, 16), tonumber(tempGreen, 16), tonumber(tempBlue, 16)
  -- [PSEUDO] END FUNCTION
end

--- Finds an installed font by name, ignoring case.
---@param inputFont string Font name.
---@return string|nil output The installed spelling, nil when not installed.
---@return boolean isUnknown true when Mudlet cannot list fonts (old Mudlet).
local function installedFont(inputFont)
  -- [PSEUDO] BEGIN FUNCTION
  local tempWanted = trim(inputFont):lower()
  local isListed, tempFonts
  if tempWanted == "" then return nil, false end
  if type(getAvailableFonts) ~= "function" then return trim(inputFont), true end
  isListed, tempFonts = pcall(getAvailableFonts)
  if not isListed or type(tempFonts) ~= "table" then return trim(inputFont), true end
  -- [PSEUDO] getAvailableFonts() returns {["Font Name"] = true, ...}
  for tempName in pairs(tempFonts) do
    if type(tempName) == "string" and tempName:lower() == tempWanted then return tempName, false end
  end
  return nil, false
  -- [PSEUDO] END FUNCTION
end

--- Font the console should use: the theme font, else the first fallback
--- that is installed.
---@param inputFont string Theme font.
---@return string output
local function resolveFont(inputFont)
  -- [PSEUDO] BEGIN FUNCTION
  local output = installedFont(inputFont)
  if output then return output end
  for _, tempCandidate in ipairs(fontFallbacks) do
    output = installedFont(tempCandidate)
    if output then return output end
  end
  return inputFont
  -- [PSEUDO] END FUNCTION
end

--- True when a GMCP field is missing, empty or the word "none".
---@param inputValue any
---@return boolean isNone
local function isNoneValue(inputValue)
  -- [PSEUDO] BEGIN FUNCTION
  local temp
  if inputValue == nil then return true end
  temp = trim(tostring(inputValue)):lower()
  return temp == "" or temp == "none"
  -- [PSEUDO] END FUNCTION
end

--- Builds "Name Surname the Race Class" from gmcp.Char.Status.
--- Parts that are none are left out; "" when no character is known.
---@return string output
local function characterTitle()
  -- [PSEUDO] BEGIN FUNCTION
  local tempStatus = type(gmcp) == "table" and type(gmcp.Char) == "table" and gmcp.Char.Status
  local output, tempRole = {}, {}
  if type(tempStatus) ~= "table" or isNoneValue(tempStatus.name) then return "" end
  output[#output + 1] = trim(tostring(tempStatus.name))
  if not isNoneValue(tempStatus.surname) then output[#output + 1] = trim(tostring(tempStatus.surname)) end
  -- [PSEUDO] "the Race Class"; no class means just "the Race"
  if not isNoneValue(tempStatus.race) then tempRole[#tempRole + 1] = trim(tostring(tempStatus.race)) end
  if not isNoneValue(tempStatus.class) then tempRole[#tempRole + 1] = trim(tostring(tempStatus.class)) end
  if #tempRole > 0 then output[#output + 1] = "the " .. table.concat(tempRole, " ") end
  return table.concat(output, " ")
  -- [PSEUDO] END FUNCTION
end

--- Escapes text for a label's HTML.
---@param inputText any
---@return string output
local function escapeHtml(inputText)
  -- [PSEUDO] BEGIN FUNCTION
  local output = tostring(inputText or ""):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
  return output
  -- [PSEUDO] END FUNCTION
end

-- ----------------------------------------------------------------
-- Adapter: the only code that touches Mudlet triggers, events,
-- timers, files, and sound. VERBATIM blocks are copied unchanged
-- from the legacy mudlet_adapter module.
-- ----------------------------------------------------------------
local Adapter = {}
Adapter.__index = Adapter

--- Creates a new adapter.
---@return table output Adapter instance.
function Adapter.new()
  -- [PSEUDO] BEGIN FUNCTION
  return setmetatable({}, Adapter)
  -- [PSEUDO] END FUNCTION
end

-- VERBATIM (legacy lines 12773-12783)
function Adapter:addLineTrigger(fn)
  return tempRegexTrigger("^.*$",function()
    local value=line
    -- Some Mudlet/platform combinations do not populate the callback's
    -- global `line` consistently for temporary regex triggers.  Reading the
    -- current console line keeps all HUD parsers, including the autoroller,
    -- functional without changing or consuming the player's output.
    if value==nil and type(getCurrentLine)=="function" then value=getCurrentLine() end
    fn(value or "")
  end)
end

-- VERBATIM (legacy lines 12769-12770, 13074-13075, 13270, 13667-13668, 13695)
function Adapter:addEvent(name,fn) return registerAnonymousEventHandler(name,fn) end
function Adapter:killEvent(id) return killAnonymousEventHandler(id) end
function Adapter:killTrigger(id) return killTrigger(id) end
function Adapter:epoch() return os.time() end
function Adapter:timestamp() return os.date("%Y-%m-%dT%H:%M:%S%z") end
function Adapter:schedule(seconds,fn) return tempTimer(seconds,fn) end
function Adapter:cancelTimer(id) return killTimer(id) end
function Adapter:getGMCP() return gmcp or {} end

-- VERBATIM (legacy lines 13076-13084)
function Adapter:chatSoundTime()
  -- Mudlet's existing clock returns fractional seconds without allocating a timer.
  if type(getEpoch)=="function" then
    local ok,value=pcall(getEpoch)
    local seconds=ok and tonumber(value) or nil
    if seconds and seconds==seconds and seconds~=math.huge and seconds~=-math.huge then return seconds end
  end
  return self:epoch()
end

--- Reports a storage error (legacy printed this once per session).
---@param inputMessage string
function Adapter:reportChatErrorOnce(inputMessage)
  -- [PSEUDO] BEGIN FUNCTION
  report(inputMessage)
  -- [PSEUDO] END FUNCTION
end

--- True when a character is in the game (legacy check, minus HUD state).
---@return boolean isActive
function Adapter:isCharacterActive()
  -- [PSEUDO] BEGIN FUNCTION
  local currentLine = tostring(getCurrentLine and getCurrentLine() or ""):gsub("\27%[[0-?]*[ -/]*[@-~]", ""):match("^%s*(.-)%s*$")
  -- [PSEUDO] Legacy menu/creator screens mean "not in game yet"
  if currentLine == "Dragon's Gate Menu" or currentLine:find("Dragon's Gate Character Creator", 1, true)
    or currentLine:match("^Your selection,.-%?%s*$") or currentLine:match("^Do you wish to %(C, D, V, Q%) %?%s*$")
    or currentLine:match("^How would you like to begin") then
    return false
  end
  return characterName() ~= nil
  -- [PSEUDO] END FUNCTION
end

-- VERBATIM (legacy lines 13558-13607)
local function prepareChatSound(sounds,record,base)
  if type(sounds.wav)~="function" then return nil,"chat sound generation is unavailable" end
  local generated,wav,generationErr=pcall(sounds.wav,record.id)
  if not generated then return nil,tostring(wav) end
  if type(wav)~="string" or #wav<44 or #wav>=65536 or wav:sub(1,4)~="RIFF" or wav:sub(9,12)~="WAVE" then return nil,generationErr or "invalid generated chat sound" end
  if type(lfs)~="table" or type(lfs.symlinkattributes)~="function" or type(lfs.mkdir)~="function" then return nil,"sound filesystem inspection is unavailable" end
  if type(io)~="table" or type(io.open)~="function" then return nil,"sound file access is unavailable" end
  local function mode(path)
    local inspected,value,err,code=pcall(lfs.symlinkattributes,path,"mode")
    if not inspected then return nil,tostring(value) end
    if value==nil and err and code~=2 then
      local lower=tostring(err):lower()
      if not lower:find("no such file",1,true) and not lower:find("cannot find the file",1,true) then return nil,tostring(err) end
    end
    return value
  end
  local directory=base.."/chat-sounds-v1"
  -- Inspect only the persistent parent, our cache directory, and this catalog file.
  for _,path in ipairs({base,directory}) do
    local current,err=mode(path); if err then return nil,err end
    if current==nil then
      local called,made,makeErr=pcall(lfs.mkdir,path)
      if not called or not made then return nil,tostring(makeErr or (not called and made) or "could not create chat sound directory") end
      current,err=mode(path); if err then return nil,err end
    end
    if current~="directory" then return nil,"chat sound cache path is not a regular directory" end
  end
  local path=directory.."/"..record.file
  local current,err=mode(path); if err then return nil,err end
  if current~=nil and current~="file" then return nil,"chat sound cache path is not a regular file" end
  local opened,file,openErr=pcall(io.open,path,current and "rb" or "wb")
  if not opened or not file then return nil,tostring(openErr or (not opened and file) or "could not open chat sound cache") end
  if current then
    local read,content,readErr=pcall(function() return file:read(65536) end)
    local closed,closeResult,closeErr=pcall(function() return file:close() end)
    if not read or content==nil then return nil,tostring(readErr or (not read and content) or "could not read chat sound cache") end
    if not closed or not closeResult then return nil,tostring(closeErr or closeResult or "could not close chat sound cache") end
    -- Exact comparison validates the bounded WAV and leaves unrelated files untouched.
    if content~=wav then return nil,"chat sound cache conflicts with the built-in sound" end
  else
    local wrote,result,writeErr=pcall(function() return file:write(wav) end)
    local closed,closeResult,closeErr=pcall(function() return file:close() end)
    if not wrote or not result or not closed or not closeResult then
      -- This call created the file; discard only its incomplete output on failure.
      pcall(os.remove,path)
      return nil,tostring(writeErr or (not wrote and result) or closeErr or (not closed and closeResult) or "could not write chat sound cache")
    end
  end
  return path
end

--- Plays a bundled chat tone (legacy playChatSound, own data folder).
---@param soundId string Catalog id such as "staff".
---@param volume integer 1-100.
---@return boolean|nil isPlayed
---@return string|nil errorMessage
function Adapter:playChatSound(soundId, volume)
  -- [PSEUDO] BEGIN FUNCTION
  local record, path, isPrepared, prepareError, isCalled, result, playError
  if type(volume) ~= "number" or volume ~= volume or volume < 1 or volume > 100 or volume % 1 ~= 0 then
    return nil, "chat sound volume must be an integer between 1 and 100"
  end
  if type(soundId) ~= "string" or not soundId:match("^[a-z]+$") then return nil, "invalid chat sound" end

  -- [PSEUDO] The catalog is the allowlist; never accept a caller path
  record = Sounds.get(soundId)
  if type(record) ~= "table" or record.id ~= soundId or record.file ~= "chat-" .. soundId .. "-v1.wav" then
    return nil, "invalid built-in chat sound"
  end
  if type(playSoundFile) ~= "function" then return nil, "sound playback is unavailable" end
  path = dataBase() .. "/chat-sounds-v1/" .. record.file

  -- [PSEUDO] Generate the WAV once per session, then play it
  if not (self.chatSoundsReady and self.chatSoundsReady[path]) then
    isPrepared, prepareError = prepareChatSound(Sounds, record, dataBase())
    if not isPrepared then return nil, prepareError end
    self.chatSoundsReady = self.chatSoundsReady or {}
    self.chatSoundsReady[path] = true
  end
  isCalled, result, playError = pcall(playSoundFile, {name = path, volume = volume, loops = 1, key = "DGChat.ChatAlert", tag = "DGChat.ChatAlert"})
  if not isCalled then return nil, tostring(result) end
  if result == false or (result == nil and playError ~= nil) then
    return nil, tostring(playError or "could not play built-in chat sound")
  end
  return true
  -- [PSEUDO] END FUNCTION
end

-- ----------------------------------------------------------------
-- Settings (JSON, never executed as Lua)
-- ----------------------------------------------------------------

--- Builds a complete settings table from defaults.
---@return table output
local function defaultSettings()
  -- [PSEUDO] BEGIN FUNCTION
  return {
    visible = true, timestamps = true, capture_outgoing = true, combine_links = true, input_bar = true,
    arrivals_visible = true,
    update_path = nil, font_size = defaultTheme.size, tab_order = Channels.tabOrder(Channels.order), combined_tab_order = nil,
    all_sources = Channels.allSources(), sounds = Sounds.defaults(),
    theme = {bar = {defaultTheme.bar[1], defaultTheme.bar[2]}, background = defaultTheme.background,
      foreground = defaultTheme.foreground, font = defaultTheme.font},
  }
  -- [PSEUDO] END FUNCTION
end

--- Validates loaded settings field by field; bad fields fall back to defaults.
---@param inputSettings any Decoded JSON.
---@return table output Complete settings.
local function normalizeSettings(inputSettings)
  -- [PSEUDO] BEGIN FUNCTION
  local output = defaultSettings()
  local temp
  if type(inputSettings) ~= "table" then return output end

  for _, key in ipairs({"visible", "timestamps", "capture_outgoing", "combine_links", "input_bar", "arrivals_visible"}) do
    if type(inputSettings[key]) == "boolean" then output[key] = inputSettings[key] end
  end
  -- [PSEUDO] Update path: plain text only, no control characters
  if type(inputSettings.update_path) == "string" and #inputSettings.update_path <= 512
      and not inputSettings.update_path:find("%c") then
    output.update_path = inputSettings.update_path
  end
  temp = tonumber(inputSettings.font_size)
  if temp and temp >= 8 and temp <= 24 and temp % 1 == 0 then output.font_size = temp end
  if type(inputSettings.tab_order) == "table" then
    temp = Channels.tabOrder(inputSettings.tab_order)
    if #temp > 0 then output.tab_order = temp end
  end
  if type(inputSettings.combined_tab_order) == "table" then
    output.combined_tab_order = Channels.combinedTabOrder(inputSettings.combined_tab_order)
  end

  -- [PSEUDO] Only boolean ALL-tab source switches are accepted
  if type(inputSettings.all_sources) == "table" then
    temp = {}
    for _, key in ipairs(Channels.sourceOrder) do
      if type(inputSettings.all_sources[key]) == "boolean" then temp[key] = inputSettings.all_sources[key] end
    end
    output.all_sources = Channels.allSources(temp)
  end
  temp = Sounds.validate(inputSettings.sounds)
  if temp then output.sounds = temp end

  -- [PSEUDO] Theme: keep each saved value only when it is still valid
  if type(inputSettings.theme) == "table" then
    local tempTheme = inputSettings.theme
    if type(tempTheme.bar) == "table" then
      local tempFirst, tempSecond = parseColor(tempTheme.bar[1]), parseColor(tempTheme.bar[2])
      if tempFirst then output.theme.bar = {tempFirst, tempSecond or tempFirst} end
    end
    output.theme.background = parseColor(tempTheme.background) or output.theme.background
    output.theme.foreground = parseColor(tempTheme.foreground) or output.theme.foreground
    if type(tempTheme.font) == "string" and trim(tempTheme.font) ~= "" and #tempTheme.font <= 64
        and not tempTheme.font:find("[%c<>;{}]") then
      output.theme.font = trim(tempTheme.font)
    end
  end
  return output
  -- [PSEUDO] END FUNCTION
end

--- Reads chat-settings.json; missing or unreadable files give defaults.
---@return table output
local function loadSettings()
  -- [PSEUDO] BEGIN FUNCTION
  local path = dataBase() .. "/chat-settings.json"
  local file = io.open(path, "rb")
  local text, isDecoded, decoded
  if not file then return defaultSettings() end
  text = file:read(65536)
  file:close()
  isDecoded, decoded = pcall(yajl.to_value, text or "")
  if not isDecoded then
    report("chat-settings.json could not be read; using defaults.")
    return defaultSettings()
  end
  return normalizeSettings(decoded)
  -- [PSEUDO] END FUNCTION
end

--- Writes chat-settings.json through a temp file and backup.
---@param inputSettings table Settings to save.
---@return boolean|nil isSaved
---@return string|nil errorMessage
local function saveSettings(inputSettings)
  -- [PSEUDO] BEGIN FUNCTION
  local base = dataBase()
  local destination = base .. "/chat-settings.json"
  local tempPath = destination .. ".tmp"
  local backupPath = destination .. ".bak"
  local isEncoded, text, file, openError, isWritten, writeError, existing, isMoved, moveError

  isEncoded, text = pcall(yajl.to_string, normalizeSettings(inputSettings))
  if not isEncoded then return nil, "could not encode chat settings" end
  if type(lfs) == "table" and type(lfs.mkdir) == "function" then pcall(lfs.mkdir, base) end

  -- [PSEUDO] Write the new file beside the old one first
  file, openError = io.open(tempPath, "wb")
  if not file then return nil, openError end
  isWritten, writeError = file:write(text)
  file:close()
  if not isWritten then os.remove(tempPath); return nil, writeError end

  -- [PSEUDO] Swap: old -> .bak, temp -> real, then drop .bak
  os.remove(backupPath)
  existing = io.open(destination, "rb")
  if existing then
    existing:close()
    isMoved, moveError = os.rename(destination, backupPath)
    if not isMoved then os.remove(tempPath); return nil, moveError end
  end
  isMoved, moveError = os.rename(tempPath, destination)
  if not isMoved then os.rename(backupPath, destination); return nil, moveError end
  os.remove(backupPath)
  return true
  -- [PSEUDO] END FUNCTION
end

--- Saves settings and reports a failure without raising.
---@return boolean isSaved
local function persist()
  -- [PSEUDO] BEGIN FUNCTION
  local isSaved, saveError = saveSettings(state.settings)
  if not isSaved then report("Could not save chat settings: " .. tostring(saveError)) end
  -- [PSEUDO] Every change is saved here, so the "Mute arrivals" box always matches the setting
  if state.view then pcall(state.view.applyMuteToggle, state.view, state.settings) end
  -- [PSEUDO] Keep an open Options window in step with commands and the window bar's check boxes
  if namespace._onSettingsSaved then pcall(namespace._onSettingsSaved) end
  return isSaved == true
  -- [PSEUDO] END FUNCTION
end

--- Shows or hides one source in the ALL tab, redraws and saves.
---@param inputSource string A key of all_sources, e.g. "WORLD".
---@param isShown boolean
local function setAllSource(inputSource, isShown)
  -- [PSEUDO] BEGIN FUNCTION
  state.settings.all_sources[inputSource] = isShown
  -- [PSEUDO] Lines can appear or vanish anywhere in the tab, so draw all of it again
  if state.view then state.view:invalidate() end
  if state.chat then state.chat:setAllSources(state.settings.all_sources) end
  persist()
  -- [PSEUDO] END FUNCTION
end

-- ----------------------------------------------------------------
-- View: a Geyser.UserWindow (floats or docks) drawn like the Wizard's
-- Thoughts window: grey frame, character title bar, tab strip, chat
-- console and command bar. Sizes are percent of the window.
-- ----------------------------------------------------------------
local View = {}
View.__index = View

--- Legacy tab ordering: preferred order, then defaults, then custom tabs.
---@param inputCategories string[] Categories seen in history.
---@param inputPreferred string[]|nil Saved order.
---@return string[] output
local function filterOrder(inputCategories, inputPreferred)
  -- [PSEUDO] BEGIN FUNCTION
  local reserved = {ALL = true, ROOM = true, PRIVATE = true, MENTAL = true, DRAGON = true, PSYCIAN = true,
    STAFF = true, COMBAT = true, WORLD = true, OWN = true, WHISPER = true, WHISPERS = true}
  local output, seen, available = {}, {}, {}
  local function clean(value)
    local category = Channels.category(value)
    if category == "" or #category > 32 or category:find("[%c<>]") or category == "OWN" or category == "WHISPER" then return nil end
    return category
  end
  for _, category in ipairs(Channels.order) do available[category] = true end
  for _, value in ipairs(inputCategories or {}) do
    local category = clean(value)
    if category and not reserved[category] then available[category] = true end
  end
  for _, value in ipairs(type(inputPreferred) == "table" and inputPreferred or {}) do
    local category = clean(value)
    if category and available[category] and not seen[category] then output[#output + 1] = category; seen[category] = true end
  end
  for _, category in ipairs(Channels.order) do
    if not seen[category] then output[#output + 1] = category; seen[category] = true end
  end
  for _, value in ipairs(inputCategories or {}) do
    local category = clean(value)
    if category and available[category] and not seen[category] then output[#output + 1] = category; seen[category] = true end
  end
  return output
  -- [PSEUDO] END FUNCTION
end

--- Caption shown on a tab (the combined link tab is "@LINK" internally).
---@param inputCategory string
---@return string output
--- Names the user sees for internal channel names, when they differ.
--- (1.3.1 showed PRIVATE as WHISPERS; 1.3.2 went back to PRIVATE, so the
--- table is empty. Add a pair here to rename a tab or tag on screen.)
local displayNames = {}

--- Internal name -> name shown in tabs, line tags and messages.
---@param inputCategory string
---@return string output
local function displayName(inputCategory)
  -- [PSEUDO] BEGIN FUNCTION
  local output = displayNames[inputCategory] or inputCategory
  return output
  -- [PSEUDO] END FUNCTION
end

--- Typed tab name -> internal name ("whispers" or "whisper" means PRIVATE).
---@param inputWord string|nil
---@return string|nil output
local function internalTab(inputWord)
  -- [PSEUDO] BEGIN FUNCTION
  local temp = trim(inputWord):upper()
  if temp == "WHISPERS" or temp == "WHISPER" then return "PRIVATE" end
  return inputWord
  -- [PSEUDO] END FUNCTION
end

local function tabCaption(inputCategory)
  -- [PSEUDO] BEGIN FUNCTION
  if inputCategory == Channels.linkFilter then return "LINK" end
  return displayName(inputCategory)
  -- [PSEUDO] END FUNCTION
end

--- The shared parser, minus COMBAT: combat lines are not captured or saved
--- (Kaydow7's choice). Everything else is passed through unchanged.
local ChatParser = setmetatable({
  parse = function(...)
    -- [PSEUDO] BEGIN FUNCTION
    local output = Parser.parse(...)
    if type(output) == "table" and Channels.category(output.category) == "COMBAT" then return nil end
    return output
    -- [PSEUDO] END FUNCTION
  end,
}, {__index = Parser})

--- Short form of a chat line for display. The saved record keeps the
--- original game line; only what is drawn changes:
---   ROOM / OWN   Kaydow7 says, "Wait"         -> Kaydow7: "Wait"
---                Kaydow7 says to Friend, "Yes" -> Kaydow7 to Friend: "Yes"
---                You say I'm new.             -> You: "I'm new."
---   direct       Kaydow7 thinks to you, "hi"  -> MENTAL You <- Kaydow7: "hi"
---   whisper      Kaydow7 whispers to you, "hi" -> WHISPER Kaydow7 -> You: "hi"
---                You whisper to Kaydow7, "hi" -> WHISPER You -> Kaydow7: "hi"
---   link         You pick up Kaydow7's mental link, "hi" -> LINK Kaydow7: "hi"
--- Outgoing contacts and every other category keep the game's own line.
---@param inputEntry table Projected chat record.
---@param inputCategory string Upper-case category.
---@return string outputTag Tag to show before the text.
---@return string output Text to show.
local function displayLine(inputEntry, inputCategory)
  -- [PSEUDO] BEGIN FUNCTION
  local tempSpeaker = trim(inputEntry.speaker)
  local tempTarget = trim(inputEntry.target)
  local tempLanguage = trim(inputEntry.language)
  local tempMessage = inputEntry.message
  local outputTag = inputCategory
  local output = tostring(inputEntry.line or inputEntry.message or "")
  local tempWho

  -- [PSEUDO] Without a speaker and message there is nothing to shorten
  if type(tempMessage) ~= "string" or tempSpeaker == "" then return outputTag, output end

  if inputCategory == "ROOM" or inputCategory == "OWN" then
    tempWho = inputCategory == "OWN" and "You" or tempSpeaker
    if tempTarget ~= "" then tempWho = tempWho .. " to " .. tempTarget end
    if tempLanguage ~= "" then tempWho = tempWho .. " (" .. tempLanguage .. ")" end
    output = tempWho .. ': "' .. tempMessage .. '"'
    outputTag = "ROOM"
  elseif inputCategory == "WHISPER" then
    -- [PSEUDO] The game line says who whispered: "You whisper to X" is outgoing
    if tostring(inputEntry.line or ""):match("^%s*You whisper") then
      output = "You -> " .. (tempTarget ~= "" and tempTarget or "?") .. ': "' .. tempMessage .. '"'
    else
      output = tempSpeaker .. ' -> You: "' .. tempMessage .. '"'
    end
  elseif Channels.linkMembers[inputCategory] and inputEntry.source ~= "outgoing" then
    if Channels.inPrivate(inputEntry) then
      output = "You <- " .. tempSpeaker .. ': "' .. tempMessage .. '"'
    else
      outputTag = "LINK"
      output = tempSpeaker .. ': "' .. tempMessage .. '"'
    end
  end
  return outputTag, output
  -- [PSEUDO] END FUNCTION
end

--- Stylesheet for the raised grey Wizard frame behind the window.
---@return string output Qt stylesheet.
local function frameStyle()
  -- [PSEUDO] BEGIN FUNCTION
  local output = "background-color:" .. chrome.face .. ";border:2px solid;border-color:" .. chrome.bevelLight .. " "
    .. chrome.bevelDark .. " " .. chrome.bevelDark .. " " .. chrome.bevelLight .. ";"
  return output
  -- [PSEUDO] END FUNCTION
end

--- Stylesheet for the window bar: one color, or a left-to-right fade.
---@param inputBar string[] One or two "#rrggbb" colors.
---@return string output Qt stylesheet.
local function titleBarStyle(inputBar)
  -- [PSEUDO] BEGIN FUNCTION
  local tempFirst = inputBar[1]
  local tempSecond = inputBar[2] or tempFirst
  local tempFill, output
  if tempFirst == tempSecond then
    tempFill = "background-color:" .. tempFirst .. ";"
  else
    tempFill = "background-color:qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 " .. tempFirst
      .. ", stop:1 " .. tempSecond .. ");"
  end
  output = tempFill .. "color:" .. chrome.titleText .. ";font-family:" .. chrome.uiFont .. ";padding-left:6px;"
  return output
  -- [PSEUDO] END FUNCTION
end

--- Stylesheet for one Windows 2000 style tab.
---@param isActive boolean The selected tab.
---@param inputFontSize number Caption size in px.
---@return string output Qt stylesheet.
local function tabStyle(isActive, inputFontSize)
  -- [PSEUDO] BEGIN FUNCTION
  local tempFace = isActive and chrome.tabActive or chrome.tabIdle
  local output = "background-color:" .. tempFace .. ";color:" .. (isActive and chrome.tabActiveText or chrome.uiText)
    .. ";font-family:" .. chrome.uiFont .. ";font-size:" .. inputFontSize .. "px;border:1px solid;border-color:"
    .. chrome.bevelLight .. " " .. chrome.bevelDark .. " " .. (isActive and tempFace or chrome.bevelLight) .. " "
    .. chrome.bevelLight .. ";border-top-left-radius:3px;border-top-right-radius:3px;"
  return output
  -- [PSEUDO] END FUNCTION
end

--- hecho color code "#rrggbb,rrggbb" (text color, then background).
---@param inputForeground string "#rrggbb"
---@param inputBackground string "#rrggbb"
---@return string output
local function hechoColor(inputForeground, inputBackground)
  -- [PSEUDO] BEGIN FUNCTION
  local output = "#" .. inputForeground:sub(2) .. "," .. inputBackground:sub(2)
  return output
  -- [PSEUDO] END FUNCTION
end

--- Formats a percent for Geyser, e.g. 7 -> "7%".
---@param inputNumber number
---@return string output
local function percent(inputNumber)
  -- [PSEUDO] BEGIN FUNCTION
  local output = string.format("%.2f%%", inputNumber)
  return output
  -- [PSEUDO] END FUNCTION
end

--- Sends text typed in the command bar to the game.
--- "Name: message" becomes "contact Name message" (Dragon's Gate Wizard
--- shortcut, name up to 25 letters); anything else runs through Mudlet's
--- aliases exactly as if typed in the main command line.
---@param ... any Mudlet passes the typed text as the last argument.
local function onCommandBar(...)
  -- [PSEUDO] BEGIN FUNCTION
  local count = select("#", ...)
  local inputText = count > 0 and select(count, ...) or ""
  local temp = tostring(inputText or ""):gsub("[\r\n]", " ")
  local tempName, tempMessage = temp:match("^%s*([%a][%a'%-]*)%s*:%s*(%S.-)%s*$")
  local widgets = namespace._widgetsV3
  if tempName and #tempName <= 25 then
    send("contact " .. tempName .. " " .. tempMessage)
  elseif trim(temp) ~= "" then
    expandAlias(temp)
  end
  if widgets and widgets.cmdChat then pcall(widgets.cmdChat.clear, widgets.cmdChat) end
  -- [PSEUDO] END FUNCTION
end

--- Creates the Geyser widgets once per profile session.
--- Kept on the namespace so a package reload reuses them instead of
--- stacking duplicate windows. Every size is a percent of the window;
--- View:applyLayout places them. Top to bottom:
---   pnlFrame (grey raised frame) > lblTitleBar (character title) >
---   pnlTabBar (tabChat1..16) > conChat (chat text) > cmdChat (command bar).
---@param inputSettings table Current settings.
---@return table output {winChat, pnlFrame, lblTitleBar, pnlTabBar, conChat, cmdChat, tabs}
local function createWidgets(inputSettings)
  -- [PSEUDO] BEGIN FUNCTION
  local output = {tabs = {}}
  local isCreated, tempCommand

  -- [PSEUDO] titleText " ": no "DGWiz Chat" in Mudlet's window strip
  output.winChat = Geyser.UserWindow:new({name = "DGChat.winChat", titleText = " ", width = 600, height = 340})
  pcall(setUserWindowTitle, "DGChat.winChat", " ")
  output.pnlFrame = Geyser.Label:new({name = "DGChat.pnlFrame", x = 0, y = 0, width = "100%", height = "100%"},
    output.winChat)
  output.lblTitleBar = Geyser.Label:new({name = "DGChat.lblTitleBar", x = "1%", y = "1%", width = "98%",
    height = "7%"}, output.winChat)
  output.pnlTabBar = Geyser.Label:new({name = "DGChat.pnlTabBar", x = "1%", y = "8%", width = "98%",
    height = "9%"}, output.winChat)
  output.conChat = Geyser.MiniConsole:new({
    name = "DGChat.conChat", x = "1%", y = "17%", width = "98%", height = "74%",
    autoWrap = false, scrollBar = true, color = "black", fontSize = inputSettings.font_size,
  }, output.winChat)
  pcall(setConsoleBufferSize, output.conChat.name, 5000, 500)

  -- [PSEUDO] Command bar needs Geyser.CommandLine (Mudlet 4.10+)
  if Geyser.CommandLine then
    isCreated, tempCommand = pcall(Geyser.CommandLine.new, Geyser.CommandLine,
      {name = "DGChat.cmdChat", x = "1%", y = "91%", width = "98%", height = "8%"}, output.winChat)
    if isCreated and tempCommand then
      output.cmdChat = tempCommand
      pcall(output.cmdChat.setAction, output.cmdChat, onCommandBar)
    end
  end

  -- [PSEUDO] Fixed pool of tab labels, reused instead of created per render
  for index = 1, maxTabs do
    local tempTab = Geyser.Label:new({name = "DGChat.tabChat" .. index, x = "0%", y = "20%", width = "10%",
      height = "80%"}, output.pnlTabBar)
    tempTab:hide()
    output.tabs[index] = tempTab
  end
  return output
  -- [PSEUDO] END FUNCTION
end

--- Adds the "Time" check box to the right end of the window bar:
--- chkTime (the box) and lblTime (its caption). Both toggle time stamps.
--- Kept separate from createWidgets so a widget set saved by an older
--- version in this session gets the check box too.
---@param inputWidgets table The namespace widget table.
local function addTimeToggle(inputWidgets)
  -- [PSEUDO] BEGIN FUNCTION
  local function onToggle()
    if not state.settings then return end
    state.settings.timestamps = not state.settings.timestamps
    persist()
    if state.view then
      state.view:applyTimeToggle(state.settings)
      -- [PSEUDO] Redraw here: the shared redraw() is defined further down
      if state.chat then
        state.view:invalidate()
        state.view:render(state.chat:entries(), state.chat.history:categories(), state.chat.filter)
      end
    end
  end
  if not inputWidgets.chkTime then
    inputWidgets.chkTime = Geyser.Label:new({name = "DGChat.chkTime", x = "100%-58px", y = "4px", width = "14px",
      height = "14px"}, inputWidgets.lblTitleBar)
    inputWidgets.lblTime = Geyser.Label:new({name = "DGChat.lblTime", x = "100%-40px", y = "2px", width = "38px",
      height = "18px"}, inputWidgets.lblTitleBar)
  end
  -- [PSEUDO] Set every time: a box kept through an update would still run the old version's click
  inputWidgets.chkTime:setClickCallback(onToggle)
  inputWidgets.lblTime:setClickCallback(onToggle)
  -- [PSEUDO] END FUNCTION
end

--- Adds the "Mute arrivals" check box, left of the Time check box:
--- chkMuteArrivals (the box) and lblMuteArrivals (its caption). Ticked
--- keeps arrivals and departures (WORLD) out of the ALL tab. It is the
--- same setting as "Arrivals and departures" in the Options window.
---@param inputWidgets table The namespace widget table.
local function addMuteToggle(inputWidgets)
  -- [PSEUDO] BEGIN FUNCTION
  -- [PSEUDO] By name, so boxes kept from before a script reload run the newest code
  local function onToggle() namespace._toggleMuteArrivals() end
  if inputWidgets.chkMuteArrivals then return end
  inputWidgets.chkMuteArrivals = Geyser.Label:new({name = "DGChat.chkMuteArrivals", x = "100%-164px", y = "4px",
    width = "14px", height = "14px"}, inputWidgets.lblTitleBar)
  inputWidgets.lblMuteArrivals = Geyser.Label:new({name = "DGChat.lblMuteArrivals", x = "100%-146px", y = "2px",
    width = "82px", height = "18px"}, inputWidgets.lblTitleBar)
  inputWidgets.chkMuteArrivals:setClickCallback(onToggle)
  inputWidgets.lblMuteArrivals:setClickCallback(onToggle)
  -- [PSEUDO] END FUNCTION
end

--- Click on "Mute arrivals": flips WORLD in the ALL tab.
function namespace._toggleMuteArrivals()
  -- [PSEUDO] BEGIN FUNCTION
  if not state.settings then return end
  setAllSource("WORLD", state.settings.all_sources.WORLD == false)
  -- [PSEUDO] END FUNCTION
end

--- Creates the Arrivals window once per profile session, Wizard style:
--- winArrivals > pnlArrivalsFrame > lblArrivalsBar ("Arrivals") >
--- conArrivals. Like the chat window it floats or docks.
---@param inputWidgets table The namespace widget table.
---@param inputSettings table Current settings.
local function addArrivals(inputWidgets, inputSettings)
  -- [PSEUDO] BEGIN FUNCTION
  if inputWidgets.winArrivals then return end
  inputWidgets.winArrivals = Geyser.UserWindow:new({name = "DGChat.winArrivals", titleText = " ", width = 380,
    height = 200})
  pcall(setUserWindowTitle, "DGChat.winArrivals", " ")
  inputWidgets.pnlArrivalsFrame = Geyser.Label:new({name = "DGChat.pnlArrivalsFrame", x = 0, y = 0, width = "100%",
    height = "100%"}, inputWidgets.winArrivals)
  inputWidgets.lblArrivalsBar = Geyser.Label:new({name = "DGChat.lblArrivalsBar", x = percent(layout.pad),
    y = layout.edge .. "px", width = percent(100 - layout.pad * 2), height = layout.titleHeight .. "px"},
    inputWidgets.winArrivals)
  inputWidgets.conArrivals = Geyser.MiniConsole:new({
    name = "DGChat.conArrivals", x = percent(layout.pad), y = (layout.edge + layout.titleHeight + 2) .. "px",
    width = percent(100 - layout.pad * 2), height = "100%-" .. (layout.edge * 2 + layout.titleHeight + 2) .. "px",
    autoWrap = true, scrollBar = true, color = "black", fontSize = inputSettings.font_size,
  }, inputWidgets.winArrivals)
  pcall(setConsoleBufferSize, inputWidgets.conArrivals.name, 2000, 200)
  -- [PSEUDO] END FUNCTION
end

--- Wraps the (possibly reused) widgets in a fresh View.
---@param inputSettings table Current settings.
---@return table output View instance.
function View.new(inputSettings)
  -- [PSEUDO] BEGIN FUNCTION
  local widgets
  local output = setmetatable({order = {}, tabSignature = nil, lastFilter = nil, lastCount = 0, lastTail = nil,
    wrapColumns = nil}, View)
  -- [PSEUDO] "V3" = 1.2.0 widget set. 1.1.0 (V2) used the same widget names,
  -- [PSEUDO] so V3 takes those widgets over; 1.0.0 (_widgets) had its own window.
  namespace._widgetsV3 = namespace._widgetsV3 or createWidgets(inputSettings)
  widgets = namespace._widgetsV3
  if type(namespace._widgets) == "table" and namespace._widgets.window then
    pcall(namespace._widgets.window.hide, namespace._widgets.window)
  end
  output.window, output.frame, output.titleBar = widgets.winChat, widgets.pnlFrame, widgets.lblTitleBar
  addTimeToggle(widgets)
  addMuteToggle(widgets)
  addArrivals(widgets, inputSettings)
  output.arrivalsWindow, output.arrivalsFrame = widgets.winArrivals, widgets.pnlArrivalsFrame
  output.arrivalsBar, output.arrivalsConsole = widgets.lblArrivalsBar, widgets.conArrivals
  output.tabBar, output.console, output.tabs, output.commandBar = widgets.pnlTabBar, widgets.conChat, widgets.tabs,
    widgets.cmdChat
  output.timeBox, output.timeText = widgets.chkTime, widgets.lblTime
  output.muteBox, output.muteText = widgets.chkMuteArrivals, widgets.lblMuteArrivals
  pcall(setUserWindowTitle, output.window.name, " ")
  output:applyTheme(inputSettings)
  if inputSettings.visible == false then output.window:hide() else output.window:show() end
  if inputSettings.arrivals_visible == false then output.arrivalsWindow:hide() else output.arrivalsWindow:show() end
  return output
  -- [PSEUDO] END FUNCTION
end

--- Places the widgets in percent of the window. The console grows into
--- the command bar's space when the bar is off.
---@param inputSettings table Current settings.
function View:applyLayout(inputSettings)
  -- [PSEUDO] BEGIN FUNCTION
  local isBarShown = inputSettings.input_bar ~= false and self.commandBar ~= nil
  local tempLeft = percent(layout.pad)
  local tempWidth = percent(100 - layout.pad * 2)
  local tempTabsTop = layout.edge + layout.titleHeight
  local tempConsoleTop = tempTabsTop + layout.tabsHeight
  -- [PSEUDO] Space under the chat text: the command bar (plus a gap) and the frame edge
  local tempBelow = layout.edge + (isBarShown and (layout.barHeight + layout.edge) or 0)

  self.titleBar:move(tempLeft, layout.edge .. "px")
  self.titleBar:resize(tempWidth, layout.titleHeight .. "px")
  self.tabBar:move(tempLeft, tempTabsTop .. "px")
  self.tabBar:resize(tempWidth, layout.tabsHeight .. "px")
  self.console:move(tempLeft, tempConsoleTop .. "px")
  self.console:resize(tempWidth, "100%-" .. (tempConsoleTop + tempBelow) .. "px")
  if self.commandBar then
    if isBarShown then
      self.commandBar:move(tempLeft, "100%-" .. (layout.edge + layout.barHeight) .. "px")
      self.commandBar:resize(tempWidth, layout.barHeight .. "px")
      self.commandBar:show()
    else
      self.commandBar:hide()
    end
  end
  -- [PSEUDO] END FUNCTION
end

--- Text color for the check boxes at the right end of the window bar:
--- black on a light bar, white on a dark one.
---@param inputBar string[] One or two "#rrggbb" colors.
---@return string output "#rrggbb"
local function barTextColor(inputBar)
  -- [PSEUDO] BEGIN FUNCTION
  local tempRed, tempGreen, tempBlue = hexToRgb(inputBar[1])
  local tempRed2, tempGreen2, tempBlue2 = hexToRgb(inputBar[2] or inputBar[1])
  local blend = 0.85 -- where the captions sit along the fade
  local brightness = 0.299 * (tempRed + (tempRed2 - tempRed) * blend)
    + 0.587 * (tempGreen + (tempGreen2 - tempGreen) * blend) + 0.114 * (tempBlue + (tempBlue2 - tempBlue) * blend)
  return brightness >= 128 and chrome.uiText or chrome.titleText
  -- [PSEUDO] END FUNCTION
end

--- Draws one window bar check box: a white box, ticked when on, and its caption.
---@param inputBox table Geyser label for the box.
---@param inputText table Geyser label for the caption.
---@param inputCaption string
---@param isTicked boolean
---@param inputSettings table Current settings.
local function drawBarToggle(inputBox, inputText, inputCaption, isTicked, inputSettings)
  -- [PSEUDO] BEGIN FUNCTION
  inputBox:setStyleSheet("background-color:#ffffff;color:#000000;border:1px solid;border-color:"
    .. chrome.bevelDark .. " " .. chrome.bevelLight .. " " .. chrome.bevelLight .. " " .. chrome.bevelDark
    .. ";font-family:" .. chrome.uiFont .. ";font-size:11px;font-weight:bold;")
  inputBox:echo(isTicked and "<center>&#10003;</center>" or "")
  inputText:setStyleSheet("background-color:transparent;color:" .. barTextColor(inputSettings.theme.bar)
    .. ";font-family:" .. chrome.uiFont .. ";font-size:12px;")
  inputText:echo(inputCaption)
  -- [PSEUDO] END FUNCTION
end

--- Draws the "Time" check box, ticked when time stamps are on.
---@param inputSettings table Current settings.
function View:applyTimeToggle(inputSettings)
  -- [PSEUDO] BEGIN FUNCTION
  if not self.timeBox then return end
  drawBarToggle(self.timeBox, self.timeText, "Time", inputSettings.timestamps ~= false, inputSettings)
  -- [PSEUDO] END FUNCTION
end

--- Draws the "Mute arrivals" check box, ticked when WORLD is left out of ALL.
---@param inputSettings table Current settings.
function View:applyMuteToggle(inputSettings)
  -- [PSEUDO] BEGIN FUNCTION
  if not self.muteBox then return end
  drawBarToggle(self.muteBox, self.muteText, "Mute arrivals", inputSettings.all_sources.WORLD == false, inputSettings)
  -- [PSEUDO] END FUNCTION
end

--- Writes the character title into the window bar (from GMCP).
function View:applyTitle()
  -- [PSEUDO] BEGIN FUNCTION
  local temp = characterTitle()
  self.titleBar:echo("<b>" .. escapeHtml(temp) .. "</b>")
  -- [PSEUDO] END FUNCTION
end

--- Sets the console's line length from its real width and font, like the
--- HUD chat box (fixed wrap, recalculated on resize).
---@return boolean isChanged true when the line length changed.
function View:applyWrap()
  -- [PSEUDO] BEGIN FUNCTION
  local consoleName = self.console.name
  local isMeasured, tempFontWidth = pcall(calcFontSize, consoleName)
  local isSized, tempWidth = pcall(self.console.get_width, self.console)
  local tempColumns
  tempFontWidth, tempWidth = tonumber(tempFontWidth), tonumber(tempWidth)
  if not isMeasured or not isSized or not tempFontWidth or tempFontWidth <= 0 or not tempWidth then return false end
  -- [PSEUDO] A window that isn't laid out yet reports a tiny width; wait for a real one
  if tempWidth < 100 then return false end
  -- [PSEUDO] Leave room for the scroll bar (15 px, as in the HUD)
  tempColumns = math.max(20, math.floor((tempWidth - 15) / tempFontWidth))
  if tempColumns == self.wrapColumns then return false end
  self.wrapColumns = tempColumns
  pcall(setWindowWrap, consoleName, tempColumns)
  return true
  -- [PSEUDO] END FUNCTION
end

--- Restyles the existing widgets from the settings; builds nothing.
--- Called at start and after every "dgchat theme" or "dgchat bar" change.
---@param inputSettings table Current settings.
function View:applyTheme(inputSettings)
  -- [PSEUDO] BEGIN FUNCTION
  local themeSettings = inputSettings.theme
  local tempRed, tempGreen, tempBlue = hexToRgb(themeSettings.background)
  local tempFont = resolveFont(themeSettings.font)

  self:applyLayout(inputSettings)
  self.frame:setStyleSheet(frameStyle())
  self.titleBar:setStyleSheet(titleBarStyle(themeSettings.bar) .. "font-size:12px;")
  self:applyTitle()
  self:applyTimeToggle(inputSettings)
  self:applyMuteToggle(inputSettings)
  self:applyArrivalsTheme(inputSettings, tempFont)
  self.tabBar:setStyleSheet("background-color:" .. chrome.face .. ";border-bottom:1px solid " .. chrome.bevelLight .. ";")
  pcall(setBackgroundColor, self.console.name, tempRed, tempGreen, tempBlue, 255)
  pcall(self.console.setFont, self.console, tempFont)
  pcall(self.console.setFontSize, self.console, inputSettings.font_size)
  if self.commandBar then
    pcall(self.commandBar.setStyleSheet, self.commandBar, "QPlainTextEdit{background-color:" .. themeSettings.background
      .. ";color:" .. themeSettings.foreground .. ";border:1px solid " .. chrome.commandBorder .. ";font-family:'"
      .. tempFont .. "';font-size:" .. inputSettings.font_size .. "pt;}")
  end
  self.wrapColumns = nil
  self:applyWrap()
  -- [PSEUDO] Measure again once Mudlet has finished placing the window
  tempTimer(0.5, function() if state.view then state.view:onResize() end end)
  -- [PSEUDO] Tabs and lines are redrawn on the next render
  self:invalidate()
  -- [PSEUDO] END FUNCTION
end

--- Redraws tab captions, sizes (percent of the tab strip) and highlight.
---@param inputCategories string[]
---@param inputFilter string Active filter.
function View:renderTabs(inputCategories, inputFilter)
  -- [PSEUDO] BEGIN FUNCTION
  local settings = state.settings
  local order = filterOrder(inputCategories, settings.tab_order)
  local active = Channels.category(inputFilter or "ALL")
  local tempKept = {}
  local tabFontSize = math.max(10, math.min(14, settings.font_size - 1))
  local tempWidths, tempTotal, tempScale = {}, 0, 1
  local tempLeft = 0.5
  local signature

  -- [PSEUDO] Collapse MENTAL/DRAGON/PSYCIAN/SECIAN into one LINK tab (legacy default)
  if settings.combine_links then
    order = Channels.combinedOrder(order, inputCategories, settings.combined_tab_order)
    if Channels.linkMembers[active] then active = Channels.linkFilter end
  end
  -- [PSEUDO] COMBAT is not captured, so it has no tab (old saved combat stays hidden)
  for _, tempCategory in ipairs(order) do
    if tempCategory ~= "COMBAT" then tempKept[#tempKept + 1] = tempCategory end
  end
  order = tempKept
  signature = table.concat(order, ",") .. "|" .. active .. "|" .. tabFontSize
  if signature == self.tabSignature then return end
  self.tabSignature = signature
  self.order = order

  -- [PSEUDO] Width follows the caption length; shrink all when they overflow
  for index = 1, math.min(#order, maxTabs) do
    tempWidths[index] = math.max(layout.tabMin, math.min(layout.tabMax, (#tabCaption(order[index]) + 3) * 1.5))
    tempTotal = tempTotal + tempWidths[index] + 0.3
  end
  if tempTotal > 99 then tempScale = 99 / tempTotal end

  for index, tab in ipairs(self.tabs) do
    local category = order[index]
    if category then
      local caption = tabCaption(category)
      local tempWidth = tempWidths[index] * tempScale
      local isActive = category == active
      -- [PSEUDO] The selected tab stands taller, like a Windows tab
      tab:move(percent(tempLeft), isActive and "2px" or "5px")
      tab:resize(percent(tempWidth), (layout.tabsHeight - (isActive and 2 or 5)) .. "px")
      tab:setStyleSheet(tabStyle(isActive, tabFontSize))
      if isActive then
        tab:echo("<center><b>" .. caption .. "</b></center>")
      else
        tab:echo("<center>" .. caption .. "</center>")
      end
      tab:setClickCallback(function() namespace.setFilter(category) end)
      tab:show()
      tempLeft = tempLeft + tempWidth + 0.3 * tempScale
    else
      tab:hide()
    end
  end
  -- [PSEUDO] END FUNCTION
end

--- Writes one chat entry to the console, in the HUD chat-box format:
--- [HH:MM] CATEGORY game line. World arrivals and departures use the
--- HUD's text styles (green / red).
---@param inputEntry table Chat record.
function View:writeEntry(inputEntry)
  -- [PSEUDO] BEGIN FUNCTION
  local entry = Channels.project(inputEntry)
  local themeSettings = state.settings.theme
  local category = tostring(entry.category or "CHAT"):upper()
  local tagColor = categoryColors[category] or chrome.accent
  local textColor = themeSettings.foreground
  local time = state.settings.timestamps and tostring(entry.timestamp or ""):match("T(%d%d:%d%d)")
  local consoleName = self.console.name
  local tempTag, tempText = displayLine(entry, category)
  local safeCategory = displayName(tempTag):gsub("[^%w _@%-]", "")
  local message = tempText:gsub("%c", " ")
  local tempStyleId, tempStyle, tempRed, tempGreen, tempBlue

  -- [PSEUDO] Old saved COMBAT lines are no longer shown
  if category == "COMBAT" then return end

  -- [PSEUDO] World arrival / departure colors (HUD View.chatLine rule)
  if category == "WORLD" then
    if entry.message == "just arrived in the world." then
      tempStyleId = "world_arrival"
    elseif entry.message == "has left the world." or entry.message == "has left the world unexpectedly." then
      tempStyleId = "world_departure"
    end
    tempStyle = tempStyleId and ColorStyles.resolve({}, tempStyleId)
    if tempStyle and tempStyle.enabled and parseColor(tempStyle.foreground) then
      tagColor = parseColor(tempStyle.foreground)
      textColor = tagColor
    end
  end

  -- [PSEUDO] Only the time goes through hecho: a tag that starts with A to F would be read as
  -- [PSEUDO] part of the color code before it ("ALL" showed as "LL")
  if time then self.console:hecho(hechoColor(chrome.muted, themeSettings.background) .. "[" .. time .. "] ") end
  tempRed, tempGreen, tempBlue = hexToRgb(themeSettings.background)
  pcall(setBgColor, consoleName, tempRed, tempGreen, tempBlue)
  tempRed, tempGreen, tempBlue = hexToRgb(tagColor)
  pcall(setFgColor, consoleName, tempRed, tempGreen, tempBlue)
  self.console:echo(safeCategory)
  tempRed, tempGreen, tempBlue = hexToRgb(textColor)
  pcall(setFgColor, consoleName, tempRed, tempGreen, tempBlue)
  self.console:echo(" " .. message .. "\n")
  pcall(resetFormat, consoleName)
  -- [PSEUDO] END FUNCTION
end

--- Styles the Arrivals window from the same theme as the chat window.
---@param inputSettings table Current settings.
---@param inputFont string Font the chat console uses.
function View:applyArrivalsTheme(inputSettings, inputFont)
  -- [PSEUDO] BEGIN FUNCTION
  local themeSettings = inputSettings.theme
  local tempRed, tempGreen, tempBlue = hexToRgb(themeSettings.background)
  if not self.arrivalsWindow then return end
  self.arrivalsFrame:setStyleSheet(frameStyle())
  self.arrivalsBar:setStyleSheet(titleBarStyle(themeSettings.bar) .. "font-size:12px;")
  self.arrivalsBar:echo("<b>Arrivals</b>")
  pcall(setBackgroundColor, self.arrivalsConsole.name, tempRed, tempGreen, tempBlue, 255)
  pcall(self.arrivalsConsole.setFont, self.arrivalsConsole, inputFont)
  pcall(self.arrivalsConsole.setFontSize, self.arrivalsConsole, inputSettings.font_size)
  -- [PSEUDO] Colors changed: draw every line again on the next update
  self.arrivalsCount, self.arrivalsTail = nil, nil
  -- [PSEUDO] END FUNCTION
end

--- Writes one arrival or departure: [HH:MM] Name event, in the HUD's
--- world colors (arrival green, departure red). The "** " is dropped.
---@param inputEntry table A WORLD chat record.
function View:writeArrival(inputEntry)
  -- [PSEUDO] BEGIN FUNCTION
  local themeSettings = state.settings.theme
  local consoleName = self.arrivalsConsole.name
  local tempTime = tostring(inputEntry.timestamp or ""):match("T(%d%d:%d%d)") or "--:--"
  local tempMessage = tostring(inputEntry.message or "")
  local tempText = tostring(inputEntry.line or tempMessage):gsub("^%s*%*%*%s*", ""):gsub("%c", " ")
  local tempStyleId, tempStyle, tempColor, tempRed, tempGreen, tempBlue

  if tempMessage == "just arrived in the world." then
    tempStyleId = "world_arrival"
  elseif tempMessage == "has left the world." or tempMessage == "has left the world unexpectedly." then
    tempStyleId = "world_departure"
  end
  tempStyle = tempStyleId and ColorStyles.resolve({}, tempStyleId)
  tempColor = tempStyle and tempStyle.enabled and parseColor(tempStyle.foreground) or themeSettings.foreground

  self.arrivalsConsole:hecho(hechoColor(chrome.muted, themeSettings.background) .. "[" .. tempTime .. "] ")
  tempRed, tempGreen, tempBlue = hexToRgb(tempColor)
  pcall(setFgColor, consoleName, tempRed, tempGreen, tempBlue)
  tempRed, tempGreen, tempBlue = hexToRgb(themeSettings.background)
  pcall(setBgColor, consoleName, tempRed, tempGreen, tempBlue)
  self.arrivalsConsole:echo(tempText .. "\n")
  pcall(resetFormat, consoleName)
  -- [PSEUDO] END FUNCTION
end

--- Brings the Arrivals window up to date with the saved WORLD entries.
--- Appends when exactly one new entry arrived; otherwise redraws the
--- newest 200.
function View:renderArrivals()
  -- [PSEUDO] BEGIN FUNCTION
  local tempEntries, tempCount, tempTail, tempFirst
  if not (self.arrivalsWindow and state.chat and state.chat.history) then return end
  tempEntries = state.chat.history:entries("WORLD")
  tempCount = #tempEntries
  tempTail = tempEntries[tempCount]
  if tempCount == self.arrivalsCount and tempTail == self.arrivalsTail then return end

  if self.arrivalsCount and tempCount == self.arrivalsCount + 1 and tempEntries[tempCount - 1] == self.arrivalsTail then
    self:writeArrival(tempTail)
  else
    self.arrivalsConsole:clear()
    tempFirst = math.max(1, tempCount - 199)
    for index = tempFirst, tempCount do self:writeArrival(tempEntries[index]) end
    pcall(scrollTo, self.arrivalsConsole.name)
  end
  self.arrivalsCount, self.arrivalsTail = tempCount, tempTail
  -- [PSEUDO] END FUNCTION
end

--- Called after Mudlet resizes the window: re-wraps and redraws when the
--- line length changed.
function View:onResize()
  -- [PSEUDO] BEGIN FUNCTION
  if self:applyWrap() then
    self:invalidate()
    if state.chat then self:render(state.chat:entries(), state.chat.history:categories(), state.chat.filter) end
  end
  -- [PSEUDO] END FUNCTION
end

--- Renders entries; appends when only one new entry arrived.
---@param inputEntries table[] Visible entries for the filter.
---@param inputCategories string[]
---@param inputFilter string
function View:render(inputEntries, inputCategories, inputFilter)
  -- [PSEUDO] BEGIN FUNCTION
  local count = #inputEntries
  local tail = inputEntries[count]
  local isSameFilter = inputFilter == self.lastFilter
  local consoleName = self.console.name

  self:renderTabs(inputCategories, inputFilter)

  -- [PSEUDO] Nothing visible changed (entry went to a hidden tab)
  if isSameFilter and count > 0 and count == self.lastCount and tail == self.lastTail then
    return
  end

  -- [PSEUDO] Fast path: previous tail is now second-to-last, so just append
  if isSameFilter and count > 0 and self.lastTail ~= nil and inputEntries[count - 1] == self.lastTail then
    self:writeEntry(tail)
  else
    self.console:clear()
    for _, entry in ipairs(inputEntries) do self:writeEntry(entry) end
    -- [PSEUDO] Show the newest line (scrollTo with no line = the end)
    pcall(scrollTo, consoleName)
  end
  self.lastFilter, self.lastCount, self.lastTail = inputFilter, count, tail
  -- [PSEUDO] END FUNCTION
end

--- Forces a full redraw on the next render.
function View:invalidate()
  -- [PSEUDO] BEGIN FUNCTION
  self.tabSignature, self.lastFilter, self.lastCount, self.lastTail = nil, nil, 0, nil
  -- [PSEUDO] END FUNCTION
end

-- ----------------------------------------------------------------
-- Public API
-- ----------------------------------------------------------------

--- Redraws the window from the controller's current view.
local function redraw()
  -- [PSEUDO] BEGIN FUNCTION
  if not (state.chat and state.view) then return end
  state.view:invalidate()
  state.view:render(state.chat:entries(), state.chat.history:categories(), state.chat.filter)
  state.view:renderArrivals()
  -- [PSEUDO] END FUNCTION
end

--- Starts capture: settings, storage, controller, window, trigger.
---@return boolean|nil isStarted
---@return string|nil errorMessage
function namespace.start()
  -- [PSEUDO] BEGIN FUNCTION
  local settings, visibleLimit, storage, isStarted, startError

  if state.chat and state.chat.started then return true end
  settings = loadSettings()
  state.settings = settings
  state.adapter = Adapter.new()
  state.sounds = Sounds.new(state.adapter, settings.sounds) or Sounds.new(state.adapter, nil)

  -- [PSEUDO] Same history size, dedupe window, and JSONL storage as the legacy HUD
  visibleLimit = History.visibleLimit(1000)
  storage = Storage.new(Storage.mudletApi(getMudletHomeDir(), dataFolder), dataBase() .. "/chat", visibleLimit)
  state.view = View.new(settings)
  -- [PSEUDO] Title follows the character; wrap follows the window size
  state.eventIds = {}
  for _, tempEvent in ipairs({"gmcp.Char.Status", "sysWindowResizeEvent", "sysUserWindowResizeEvent"}) do
    local isRegistered, tempId = pcall(registerAnonymousEventHandler, tempEvent, function(eventName)
      if not state.view then return end
      if eventName == "gmcp.Char.Status" then state.view:applyTitle(); return end
      -- [PSEUDO] Wait for Geyser to finish resizing, and coalesce bursts of events
      if state.resizeTimer then return end
      state.resizeTimer = tempTimer(0.15, function()
        state.resizeTimer = nil
        if state.view then state.view:onResize() end
      end)
    end)
    if isRegistered and tempId then state.eventIds[#state.eventIds + 1] = tempId end
  end

  state.chat = Controller.new(state.adapter, ChatParser, History.new(visibleLimit, 3), storage,
    function(entries, categories, filter)
      if state.view then
        state.view:render(entries, categories, filter)
        state.view:renderArrivals()
      end
    end,
    characterName, settings.all_sources,
    function(entry)
      if state.sounds then state.sounds:onEntry(entry, state.settings.all_sources) end
    end,
    settings.capture_outgoing)
  state.chat.sessionActive = function() return characterName() ~= nil end
  state.chat:setLinkCombined(settings.combine_links)

  isStarted, startError = state.chat:start()
  if not isStarted then
    state.chat = nil
    return nil, startError
  end
  return true
  -- [PSEUDO] END FUNCTION
end

--- Stops capture and releases the trigger and event handler.
---@return boolean isStopped
function namespace.shutdown()
  -- [PSEUDO] BEGIN FUNCTION
  local chat = state.chat
  state.chat = nil
  if chat then pcall(chat.shutdown, chat) end
  for _, tempId in ipairs(state.eventIds or {}) do pcall(killAnonymousEventHandler, tempId) end
  state.eventIds = {}
  if state.resizeTimer then pcall(killTimer, state.resizeTimer); state.resizeTimer = nil end
  return true
  -- [PSEUDO] END FUNCTION
end

--- Restarts capture and reloads saved settings and history.
---@return boolean|nil isStarted
---@return string|nil errorMessage
function namespace.restart()
  -- [PSEUDO] BEGIN FUNCTION
  namespace.shutdown()
  return namespace.start()
  -- [PSEUDO] END FUNCTION
end

--- Adds a message from another script (legacy DGHUD.chat.capture).
---@param inputCategory string Tab name, e.g. "GROUP".
---@param inputText string Message text.
---@param inputMetadata table|nil {speaker, target, language, timestamp, line}
---@return boolean|nil isCaptured
---@return string|nil errorMessage
function namespace.capture(inputCategory, inputText, inputMetadata)
  -- [PSEUDO] BEGIN FUNCTION
  if not state.chat then return nil, "chat is not running" end
  return state.chat:capture(inputCategory, inputText, inputMetadata)
  -- [PSEUDO] END FUNCTION
end

--- Switches the visible tab.
---@param inputFilter string Tab name.
---@return boolean|nil isSet
---@return string|nil errorMessage
function namespace.setFilter(inputFilter)
  -- [PSEUDO] BEGIN FUNCTION
  local filter = Channels.category(internalTab(inputFilter))
  if not state.chat then return nil, "chat is not running" end
  if filter == "LINK" and state.settings.combine_links then filter = Channels.linkFilter end
  return state.chat:setFilter(filter)
  -- [PSEUDO] END FUNCTION
end

--- Returns the controller status table.
---@return table output
function namespace.status()
  -- [PSEUDO] BEGIN FUNCTION
  if not state.chat then return {active_filter = "OFF", visible_count = 0} end
  return state.chat:status()
  -- [PSEUDO] END FUNCTION
end

-- ----------------------------------------------------------------
-- Updates: compare with DGWizChat.xml at the update path
-- ----------------------------------------------------------------

--- Full path of the update file: expands ~ and adds the file name to a folder.
---@return string output
local function resolveUpdatePath()
  -- [PSEUDO] BEGIN FUNCTION
  local home = os.getenv("HOME") or "~"
  local output = state.settings and state.settings.update_path or (getMudletHomeDir() .. defaultUpdateFile)
  local isFolder
  output = output:gsub('^%s*["\']?', ""):gsub('["\']?%s*$', "")
  if output:sub(1, 1) == "~" then output = home .. output:sub(2) end
  -- [PSEUDO] A folder (trailing slash or an existing directory) gets the package file name
  isFolder = output:sub(-1) == "/"
  if not isFolder and type(lfs) == "table" and lfs.attributes then
    isFolder = lfs.attributes(output, "mode") == "directory"
  end
  if isFolder then output = output:gsub("/*$", "") .. "/" .. packageName .. ".xml" end
  return output
  -- [PSEUDO] END FUNCTION
end

--- Reads the DGChat.version line from a package XML file.
---@param inputPath string
---@return string|nil output Version text, nil when the file can't be read.
local function readFileVersion(inputPath)
  -- [PSEUDO] BEGIN FUNCTION
  local tempFile = io.open(inputPath, "r")
  local tempText, output
  if not tempFile then return nil end
  tempText = tempFile:read("*a") or ""
  tempFile:close()
  -- [PSEUDO] Mudlet XML stores quotes as &quot;
  output = tempText:match('DGChat%.version%s*=%s*&quot;([%w%.%-]+)&quot;')
    or tempText:match('DGChat%.version%s*=%s*"([%w%.%-]+)"')
  return output
  -- [PSEUDO] END FUNCTION
end

--- Tells the user whether the update file holds a different version.
---@param isVerbose boolean Also report "up to date" and a missing file.
local function checkForUpdate(isVerbose)
  -- [PSEUDO] BEGIN FUNCTION
  local path = resolveUpdatePath()
  local tempVersion
  if isVerbose then report("Installed version: " .. tostring(namespace.version) .. "  |  update file: " .. path) end
  if not io.exists(path) then
    if isVerbose then report("No package file there. Set one with: dgchat path <file or folder>") end
    return
  end
  tempVersion = readFileVersion(path)
  if not tempVersion then
    if isVerbose then report("Couldn't read a version from " .. path) end
  elseif tempVersion ~= namespace.version then
    report("A different version is available: " .. tempVersion .. " (you have " .. tostring(namespace.version)
      .. "). Type: dgchat update")
  elseif isVerbose then
    report("You're up to date (version " .. tostring(namespace.version) .. ").")
  end
  -- [PSEUDO] END FUNCTION
end

--- Sets the update path, or shows it when no path is given.
---@param inputPath string|nil
local function setUpdatePath(inputPath)
  -- [PSEUDO] BEGIN FUNCTION
  local temp = trim(inputPath)
  local path
  if temp ~= "" then
    if #temp > 512 or temp:find("%c") then report("That path is not usable."); return end
    state.settings.update_path = temp
    persist()
  end
  path = resolveUpdatePath()
  report("Update path: " .. path .. (io.exists(path) and "  (found)" or "  (not found)"))
  if temp ~= "" then checkForUpdate(false) end
  -- [PSEUDO] END FUNCTION
end

--- Replaces this package with the one at the update path.
local function updatePackage()
  -- [PSEUDO] BEGIN FUNCTION
  local path = resolveUpdatePath()
  if not io.exists(path) then
    report("No package file at " .. path .. ". Set one with: dgchat path <file or folder>")
    return
  end
  report("Updating from version " .. tostring(namespace.version) .. " using " .. path .. " ...")
  namespace._updatingFrom = namespace.version
  -- [PSEUDO] Run after this alias finishes, since uninstalling removes the alias itself
  tempTimer(0.1, function()
    local isInstalled, installError
    uninstallPackage(packageName)
    isInstalled, installError = installPackage(path)
    if isInstalled == false or (isInstalled == nil and installError) then
      namespace._updatingFrom = nil
      report("Update failed: " .. tostring(installError or "install error")
        .. ". Reinstall it with: lua installPackage(\"" .. path .. "\")")
    end
  end)
  -- [PSEUDO] END FUNCTION
end

-- ----------------------------------------------------------------
-- Commands (the alias calls DGChat.command)
-- ----------------------------------------------------------------

local helpLines = {
  "dgchat options                     the Options window: settings with check boxes",
  "dgchat show | hide | toggle        the chat window",
  "dgchat tab <NAME>                  switch tab (ALL ROOM WHISPERS LINK STAFF WORLD ...)",
  "dgchat status                      filter, count, storage errors",
  "dgchat clear                       clear the window (saved logs kept)",
  "dgchat clear saved confirm         permanently delete saved logs",
  "dgchat timestamps on|off           [HH:MM] prefix",
  "dgchat outgoing on|off             log your own CONTACT sends",
  "dgchat links on|off                merge MENTAL/DRAGON/PSYCIAN/SECIAN into LINK",
  "dgchat all <SOURCE> on|off         what the ALL tab includes",
  "  sources: ROOM WHISPER MENTAL DRAGON PSYCIAN SECIAN STAFF COMBAT WORLD",
  "dgchat sound <TAB> on|off|<id>     alert for a tab; dgchat sounds lists ids",
  "dgchat volume <1-100>              alert volume",
  "dgchat font <8-24>                 chat text size (same as dgchat theme size)",
  "dgchat theme                       show the five theme settings",
  "dgchat theme bar <color> [<color>] window bar color; two colors fade left to right",
  "dgchat theme background <color>    color behind the chat text",
  "dgchat theme foreground <color>    chat text color",
  "dgchat theme font <font name>      chat text font",
  "dgchat theme size <8-24>           chat text size",
  "dgchat theme reset [setting]       Wizard defaults (all, or bar|background|foreground|font|size)",
  "  colors: #RRGGBB or a Mudlet color name, e.g. navy",
  "dgchat bar on|off                  command bar under the chat (Name: message = contact)",
  "dgchat arrivals on|off             show or hide the Arrivals window (logins and logouts)",
  "dgchat version                     your version, and whether an update is waiting",
  "dgchat update                      install the package found at the update path",
  "dgchat path [file or folder]       set or show where to look for DGWizChat.xml",
  "dgchat restart                     reload settings and history",
}

local themeKeys = {bar = true, background = true, foreground = true, font = true, size = true}

--- Saves the settings, restyles the window, and redraws the chat.
local function applyThemeChange()
  -- [PSEUDO] BEGIN FUNCTION
  persist()
  if state.view then
    state.view:applyTheme(state.settings)
    redraw()
  end
  -- [PSEUDO] END FUNCTION
end

--- Prints the five theme settings.
local function reportTheme()
  -- [PSEUDO] BEGIN FUNCTION
  local themeSettings = state.settings.theme
  local tempBar = themeSettings.bar[1]
  local tempFont = resolveFont(themeSettings.font)
  if themeSettings.bar[2] and themeSettings.bar[2] ~= themeSettings.bar[1] then
    tempBar = tempBar .. " to " .. themeSettings.bar[2]
  end
  report("Theme settings:")
  report("  bar         " .. tempBar)
  report("  background  " .. themeSettings.background)
  report("  foreground  " .. themeSettings.foreground)
  if tempFont:lower() == themeSettings.font:lower() then
    report("  font        " .. themeSettings.font)
  else
    report("  font        " .. themeSettings.font .. " (not installed; showing " .. tempFont .. ")")
  end
  report("  size        " .. tostring(state.settings.font_size))
  -- [PSEUDO] END FUNCTION
end

--- Sets the chat text size and applies it.
---@param inputValue string User text.
local function setFontSize(inputValue)
  -- [PSEUDO] BEGIN FUNCTION
  local tempSize = tonumber(inputValue)
  if not tempSize or tempSize < 8 or tempSize > 24 or tempSize % 1 ~= 0 then report("Font size must be 8-24"); return end
  state.settings.font_size = tempSize
  applyThemeChange()
  report("Size: " .. tempSize)
  -- [PSEUDO] END FUNCTION
end

--- Puts one theme setting (or all five) back to the Wizard default.
---@param inputKey string "" for all, else one of themeKeys.
local function resetTheme(inputKey)
  -- [PSEUDO] BEGIN FUNCTION
  local tempDefaults = defaultSettings()
  local tempKey = inputKey:lower()
  local isAll = tempKey == ""
  if not isAll and not themeKeys[tempKey] then
    report("Usage: dgchat theme reset [bar|background|foreground|font|size]"); return
  end
  if isAll or tempKey == "bar" then state.settings.theme.bar = tempDefaults.theme.bar end
  if isAll or tempKey == "background" then state.settings.theme.background = tempDefaults.theme.background end
  if isAll or tempKey == "foreground" then state.settings.theme.foreground = tempDefaults.theme.foreground end
  if isAll or tempKey == "font" then state.settings.theme.font = tempDefaults.theme.font end
  if isAll or tempKey == "size" then state.settings.font_size = tempDefaults.font_size end
  applyThemeChange()
  report(isAll and "Theme reset to the Wizard defaults." or (tempKey .. " reset to the Wizard default."))
  -- [PSEUDO] END FUNCTION
end

--- Handles "dgchat theme ...".
---@param inputArgs string Everything after "dgchat theme".
local function themeCommand(inputArgs)
  -- [PSEUDO] BEGIN FUNCTION
  local tempKey, tempValue = trim(inputArgs):match("^(%S*)%s*(.-)$")
  local themeSettings = state.settings.theme
  tempKey = tempKey:lower()

  if tempKey == "" or tempKey == "show" or tempKey == "list" then
    reportTheme()
  elseif tempKey == "bar" then
    local tempFirstWord, tempSecondWord, tempExtra = tempValue:match("^(%S+)%s*(%S*)%s*(.-)$")
    local tempFirst = parseColor(tempFirstWord)
    local tempSecond = tempSecondWord ~= "" and parseColor(tempSecondWord) or tempFirst
    if not tempFirst or not tempSecond or (tempExtra or "") ~= "" then
      report("Usage: dgchat theme bar <color> [<color>]   e.g. dgchat theme bar #0a246a #a6caf0"); return
    end
    themeSettings.bar = {tempFirst, tempSecond}
    applyThemeChange()
    report("Bar: " .. tempFirst .. (tempSecond ~= tempFirst and (" to " .. tempSecond) or ""))
  elseif tempKey == "background" or tempKey == "bg" or tempKey == "foreground" or tempKey == "fg" then
    local tempColor = parseColor(tempValue)
    local tempField = (tempKey == "background" or tempKey == "bg") and "background" or "foreground"
    if not tempColor then report("Usage: dgchat theme " .. tempField .. " <#RRGGBB or color name>"); return end
    themeSettings[tempField] = tempColor
    applyThemeChange()
    report(tempField:sub(1, 1):upper() .. tempField:sub(2) .. ": " .. tempColor)
  elseif tempKey == "font" then
    local tempFont, isUnknown = installedFont(tempValue)
    if trim(tempValue) == "" or #tempValue > 64 or tempValue:find("[%c<>;{}]") then
      report("Usage: dgchat theme font <font name>   e.g. dgchat theme font Monaco"); return
    end
    if not tempFont then report("Font not found on this computer: " .. trim(tempValue)); return end
    themeSettings.font = tempFont
    applyThemeChange()
    report("Font: " .. tempFont .. (isUnknown and " (this Mudlet cannot list fonts; check the window)" or ""))
  elseif tempKey == "size" then
    setFontSize(tempValue)
  elseif tempKey == "reset" then
    resetTheme(trim(tempValue))
  else
    report("Unknown theme setting. Type: dgchat help")
  end
  -- [PSEUDO] END FUNCTION
end

--- Applies a boolean setting, saves it, and reports.
---@param inputKey string Settings key.
---@param inputWord string on/off word.
---@param inputLabel string Display name.
---@return boolean|nil output New value.
local function switchSetting(inputKey, inputWord, inputLabel)
  -- [PSEUDO] BEGIN FUNCTION
  local value = parseSwitch(inputWord)
  if value == nil then report(inputLabel .. " needs on or off"); return nil end
  state.settings[inputKey] = value
  persist()
  report(inputLabel .. ": " .. (value and "ON" or "OFF"))
  return value
  -- [PSEUDO] END FUNCTION
end

--- Handles "dgchat sound <TAB> on|off|<id>".
---@param inputArgs string
local function soundCommand(inputArgs)
  -- [PSEUDO] BEGIN FUNCTION
  local tabWord, value = tostring(inputArgs or ""):match("^%s*(%S+)%s+(%S+)%s*$")
  local tabKey = tabWord and Sounds.tabKey(internalTab(tabWord))
  local candidate, validated, validateError
  if not tabKey then report("Usage: dgchat sound <TAB> on|off|<sound id>"); return end
  -- [PSEUDO] LINK is a display-only merge; alerts belong to the real channels
  if tabKey == "LINK" or tabKey == Channels.linkFilter then
    report("Set alerts on MENTAL, DRAGON, PSYCIAN, or SECIAN; LINK only merges them for display.")
    return
  end

  candidate = deepCopy(state.settings.sounds)
  candidate.tabs[tabKey] = candidate.tabs[tabKey] or {enabled = false, sound = "all"}
  if parseSwitch(value) ~= nil then
    candidate.tabs[tabKey].enabled = parseSwitch(value)
  elseif Sounds.get(value:lower()) then
    candidate.tabs[tabKey].sound = value:lower()
    candidate.tabs[tabKey].enabled = true
  else
    report("Unknown sound. Type: dgchat sounds"); return
  end

  -- [PSEUDO] Same validator the legacy settings screen used
  validated, validateError = Sounds.validate(candidate)
  if not validated then report(validateError); return end
  state.settings.sounds = validated
  state.sounds:setConfig(validated)
  persist()
  report(displayName(tabKey) .. " alert: " .. (validated.tabs[tabKey].enabled and ("ON (" .. validated.tabs[tabKey].sound .. ")") or "OFF"))
  -- [PSEUDO] END FUNCTION
end

--- Entry point for the dgchat alias.
---@param inputArgs string|nil Everything after "dgchat".
function namespace.command(inputArgs)
  -- [PSEUDO] BEGIN FUNCTION
  local args = trim(inputArgs)
  local first, rest = args:match("^(%S*)%s*(.-)$")
  local output, commandError
  first = first:lower()

  if not state.chat and first ~= "restart" and first ~= "help" and first ~= "version" and first ~= "update" then
    report("Chat is not running. Type: dgchat restart")
    return
  end

  if first == "" or first == "help" then
    for _, helpLine in ipairs(helpLines) do report(helpLine) end
  elseif first == "options" then
    output, commandError = namespace.openOptions()
    if not output then report(commandError) end
  elseif first == "show" or first == "hide" or first == "toggle" then
    local isVisible = first == "show" or (first == "toggle" and not state.settings.visible)
    state.settings.visible = isVisible
    if isVisible then state.view.window:show(); redraw() else state.view.window:hide() end
    persist()
  elseif first == "tab" then
    output, commandError = namespace.setFilter(rest)
    if not output then report(commandError) end
  elseif first == "status" then
    local status = namespace.status()
    report("tab=" .. displayName(tostring(status.active_filter)) .. "  visible=" .. tostring(status.visible_count)
      .. "  character=" .. tostring(characterName() or "none")
      .. "  last storage error=" .. tostring(status.last_storage_error or "none"))
  elseif first == "clear" then
    local scope = rest:lower()
    if scope == "" then
      output, commandError = state.chat:clearVisibleHistory()
      report("Cleared " .. tostring(commandError or 0) .. " visible entries; saved logs kept.")
    elseif scope == "saved" then
      report("This permanently deletes every saved chat log. Type: dgchat clear saved confirm")
    elseif scope == "saved confirm" then
      output, commandError = state.chat:clearSavedHistory(true)
      if output then report("Removed " .. tostring(commandError) .. " saved log files.") else report(commandError) end
    else
      report("Usage: dgchat clear | dgchat clear saved confirm")
    end
  elseif first == "timestamps" then
    if switchSetting("timestamps", rest, "Timestamps") ~= nil then
      state.view:applyTimeToggle(state.settings)
      redraw()
    end
  elseif first == "arrivals" then
    local isShown = switchSetting("arrivals_visible", rest, "Arrivals window")
    if isShown ~= nil then
      if isShown then
        state.view.arrivalsWindow:show()
        state.view.arrivalsCount, state.view.arrivalsTail = nil, nil
        state.view:renderArrivals()
      else
        state.view.arrivalsWindow:hide()
      end
    end
  elseif first == "bar" then
    if not state.view.commandBar then
      report("The command bar needs Mudlet 4.10 or newer.")
    elseif switchSetting("input_bar", rest, "Command bar") ~= nil then
      state.view:applyTheme(state.settings)
      redraw()
    end
  elseif first == "version" then
    checkForUpdate(true)
  elseif first == "update" then
    updatePackage()
  elseif first == "path" then
    setUpdatePath(rest)
  elseif first == "outgoing" then
    if switchSetting("capture_outgoing", rest, "Outgoing CONTACT capture") ~= nil then
      state.chat:setCaptureOutgoing(state.settings.capture_outgoing)
    end
  elseif first == "links" then
    if switchSetting("combine_links", rest, "Combined LINK tab") ~= nil then
      state.chat:setLinkCombined(state.settings.combine_links)
      redraw()
    end
  elseif first == "all" then
    local source, word = rest:match("^(%S+)%s+(%S+)$")
    local value = parseSwitch(word)
    source = source and Channels.category(source)
    if source == "WHISPERS" then source = "WHISPER" end
    if not source or value == nil or state.settings.all_sources[source] == nil then
      report("Usage: dgchat all <SOURCE> on|off"); return
    end
    setAllSource(source, value)
    report("ALL tab includes " .. displayName(source) .. ": " .. (value and "ON" or "OFF"))
  elseif first == "sound" then
    soundCommand(rest)
  elseif first == "sounds" then
    for _, sound in ipairs(Sounds.catalog) do report(sound.id .. "  (" .. sound.label .. ")") end
    for _, tab in ipairs(Sounds.tabOrder) do
      local entry = state.settings.sounds.tabs[tab]
      if entry then report(displayName(tab) .. ": " .. (entry.enabled and "ON" or "off") .. " " .. entry.sound) end
    end
  elseif first == "volume" then
    local volume = tonumber(rest)
    if not volume or volume < 1 or volume > 100 or volume % 1 ~= 0 then report("Volume must be 1-100"); return end
    state.settings.sounds.volume = volume
    state.sounds:setConfig(state.settings.sounds)
    persist()
    report("Alert volume: " .. volume)
  elseif first == "font" then
    setFontSize(rest)
  elseif first == "theme" then
    themeCommand(rest)
  elseif first == "restart" then
    output, commandError = namespace.restart()
    if output then report("Restarted.") else report(commandError) end
  else
    report("Unknown command. Type: dgchat help")
  end
  -- [PSEUDO] END FUNCTION
end

-- ----------------------------------------------------------------
-- Lifecycle: uninstall cleanup and startup
-- ----------------------------------------------------------------

-- [PSEUDO] Replace any previous uninstall handler, then register a new one
if namespace._uninstallHandler then
  pcall(killAnonymousEventHandler, namespace._uninstallHandler)
end
namespace._uninstallHandler = registerAnonymousEventHandler("sysUninstallPackage", function(_, uninstalledName)
  if uninstalledName ~= packageName then return end
  if namespace.closeOptions then pcall(namespace.closeOptions) end
  namespace.shutdown()
  if state.view and state.view.window then pcall(state.view.window.hide, state.view.window) end
  if state.view and state.view.arrivalsWindow then pcall(state.view.arrivalsWindow.hide, state.view.arrivalsWindow) end
  if namespace._uninstallHandler then
    pcall(killAnonymousEventHandler, namespace._uninstallHandler)
    namespace._uninstallHandler = nil
  end
end)

-- [PSEUDO] Helpers shared with the DGChat Options script, which loads after this one
namespace._p = {state = state, Sounds = Sounds, Channels = Channels, report = report, deepCopy = deepCopy,
  escapeHtml = escapeHtml, parseColor = parseColor, installedFont = installedFont, resolveFont = resolveFont,
  defaultSettings = defaultSettings, persist = persist, redraw = redraw, setAllSource = setAllSource}

-- [PSEUDO] Start immediately; report but do not raise on failure
do
  local isStarted, startError = namespace.start()
  if not isStarted then
    report("Could not start: " .. tostring(startError))
  end
  -- [PSEUDO] Confirm a finished update, then quietly look for a newer version
  if namespace._updatingFrom then
    report("Updated from version " .. tostring(namespace._updatingFrom) .. " to " .. tostring(namespace.version) .. ".")
    namespace._updatingFrom = nil
  end
  tempTimer(2, function() pcall(checkForUpdate, false) end)
end

-- [PSEUDO] END PROGRAM
