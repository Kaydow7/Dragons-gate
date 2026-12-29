-- ================================================================
-- Title: src/ui/screen.lua (Pathfinder)
-- Purpose: Draw "terminal panels" (docs/UI.md): a menu bar, then bordered panels of text lines with
--          bracketed buttons, plus one-line input boxes placed on a panel's line.
-- Author: Kaydow7
-- Notes: From docs/code.md sections 5-7 (proven in DGSell). A line is a list of parts: cecho text, or
--        { text, action, hint } for a link. Input boxes need Geyser.CommandLine (Mudlet 4.10+); without it,
--        the window puts the matching /walk command on the command line instead.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = Pathfinder._p

--- Write one line of parts into a console.
---@param consoleName string
---@param parts table
function P.line(consoleName, parts)
    cecho(consoleName, "<uiFg>")
    for _, part in ipairs(parts) do
        if type(part) == "table" then
            cechoLink(consoleName, part[1], part[2], part[3] or "", true)
        else
            cecho(consoleName, part)
        end
    end
    cecho(consoleName, "<reset>\n")
end

local looks = { plain = "<uiFg>", selected = "<uiSelFg:uiSelBg>", primary = "<uiPriFg:uiPriBg>",
                danger = "<uiDanger>", disabled = "<uiDisabled>", muted = "<uiMuted>" }

--- A bracketed button part. kind: plain | selected | primary | danger | disabled | muted
---@return table|string part (disabled = plain text, not a link)
function P.button(label, action, hint, kind)
    local text = (looks[kind or "plain"] or looks.plain) .. "[" .. label .. "]<reset>"
    if kind == "disabled" or not action then return text end
    return { text, action, hint }
end

--- [-][+] stepper parts.
function P.stepper(onStep)
    return P.button("-", function() onStep(-1) end, "Less"), P.button("+", function() onStep(1) end, "More")
end

--- Text cut to a width, with "..." when cut.
---@param text string
---@param width number characters
function P.fit(text, width)
    text = tostring(text or "")
    if #text <= width then return text end
    if width <= 3 then return string.sub(text, 1, width) end
    return string.sub(text, 1, width - 3) .. "..."
end

--- Text padded with spaces to a width (cut when longer).
function P.pad(text, width)
    text = P.fit(text, width)
    return text .. string.rep(" ", width - #text)
end

--- Build (once) or re-lay-out the panels. panels = { {id, title, isBar} } in order; content[id] = lines.
--- Panels without lines are hidden (that's how pages share one screen).
---@param parent table Geyser container
---@param panels table
---@param content table
---@return table ui
function P.layoutScreen(parent, panels, content)
    local ui = Pathfinder.screenUI or { panels = {}, inputs = {} }
    Pathfinder.screenUI = ui
    local t = P.theme
    local isOk, charWidth, charHeight = pcall(calcFontSize, t.fontSize, t.fontFamily)
    if not isOk or not tonumber(charHeight) then charWidth, charHeight = math.ceil(t.fontSize * 0.62), math.ceil(t.fontSize * 1.5) end
    local lineHeight = charHeight + 2
    ui.charWidth, ui.lineHeight = charWidth, lineHeight
    if not ui.cover then
        ui.cover = Geyser.Label:new({ name = "PathfinderCover", x = 0, y = 0, width = "100%", height = "100%" }, parent)
        ui.body = Geyser.ScrollBox and Geyser.ScrollBox:new({ name = "PathfinderScroll", x = 0, y = 0, width = "100%", height = "100%" }, ui.cover)
            or ui.cover
    end
    ui.cover:setStyleSheet(P.css("cover"))
    local y = 0
    ui.barBottom = nil
    for _, panel in ipairs(panels) do
        local lines = content[panel.id]
        local widgets = ui.panels[panel.id]
        if not lines or #lines == 0 then
            if widgets then widgets.frame:hide(); if widgets.title then widgets.title:hide() end end
        else
            local rows = #lines
            local height = panel.isBar and (rows * lineHeight + 6) or (rows * lineHeight + lineHeight)
            local x, width = panel.isBar and 0 or "2%", panel.isBar and "100%" or "95%"
            local textY = panel.isBar and 3 or math.floor(lineHeight * 0.6)
            if not panel.isBar and y == ui.barBottom then y = y + math.floor(lineHeight / 2) + 4 end
            if not widgets then
                widgets = {}
                widgets.frame = Geyser.Label:new({ name = "PathfinderPanel_" .. panel.id, x = x, y = y, width = width, height = height }, ui.body)
                widgets.console = Geyser.MiniConsole:new({ name = "PathfinderText_" .. panel.id, x = 8, y = textY, width = "96%",
                    height = rows * lineHeight + 4, color = "black", fontSize = t.fontSize, autoWrap = false }, widgets.frame)
                if not panel.isBar then
                    widgets.title = Geyser.Label:new({ name = "PathfinderTitle_" .. panel.id, x = "4%", y = y - math.floor(lineHeight / 2),
                        width = 10, height = lineHeight }, ui.body)
                end
                ui.panels[panel.id] = widgets
            end
            widgets.textY = textY
            widgets.frame:setStyleSheet(P.css(panel.isBar and "bar" or "panel"))
            widgets.frame:move(x, y); widgets.frame:resize(width, height); widgets.frame:show()
            widgets.console:move(8, textY); widgets.console:resize("96%", rows * lineHeight + 4)
            local background = color_table.uiBg or { 0, 0, 0 }
            pcall(setBackgroundColor, widgets.console.name, background[1], background[2], background[3], 255)
            pcall(setFont, widgets.console.name, t.fontFamily)
            pcall(setFontSize, widgets.console.name, t.fontSize)
            if widgets.title then
                local title = panel.title or ""
                widgets.title:move("4%", y - math.floor(lineHeight / 2))
                widgets.title:resize((#title + 2) * charWidth + 8, lineHeight)
                widgets.title:setStyleSheet(P.css("title"))
                widgets.title:echo("&nbsp;" .. title .. "&nbsp;")
                widgets.title:show()
            end
            clearWindow(widgets.console.name)
            for _, parts in ipairs(lines) do P.line(widgets.console.name, parts) end
            y = y + height + (panel.isBar and 0 or lineHeight)
            if panel.isBar then ui.barBottom = y end
        end
    end
    ui.cover:show()
    return ui
end

--- Put a one-line input box over a panel's line (Mudlet 4.10+). Made once per key, then moved and shown.
---@param panelId string
---@param key string box id (also its text field in Pathfinder.state.form)
---@param row number line in the panel, from 0
---@param column number characters from the left of the line
---@param widthChars number box width in characters
---@param onEnter function|nil called with the text when Enter is pressed
---@return boolean isPlaced
function P.placeInput(panelId, key, row, column, widthChars, onEnter)
    local ui = Pathfinder.screenUI
    local widgets = ui and ui.panels[panelId]
    if not widgets or not Geyser.CommandLine then return false end
    local box = ui.inputs[key]
    local x, y = 8 + column * ui.charWidth, widgets.textY + row * ui.lineHeight
    if not box then
        box = Geyser.CommandLine:new({ name = "PathfinderInput_" .. key, x = x, y = y,
            width = widthChars * ui.charWidth, height = ui.lineHeight }, widgets.frame)
        pcall(function() box:setStyleSheet(P.css("input")) end)
        pcall(function()
            box:setAction(function(text)
                Pathfinder.state.form[key] = text or ""
                pcall(function() box:print(text or "") end)
                if onEnter then onEnter(text or "") else Pathfinder.render() end
            end)
        end)
        ui.inputs[key] = box
    end
    box:move(x, y)
    box:resize(widthChars * ui.charWidth, ui.lineHeight)
    box:show()
    return true
end

--- Hide every input box except the ones named.
---@param keep table set of keys to keep
function P.hideInputs(keep)
    local ui = Pathfinder.screenUI
    for key, box in pairs(ui and ui.inputs or {}) do
        if not keep[key] then box:hide() end
    end
end

--- What is typed in an input box now (getCmdLine), else what was there at the last Enter.
---@param key string
---@return string text
function P.inputText(key)
    local ui = Pathfinder.screenUI
    local box = ui and ui.inputs and ui.inputs[key]
    if box and getCmdLine then
        local isOk, text = pcall(getCmdLine, box.name)
        if isOk and type(text) == "string" then return text end
    end
    return Pathfinder.state.form[key] or ""
end

--- Empty an input box.
---@param key string
function P.clearInput(key)
    Pathfinder.state.form[key] = ""
    local ui = Pathfinder.screenUI
    local box = ui and ui.inputs and ui.inputs[key]
    if box then pcall(function() box:clear() end) end
end
-- [PSEUDO] END PROGRAM
