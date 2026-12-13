-- ================================================================
-- Title: theme.lua
-- Purpose: Central styling for Discord Presence and its Help window.
-- Author: Kc and project contributors
-- Notes: Theme infrastructure is present; selection is deliberately disabled.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local theme = {}
local isThemeSelectionEnabled = false
local activeTheme = "monochrome"
local themes = {
    monochrome = {
        background = "#000000", foreground = "#FFFFFF", border = "#FFFFFF", disabled = "#999999",
        borderWidth = 1, focusWidth = 2, cornerRadius = 0, update = "#FFD75F",
    },
}

local function copy(input)
    local output = {}
    for key, value in pairs(input) do output[key] = value end
    return output
end

--- Read the main console every time the visible form checks its geometry.
--- A palette never owns the profile's typography.
function theme.profile()
    local output = copy(themes[activeTheme])
    local family, size = getFont("main"), getFontSize("main")
    local width, height = calcFontSize("main")
    assert(type(family) == "string" and family ~= "" and type(size) == "number" and size > 0,
        "Mudlet could not read the main console font.")
    assert(type(width) == "number" and width > 0 and type(height) == "number" and height > 0,
        "Mudlet could not measure the main console font.")
    output.font, output.fontSize = family, size
    output.cell, output.line = math.ceil(width), math.ceil(height)
    output.gap = math.max(4, math.ceil(height * 0.4))
    output.pad = output.gap * 2
    output.key = table.concat({family, size, width, height, activeTheme}, "|")
    return output
end

function theme.getName() return activeTheme end
function theme.isSelectionEnabled() return isThemeSelectionEnabled end

--- Registers a future palette without selecting it or changing existing UI.
---@param inputName string Internal palette identifier.
---@param inputTokens table Complete theme token set.
---@return boolean|nil, string|nil
function theme.register(inputName, inputTokens)
    if type(inputName) ~= "string" or not inputName:match("^[%w_]+$") then
        return nil, "Theme names must contain letters, digits or underscores."
    end
    if themes[inputName] then return nil, "That theme is already registered." end
    if type(inputTokens) ~= "table" then return nil, "A token table is required." end
    for _, key in ipairs({ "background", "foreground", "border" }) do
        if type(inputTokens[key]) ~= "string" or not inputTokens[key]:match("^#%x%x%x%x%x%x$") then
            return nil, "Theme colors must be six-digit hex colors."
        end
    end
    for _, key in ipairs({ "borderWidth", "focusWidth", "cornerRadius" }) do
        local value = inputTokens[key]
        if type(value) ~= "number" or value ~= math.floor(value) or value < 0 or value > 48 then
            return nil, "Invalid numeric theme token: " .. key
        end
    end
    if inputTokens.borderWidth < 1
        or inputTokens.focusWidth < inputTokens.borderWidth then
        return nil, "Theme text and focus borders must stay readable."
    end
    themes[inputName] = copy(inputTokens)
    return true
end

--- Future selection entry point. No command or UI enables it in this release.
function theme.select(inputName)
    if not isThemeSelectionEnabled then return nil, "Theme selection is not enabled yet." end
    if not themes[inputName] then return nil, "Unknown theme." end
    activeTheme = inputName
    return true
end

--- Builds every visual role from tokens; runtime code contains no palette literals.
function theme.styles(t)
    local family = t.font:gsub("\\", "\\\\"):gsub('"', '\\"')
    local base = string.format('background-color:%s;color:%s;border-radius:%dpx;'
        .. 'font-family:"%s";font-size:%gpt;',
        t.background, t.foreground, t.cornerRadius, family, t.fontSize)
    local border = string.format("border:%dpx solid %s;", t.borderWidth, t.border)
    local focus = string.format("border:%dpx solid %s;", t.focusWidth, t.border)
    local strongFocus = string.format("border:%dpx solid %s;", t.focusWidth + 1, t.border)
    return {
        label = base .. "border:0;padding:0;",
        rule = "background-color:" .. t.border .. ";border:0;",
        panel = base .. border,
        button = "QLabel {" .. base .. border .. "padding:2px;}"
            .. "QLabel:focus {" .. focus .. "padding:1px;}",
        stop = "QLabel {" .. base .. focus .. "padding:1px;}"
            .. "QLabel:focus {" .. strongFocus .. "padding:0;}",
        disabled = base .. string.format("border:%dpx solid %s;padding:2px;",
            t.borderWidth, t.disabled or t.border),
        menu = "QLabel {" .. base .. "border:0;padding:2px;}"
            .. "QLabel:focus {" .. focus .. "padding:0;}",
        update = "QLabel {" .. base .. "border:0;padding:2px;}"
            .. "QLabel:focus {" .. focus .. "padding:0;}",
        input = "QPlainTextEdit {" .. base .. border .. "padding:3px;}"
            .. "QPlainTextEdit:focus {" .. focus .. "padding:2px;}"
            .. "QScrollBar {background:" .. t.background .. ";width:10px;height:10px;}"
            .. "QScrollBar::handle {background:" .. t.foreground .. ";min-height:16px;}",
        window = "QDockWidget {" .. base .. "}QDockWidget::title {"
            .. base .. "text-align:center;}QScrollArea,QScrollArea > QWidget > QWidget {"
            .. "background-color:" .. t.background .. ";border:0;}",
    }
end
return theme
-- [PSEUDO] END PROGRAM
