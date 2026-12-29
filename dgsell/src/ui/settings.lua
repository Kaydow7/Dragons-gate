-- ================================================================
-- Title: ui/settings.lua (DGSell)
-- Purpose: The settings screen: Geyser panels, menu bar, no-sell add form.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 3577-4137.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] Options screen: Geyser panels laid over the item list (black, white text, white borders).
-- [PSEUDO] Changes are a draft until [Save]; leaving with unsaved changes asks first. Live mode switches at once.
-- ----------------------------------------------------------------

-- [PSEUDO] The settings the screen edits, and where each one lives
local optionFields = {
    { key = "isBagSellAllowed", owner = "config" }, { key = "gapSeconds", owner = "config" },
    { key = "isSorted", owner = "state" }, { key = "fontSize", owner = "state" }, { key = "condense", owner = "state" },
    { key = "isGagOn", owner = "state" }, { key = "isQuiet", owner = "state" },
    { key = "isLearnGets", owner = "state" }, { key = "isLookPickups", owner = "state" },
    { key = "isAppraiseBags", owner = "state" },
    { key = "isDebug", owner = "state" },
    { key = "isDebugEcho", owner = "state" }, { key = "isDebugFile", owner = "state" },
}
-- [PSEUDO] Panels: id and title. "menu" is the bar along the top (no border box, no title).
local optionPanels = {
    { id = "menu", isBar = true }, { id = "head", title = "Options" }, { id = "help", title = "Help: no-sell list" },
    { id = "selling", title = "Selling" }, { id = "list", title = "List" }, { id = "main", title = "Main window" },
    { id = "lists", title = "Lists and keywords" }, { id = "nosellAdd", title = "Add to the no-sell list" },
    { id = "nosell", title = "No-sell list" }, { id = "debug", title = "Debug" }, { id = "updates", title = "Updates" },
    { id = "save", title = "Save" },
}
-- [PSEUDO] Which panels each Settings page shows, top to bottom (a panel with no lines is skipped)
local optionPages = {
    options = { "menu", "head", "selling", "list", "main", "debug", "updates", "save" },
    lists = { "menu", "head", "help", "lists", "nosellAdd", "nosell", "save" },
}
-- [PSEUDO] The no-sell add form: labels are padded to this many characters, then the input box starts
local addLabelWidth, addKeywordWidth, addNameWidth = 23, 22, 42

local function settingOwner(field) return field.owner == "config" and DGSell.config or DGSell.state end

--- The current (saved) value of every option.
local function currentOptions()
    local values = {}
    for _, field in ipairs(optionFields) do values[field.key] = settingOwner(field)[field.key] end
    values.fontSize = values.fontSize or DGSell.state.baseFontSize or 8
    return values
end

--- True when the draft differs from what's saved.
local function isOptionsDirty()
    local options = DGSell.state.options
    if not options then return false end
    local saved = currentOptions()
    for _, field in ipairs(optionFields) do
        if options.draft[field.key] ~= saved[field.key] then return true end
    end
    return false
end

local function countEntries(list)
    local count = 0
    for _ in pairs(list or {}) do count = count + 1 end
    return count
end

--- Write one line of links and text into a panel's console.
---@param consoleName string
---@param parts table { {text, action, hint} or "plain cecho text" }
local function optionLine(consoleName, parts)
    for _, part in ipairs(parts) do
        if type(part) == "table" then
            cechoLink(consoleName, part[1], part[2], part[3] or "", true)
        else
            cecho(consoleName, part)
        end
    end
    cecho(consoleName, "\n")
end

--- A [ON][off] pair: the chosen side is black on white, the other grey. Clicking sets the draft.
local function optionSwitch(key, onText, offText)
    local draft = DGSell.state.options.draft
    local function side(text, isOn, value)
        local look = (draft[key] == value) and ("<black:white>" .. text .. "<reset>") or ("<gray>" .. text .. "<reset>")
        return { look, function() DGSell.setOption(key, value) end, isOn and "Turn on" or "Turn off" }
    end
    return side(onText or "[ON]", true, true), side(offText or "[off]", false, false)
end

--- The lines each panel shows (built fresh on every draw).
---@return table lines per panel id
local function optionContent()
    local state, options = DGSell.state, DGSell.state.options
    local draft = options.draft
    local content = {}
    local isDirty = isOptionsDirty()
    local mode = DGSell.config.isLive and "<red>LIVE<reset>" or "<green>DRY-RUN<reset>"
    -- [PSEUDO] Menu bar: [Settings] is lit on every settings page; [Help] works on Lists and keywords
    local isListsPage = options.page == "lists"
    local helpPart = isListsPage
        and { options.isHelpOpen and "<black:white>[Help]<reset>" or "<white>[Help]<reset>",
              function() DGSell.toggleOptionsHelp() end, "How the no-sell list works" }
        or "<dim_grey>[Help]<reset>"
    local closePart = options.isHelpOpen
        and { "<white>[Close]<reset>", function() DGSell.toggleOptionsHelp(false) end, "Close the help" }
        or "<dim_grey>[Close]<reset>"
    content.menu = { { { "<black:white>[Settings]<reset>", function()
        DGSell.state.options.isMenuOpen = not DGSell.state.options.isMenuOpen
        DGSell.renderOptions()
    end, "Options, or Lists and keywords" }, "  ", helpPart, "  ", closePart } }
    if options.isMenuOpen then
        local function pageLink(page, text, hint)
            local look = options.page == page and ("<black:white>" .. text .. "<reset>") or ("<white>" .. text .. "<reset>")
            return { look, function() DGSell.showOptionsPage(page) end, hint }
        end
        content.menu[2] = { "    ", pageLink("options", "[Options]", "Selling, list, window, debug and update settings"), " ",
            pageLink("lists", "[Lists and keywords]", "No-sell list, shop refusals, offers and keywords") }
    end
    content.head = {
        { mode, "  ", { "<white>[< Back to list]<reset>", function() DGSell.exitOptions() end, "Leave the options" } },
        { "<gray>Changes take effect when you click Save. Live mode switches at once.<reset>" },
    }
    if options.isAskingExit then
        content.head[#content.head + 1] = {
            { "<black:white>[Save & exit]<reset>", function() DGSell.saveOptions(true) end, "Save, then go back to the list" }, " ",
            { "<white>[Discard]<reset>", function() DGSell.closeOptions() end, "Leave without saving" }, " ",
            { "<white>[Keep editing]<reset>", function() DGSell.state.options.isAskingExit = false; DGSell.renderOptions() end, "Stay here" },
            "  <yellow>You have unsaved changes.<reset>",
        }
    end
    local dry = DGSell.config.isLive and "<gray>[DRY-RUN]<reset>" or "<black:green>[DRY-RUN]<reset>"
    local live = DGSell.config.isLive and "<black:red>[LIVE]<reset>" or "<gray>[LIVE]<reset>"
    content.selling = {
        { { dry, function() DGSell.setLiveFromOptions(false) end, "Only show what would be sent" },
          { live, function() DGSell.setLiveFromOptions(true) end, "Send real commands after you confirm" },
          "  Mode <gray>(back to dry-run every session)<reset>" },
    }
    if options.isAskingLive then
        content.selling[#content.selling + 1] = {
            "    ", { "<white>[Yes]<reset>", function() DGSell.setLiveFromOptions(true, true) end, "Go live" }, " ",
            { "<white>[No]<reset>", function() DGSell.state.options.isAskingLive = false; DGSell.renderOptions() end, "Stay in dry-run" },
            "  <yellow>Go live? Sell/Haggle will send real commands.<reset>",
        }
    end
    local bagsOn, bagsOff = optionSwitch("isBagSellAllowed")
    content.selling[#content.selling + 1] = { bagsOn, bagsOff, "  Bags can be ticked and sold" }
    local pickupOn, pickupOff = optionSwitch("isLookPickups")
    content.selling[#content.selling + 1] = { pickupOn, pickupOff, "  Open and look in bags you pick up <gray>(hidden)<reset>" }
    local appraiseOn, appraiseOff = optionSwitch("isAppraiseBags")
    content.selling[#content.selling + 1] = { appraiseOn, appraiseOff, "  Appraise a bag after looking in it at a shop <gray>(hidden)<reset>" }
    content.selling[#content.selling + 1] = {
        { "<white>[-]<reset>", function() DGSell.stepOption("gapSeconds", -0.1) end, "Shorter pause" },
        { "<white>[+]<reset>", function() DGSell.stepOption("gapSeconds", 0.1) end, "Longer pause" },
        string.format("  <white>%.1f s<reset>  Pause between commands <gray>(0.3-10)<reset>", draft.gapSeconds),
    }
    local sortOn, sortOff = optionSwitch("isSorted", "[Backpack, bags, A-Z]", "[Game order]")
    content.list = {
        { sortOn, sortOff, "  Sort" },
        { { "<white>[-]<reset>", function() DGSell.stepOption("fontSize", -1) end, "Smaller text" },
          { "<white>[+]<reset>", function() DGSell.stepOption("fontSize", 1) end, "Larger text" },
          string.format("  <white>%d<reset>  Font size <gray>(%d-%d)<reset>", draft.fontSize, state.baseFontSize or 8, DGSell.maxFontSize) },
    }
    -- [PSEUDO] Copies: three choices, one chosen (Condense all is greyed until it's designed)
    local function condenseChoice(value, text, hint)
        local look = draft.condense == value and ("<black:white>" .. text .. "<reset>") or ("<gray>" .. text .. "<reset>")
        return { look, function() DGSell.setOption("condense", value) end, hint }
    end
    content.list[#content.list + 1] = {
        condenseChoice("off", "[Normal]", "Every copy on its own line"),
        condenseChoice("items", "[Condense]", "Copies on one line: dagger x5"),
        "<dim_grey>[Condense all]<reset>", "  Copies",
    }
    content.list[#content.list + 1] = { "<gray>    Condense: dagger x5; each bag counts its own items<reset>" }
    content.list[#content.list + 1] = { "<gray>    Condense all: one count per item, wherever it is (coming later)<reset>" }
    local gagOn, gagOff = optionSwitch("isGagOn")
    local quietOn, quietOff = optionSwitch("isQuiet", "[on]", "[OFF]")
    content.main = {
        { gagOn, gagOff, "  Hide DGSell's own inventory / look output" },
        { quietOn, quietOff, "  Quiet <gray>(the red space alert always shows)<reset>" },
    }
    local learnOn, learnOff = optionSwitch("isLearnGets")
    local shopOffers = state.appraisals[P.currentShop()]
    local refusalCount = 0
    for _, shopList in pairs(state.refusals) do refusalCount = refusalCount + countEntries(shopList) end
    content.lists = {
        { learnOn, learnOff, "  Learn keywords from your own gets" },
        { { "<white>[View]<reset>", function() DGSell.handleCommand("nosell") end, "List it in the main window" }, " ",
          { options.isAddOpen and "<black:white>[Add]<reset>" or "<white>[Add]<reset>", function() DGSell.openNoSellAdd() end,
            "A keyword, then the item's full name if you want only that item" },
          string.format("  No-sell list <gray>(%d entries)<reset>", countEntries(state.noSell)) },
        { { "<white>[View]<reset>", function() DGSell.handleCommand("notbag") end, "List it in the main window" },
          string.format("        Not-a-bag list <gray>(%d: open and close but hold nothing)<reset>",
            countEntries(state.notBags)) },
        { { "<white>[View]<reset>", function() DGSell.handleCommand("refused") end, "List them in the main window" },
          string.format("        Shop refusals <gray>(%d)<reset>", refusalCount) },
        { { "<white>[View]<reset>", function() DGSell.handleCommand("offers") end, "List them in the main window" },
          string.format("        Offers at this shop <gray>(%s: %d)<reset>", P.plain(P.currentShop()), countEntries(shopOffers)) },
        { { "<white>[View]<reset>", function() DGSell.handleCommand("keywords") end, "List them in the main window" }, " ",
          { "<white>[Reload]<reset>", function() DGSell.handleCommand("reload") end, "Re-read the files in DGSell-data" },
          string.format("  Keywords <gray>(%d learned)<reset>", countEntries(state.keywords.items)) },
    }
    if options.isHelpOpen then
        content.help = {
            { { "<white>[Close]<reset>", function() DGSell.toggleOptionsHelp(false) end, "Close the help" } },
            { "<white>Before selling: the appraise check<reset>" },
            { "<gray>Ticked: the double-edged copper war blade. The war axe on your no-sell list answers to \"war\" too.<reset>" },
            { "<gray>> shop appraise 1 war<reset>" },
            { "The merchant examines your heavy iron war axe and makes an initial offer of ..." },
            { "<gray>    no sell: skip it, try 2<reset>" },
            { "<gray>> shop appraise 2 war<reset>" },
            { "The merchant examines your double-edged copper war blade and makes an initial offer of ..." },
            { "<green>    the ticked item: sell it<reset>" },
            { "<gray>> sell 2 war<reset>" },
            { "<gray>Appraise is a shop command like sell, so it counts the same items. Look counts the floor<reset>" },
            { "<gray>and worn gear too, so its numbers can drift from sell's.<reset>" },
            { "<gray>Checks only happen for items sharing a keyword with a named no-sell entry.<reset>" },
            { "<gray>No appraise names the ticked item: DGSell skips it and says why. Nothing is sold on a guess.<reset>" },
            { "<gray>In a bag: the get reply names it (\"You remove the ... from your ...\"), so no check is needed.<reset>" },
            { "<white>Typing it instead<reset>" },
            { "dgsell nosell add war<gray>                         every item that answers to \"war\"<reset>" },
            { "dgsell nosell add war = heavy iron war axe<gray>    only the war axe<reset>" },
        }
    end
    if isListsPage and options.isAddOpen then
        local isOk, message, detail = P.checkNoSell(options.addKeyword, options.addName)
        local color = (options.addKeyword or "") == "" and "<gray>"
            or (not isOk and "<red>") or ((options.addName or "") ~= "" and "<white>" or "<yellow>")
        if options.addResult then message, detail, color = options.addResult, "", options.isAddOk and "<green>" or "<red>" end
        content.nosellAdd = {
            { string.format("%-" .. addLabelWidth .. "s%s  <gray>required, one word<reset>", "Keyword:",
                string.rep(" ", addKeywordWidth)) },
            { "Full name (optional):" },
            { { "<black:green>[Add]<reset>", function() DGSell.addNoSellFromOptions() end, "Add it to the no-sell list" }, " ",
              { "<white>[Cancel]<reset>", function() DGSell.closeNoSellAdd() end, "Close the form" },
              "  " .. color .. P.plain(message) .. "<reset>" },
            { "<gray>    " .. P.plain(detail) .. "<reset>" },
            { "<gray>Press Enter in a box to see what the entry will cover.<reset>" },
        }
    end
    if isListsPage then
        content.nosell = {}
        for _, row in ipairs(P.noSellRows()) do
            content.nosell[#content.nosell + 1] = {
                { "<red>[Remove]<reset>", function() P.removeNoSell(row); DGSell.render(); DGSell.renderOptions() end,
                  "Take it off the no-sell list" },
                "  <white>" .. P.plain(row.keyword or row.key) .. "<reset>"
                    .. (row.keyword and ("<gray> = " .. P.plain(row.key) .. "<reset>") or "")
                    .. (row.keyword and "<gray>   only this item<reset>" or "<gray>   every item that answers to it<reset>"),
            }
        end
        if #content.nosell == 0 then content.nosell[1] = { "<gray>Nothing on the list.<reset>" } end
        content.nosell[#content.nosell + 1] =
            { "<gray>Keyword + name: only that item. Keyword alone: every item that answers to the word.<reset>" }
    end
    local debugOn, debugOff = optionSwitch("isDebug", "[on]", "[OFF]")
    local echoOn, echoOff = optionSwitch("isDebugEcho")
    local fileOn, fileOff = optionSwitch("isDebugFile", "[on]", "[OFF]")
    content.debug = {
        { debugOn, debugOff, "  Record what's sent and what replies meant" },
        { echoOn, echoOff, "  Show debug lines on screen" },
        { fileOn, fileOff, "  Also write them to <gray>DGSell-data/debug.log<reset>" },
    }
    local status = state.availableVersion
        and { { "<yellow>[Update to " .. state.availableVersion .. "]<reset>", function() DGSell.update() end, "Install it" },
              "  <yellow>Version " .. state.availableVersion .. " is waiting<reset>" }
        or { "<green>You have the latest (" .. DGSell.version .. ")<reset>" }
    local updateLine = { { "<white>[Check now]<reset>", function() DGSell.handleCommand("update check"); DGSell.renderOptions() end,
        "Look in the update folder again" }, "  " }
    for _, part in ipairs(status) do updateLine[#updateLine + 1] = part end
    content.updates = {
        updateLine,
        { { "<white>[Change]<reset>", function() pcall(printCmdLine, "dgsell update from ") end, "Type the folder after it" },
          "  Folder <gray>" .. P.plain(P.updateFolder() or "not set") .. "<reset>" },
    }
    content.save = {
        { { "<black:white>[Save]<reset>", function() DGSell.saveOptions(false) end, "Save and stay here" }, " ",
          { "<white>[Save & exit]<reset>", function() DGSell.saveOptions(true) end, "Save, then go back to the list" }, " ",
          { "<white>[Exit]<reset>", function() DGSell.exitOptions() end, "Go back to the list" },
          isDirty and "  <yellow>Unsaved changes<reset>" or "  <gray>Nothing to save<reset>" },
    }
    return content
end

--- The panels the current page shows, in order (a panel with no lines is skipped).
---@param content table lines per panel id
---@return table ids
local function visiblePanels(content)
    local ids = {}
    for _, id in ipairs(optionPages[DGSell.state.options.page] or optionPages.options) do
        if content[id] and #content[id] > 0 then ids[#ids + 1] = id end
    end
    return ids
end

--- The two input boxes of the no-sell add form (Geyser.CommandLine, Mudlet 4.10+), made once inside its panel.
--- Enter in a box keeps the text and updates the line that says what the entry will cover.
---@param frame table the "nosellAdd" panel's frame
---@param charWidth number
---@param lineHeight number
local function placeAddInputs(frame, charWidth, lineHeight)
    local ui = DGSell.optionsUI
    if not Geyser.CommandLine then return end
    local top = math.floor(lineHeight * 0.6)
    local boxes = {
        { key = "addKeyword", name = "DGSellNoSellKeyword", row = 0, width = addKeywordWidth },
        { key = "addName", name = "DGSellNoSellName", row = 1, width = addNameWidth },
    }
    ui.inputs = ui.inputs or {}
    for _, box in ipairs(boxes) do
        local widget = ui.inputs[box.key]
        if not widget then
            widget = Geyser.CommandLine:new({ name = box.name, x = 8 + addLabelWidth * charWidth, y = top + box.row * lineHeight,
                width = box.width * charWidth, height = lineHeight }, frame)
            pcall(function()
                widget:setStyleSheet("QPlainTextEdit { background-color: black; color: white; border: 1px solid white; }")
            end)
            pcall(function()
                widget:setAction(function(text)
                    local options = DGSell.state.options
                    if not options then return end
                    options[box.key], options.addResult = text or "", nil
                    pcall(function() widget:print(text or "") end)
                    DGSell.renderOptions()
                end)
            end)
            ui.inputs[box.key] = widget
        end
        widget:move(8 + addLabelWidth * charWidth, top + box.row * lineHeight)
        widget:resize(box.width * charWidth, lineHeight)
        widget:show()
    end
end

--- What is typed in an input box now (getCmdLine), else what was there at the last Enter.
local function inputText(key)
    local ui, options = DGSell.optionsUI, DGSell.state.options
    local widget = ui and ui.inputs and ui.inputs[key]
    if widget and getCmdLine then
        local isOk, text = pcall(getCmdLine, widget.name)
        if isOk and type(text) == "string" then return text end
    end
    return options and options[key] or ""
end

--- Build (once) or move the Geyser panels: a black cover over the list, the menu bar, then one bordered panel per
--- section of the current page. Panels of the other page are hidden.
---@param content table lines per panel id, for the heights
local function layoutOptions(content)
    local ui = DGSell.optionsUI or { panels = {} }
    DGSell.optionsUI = ui
    local size = DGSell.state.fontSize or DGSell.state.baseFontSize or 8
    local isOk, charWidth, charHeight = pcall(calcFontSize, size, DGSell.fontName)
    if not isOk or not tonumber(charHeight) then charWidth, charHeight = math.ceil(size * 0.62), math.ceil(size * 1.5) end
    local lineHeight = charHeight + 2
    local panelStyle = "background-color: black; border: 1px solid white; border-radius: 0px;"
    local barStyle = "background-color: black; border: 0px; border-bottom: 1px solid white; border-radius: 0px;"
    local titleStyle = string.format("background-color: black; color: white; font-weight: bold; font-family: '%s'; font-size: %dpt;",
        DGSell.fontName, size)
    if not ui.cover then
        ui.cover = Geyser.Label:new({ name = "DGSellOptionsCover", x = 0, y = 0, width = "100%", height = "100%" }, DGSell.window)
        ui.cover:setStyleSheet("background-color: black;")
        -- [PSEUDO] Scrolls when the panels are taller than the window (Geyser.ScrollBox, Mudlet 4.13+)
        local scrollClass = Geyser.ScrollBox
        ui.body = scrollClass and scrollClass:new({ name = "DGSellOptionsScroll", x = 0, y = 0, width = "100%", height = "100%" }, ui.cover)
            or ui.cover
    end
    local shown = {}
    for _, id in ipairs(visiblePanels(content)) do shown[id] = true end
    local pageTitle = DGSell.state.options.page == "lists" and "Lists and keywords" or "Options"
    local y = 0
    for _, panel in ipairs(optionPanels) do
        local widgets = ui.panels[panel.id]
        if not shown[panel.id] then
            if widgets then
                widgets.frame:hide()
                if widgets.title then widgets.title:hide() end
            end
        else
            local title = panel.id == "head" and ("DGSell " .. DGSell.version .. " - " .. pageTitle) or panel.title
            local rows = math.max(1, #content[panel.id])
            local height = panel.isBar and (rows * lineHeight + 6) or (rows * lineHeight + lineHeight)
            local frameX, frameWidth = panel.isBar and 0 or "2%", panel.isBar and "100%" or "95%"
            local consoleY = panel.isBar and 3 or math.floor(lineHeight * 0.6)
            if not panel.isBar and y == ui.barBottom then y = y + math.floor(lineHeight / 2) + 4 end
            if not widgets then
                widgets = {}
                widgets.frame = Geyser.Label:new({ name = "DGSellOpt_" .. panel.id, x = frameX, y = y, width = frameWidth,
                    height = height }, ui.body)
                widgets.console = Geyser.MiniConsole:new({ name = "DGSellOptText_" .. panel.id, x = 8, y = consoleY,
                    width = "96%", height = rows * lineHeight + 4, color = "black", fontSize = size, autoWrap = false }, widgets.frame)
                if not panel.isBar then
                    widgets.title = Geyser.Label:new({ name = "DGSellOptTitle_" .. panel.id, x = "4%", y = y - math.floor(lineHeight / 2),
                        width = (#title + 2) * charWidth + 8, height = lineHeight }, ui.body)
                end
                ui.panels[panel.id] = widgets
            end
            widgets.frame:setStyleSheet(panel.isBar and barStyle or panelStyle)
            widgets.frame:move(frameX, y)
            widgets.frame:resize(frameWidth, height)
            widgets.frame:show()
            widgets.console:move(8, consoleY)
            widgets.console:resize("96%", rows * lineHeight + 4)
            if widgets.title then
                widgets.title:move("4%", y - math.floor(lineHeight / 2))
                widgets.title:resize((#title + 2) * charWidth + 8, lineHeight)
                widgets.title:setStyleSheet(titleStyle)
                widgets.title:echo("&nbsp;" .. title .. "&nbsp;")
                widgets.title:show()
            end
            pcall(setFont, widgets.console.name, DGSell.fontName)
            pcall(setFontSize, widgets.console.name, size)
            if panel.id == "nosellAdd" then placeAddInputs(widgets.frame, charWidth, lineHeight) end
            y = y + height + (panel.isBar and 0 or lineHeight)
            if panel.isBar then ui.barBottom = y end
        end
    end
    ui.cover:show()
    return ui
end

--- Draw the options screen (only while it's open).
function DGSell.renderOptions()
    local options = DGSell.state.options
    if not options or not DGSell.window then return end
    local content = optionContent()
    local ui = layoutOptions(content)
    for _, id in ipairs(visiblePanels(content)) do
        local consoleName = ui.panels[id].console.name
        clearWindow(consoleName)
        for _, parts in ipairs(content[id]) do optionLine(consoleName, parts) end
    end
end

--- Open a settings page over the item list: "options" (the default) or "lists" (Lists and keywords).
---@param page string|nil
function DGSell.openOptions(page)
    P.ensureWindow()
    DGSell.window:show()
    DGSell.state.isSizeMenuOpen = false
    DGSell.state.isSettingsMenuOpen = false
    if DGSell.state.options then return DGSell.showOptionsPage(page or "options") end
    DGSell.state.options = { draft = currentOptions(), isAskingExit = false, isAskingLive = false,
        page = optionPages[page or ""] and page or "options", isMenuOpen = true, isHelpOpen = false, isAddOpen = false,
        addKeyword = "", addName = "" }
    DGSell.renderOptions()
end

--- Switch between the two settings pages (the draft is kept; Save covers both).
---@param page string "options" or "lists"
function DGSell.showOptionsPage(page)
    local options = DGSell.state.options
    if not options then return DGSell.openOptions(page) end
    options.page = optionPages[page] and page or "options"
    options.isHelpOpen, options.isAskingExit = false, false
    if options.page ~= "lists" then options.isAddOpen = false end
    DGSell.renderOptions()
end

--- [Help] on the menu bar opens or closes the help panel; [Close] closes it.
---@param isOpen boolean|nil nil toggles
function DGSell.toggleOptionsHelp(isOpen)
    local options = DGSell.state.options
    if not options or options.page ~= "lists" then return end
    if isOpen == nil then isOpen = not options.isHelpOpen end
    options.isHelpOpen = isOpen and true or false
    DGSell.renderOptions()
end

--- [Add] on Lists and keywords: open the two input boxes (or, before Mudlet 4.10, type the command for you).
function DGSell.openNoSellAdd()
    local options = DGSell.state.options
    if not options then return end
    if not Geyser.CommandLine then
        pcall(printCmdLine, "dgsell nosell add ")
        return P.say("Type a keyword, and if you want only one item: = its full name. Example: dgsell nosell add war = heavy iron war axe")
    end
    options.isAddOpen, options.addResult = true, nil
    DGSell.renderOptions()
end

--- [Cancel]: close the form.
function DGSell.closeNoSellAdd()
    local options = DGSell.state.options
    if not options then return end
    options.isAddOpen, options.addResult, options.addKeyword, options.addName = false, nil, "", ""
    local inputs = DGSell.optionsUI and DGSell.optionsUI.inputs or {}
    for _, widget in pairs(inputs) do pcall(function() widget:clear() end) end
    DGSell.renderOptions()
end

--- [Add] in the form: read both boxes, check them and save. Saved at once (not part of the Save draft).
function DGSell.addNoSellFromOptions()
    local options = DGSell.state.options
    if not options then return end
    options.addKeyword, options.addName = inputText("addKeyword"), inputText("addName")
    local isAdded, message = P.addNoSell(options.addKeyword, options.addName)
    options.isAddOk = isAdded
    options.addResult = isAdded and ("Added: " .. message .. " Saved to no-sell.json.") or message
    if isAdded then
        options.addKeyword, options.addName = "", ""
        local inputs = DGSell.optionsUI and DGSell.optionsUI.inputs or {}
        for _, widget in pairs(inputs) do pcall(function() widget:clear() end) end
        DGSell.render()
    end
    DGSell.renderOptions()
end

--- Leave without saving and show the list again.
function DGSell.closeOptions()
    DGSell.state.options = false
    if DGSell.optionsUI and DGSell.optionsUI.cover then DGSell.optionsUI.cover:hide() end
    DGSell.render()
end

--- [Exit] / [< Back to list]: asks first when there are unsaved changes.
function DGSell.exitOptions()
    local options = DGSell.state.options
    if not options then return end
    if isOptionsDirty() then
        options.isAskingExit = true
        return DGSell.renderOptions()
    end
    DGSell.closeOptions()
end

--- Set one option in the draft.
function DGSell.setOption(key, value)
    local options = DGSell.state.options
    if not options then return end
    options.draft[key] = value
    options.isAskingExit = false
    DGSell.renderOptions()
end

--- Step a number option in the draft, within its limits.
function DGSell.stepOption(key, step)
    local options = DGSell.state.options
    if not options then return end
    local value = options.draft[key] + step
    if key == "gapSeconds" then
        value = math.max(0.3, math.min(10, math.floor(value * 10 + 0.5) / 10))
    elseif key == "fontSize" then
        value = math.max(DGSell.state.baseFontSize or 8, math.min(DGSell.maxFontSize, value))
    end
    DGSell.setOption(key, value)
end

--- Mode switches at once (not part of Save); going live asks [Yes]/[No] first.
---@param isLive boolean
---@param isConfirmed boolean|nil
function DGSell.setLiveFromOptions(isLive, isConfirmed)
    local options = DGSell.state.options
    if not options then return end
    if isLive and not DGSell.config.isLive and not isConfirmed then
        options.isAskingLive = true
        return DGSell.renderOptions()
    end
    options.isAskingLive = false
    if isLive ~= DGSell.config.isLive then DGSell.handleCommand(isLive and "live on" or "live off") end
    DGSell.renderOptions()
end

--- [Save] / [Save & exit]: apply the draft, write settings.txt, then stay or go back to the list.
---@param isExit boolean
function DGSell.saveOptions(isExit)
    local options = DGSell.state.options
    if not options then return end
    for _, field in ipairs(optionFields) do settingOwner(field)[field.key] = options.draft[field.key] end
    P.saveSettings()
    P.applyFont()
    P.say("Options saved.")
    options.isAskingExit = false
    if isExit then return DGSell.closeOptions() end
    DGSell.render()
    DGSell.renderOptions()
end
-- [PSEUDO] END PROGRAM
