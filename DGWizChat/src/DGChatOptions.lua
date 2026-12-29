-- ================================================================
-- Title: DGChat Options.lua
-- Purpose: The Options window ("dgchat options"): chat, appearance and
--          graphics panel settings with check boxes instead of commands.
-- Author: Kaydow7
-- Notes: Lua 5.1 / Mudlet 4.10+. Runs after DGChat Runtime and uses the
--        helpers it shares in DGChat._p. Changes show right away. Cancel
--        puts back everything the window can change; OK keeps it.
--        The Panel page drives DGateWizardPanel when it is installed.
--        Widgets are made once per profile session and reused.
-- ================================================================

-- [PSEUDO] BEGIN PROGRAM

local namespace = DGChat
local shared = namespace._p
local state = shared.state
local Sounds = shared.Sounds

-- ----------------------------------------------------------------
-- Look: black, white borders and text. The only place colors are named.
-- ----------------------------------------------------------------
local look = {
  back = "#000000", front = "#ffffff", hint = "#bfbfbf", disabled = "#8c8c8c",
  font = "font-family:Tahoma,Arial,sans-serif;font-size:12px;",
}
local palette = {"#000000", "#808080", "#800000", "#808000", "#008000", "#008080", "#000080", "#800080",
  "#ffffff", "#c0c0c0", "#ff0000", "#ffff00", "#00ff00", "#00ffff", "#0a246a", "#a6caf0"}
local fontChoices = {"Fixedsys", "Fixedsys Excelsior 3.01", "Fixedsys Excelsior", "Monaco", "Menlo", "SF Mono",
  "Andale Mono", "Courier New", "Courier", "Consolas", "Lucida Console", "Bitstream Vera Sans Mono"}
local maxFontRows = 8
local colorNames = {bar1 = "window bar (left)", bar2 = "window bar (right)", background = "background",
  foreground = "text"}
local pageNames = {"Chat", "Appearance", "Panel"}
-- [PSEUDO] Everything Cancel puts back; other settings (tab order, update path) are left alone
local chatKeys = {"visible", "arrivals_visible", "input_bar", "timestamps", "capture_outgoing", "combine_links",
  "all_sources", "sounds", "font_size", "theme"}
local panelKeys = {"position", "size", "isVisible", "isShowingBarNumbers", "isCompassClickable", "isAutoReligion"}

-- [PSEUDO] Widgets outlive a script reload; the item list and session state do not
namespace._optionsWidgets = namespace._optionsWidgets or {labels = {}}
local widgets = namespace._optionsWidgets
local items, itemsById = {}, {}
local session = {isOpen = false, page = "Chat", target = "bar1", snapshot = nil, isFontListOpen = false,
  isDeleteArmed = false, isDragging = false}

local refresh -- defined below; the actions above it need it

-- ----------------------------------------------------------------
-- Applying settings
-- ----------------------------------------------------------------

--- The graphics panel, when a version this window understands is running.
---@return table|nil output
local function graphicsPanel()
  -- [PSEUDO] BEGIN FUNCTION
  local output = DGateWizardPanel
  if type(output) ~= "table" or type(output.settings) ~= "table" or type(output.sizeLayouts) ~= "table"
      or type(output.applyPlacement) ~= "function" or type(output.applyLayout) ~= "function"
      or type(output.saveSettings) ~= "function" or not output.ui then
    return nil
  end
  return output
  -- [PSEUDO] END FUNCTION
end

--- Shows or hides one of the chat windows.
---@param inputWindow table Geyser window.
---@param isShown boolean
local function showWindowIf(inputWindow, isShown)
  -- [PSEUDO] BEGIN FUNCTION
  if not inputWindow then return end
  if isShown then inputWindow:show() else inputWindow:hide() end
  -- [PSEUDO] END FUNCTION
end

--- What to do after each chat setting changes. Saving is separate.
local applyChat = {
  visible = function(settings) showWindowIf(state.view.window, settings.visible); shared.redraw() end,
  arrivals_visible = function(settings)
    showWindowIf(state.view.arrivalsWindow, settings.arrivals_visible)
    state.view.arrivalsCount, state.view.arrivalsTail = nil, nil
    state.view:renderArrivals()
  end,
  timestamps = function(settings) state.view:applyTimeToggle(settings); shared.redraw() end,
  capture_outgoing = function(settings) state.chat:setCaptureOutgoing(settings.capture_outgoing) end,
  combine_links = function(settings) state.chat:setLinkCombined(settings.combine_links); shared.redraw() end,
  all_sources = function(settings) state.view:invalidate(); state.chat:setAllSources(settings.all_sources) end,
  sounds = function(settings) state.sounds:setConfig(settings.sounds) end,
  theme = function(settings) state.view:applyTheme(settings); shared.redraw() end,
}
applyChat.input_bar = applyChat.theme
applyChat.font_size = applyChat.theme

--- Applies one changed chat setting, saves, and redraws this window.
---@param inputKey string Key in applyChat.
local function changedChat(inputKey)
  -- [PSEUDO] BEGIN FUNCTION
  applyChat[inputKey](state.settings)
  shared.persist()
  -- [PSEUDO] END FUNCTION
end

--- Flips an on/off chat setting.
---@param inputKey string
local function flipChat(inputKey)
  -- [PSEUDO] BEGIN FUNCTION
  state.settings[inputKey] = not state.settings[inputKey]
  changedChat(inputKey)
  -- [PSEUDO] END FUNCTION
end

--- Sets one graphics panel setting, applies and saves it.
---@param inputKey string One of panelKeys.
---@param inputValue any
local function setPanel(inputKey, inputValue)
  -- [PSEUDO] BEGIN FUNCTION
  local panel = graphicsPanel()
  if not panel then return end
  panel.settings[inputKey] = inputValue
  if inputKey == "size" then panel.applyLayout() end
  if inputKey == "size" or inputKey == "position" or inputKey == "isVisible" then panel.applyPlacement() end
  if inputKey == "isShowingBarNumbers" and panel.onVitals then panel.onVitals() end
  panel.saveSettings()
  -- [PSEUDO] END FUNCTION
end

--- Remembers every setting this window can change.
---@return table output {chat, panel}
local function takeSnapshot()
  -- [PSEUDO] BEGIN FUNCTION
  local output = {chat = {}, panel = nil}
  local panel = graphicsPanel()
  for _, key in ipairs(chatKeys) do output.chat[key] = shared.deepCopy(state.settings[key]) end
  if panel then
    output.panel = {}
    for _, key in ipairs(panelKeys) do output.panel[key] = panel.settings[key] end
  end
  return output
  -- [PSEUDO] END FUNCTION
end

--- Compares plain values and tables.
---@return boolean isSame
local function isSameValue(inputFirst, inputSecond)
  -- [PSEUDO] BEGIN FUNCTION
  if type(inputFirst) ~= "table" or type(inputSecond) ~= "table" then return inputFirst == inputSecond end
  for key, value in pairs(inputFirst) do if not isSameValue(value, inputSecond[key]) then return false end end
  for key in pairs(inputSecond) do if inputFirst[key] == nil then return false end end
  return true
  -- [PSEUDO] END FUNCTION
end

--- Puts back every setting that differs from the snapshot.
---@param inputSnapshot table From takeSnapshot.
local function restoreSnapshot(inputSnapshot)
  -- [PSEUDO] BEGIN FUNCTION
  local panel = graphicsPanel()
  local tempChanged = {}
  -- [PSEUDO] Put all the values back first, then apply, so no step sees a half-restored mix
  for _, key in ipairs(chatKeys) do
    if not isSameValue(state.settings[key], inputSnapshot.chat[key]) then
      state.settings[key] = shared.deepCopy(inputSnapshot.chat[key])
      tempChanged[#tempChanged + 1] = key
    end
  end
  for _, key in ipairs(tempChanged) do applyChat[key](state.settings) end
  if #tempChanged > 0 then shared.persist() end
  if panel and inputSnapshot.panel then
    for _, key in ipairs(panelKeys) do
      if panel.settings[key] ~= inputSnapshot.panel[key] then setPanel(key, inputSnapshot.panel[key]) end
    end
  end
  -- [PSEUDO] END FUNCTION
end

-- ----------------------------------------------------------------
-- Colors, fonts, sounds
-- ----------------------------------------------------------------

--- Reads the color a swatch stands for.
---@param inputTarget string bar1 | bar2 | background | foreground
---@return string output "#rrggbb"
local function targetColor(inputTarget)
  -- [PSEUDO] BEGIN FUNCTION
  local themeSettings = state.settings.theme
  if inputTarget == "bar1" then return themeSettings.bar[1] end
  if inputTarget == "bar2" then return themeSettings.bar[2] or themeSettings.bar[1] end
  return themeSettings[inputTarget]
  -- [PSEUDO] END FUNCTION
end

--- Gives the chosen swatch a color.
---@param inputColor string "#rrggbb"
local function setTargetColor(inputColor)
  -- [PSEUDO] BEGIN FUNCTION
  local themeSettings = state.settings.theme
  if session.target == "bar1" then themeSettings.bar = {inputColor, targetColor("bar2")}
  elseif session.target == "bar2" then themeSettings.bar = {themeSettings.bar[1], inputColor}
  else themeSettings[session.target] = inputColor end
  changedChat("theme")
  -- [PSEUDO] END FUNCTION
end

--- Runs when Enter is pressed in the hex box.
---@param ... any Mudlet passes the typed text last.
local function onHexTyped(...)
  -- [PSEUDO] BEGIN FUNCTION
  local count = select("#", ...)
  local tempText = count > 0 and tostring((select(count, ...))) or ""
  local tempColor = shared.parseColor(tempText)
  widgets.hexShown = nil
  if tempColor then setTargetColor(tempColor)
  else shared.report("Not a color: " .. tempText .. ". Type six hex digits, like #0a246a, or a color name.") end
  refresh()
  -- [PSEUDO] END FUNCTION
end

--- Fonts for the list: fixed-width ones this computer has, plus the current one.
---@return string[] output
local function fontList()
  -- [PSEUDO] BEGIN FUNCTION
  local output, seen = {}, {}
  local tempCurrent = state.settings.theme.font
  -- [PSEUDO] Asking Mudlet for its fonts is slow, so look once per opening
  if not session.installedFonts then
    session.installedFonts = {}
    for _, name in ipairs(fontChoices) do
      session.installedFonts[#session.installedFonts + 1] = (shared.installedFont(name))
    end
  end
  local function add(inputName)
    if inputName and not seen[inputName:lower()] and #output < maxFontRows then
      output[#output + 1] = inputName
      seen[inputName:lower()] = true
    end
  end
  add(tempCurrent)
  for _, name in ipairs(session.installedFonts) do add(name) end
  return output
  -- [PSEUDO] END FUNCTION
end

--- Changes the text size by one step, inside 8 to 24.
---@param inputStep number
local function stepFontSize(inputStep)
  -- [PSEUDO] BEGIN FUNCTION
  local tempSize = math.max(8, math.min(24, state.settings.font_size + inputStep))
  if tempSize == state.settings.font_size then return end
  state.settings.font_size = tempSize
  changedChat("font_size")
  -- [PSEUDO] END FUNCTION
end

--- Plays a tab's alert sound, also when its alert is off.
---@param inputTab string
local function playSound(inputTab)
  -- [PSEUDO] BEGIN FUNCTION
  local isPlayed, playError = state.sounds:play(state.settings.sounds.tabs[inputTab].sound)
  if not isPlayed then shared.report(tostring(playError)) end
  -- [PSEUDO] END FUNCTION
end

--- Moves a tab to the next alert sound and plays it.
---@param inputTab string
local function nextSound(inputTab)
  -- [PSEUDO] BEGIN FUNCTION
  local entry = state.settings.sounds.tabs[inputTab]
  local tempIndex = 0
  for index, sound in ipairs(Sounds.catalog) do if sound.id == entry.sound then tempIndex = index end end
  entry.sound = Sounds.catalog[tempIndex % #Sounds.catalog + 1].id
  changedChat("sounds")
  playSound(inputTab)
  -- [PSEUDO] END FUNCTION
end

--- Sets the volume from a click or drag on the slider.
---@param inputEvent table|nil Mudlet mouse event.
---@param inputWidth number Slider width in px.
local function setVolumeAt(inputEvent, inputWidth)
  -- [PSEUDO] BEGIN FUNCTION
  local tempX = type(inputEvent) == "table" and tonumber(inputEvent.x)
  if not tempX then return end
  state.settings.sounds.volume = math.max(1, math.min(100, math.floor(tempX / inputWidth * 100 + 0.5)))
  -- [PSEUDO] END FUNCTION
end

-- ----------------------------------------------------------------
-- Item list: every label in the window, with its place, look and click
-- ----------------------------------------------------------------

--- Adds one label to the window.
---@param inputPage string|nil Page name; nil shows it on every page.
---@param inputId string Widget name without "DGChat.", Hungarian prefix first.
---@param inputRect table {x, y, width, height}; numbers are px.
---@param inputOptions table {draw = function() -> css, html, hoverCss; click = function(event); when = function}
local function addItem(inputPage, inputId, inputRect, inputOptions)
  -- [PSEUDO] BEGIN FUNCTION
  local item = {page = inputPage, id = inputId, rect = inputRect, draw = inputOptions.draw,
    click = inputOptions.click, when = inputOptions.when}
  -- [PSEUDO] Two items with one name would share a label and overwrite each other
  assert(not itemsById[inputId], "duplicate Options item: " .. inputId)
  items[#items + 1] = item
  itemsById[inputId] = item
  -- [PSEUDO] END FUNCTION
end

--- Plain text.
local function addText(inputPage, inputId, inputRect, inputText, inputColor, inputWhen, isWrapped)
  -- [PSEUDO] BEGIN FUNCTION
  addItem(inputPage, inputId, inputRect, {when = inputWhen, draw = function()
    return "background-color:transparent;color:" .. (inputColor or look.front) .. ";" .. look.font
      .. (isWrapped and "qproperty-wordWrap:true;qproperty-alignment:'AlignTop|AlignLeft';"
        or "qproperty-alignment:'AlignVCenter|AlignLeft';"),
      type(inputText) == "function" and inputText() or inputText
  end})
  -- [PSEUDO] END FUNCTION
end

--- White box with its title set into the top edge.
local function addGroup(inputPage, inputId, inputRect, inputTitle, inputWhen)
  -- [PSEUDO] BEGIN FUNCTION
  addItem(inputPage, "pnl" .. inputId, inputRect, {when = inputWhen, draw = function()
    return "background-color:transparent;border:1px solid " .. look.front .. ";", ""
  end})
  addItem(inputPage, "lbl" .. inputId, {inputRect[1] + 8, inputRect[2] - 8, #inputTitle * 6.6 + 12, 16},
    {when = inputWhen, draw = function()
      return "background-color:" .. look.back .. ";color:" .. look.front .. ";" .. look.font
        .. "qproperty-alignment:'AlignCenter';", inputTitle
    end})
  -- [PSEUDO] END FUNCTION
end

--- Black button with a white border; white with black text under the mouse.
local function addButton(inputPage, inputId, inputRect, inputText, inputClick, inputWhen)
  -- [PSEUDO] BEGIN FUNCTION
  addItem(inputPage, inputId, inputRect, {when = inputWhen, click = inputClick, draw = function()
    return "background-color:" .. look.back .. ";color:" .. look.front .. ";border:1px solid " .. look.front .. ";"
      .. look.font .. "qproperty-alignment:'AlignCenter';",
      type(inputText) == "function" and inputText() or inputText,
      "background-color:" .. look.front .. ";color:" .. look.back .. ";"
  end})
  -- [PSEUDO] END FUNCTION
end

--- Check box or radio button with its caption. A click on either works.
---@param inputOptions table {isOn = function, click = function|nil, isRadio, when}; no click = greyed out
local function addCheck(inputPage, inputId, inputX, inputY, inputWidth, inputCaption, inputOptions)
  -- [PSEUDO] BEGIN FUNCTION
  local tempColor = inputOptions.click and look.front or look.disabled
  addItem(inputPage, "chk" .. inputId, {inputX, inputY + 4, 13, 13}, {when = inputOptions.when,
    click = inputOptions.click, draw = function()
      local isOn = inputOptions.isOn and inputOptions.isOn()
      return "background-color:" .. look.back .. ";color:" .. tempColor .. ";border:1px solid " .. tempColor .. ";"
        .. (inputOptions.isRadio and "border-radius:6px;" or "")
        .. "font-family:Arial;font-size:" .. (inputOptions.isRadio and 8 or 11) .. "px;qproperty-alignment:'AlignCenter';",
        isOn and (inputOptions.isRadio and "&#9679;" or "&#10003;") or ""
    end})
  addItem(inputPage, "lbl" .. inputId, {inputX + 20, inputY, inputWidth - 20, 21}, {when = inputOptions.when,
    click = inputOptions.click, draw = function()
      return "background-color:transparent;color:" .. tempColor .. ";" .. look.font
        .. "qproperty-alignment:'AlignVCenter|AlignLeft';", inputCaption
    end})
  -- [PSEUDO] END FUNCTION
end

--- Closes the window. The settings stay as they are now.
local function closeWindow()
  -- [PSEUDO] BEGIN FUNCTION
  session.isOpen, session.snapshot, session.isFontListOpen, session.isDeleteArmed = false, nil, false, false
  if widgets.winOptions then widgets.winOptions:hide() end
  -- [PSEUDO] END FUNCTION
end

--- Cancel and the x: puts everything back, then closes.
local function cancelChanges()
  -- [PSEUDO] BEGIN FUNCTION
  local tempSnapshot = session.snapshot
  closeWindow()
  if tempSnapshot then restoreSnapshot(tempSnapshot) end
  -- [PSEUDO] END FUNCTION
end

--- First click asks, second click deletes the saved logs.
local function onDeleteLogs()
  -- [PSEUDO] BEGIN FUNCTION
  local output, tempResult
  if not session.isDeleteArmed then session.isDeleteArmed = true; return end
  session.isDeleteArmed = false
  output, tempResult = state.chat:clearSavedHistory(true)
  shared.report(output and ("Removed " .. tostring(tempResult) .. " saved log files.") or tostring(tempResult))
  -- [PSEUDO] END FUNCTION
end

--- Frame, title bar, tabs, OK and Cancel.
local function addFrameItems()
  -- [PSEUDO] BEGIN FUNCTION
  local tempLeft = 10
  addItem(nil, "pnlOptionsFrame", {0, 0, "100%", "100%"}, {draw = function()
    return "background-color:" .. look.back .. ";border:1px solid " .. look.front .. ";", ""
  end})
  addItem(nil, "lblOptionsBar", {0, 0, "100%", 24}, {draw = function()
    return "background-color:" .. look.back .. ";color:" .. look.front .. ";border:1px solid " .. look.front
      .. ";padding-left:6px;" .. look.font .. "qproperty-alignment:'AlignVCenter|AlignLeft';", "<b>Options</b>"
  end})
  addButton(nil, "btnOptionsClose", {"100%-24px", 3, 20, 18}, "x", cancelChanges)
  addItem(nil, "pnlOptionsPage", {10, 61, "100%-20px", "100%-109px"}, {draw = function()
    return "background-color:" .. look.back .. ";border:1px solid " .. look.front .. ";", ""
  end})
  for _, name in ipairs(pageNames) do
    local tempWidth = #name * 7 + 30
    -- [PSEUDO] The chosen tab has no bottom edge, so it joins the page below it
    addItem(nil, "tabOptions" .. name, {tempLeft, 34, tempWidth, 28}, {
      click = function() session.page, session.isFontListOpen = name, false end,
      draw = function()
        local isActive = session.page == name
        return "background-color:" .. look.back .. ";color:" .. look.front .. ";border:1px solid " .. look.front
          .. ";border-bottom:1px solid " .. (isActive and look.back or look.front) .. ";" .. look.font
          .. "qproperty-alignment:'AlignCenter';", isActive and ("<b>" .. name .. "</b>") or name
      end})
    tempLeft = tempLeft + tempWidth - 1
  end
  addText(nil, "lblOptionsHint", {10, "100%-38px", 400, 26}, "Changes show right away. Cancel puts everything back.",
    look.hint)
  addButton(nil, "btnOptionsOk", {"100%-190px", "100%-38px", 86, 28}, "OK", closeWindow)
  addButton(nil, "btnOptionsCancel", {"100%-96px", "100%-38px", 86, 28}, "Cancel", cancelChanges)
  -- [PSEUDO] END FUNCTION
end

--- Chat page: windows, ALL tab, sounds, clearing.
local function addChatPage()
  -- [PSEUDO] BEGIN FUNCTION
  local page = "Chat"
  local sliderWidth = 240
  local tempIndex = 0

  addGroup(page, "OptWindows", {22, 78, 323, 144}, "Chat windows")
  for index, row in ipairs({{"visible", "Show the chat window"}, {"arrivals_visible", "Show the Arrivals window"},
      {"input_bar", "Command bar under the chat"}, {"timestamps", "Time stamps [HH:MM]"},
      {"capture_outgoing", "Record my own contacts"}, {"combine_links", "Combine links into one LINK tab"}}) do
    addCheck(page, "Opt_" .. row[1], 34, 66 + index * 21, 300, row[2], {
      isOn = function() return state.settings[row[1]] end, click = function() flipChat(row[1]) end})
  end

  addGroup(page, "OptLater", {355, 78, 323, 144}, "Wizard options (coming later)")
  for index, caption in ipairs({"Compress Thought Messages", "Ignore Yells", "Only show arrivals of players in my list"}) do
    addCheck(page, "OptLater" .. index, 367, 66 + index * 21, 300, caption, {})
  end

  -- [PSEUDO] COMBAT is not captured any more, so it is in neither list
  addGroup(page, "OptAll", {22, 238, 656, 80}, "The ALL tab shows")
  for _, source in ipairs(shared.Channels.sourceOrder) do
    if source ~= "COMBAT" then
      addCheck(page, "OptAll_" .. source, 34 + (tempIndex % 3) * 215, 247 + math.floor(tempIndex / 3) * 21, 200,
        source == "WORLD" and "Arrivals and departures" or source:sub(1, 1) .. source:sub(2):lower(), {
          isOn = function() return state.settings.all_sources[source] end,
          click = function() shared.setAllSource(source, not state.settings.all_sources[source]) end})
      tempIndex = tempIndex + 1
    end
  end

  addGroup(page, "OptSounds", {22, 334, 656, 166}, "Sounds")
  tempIndex = 0
  for _, tab in ipairs(Sounds.tabOrder) do
    if tab ~= "COMBAT" then
      local tempX, tempY = 34 + (tempIndex % 2) * 325, 345 + math.floor(tempIndex / 2) * 24
      addCheck(page, "OptSound_" .. tab, tempX, tempY + 1, 96, tab, {
        isOn = function() return state.settings.sounds.tabs[tab].enabled end,
        click = function()
          state.settings.sounds.tabs[tab].enabled = not state.settings.sounds.tabs[tab].enabled
          changedChat("sounds")
        end})
      addText(page, "lblOptSoundName_" .. tab, {tempX + 98, tempY, 106, 24}, function()
        return Sounds.get(state.settings.sounds.tabs[tab].sound).label
      end, look.hint)
      addButton(page, "btnOptPlay_" .. tab, {tempX + 206, tempY + 2, 42, 20}, "Play", function() playSound(tab) end)
      addButton(page, "btnOptChange_" .. tab, {tempX + 252, tempY + 2, 58, 20}, "Change", function() nextSound(tab) end)
      tempIndex = tempIndex + 1
    end
  end
  addText(page, "lblOptVolume", {34, 470, 50, 20}, "Volume")
  addItem(page, "pnlOptVolume", {90, 473, sliderWidth, 14}, {
    click = function(event) session.isDragging = true; setVolumeAt(event, sliderWidth); changedChat("sounds") end,
    draw = function()
      local tempStop = math.max(0.01, math.min(0.998, state.settings.sounds.volume / 100))
      return string.format("border:1px solid %s;background-color:qlineargradient(x1:0,y1:0,x2:1,y2:0,stop:0 %s,"
        .. "stop:%.3f %s,stop:%.3f %s,stop:1 %s);", look.front, look.front, tempStop, look.front, tempStop + 0.001,
        look.back, look.back), ""
    end})
  -- [PSEUDO] Dragging only moves the slider; the value is saved when the button is let go
  itemsById.pnlOptVolume.move = function(event) if session.isDragging then setVolumeAt(event, sliderWidth) end end
  itemsById.pnlOptVolume.release = function()
    if session.isDragging then session.isDragging = false; changedChat("sounds") end
  end
  addText(page, "lblOptVolumeValue", {340, 470, 40, 20}, function() return tostring(state.settings.sounds.volume) end)
  addText(page, "lblOptSoundHint", {384, 470, 290, 20}, "Tick a tab to turn its sound on.", look.hint)

  addButton(page, "btnOptClear", {22, 514, 110, 26}, "Clear window", function()
    state.chat:clearVisibleHistory()
  end)
  addButton(page, "btnOptDeleteLogs", {140, 514, 170, 26}, function()
    return session.isDeleteArmed and "<b>Click again to delete</b>" or "Delete saved logs..."
  end, onDeleteLogs)
  addText(page, "lblOptClearHint", {320, 514, 356, 26}, "Delete asks again first. Neither can be undone by Cancel.",
    look.hint)
  -- [PSEUDO] END FUNCTION
end

--- Appearance page: the five theme settings.
local function addAppearancePage()
  -- [PSEUDO] BEGIN FUNCTION
  local page = "Appearance"

  addGroup(page, "OptColors", {22, 78, 656, 228}, "Chat window colors")
  for _, row in ipairs({{"bar1", "Window bar", 90}, {"background", "Background", 120}, {"foreground", "Text", 150}}) do
    addText(page, "lblOptColor_" .. row[1], {34, row[3], 90, 24}, row[2])
  end
  for _, row in ipairs({{"bar1", 130, 90}, {"bar2", 188, 90}, {"background", 130, 120}, {"foreground", 130, 150}}) do
    addItem(page, "btnOptColor_" .. row[1], {row[2], row[3], 50, 24}, {
      click = function() session.target = row[1] end,
      draw = function()
        -- [PSEUDO] The chosen swatch has a thick white edge
        return "background-color:" .. targetColor(row[1]) .. ";border:" .. (session.target == row[1]
          and ("3px solid " .. look.front) or ("1px solid " .. look.disabled)) .. ";", ""
      end})
  end
  addItem(page, "sepOptColors", {34, 184, 632, 1}, {draw = function() return "background-color:" .. look.front .. ";", "" end})
  addText(page, "lblOptTarget", {34, 190, 400, 22}, function()
    return "Choosing a color for: <b>" .. colorNames[session.target] .. "</b>"
  end)
  for index, color in ipairs(palette) do
    addItem(page, "btnOptPalette" .. index, {34 + (index - 1) % 8 * 34, 216 + math.floor((index - 1) / 8) * 26, 30, 22}, {
      click = function() setTargetColor(color) end,
      draw = function() return "background-color:" .. color .. ";border:1px solid " .. look.front .. ";", "" end})
  end
  addText(page, "lblOptHex", {34, 274, 30, 24}, "Hex")
  addText(page, "lblOptHexHint", {180, 274, 300, 24}, "Type a color and press Enter.", look.hint)

  addGroup(page, "OptFont", {22, 322, 656, 52}, "Font")
  addText(page, "lblOptFontName", {34, 336, 34, 26}, "Font")
  addButton(page, "btnOptFont", {70, 336, 220, 26}, function()
    return shared.escapeHtml(state.settings.theme.font) .. "&nbsp; &#9662;"
  end, function() session.isFontListOpen = not session.isFontListOpen end)
  addText(page, "lblOptSize", {310, 336, 30, 26}, "Size")
  addButton(page, "btnOptSizeDown", {344, 336, 26, 26}, "-", function() stepFontSize(-1) end)
  addText(page, "lblOptSizeValue", {380, 336, 24, 26}, function() return tostring(state.settings.font_size) end)
  addButton(page, "btnOptSizeUp", {406, 336, 26, 26}, "+", function() stepFontSize(1) end)
  addText(page, "lblOptFontNote", {446, 336, 226, 26}, function()
    local tempShown = shared.resolveFont(state.settings.theme.font)
    if tempShown:lower() == state.settings.theme.font:lower() then return "" end
    return "Not installed; showing " .. shared.escapeHtml(tempShown)
  end, look.hint)
  addButton(page, "btnOptDefaults", {22, 388, 130, 26}, "Wizard defaults", function()
    local tempDefaults = shared.defaultSettings()
    state.settings.theme, state.settings.font_size = tempDefaults.theme, tempDefaults.font_size
    changedChat("theme")
  end)

  -- [PSEUDO] Font list: made last, so it opens on top of the button below it
  for index = 1, maxFontRows do
    addItem(page, "btnOptFontRow" .. index, {70, 361 + (index - 1) * 21, 220, 22}, {
      when = function() return session.isFontListOpen and fontList()[index] ~= nil end,
      click = function()
        state.settings.theme.font = fontList()[index]
        session.isFontListOpen = false
        changedChat("theme")
      end,
      draw = function()
        return "background-color:" .. look.back .. ";color:" .. look.front .. ";border:1px solid " .. look.front
          .. ";padding-left:6px;" .. look.font .. "qproperty-alignment:'AlignVCenter|AlignLeft';",
          shared.escapeHtml(fontList()[index]), "background-color:" .. look.front .. ";color:" .. look.back .. ";"
      end})
  end
  -- [PSEUDO] END FUNCTION
end

--- Panel page: the DGateWizardPanel graphics strip.
local function addPanelPage()
  -- [PSEUDO] BEGIN FUNCTION
  local page = "Panel"
  local function isThere() return graphicsPanel() ~= nil end
  local function isMissing() return graphicsPanel() == nil end
  local function panelSetting(inputKey) return graphicsPanel().settings[inputKey] end

  addText(page, "lblOptPanelMissing", {22, 78, 656, 40}, "The graphics panel (DGateWizardPanel) isn't running in this "
    .. "profile. Install it in Package Manager, then open Options again.", look.front, isMissing, true)
  addText(page, "lblOptPanelAbout", {22, 70, 656, 48}, "The graphics panel is the Wizard's status strip: health, "
    .. "fatigue, psi, web and weight bars, roundtime, gold and silver, the compass, your posture figure, sword and "
    .. "shield, and your name, race, religion and class.", look.hint, isThere, true)

  addGroup(page, "OptPlace", {22, 130, 323, 182}, "Where it sits", isThere)
  for index, row in ipairs({{"top", "At the top of the screen"}, {"bottom", "At the bottom of the screen"}}) do
    addCheck(page, "OptPlace_" .. row[1], 34, 119 + index * 21, 300, row[2], {isRadio = true, when = isThere,
      isOn = function() return (panelSetting("position") == "bottom") == (row[1] == "bottom") end,
      click = function() setPanel("position", row[1]) end})
  end
  addCheck(page, "OptFullScreen", 34, 182, 300, "Full-screen mode", {when = isThere,
    isOn = function() return not panelSetting("isVisible") end,
    click = function() setPanel("isVisible", not panelSetting("isVisible")) end})
  addText(page, "lblOptFullScreenHint", {54, 203, 280, 34}, "Hides the panel so the game text gets the whole window.",
    look.hint, isThere, true)

  addGroup(page, "OptPanelSize", {355, 130, 323, 182}, "Size", isThere)
  for index, row in ipairs({{"classic", "Classic: 12 px, one row"}, {"1", "1: 14 px, one row"}, {"2", "2: 16 px, one row"},
      {"3", "3: 16 px, two rows"}, {"4", "4: 18 px, two rows"}, {"5", "5: 20 px, two rows"}}) do
    addCheck(page, "OptSize_" .. row[1], 367, 119 + index * 21, 300, row[2], {isRadio = true, when = isThere,
      isOn = function() return panelSetting("size") == row[1] end,
      click = function() setPanel("size", row[1]) end})
  end
  addText(page, "lblOptSizeHint", {367, 272, 304, 34}, "Bigger text and art for larger screens. Two-row sizes stack "
    .. "the panel.", look.hint, isThere, true)

  addGroup(page, "OptBehavior", {22, 328, 656, 162}, "Behavior", isThere)
  for index, row in ipairs({
      {"isShowingBarNumbers", "Show numbers on the bars", "Prints current/max beside each bar, e.g. 82/100."},
      {"isCompassClickable", "Click the compass to walk", "Clicking a lit arrow sends that direction to the game."},
      {"isAutoReligion", "Look up religion when I log in", "Religion isn't sent by the game's data feed, so the panel "
        .. "runs \"inf rel\" quietly and hides the output."}}) do
    addCheck(page, "Opt_" .. row[1], 34, 300 + index * 38, 600, row[2], {when = isThere,
      isOn = function() return panelSetting(row[1]) end,
      click = function() setPanel(row[1], not panelSetting(row[1])) end})
    addText(page, "lblOptHint_" .. row[1], {54, 319 + index * 38, 616, 16}, row[3], look.hint, isThere)
  end
  addButton(page, "btnOptReligion", {34, 456, 160, 26}, "Look up religion now", function()
    local panel = graphicsPanel()
    if panel.finishReligionRequest and panel.requestReligion then
      panel.finishReligionRequest()
      panel.requestReligion()
    end
  end, isThere)
  -- [PSEUDO] END FUNCTION
end

-- ----------------------------------------------------------------
-- Window
-- ----------------------------------------------------------------

--- Runs an item's mouse action, then redraws. Labels call this by item id,
--- so labels kept from before a script reload use the newest code.
---@param inputId string
---@param inputKind string click | move | release
---@param inputEvent table|nil Mudlet mouse event.
function namespace._optionsMouse(inputId, inputKind, inputEvent)
  -- [PSEUDO] BEGIN FUNCTION
  local item = itemsById[inputId]
  local isDone, tempError
  if not session.isOpen or not (state.chat and state.view) or not item or not item[inputKind] then return end
  if inputKind == "move" and not session.isDragging then return end
  if type(inputEvent) == "table" and inputKind == "click" and inputEvent.button
      and inputEvent.button ~= "LeftButton" then return end
  -- [PSEUDO] Clicking anything else calls off the delete and closes the font list
  if inputKind == "click" and inputId ~= "btnOptDeleteLogs" then session.isDeleteArmed = false end
  if inputKind == "click" and inputId ~= "btnOptFont" and not inputId:find("^btnOptFontRow") then
    session.isFontListOpen = false
  end
  isDone, tempError = pcall(item[inputKind], inputEvent)
  if not isDone then shared.report("Options: " .. tostring(tempError)) end
  refresh()
  -- [PSEUDO] END FUNCTION
end

--- "12" -> "12px"; Geyser text like "100%-20px" is kept.
local function pixels(inputValue)
  -- [PSEUDO] BEGIN FUNCTION
  if type(inputValue) == "number" then return math.floor(inputValue + 0.5) .. "px" end
  return inputValue
  -- [PSEUDO] END FUNCTION
end

--- Makes the window and its labels, or takes over the ones already made.
local function buildWidgets()
  -- [PSEUDO] BEGIN FUNCTION
  local isCreated, tempField
  if not widgets.winOptions then
    widgets.winOptions = Geyser.UserWindow:new({name = "DGChat.winOptions", titleText = " ", x = 120, y = 80,
      width = 704, height = 620, autoDock = false, color = "black"})
    pcall(setUserWindowTitle, "DGChat.winOptions", " ")
  end
  -- [PSEUDO] After an update in the same session: labels an older version made but this one dropped
  for id, entry in pairs(widgets.labels) do
    if not itemsById[id] and entry.isShown then entry.label:hide(); entry.isShown = false end
  end
  for _, item in ipairs(items) do
    local rect = item.rect
    local place = pixels(rect[1]) .. "," .. pixels(rect[2]) .. "," .. pixels(rect[3]) .. "," .. pixels(rect[4])
    if widgets.labels[item.id] and widgets.labels[item.id].place ~= place then
      -- [PSEUDO] ...and labels that have moved since
      widgets.labels[item.id].label:move(pixels(rect[1]), pixels(rect[2]))
      widgets.labels[item.id].label:resize(pixels(rect[3]), pixels(rect[4]))
      widgets.labels[item.id].place = place
    elseif not widgets.labels[item.id] then
      local tempId = item.id
      local label = Geyser.Label:new({name = "DGChat." .. tempId, x = pixels(rect[1]), y = pixels(rect[2]),
        width = pixels(rect[3]), height = pixels(rect[4])}, widgets.winOptions)
      widgets.labels[tempId] = {label = label, isShown = true, place = place}
      if item.click then
        label:setClickCallback(function(event) namespace._optionsMouse(tempId, "click", event) end)
      end
      if item.move then
        label:setMoveCallback(function(event) namespace._optionsMouse(tempId, "move", event) end)
        label:setReleaseCallback(function(event) namespace._optionsMouse(tempId, "release", event) end)
      end
    end
  end
  -- [PSEUDO] Typing box for hex colors; needs Geyser.CommandLine (Mudlet 4.10+)
  if not widgets.cmdOptHex and Geyser.CommandLine then
    isCreated, tempField = pcall(Geyser.CommandLine.new, Geyser.CommandLine, {name = "DGChat.cmdOptHex", x = "68px",
      y = "274px", width = "100px", height = "24px"}, widgets.winOptions)
    if isCreated and tempField then
      widgets.cmdOptHex = tempField
      pcall(tempField.setStyleSheet, tempField, "QPlainTextEdit{background-color:" .. look.back .. ";color:"
        .. look.front .. ";border:1px solid " .. look.front .. ";" .. look.font .. "}")
    end
  end
  if widgets.cmdOptHex then pcall(widgets.cmdOptHex.setAction, widgets.cmdOptHex, onHexTyped) end
  -- [PSEUDO] END FUNCTION
end

--- Redraws the window from the current settings. Only labels whose look
--- or text changed are touched.
function refresh()
  -- [PSEUDO] BEGIN FUNCTION
  local isHexShown, tempHex
  if not session.isOpen or not state.settings then return end
  for _, item in ipairs(items) do
    local entry = widgets.labels[item.id]
    local isShown = (item.page == nil or item.page == session.page) and (item.when == nil or item.when()) and true or false
    if isShown then
      local css, html, hoverCss = item.draw()
      css = "QLabel{" .. css .. "}" .. (hoverCss and ("QLabel::hover{" .. hoverCss .. "}") or "")
      if css ~= entry.css then entry.label:setStyleSheet(css); entry.css = css end
      if html ~= entry.html then entry.label:rawEcho(html); entry.html = html end
    end
    if isShown ~= entry.isShown then
      if isShown then entry.label:show() else entry.label:hide() end
      entry.isShown = isShown
    end
  end
  if widgets.cmdOptHex then
    isHexShown = session.page == "Appearance"
    if isHexShown then widgets.cmdOptHex:show() else widgets.cmdOptHex:hide() end
    tempHex = session.target .. targetColor(session.target)
    if tempHex ~= widgets.hexShown then
      pcall(widgets.cmdOptHex.print, widgets.cmdOptHex, targetColor(session.target))
      widgets.hexShown = tempHex
    end
  end
  -- [PSEUDO] END FUNCTION
end

--- Opens the Options window ("dgchat options").
---@return boolean|nil isOpened
---@return string|nil errorMessage
function namespace.openOptions()
  -- [PSEUDO] BEGIN FUNCTION
  local isStillShown = session.isOpen
  if not (state.chat and state.view) then return nil, "Chat is not running. Type: dgchat restart" end
  buildWidgets()
  -- [PSEUDO] Closed with the strip's own x: those changes were kept, so start a new session
  if isStillShown and type(windowVisible) == "function" then
    local isChecked, isVisible = pcall(windowVisible, widgets.winOptions.name)
    if isChecked and isVisible == false then isStillShown = false end
  end
  if not isStillShown then session.snapshot = takeSnapshot() end
  session.isOpen, session.isDeleteArmed, session.isFontListOpen, session.installedFonts = true, false, false, nil
  widgets.winOptions:show()
  refresh()
  return true
  -- [PSEUDO] END FUNCTION
end

--- Closes the Options window and keeps the changes (used on uninstall).
function namespace.closeOptions()
  -- [PSEUDO] BEGIN FUNCTION
  closeWindow()
  -- [PSEUDO] END FUNCTION
end

--- Called by the runtime after any setting is saved, so a dgchat command
--- or the Time check box shows here too.
function namespace._onSettingsSaved()
  -- [PSEUDO] BEGIN FUNCTION
  refresh()
  -- [PSEUDO] END FUNCTION
end

addFrameItems()
addChatPage()
addAppearancePage()
addPanelPage()

-- [PSEUDO] A reload while the window was open: hide it, the old session is gone
if widgets.winOptions then widgets.winOptions:hide() end

-- [PSEUDO] END PROGRAM
