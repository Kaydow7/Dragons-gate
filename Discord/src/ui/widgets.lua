-- ================================================================
-- Title: widgets.lua
-- Purpose: Reflow Geyser controls in a scrollable, resizable UserWindow.
-- Author: Kc and project contributors
-- Notes: Reuse native editors so geometry changes preserve focus and selection.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local theme = (...).theme
local widgets = {}
local view = {}
view.__index = view

local function escape(input)
    return (input:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

--- Wrap user text at word boundaries and split long words only between UTF-8 characters.
local function wrapped(input, columns)
    local lines, current, count = {}, "", 0
    local function flush()
        lines[#lines + 1] = escape(current)
        current, count = "", 0
    end
    for word in input:gmatch("%S+") do
        local _, length = word:gsub("[^\128-\191]", "")
        if count > 0 and count + length + 1 > columns then flush() end
        if count > 0 then current, count = current .. " ", count + 1 end
        for char in word:gmatch("[^\128-\191][\128-\191]*") do
            if count == columns then flush() end
            current, count = current .. char, count + 1
        end
    end
    flush()
    return table.concat(lines, "<br>"), #lines
end

function widgets.new(name, title, isHelp, metrics, onAction)
    local screenW, screenH = getMainWindowSize()
    local width = math.min(math.floor(screenW * 0.92), metrics.cell * (isHelp and 104 or 58))
    local height = math.min(math.floor(screenH * 0.90), metrics.line * (isHelp and 32 or 38))
    local self = setmetatable({name = name, controls = {}, onAction = onAction}, view)
    self.window = assert(Geyser.UserWindow:new({
        name = name, titleText = title, x = isHelp and 64 or 32, y = isHelp and 64 or 32,
        width = width, height = height, font = metrics.font, fontSize = metrics.fontSize,
        dockPosition = "floating", docked = false, autoDock = true, restoreLayout = false,
    }))
    local ok, box = pcall(Geyser.ScrollBox.new, Geyser.ScrollBox,
        {name = name .. ".scrContent", x = 0, y = 0, width = "100%", height = "100%"}, self.window)
    if not ok or not box then
        self.window:delete()
        error("Could not create the scrolling area for " .. title)
    end
    self.box = box
    return self
end

function view:begin(metrics)
    local w, h = getUserWindowSize(self.name)
    if not w or w <= 0 or not h or h <= 0 then return false end
    if not self.metrics or self.metrics.key ~= metrics.key then
        self.styles = theme.styles(metrics)
        self.window:setStyleSheet(self.styles.window)
        self.window:setFont(metrics.font)
        self.window:setFontSize(metrics.fontSize)
    end
    self.metrics, self.width, self.height = metrics, w, h
    self.x, self.gap, self.line = metrics.pad, metrics.gap, metrics.line
    self.row = metrics.line + math.max(16, 2 * self.gap)
    -- [PSEUDO] Leave room for the scroll bar. At extreme widths preserve legibility
    -- and let the viewport scroll across the smallest usable single column.
    self.inner = math.max(27 * metrics.cell + 8, w - 2 * self.x - math.max(18, metrics.line))
    self.placed = {}
    return true
end

--- Place a named widget once, then only update changed attributes.
function view:put(id, role, x, y, w, h, markup, format, action)
    local item, m = self.controls[id], self.metrics
    x, y, w, h = math.floor(x), math.floor(y), math.floor(w), math.floor(h)
    if not item then
        local class = role == "input" and Geyser.TextEdit or Geyser.Label
        local control = assert(class:new({name = self.name .. "." .. id, x = x, y = y,
            width = w, height = h, font = m.font, fontSize = m.fontSize}, self.box))
        item = {object = control, role = role, x = x, y = y, w = w, h = h}
        self.controls[id] = item
        if role == "input" then
            control:setTabMovesFocus(true)
        elseif action then
            control:setClickCallback(function() self.onAction(action) end)
        end
    end
    self.placed[id] = true
    local control = item.object
    if item.x ~= x or item.y ~= y then control:move(x, y) end
    if item.w ~= w or item.h ~= h then control:resize(w, h) end
    item.x, item.y, item.w, item.h = x, y, w, h
    if item.isHidden then control:show(); item.isHidden = false end
    if item.key ~= m.key or item.role ~= role then
        control:setStyleSheet(self.styles[role])
        control:setFont(m.font)
        control:setFontSize(m.fontSize)
        item.key, item.role, item.markup = m.key, role, nil
    end
    if role ~= "input" and (item.markup ~= markup or item.format ~= format) then
        local color = role == "disabled" and m.disabled or role == "update" and m.update or m.foreground
        control:echo(markup or "", color, (format or "l") .. m.fontSize)
        if action and control.setAccessibleName then
            local name = markup:gsub("&amp;", "&")
            control:setAccessibleName(name .. (role == "disabled" and " (disabled)" or ""))
        end
        item.markup, item.format = markup, format
    end
    return control
end

function view:finish()
    for id, item in pairs(self.controls) do
        if not self.placed[id] and not item.isHidden then
            item.object:hide()
            item.object:move(0, 0)
            item.object:resize(1, 1)
            item.x, item.y, item.w, item.h, item.isHidden = 0, 0, 1, 1, true
        end
    end
end

function view:text(id, x, y, w, text, format)
    local cols = math.max(1, math.floor((w - 4) / self.metrics.cell))
    local markup, lines = wrapped(text, cols)
    local height = lines * (self.line + 2) + 4
    self:put(id, "label", x, y, w, height, markup, format)
    return y + height
end

function view:field(id, x, y, w, value)
    local field = self:put(id, "input", x, y, w, self.row)
    -- [PSEUDO] Never reset the cursor when the displayed text is already current.
    if field:getText() ~= value then field:setText(value) end
    return y + self.row
end

function view:button(id, x, y, w, text, action, isFlat, role)
    self:put(id, role or (isFlat and "menu" or "button"), x, y, w, self.row,
        escape(text), role == "update" and "cb" or isFlat and "l" or (role == "stop" and "cb" or "c"), action)
    return y + self.row
end

--- Equal-width buttons collapse to a vertical list when the widest label needs it.
function view:buttons(x, y, w, buttons, isDisabled)
    local widest, gap = 0, self.gap
    local cell = math.floor((w - gap * (#buttons - 1)) / #buttons)
    for _, spec in ipairs(buttons) do widest = math.max(widest, #spec[2]) end
    local stack = cell < widest * self.metrics.cell + 12
    for i, spec in ipairs(buttons) do
        self:button(spec[1], stack and x or x + (i - 1) * (cell + gap), y,
            stack and w or cell, spec[2], spec[3], false, isDisabled and "disabled" or nil)
        if stack and i < #buttons then y = y + self.row + gap end
    end
    return y + self.row
end

function view:rule(id, x, y, w, h)
    self:put(id, "rule", x, y, w, h or 1, "")
end

function view:close()
    self.window:hide()
end

function view:destroy()
    self.window:delete()
end
return widgets
-- [PSEUDO] END PROGRAM
