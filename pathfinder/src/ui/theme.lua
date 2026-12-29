-- ================================================================
-- Title: src/ui/theme.lua (Pathfinder)
-- Purpose: Every colour, font and border of Pathfinder's window, in one table (docs/UI.md "terminal panels").
-- Author: Kaydow7
-- Notes: From docs/code.md section 4. cecho takes colour names only, so the theme registers its colours in
--        color_table as uiFg, uiMuted, ... (writing <r,g,b> would print as text).
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = Pathfinder._p

-- [PSEUDO] Presets: name -> tokens. "classic" is the black-and-white panel look.
P.themes = {
    classic = { bg = "#000000", fg = "#ffffff", border = "#ffffff", muted = "#c0c0c0", disabled = "#696969",
                selectedFg = "#000000", selectedBg = "#ffffff", primaryFg = "#000000", primaryBg = "#3bd63b",
                danger = "#ff3b3b", ok = "#3bd63b", warn = "#ffd75f", live = "#ff3b3b", accent = "#5fd7ff",
                fontFamily = "DejaVu Sans Mono", borderWidth = 1, radius = 0 },
}

--- "#rrggbb" -> r, g, b
local function rgb(hex)
    return tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)
end

--- Use a preset; registers its colours as uiFg, uiMuted, ... for cecho.
---@param name string preset name
function P.applyTheme(name)
    local theme = {}
    for key, value in pairs(P.themes[name] or P.themes.classic) do theme[key] = value end
    theme.fontSize = Pathfinder.config.fontSize
    P.theme = theme
    local names = { bg = "uiBg", fg = "uiFg", border = "uiBorder", muted = "uiMuted", disabled = "uiDisabled",
        selectedFg = "uiSelFg", selectedBg = "uiSelBg", primaryFg = "uiPriFg", primaryBg = "uiPriBg",
        danger = "uiDanger", ok = "uiOk", warn = "uiWarn", live = "uiLive", accent = "uiAccent" }
    for token, colourName in pairs(names) do
        local r, g, b = rgb(theme[token])
        color_table[colourName] = { r, g, b }
    end
end

--- CSS for Geyser labels, built from the theme.
---@param kind string panel | bar | title | input | cover
---@return string css
function P.css(kind)
    local t = P.theme
    if kind == "panel" then
        return string.format("background-color: %s; border: %dpx solid %s; border-radius: %dpx;",
            t.bg, t.borderWidth, t.border, t.radius)
    elseif kind == "bar" then
        return string.format("background-color: %s; border: 0px; border-bottom: %dpx solid %s;", t.bg, t.borderWidth, t.border)
    elseif kind == "title" then
        return string.format("background-color: %s; color: %s; font-weight: bold; font-family: '%s'; font-size: %dpt;",
            t.bg, t.fg, t.fontFamily, t.fontSize)
    elseif kind == "input" then
        return string.format("QPlainTextEdit { background-color: %s; color: %s; border: %dpx solid %s; }",
            t.bg, t.fg, t.borderWidth, t.border)
    end
    return string.format("background-color: %s;", t.bg)
end

P.applyTheme("classic")
-- [PSEUDO] END PROGRAM
