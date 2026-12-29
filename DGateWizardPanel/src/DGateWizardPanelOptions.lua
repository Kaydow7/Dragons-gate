-- ================================================================
-- Title: DGateWizardPanelOptions.lua
-- Purpose: The Panel Options window ("dgInterface options"): panel, color,
--          click, game info and tool settings without typing commands.
-- Author: Kaydow7
-- Notes: Lua 5.1 / Mudlet 4.10+. Runs after DGateWizardPanel.lua.
--        Changes show right away. Cancel puts back every setting the window
--        can change; OK keeps them. Same look and method as the DGWiz Chat
--        Options window. Widgets are made once per profile session and reused.
-- ================================================================

-- [PSEUDO] BEGIN PROGRAM

local panel = DGateWizardPanel

-- ----------------------------------------------------------------
-- Look and lists
-- ----------------------------------------------------------------
local look = {
  back = "#000000", front = "#ffffff", hint = "#bfbfbf", disabled = "#8c8c8c",
  font = "font-family:Tahoma,Arial,sans-serif;font-size:12px;",
}
local palette = { "#000000", "#808080", "#800000", "#808000", "#008000", "#008080", "#000080", "#800080",
  "#ffffff", "#c0c0c0", "#ff0000", "#ffff00", "#00ff00", "#00ffff", "#0a246a", "#a6caf0" }
local pageNames = { "Panel", "Colors", "Clicks", "Game info", "Tools" }
local barColors = { { "hp", "Hp" }, { "fatigue", "Ftg" }, { "weight", "Weight" }, { "psi", "Psi" }, { "web", "Web" },
  { "rt", "RT" }, { "pause", "Pause" } }
local panelColors = { { "background", "Background" }, { "text", "Text" }, { "boxes", "Boxes" } }

-- [PSEUDO] Widgets outlive a script reload; the item list and session state do not
panel._optionsWidgets = panel._optionsWidgets or { labels = {}, fields = {} }
local widgets = panel._optionsWidgets
local items, itemsById, fields = {}, {}, {}
local session = { isOpen = false, page = "Panel", target = "hp", snapshot = nil, isRemoveArmed = false }

local refresh -- defined below; the actions above it need it

-- ----------------------------------------------------------------
-- Settings
-- ----------------------------------------------------------------

--- Applies one setting that has already been changed.
---@param inputKey string key in panel.settings
local function applySetting(inputKey)
  if inputKey == "size" then
    panel.applyLayout()
    panel.applyPlacement()
  elseif inputKey == "position" or inputKey == "isFloating" or inputKey == "isVisible" then
    panel.applyPlacement()
  elseif inputKey == "isShowingBarNumbers" then
    for key, values in pairs(panel.state.barValues or {}) do panel.setBar(key, values[1], values[2]) end
  elseif inputKey == "colors" then
    panel.applyColors()
  elseif inputKey == "isRtCheck" then
    panel.state.rtCheck.isSuspended = false
  end
end

--- Changes one setting, applies it and saves.
local function setSetting(inputKey, inputValue)
  panel.settings[inputKey] = inputValue
  applySetting(inputKey)
  panel.saveSettings()
end

--- Remembers every setting this window can change.
---@return table
local function takeSnapshot()
  local output = { settings = {}, isPauseDebug = panel.state.pause.isDebug }
  for key in pairs(panel.userSettingKeys) do
    local value = panel.settings[key]
    output.settings[key] = type(value) == "table" and table.deepcopy(value) or value
  end
  return output
end

--- Puts back every setting that differs from the snapshot.
local function restoreSnapshot(inputSnapshot)
  local tempChanged = {}
  -- [PSEUDO] Put all the values back first, then apply, so no step sees a half-restored mix
  for key in pairs(panel.userSettingKeys) do
    local before, now = inputSnapshot.settings[key], panel.settings[key]
    local isSame = before == now
    if type(before) == "table" and type(now) == "table" then
      isSame = true
      for name, value in pairs(before) do if now[name] ~= value then isSame = false end end
    end
    if not isSame then
      panel.settings[key] = before
      tempChanged[#tempChanged + 1] = key
    end
  end
  for _, key in ipairs(tempChanged) do applySetting(key) end
  panel.state.pause.isDebug = inputSnapshot.isPauseDebug
  if #tempChanged > 0 then panel.saveSettings() end
end

--- Gives the chosen swatch a color.
local function setTargetColor(inputColor)
  panel.settings.colors[session.target] = inputColor
  setSetting("colors", panel.settings.colors)
end

--- Saves the name the sword or shield icon uses. An empty name clears it.
local function setEquipment(inputKind, inputName)
  local name = (inputName or ""):match("^%s*(.-)%s*$")
  setSetting(inputKind .. "Name", name ~= "" and name or nil)
end

-- ----------------------------------------------------------------
-- Item list: every label in the window, with its place, look and click
-- ----------------------------------------------------------------

--- Adds one label to the window.
---@param inputPage string|nil page name; nil shows it on every page
---@param inputId string widget name, Hungarian prefix first
---@param inputRect table {x, y, width, height}; numbers are px
---@param inputOptions table {draw = function() -> css, html, hoverCss; click = function; when = function}
local function addItem(inputPage, inputId, inputRect, inputOptions)
  local item = { page = inputPage, id = inputId, rect = inputRect, draw = inputOptions.draw,
    click = inputOptions.click, when = inputOptions.when }
  -- [PSEUDO] Two items with one name would share a label and overwrite each other
  assert(not itemsById[inputId], "duplicate Options item: " .. inputId)
  items[#items + 1] = item
  itemsById[inputId] = item
end

--- Plain text; the text can be a function.
local function addText(inputPage, inputId, inputRect, inputText, inputColor, isWrapped)
  addItem(inputPage, inputId, inputRect, { draw = function()
    return "background-color:transparent;color:" .. (inputColor or look.front) .. ";" .. look.font
      .. (isWrapped and "qproperty-wordWrap:true;qproperty-alignment:'AlignTop|AlignLeft';"
        or "qproperty-alignment:'AlignVCenter|AlignLeft';"),
      type(inputText) == "function" and inputText() or inputText
  end })
end

--- Title set into the top edge of a group box.
local function addGroupTitle(inputPage, inputId, inputX, inputY, inputTitle, inputWhen)
  addItem(inputPage, "lbl" .. inputId, { inputX + 8, inputY - 8, #inputTitle * 5.4 + 18, 16 }, { when = inputWhen,
    draw = function()
      return "background-color:" .. look.back .. ";color:" .. look.front .. ";" .. look.font
        .. "qproperty-alignment:'AlignCenter';", inputTitle
    end })
end

--- White box, with a title when one is given.
local function addGroup(inputPage, inputId, inputRect, inputTitle)
  addItem(inputPage, "pnl" .. inputId, inputRect, { draw = function()
    return "background-color:transparent;border:1px solid " .. look.front .. ";", ""
  end })
  if inputTitle then addGroupTitle(inputPage, inputId, inputRect[1], inputRect[2], inputTitle) end
end

--- Black button with a white border; white with black text under the mouse.
local function addButton(inputPage, inputId, inputRect, inputText, inputClick)
  addItem(inputPage, inputId, inputRect, { click = inputClick, draw = function()
    return "background-color:" .. look.back .. ";color:" .. look.front .. ";border:1px solid " .. look.front .. ";"
      .. look.font .. "qproperty-alignment:'AlignCenter';",
      type(inputText) == "function" and inputText() or inputText,
      "background-color:" .. look.front .. ";color:" .. look.back .. ";"
  end })
end

--- Check box or radio button with its caption. A click on either works.
local function addCheck(inputPage, inputId, inputX, inputY, inputWidth, inputCaption, inputIsOn, inputClick, isRadio)
  addItem(inputPage, "chk" .. inputId, { inputX, inputY + 4, 13, 13 }, { click = inputClick, draw = function()
    return "background-color:" .. look.back .. ";color:" .. look.front .. ";border:1px solid " .. look.front .. ";"
      .. (isRadio and "border-radius:6px;" or "") .. "font-family:Arial;font-size:" .. (isRadio and 8 or 11)
      .. "px;qproperty-alignment:'AlignCenter';",
      inputIsOn() and (isRadio and "&#9679;" or "&#10003;") or ""
  end })
  addItem(inputPage, "lbl" .. inputId, { inputX + 20, inputY, inputWidth - 20, 21 }, { click = inputClick,
    draw = function()
      return "background-color:transparent;color:" .. look.front .. ";" .. look.font
        .. "qproperty-alignment:'AlignVCenter|AlignLeft';", inputCaption
    end })
end

--- Check box for an on/off setting.
local function addSettingCheck(inputPage, inputKey, inputX, inputY, inputWidth, inputCaption, isReversed)
  addCheck(inputPage, "Opt_" .. inputKey, inputX, inputY, inputWidth, inputCaption,
    function() return (panel.settings[inputKey] and true or false) ~= (isReversed or false) end,
    function() setSetting(inputKey, not panel.settings[inputKey]) end)
end

--- Typing box: Enter hands the text to inputEnter. Without Geyser.CommandLine
--- (older than Mudlet 4.10) the same place just shows the value.
local function addField(inputPage, inputId, inputRect, inputValue, inputEnter)
  fields[#fields + 1] = { page = inputPage, id = inputId, rect = inputRect, value = inputValue, enter = inputEnter }
  addItem(inputPage, "out" .. inputId, inputRect, { when = function() return widgets.fields[inputId] == nil end,
    draw = function()
      return "background-color:" .. look.back .. ";color:" .. look.front .. ";border:1px solid " .. look.front
        .. ";padding-left:6px;" .. look.font .. "qproperty-alignment:'AlignVCenter|AlignLeft';",
        panel.escapeHtml(inputValue())
    end })
end

-- ----------------------------------------------------------------
-- Closing
-- ----------------------------------------------------------------

--- Closes the window. The settings stay as they are now.
local function closeWindow()
  session.isOpen, session.snapshot, session.isRemoveArmed = false, nil, false
  if widgets.winOptions then widgets.winOptions:hide() end
end

--- Cancel and the x: puts everything back, then closes.
local function cancelChanges()
  local tempSnapshot = session.snapshot
  closeWindow()
  if tempSnapshot then restoreSnapshot(tempSnapshot) end
end

--- First click asks, second click stops the panel.
local function onRemove()
  if not session.isRemoveArmed then session.isRemoveArmed = true; return end
  closeWindow()
  panel.remove()
end

-- ----------------------------------------------------------------
-- Pages
-- ----------------------------------------------------------------

--- Frame, title bar, tabs, OK and Cancel.
local function addFrameItems()
  local tempLeft = 10
  addItem(nil, "pnlOptionsFrame", { 0, 0, "100%", "100%" }, { draw = function()
    return "background-color:" .. look.back .. ";border:1px solid " .. look.front .. ";", ""
  end })
  addItem(nil, "lblOptionsBar", { 0, 0, "100%", 24 }, { draw = function()
    return "background-color:" .. look.back .. ";color:" .. look.front .. ";border:1px solid " .. look.front
      .. ";padding-left:6px;" .. look.font .. "qproperty-alignment:'AlignVCenter|AlignLeft';", "<b>Panel Options</b>"
  end })
  addButton(nil, "btnOptionsClose", { "100%-24px", 3, 20, 18 }, "x", cancelChanges)
  addItem(nil, "pnlOptionsPage", { 10, 61, "100%-20px", "100%-109px" }, { draw = function()
    return "background-color:" .. look.back .. ";border:1px solid " .. look.front .. ";", ""
  end })
  for index, name in ipairs(pageNames) do
    local tempWidth = #name * 7 + 30
    -- [PSEUDO] The chosen tab has no bottom edge, so it joins the page below it
    addItem(nil, "tabOptions" .. index, { tempLeft, 34, tempWidth, 28 }, {
      click = function() session.page = name end,
      draw = function()
        local isActive = session.page == name
        return "background-color:" .. look.back .. ";color:" .. look.front .. ";border:1px solid " .. look.front
          .. ";border-bottom:1px solid " .. (isActive and look.back or look.front) .. ";" .. look.font
          .. "qproperty-alignment:'AlignCenter';", isActive and ("<b>" .. name .. "</b>") or name
      end })
    tempLeft = tempLeft + tempWidth - 1
  end
  addText(nil, "lblOptionsHint", { 10, "100%-38px", 400, 26 }, function()
    return session.page == "Tools" and "Cancel can't undo an update or turning the panel off."
      or "Changes show right away. Cancel puts everything back."
  end, look.hint)
  addButton(nil, "btnOptionsOk", { "100%-190px", "100%-38px", 86, 28 }, "OK", closeWindow)
  addButton(nil, "btnOptionsCancel", { "100%-96px", "100%-38px", 86, 28 }, "Cancel", cancelChanges)
end

--- Panel page: place, size, bar numbers.
local function addPanelPage()
  local page = "Panel"
  addGroup(page, "OptPlace", { 22, 82, 292, 210 }, "Where it sits")
  for index, row in ipairs({ { "top", "At the top of the window" }, { "bottom", "At the bottom of the window" } }) do
    addCheck(page, "OptPlace_" .. row[1], 34, 70 + index * 25, 268, row[2],
      function() return (panel.settings.position == "bottom") == (row[1] == "bottom") end,
      function() setSetting("position", row[1]) end, true)
  end
  addSettingCheck(page, "isFloating", 34, 145, 268, "Float in its own window")
  addText(page, "lblOptFloatHint", { 54, 166, 250, 34 }, "Off: the panel stays docked. On: drag it anywhere.",
    look.hint, true)
  addSettingCheck(page, "isVisible", 34, 202, 268, "Hide the panel", true)
  addText(page, "lblOptHideHint", { 54, 223, 250, 16 }, "Gives the space back to the game text.", look.hint)

  addGroup(page, "OptSize", { 326, 82, 292, 210 }, "Size")
  for index, row in ipairs({ { "classic", "Classic: 12 px, one row" }, { "1", "1: 14 px, one row" },
      { "2", "2: 16 px, one row" }, { "3", "3: 16 px, two rows" }, { "4", "4: 18 px, two rows" },
      { "5", "5: 20 px, two rows" } }) do
    local layout = panel.sizeLayouts[row[1]]
    addCheck(page, "OptSize_" .. row[1], 338, 70 + index * 25, 176, row[2],
      function() return panel.settings.size == row[1] end,
      function() setSetting("size", row[1]) end, true)
    addText(page, "lblOptPixels_" .. row[1], { 516, 70 + index * 25, 96, 21 }, layout.width .. " x " .. layout.height,
      look.hint)
  end
  addText(page, "lblOptSizeHint", { 338, 250, 272, 34 },
    "Width x height in pixels. If your window is narrower, the right end is cut off.", look.hint, true)

  addGroup(page, "OptBars", { 22, 312, 596, 62 }, "Bars")
  addSettingCheck(page, "isShowingBarNumbers", 34, 320, 560, "Show numbers beside the bars")
  addText(page, "lblOptNumbersHint", { 54, 341, 550, 16 }, "Current and max, such as 85/100.", look.hint)
end

--- Colors page: seven bars, background, text and boxes.
local function addColorsPage()
  local page = "Colors"
  local function addSwatches(inputList, inputY, inputSuffix)
    for index, row in ipairs(inputList) do
      local tempX = 34 + (index - 1) * 74
      addText(page, "lblOptColor_" .. row[1], { tempX, inputY, 72, 16 }, row[2])
      addItem(page, "btnOptColor_" .. row[1], { tempX, inputY + 20, 50, 24 }, {
        click = function() session.target = row[1] end,
        draw = function()
          -- [PSEUDO] The chosen swatch has a thick white edge
          return "background-color:" .. panel.settings.colors[row[1]] .. ";border:" .. (session.target == row[1]
            and ("3px solid " .. look.front) or ("1px solid " .. look.disabled)) .. ";", ""
        end })
      addGroupTitle(page, "OptTarget_" .. row[1], 22, 293, "Choosing a color for: " .. row[2] .. inputSuffix,
        function() return session.target == row[1] end)
    end
  end
  addGroup(page, "OptPick", { 22, 293, 596, 114 })
  addGroup(page, "OptBarColors", { 22, 82, 596, 73 }, "Bars")
  addSwatches(barColors, 94, " bar")
  addGroup(page, "OptPanelColors", { 22, 175, 596, 98 }, "Panel")
  addSwatches(panelColors, 187, "")
  addText(page, "lblOptPicturesHint", { 34, 245, 576, 16 },
    "The compass, posture figure, sword and shield are pictures, so they keep their colors.", look.hint)
  for index, color in ipairs(palette) do
    addItem(page, "btnOptPalette" .. index,
      { 34 + (index - 1) % 8 * 34, 307 + math.floor((index - 1) / 8) * 26, 30, 22 }, {
        click = function() setTargetColor(color) end,
        draw = function() return "background-color:" .. color .. ";border:1px solid " .. look.front .. ";", "" end })
  end
  addText(page, "lblOptHex", { 34, 367, 28, 26 }, "Hex")
  addField(page, "OptHex", { 64, 367, 100, 26 }, function() return panel.settings.colors[session.target] end,
    function(inputText)
      local color = panel.parseColor(inputText)
      if color then
        setTargetColor(color)
      else
        panel.say("Not a color: " .. inputText .. ". Type six hex digits, like #5adc5a.")
      end
    end)
  addText(page, "lblOptHexHint", { 174, 367, 240, 26 }, "Type a color and press Enter.", look.hint)
  addButton(page, "btnOptDefaults", { 490, 367, 116, 26 }, "Wizard defaults", function()
    setSetting("colors", table.deepcopy(panel.defaults.colors))
  end)
end

--- Clicks page: compass, sword and shield, dry run.
local function addClicksPage()
  local page = "Clicks"
  addGroup(page, "OptCompass", { 22, 82, 596, 46 }, "Compass")
  addSettingCheck(page, "isCompassClickable", 34, 93, 560, "Click a lit arrow to walk that way")

  addGroup(page, "OptIcons", { 22, 148, 596, 138 }, "Sword and shield icons")
  addText(page, "lblOptIconsHint", { 34, 160, 576, 16 },
    "Clicking a lit icon sends sheath and the name. Clicking a grey one sends ready and the name.", look.hint)
  for index, row in ipairs({ { "weapon", "Weapon" }, { "shield", "Shield" } }) do
    local tempY = 148 + index * 36
    addText(page, "lblOptName_" .. row[1], { 34, tempY, 52, 26 }, row[2])
    addField(page, "OptName_" .. row[1], { 92, tempY, 440, 26 },
      function() return panel.settings[row[1] .. "Name"] or "" end,
      function(inputText) setEquipment(row[1], inputText) end)
    addButton(page, "btnOptClear_" .. row[1], { 540, tempY, 66, 26 }, "Clear", function() setEquipment(row[1], "") end)
  end
  addText(page, "lblOptNamesHint", { 34, 256, 576, 16 },
    "Type a name and press Enter. With no name, clicking the icon sends nothing.", look.hint)

  addGroup(page, "OptTrying", { 22, 306, 596, 62 }, "Trying things out")
  addSettingCheck(page, "isDryRun", 34, 314, 560, "Show clicks without sending them")
  addText(page, "lblOptDryRunHint", { 54, 335, 550, 16 },
    "Prints the command in the game window instead. Covers the compass, sword and shield.", look.hint)
end

--- Game info page: roundtime check and religion.
local function addInfoPage()
  local page = "Game info"
  addGroup(page, "OptRoundtime", { 22, 82, 596, 62 }, "Roundtime")
  addCheck(page, "Opt_isRtCheck", 34, 90, 560, "Check roundtime with the game",
    function() return panel.settings.isRtCheck end,
    function() panel.setRtCheck(not panel.settings.isRtCheck) end)
  addText(page, "lblOptRtHint", { 54, 111, 550, 16 },
    "Quietly sends \"delay\" after roundtime starts, then corrects the RT bar.", look.hint)

  addGroup(page, "OptReligion", { 22, 164, 596, 98 }, "Religion")
  addSettingCheck(page, "isAutoReligion", 34, 172, 560, "Look up religion when a character loads")
  addText(page, "lblOptReligionHint", { 54, 193, 556, 16 },
    "The game's data feed leaves religion out, so the panel runs \"inf rel\" and hides the reply.", look.hint)
  addButton(page, "btnOptReligion", { 34, 221, 100, 26 }, "Look up now", function()
    panel.finishReligionRequest()
    panel.requestReligion()
  end)
end

--- Tools page: updates, layout check, troubleshooting.
local function addToolsPage()
  local page = "Tools"
  addGroup(page, "OptUpdates", { 22, 82, 596, 112 }, "Updates")
  addText(page, "lblOptVersion", { 34, 94, 160, 16 }, "Installed version: " .. panel.version)
  addText(page, "lblOptUpdateStatus", { 200, 94, 406, 16 }, function() return panel.state.updateStatus or "" end, look.hint)
  addText(page, "lblOptPath", { 34, 118, 66, 26 }, "Update file")
  addField(page, "OptPath", { 104, 118, 502, 26 }, function() return panel.resolveUpdatePath() end,
    function(inputText) panel.setUpdatePath(inputText) end)
  addButton(page, "btnOptCheckUpdate", { 34, 154, 124, 26 }, "Check for update", function()
    panel.state.updateStatus = "Checking..."
    panel.checkForUpdate(true)
  end)
  addButton(page, "btnOptUpdate", { 166, 154, 106, 26 }, "Install update", function() panel.update() end)
  addText(page, "lblOptPathHint", { 284, 154, 322, 26 }, "To change the file, type its path and press Enter.", look.hint)

  addGroup(page, "OptLayout", { 22, 214, 596, 54 }, "Check the layout")
  addButton(page, "btnOptSample", { 34, 229, 112, 26 }, "Sample values", function() panel.showSample() end)
  addButton(page, "btnOptLargest", { 154, 229, 112, 26 }, "Largest values", function() panel.showPreview() end)
  addButton(page, "btnOptLive", { 274, 229, 134, 26 }, "Back to live values", function() panel.command("refresh") end)

  addGroup(page, "OptTrouble", { 22, 288, 596, 98 }, "Troubleshooting")
  addCheck(page, "Opt_isPauseDebug", 34, 296, 560, "Print Pause bar timing",
    function() return panel.state.pause.isDebug end,
    function() panel.state.pause.isDebug = not panel.state.pause.isDebug end)
  addText(page, "lblOptTimingHint", { 54, 317, 550, 16 },
    "Lists commands, prompts and delay lines in the game window.", look.hint)
  addButton(page, "btnOptRemove", { 34, 345, 160, 26 }, function()
    return session.isRemoveArmed and "<b>Click again to turn off</b>" or "Turn the panel off"
  end, onRemove)
  addText(page, "lblOptRemoveHint", { 204, 345, 400, 26 }, "Stops it until the profile reloads.", look.hint)
end

-- ----------------------------------------------------------------
-- Window
-- ----------------------------------------------------------------

--- Runs an item's click, then redraws. Labels call this by item id,
--- so labels kept from before a script reload use the newest code.
---@param inputId string
---@param inputEvent table|nil Mudlet mouse event
function panel._optionsClick(inputId, inputEvent)
  local item = itemsById[inputId]
  if not session.isOpen or not item or not item.click then return end
  if type(inputEvent) == "table" and inputEvent.button and inputEvent.button ~= "LeftButton" then return end
  -- [PSEUDO] Clicking anything else calls off turning the panel off
  if inputId ~= "btnOptRemove" then session.isRemoveArmed = false end
  local isDone, errorText = pcall(item.click)
  if not isDone then panel.say("Options: " .. tostring(errorText)) end
  refresh()
end

--- Enter in a typing box. Mudlet passes the typed text last.
function panel._optionsEnter(inputId, ...)
  local count = select("#", ...)
  local text = count > 0 and tostring((select(count, ...))) or ""
  if not session.isOpen then return end
  for _, field in ipairs(fields) do
    if field.id == inputId then
      -- [PSEUDO] Forget what the box shows so refresh writes the saved value back into it
      widgets.fields[inputId].shown = nil
      local isDone, errorText = pcall(field.enter, text)
      if not isDone then panel.say("Options: " .. tostring(errorText)) end
    end
  end
  refresh()
end

--- 12 -> "12px"; Geyser text like "100%-20px" is kept.
local function pixels(inputValue)
  if type(inputValue) == "number" then return math.floor(inputValue + 0.5) .. "px" end
  return inputValue
end

--- Makes the window and its labels, or takes over the ones already made.
local function buildWidgets()
  if not widgets.winOptions then
    widgets.winOptions = Geyser.UserWindow:new({ name = "DGateWizardPanel.winOptions", titleText = " ", x = 140, y = 220,
      width = 640, height = 500, autoDock = false, color = "black" })
    pcall(setUserWindowTitle, "DGateWizardPanel.winOptions", " ")
  end
  -- [PSEUDO] After an update in the same session: hide labels and boxes this version dropped
  for id, entry in pairs(widgets.labels) do
    if not itemsById[id] and entry.isShown then entry.label:hide(); entry.isShown = false end
  end
  for _, item in ipairs(items) do
    local x, y, width, height = pixels(item.rect[1]), pixels(item.rect[2]), pixels(item.rect[3]), pixels(item.rect[4])
    local place = table.concat({ x, y, width, height }, ",")
    local entry = widgets.labels[item.id]
    if entry and entry.place ~= place then
      entry.label:move(x, y)
      entry.label:resize(width, height)
      entry.place = place
    elseif not entry then
      local tempId = item.id
      local label = Geyser.Label:new({ name = "DGateWizardPanel." .. tempId, x = x, y = y, width = width,
        height = height }, widgets.winOptions)
      widgets.labels[tempId] = { label = label, isShown = true, place = place }
      if item.click then
        label:setClickCallback(function(event) panel._optionsClick(tempId, event) end)
      end
    end
  end
  -- [PSEUDO] Typing boxes need Geyser.CommandLine (Mudlet 4.10+)
  for _, field in ipairs(fields) do
    if not widgets.fields[field.id] and Geyser.CommandLine then
      local tempId = field.id
      local isCreated, box = pcall(Geyser.CommandLine.new, Geyser.CommandLine, { name = "DGateWizardPanel.cmd" .. tempId,
        x = pixels(field.rect[1]), y = pixels(field.rect[2]), width = pixels(field.rect[3]),
        height = pixels(field.rect[4]) }, widgets.winOptions)
      if isCreated and box then
        widgets.fields[tempId] = { box = box }
        pcall(box.setStyleSheet, box, "QPlainTextEdit{background-color:" .. look.back .. ";color:" .. look.front
          .. ";border:1px solid " .. look.front .. ";" .. look.font .. "}")
        pcall(box.setAction, box, function(...) panel._optionsEnter(tempId, ...) end)
      end
    end
  end
end

--- Redraws the window from the current settings. Only what changed is touched.
function refresh()
  if not session.isOpen then return end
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
  for _, field in ipairs(fields) do
    local entry = widgets.fields[field.id]
    if entry then
      if field.page == session.page then
        local value = field.value()
        entry.box:show()
        if value ~= entry.shown then
          if value == "" then pcall(entry.box.clear, entry.box) else pcall(entry.box.print, entry.box, value) end
          entry.shown = value
        end
      else
        entry.box:hide()
      end
    end
  end
end

--- Opens the window ("dgInterface options", or a click on the panel's icon).
function panel.openOptions()
  if panel.state.isRemoved then
    panel.say("The panel is turned off. Reload the profile to bring it back.")
    return
  end
  local isStillShown = session.isOpen
  buildWidgets()
  -- [PSEUDO] Closed with Mudlet's own x: those changes were kept, so start a new session
  if isStillShown and type(windowVisible) == "function" then
    local isChecked, isVisible = pcall(windowVisible, widgets.winOptions.name)
    if isChecked and isVisible == false then isStillShown = false end
  end
  if not isStillShown then
    session.snapshot = takeSnapshot()
    panel.state.updateStatus = nil
    -- [PSEUDO] Half-typed text from last time is replaced by the saved values
    for _, entry in pairs(widgets.fields) do entry.shown = nil end
  end
  session.isOpen, session.isRemoveArmed = true, false
  widgets.winOptions:show()
  refresh()
end

--- Closes the window and keeps the changes (used before an update).
function panel.closeOptions()
  closeWindow()
end

--- Called after any setting is saved or an update check ends, so typed commands show here too.
function panel.refreshOptions()
  refresh()
end

addFrameItems()
addPanelPage()
addColorsPage()
addClicksPage()
addInfoPage()
addToolsPage()

-- [PSEUDO] A reload while the window was open: hide it, the old session is gone
if widgets.winOptions then widgets.winOptions:hide() end

-- [PSEUDO] END PROGRAM
