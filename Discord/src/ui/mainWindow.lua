-- ================================================================
-- Title: mainWindow.lua
-- Purpose: Arrange the Discord Presence editor and collect draft text.
-- Author: Kc and project contributors
-- Notes: Expanded controls share the same draft in either column layout.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local widgets = (...).widgets
local mainWindow = { name = "frmDiscordPresence" }
local fields = {
    txtDetails = "details", txtActivity = "activity", txtCurrent = "partySize",
    txtMaximum = "partyMax", txtMinutes = "minutes",
}

function mainWindow.new(metrics, callback)
    return widgets.new(mainWindow.name, "Discord Presence", false, metrics, callback)
end

function mainWindow.read(view)
    local values = {}
    for id, key in pairs(fields) do
        local item = view.controls[id]
        if item and not item.isHidden then values[key] = item.object:getText() or "" end
    end
    return values
end

--- Erase retained text even if Expanded is collapsed or the window is closed.
---@param view table Existing editor widgets.
function mainWindow.clear(view)
    for id, item in pairs(view.controls) do
        if fields[id] then
            if item.object:getText() ~= "" then item.object:setText("") end
        elseif (id:match("^outLine%d+$") or id == "lblGame" or id == "lblClock") and item.markup then
            item.object:clear()
            item.markup = nil
        end
    end
end

local function check(isChecked, caption)
    return (isChecked and "☑ " or "☐ ") .. caption
end

local function basic(v, x, y, w, data)
    local d, g = data.draft, v.gap
    y = v:text("lblDetails", x, y, w, "Details")
    y = v:field("txtDetails", x, y, w, d.details) + g
    y = v:text("lblActivity", x, y, w, "Activity")
    y = v:field("txtActivity", x, y, w, d.activity) + g
    y = v:buttons(x, y, w, {
        {"btnExploring", "Exploring", "exploring"}, {"btnHunting", "Hunting", "hunting"},
        {"btnCrafting", "Crafting", "crafting"},
    }) + g
    y = v:text("lblClock", x, y, w, data.clock)
    return v:buttons(x, y, w, {
        {"btnGameTime", "Use Game Time", "gameTime"}, {"btnRestart", "Restart", "restart"},
    })
end

local function expanded(v, x, y, w, d)
    local g, half = v.gap, math.floor((w - v.gap) / 2)
    y = v:button("chkParty", x, y, w, check(d.isPartyEnabled, "Show party size"), "party", true)
    local endLabel = v:text("lblCurrent", x, y, half, "Current")
    y = math.max(endLabel, v:text("lblMaximum", x + half + g, y, half, "Maximum"))
    v:field("txtCurrent", x, y, half, d.partySize)
    y = v:field("txtMaximum", x + half + g, y, half, d.partyMax) + g
    y = v:button("chkCountdown", x, y, w, check(d.isCountdownEnabled, "Show return countdown"),
        "countdown", true)
    y = v:text("lblMinutes", x, y, w, "Return in (minutes)")
    y = v:field("txtMinutes", x, y, w, d.minutes) + g
    return v:text("lblReplaces", x, y, w, "Replaces elapsed time")
end

function mainWindow.render(v, metrics, data, availableVersion)
    if not v:begin(metrics) then return end
    local x, y, w, g, c = v.x, v.gap, v.inner, v.gap, metrics.cell
    local d, isGame = data.draft, data.draft.mode == "game"
    if availableVersion then
        y = v:button("btnUpdate", x, y, w, "[Update to " .. availableVersion .. "]",
            "update", true, "update") + g
    else
        y = v:text("lblTitle", x, y, w, "Discord Presence", "cb") + g
    end
    v:rule("sepTitle", 0, y, w + x * 2)
    y = y + 1
    local menuWidth = math.floor(w * 0.25)
    v:button("mnuClose", x, y, menuWidth, "Close", "close", true)
    v:button("mnuHelp", x + menuWidth, y, menuWidth, "Help", "help", true)
    local toggleWidth = math.min(math.floor(w / 2), c * 12 + 8)
    y = v:button("chkExpanded", x + w - toggleWidth, y, toggleWidth,
        check(data.isExpanded, "Expanded"), "expanded", true)
    v:rule("sepMenu", 0, y, w + x * 2)
    -- [PSEUDO] Give the stop action its own row when the profile font needs it.
    local stopWidth, gameTop = 16 * c + 16, y + g
    local stacked = w < stopWidth + g + 21 * c
    local gameBottom = v:text("lblGame", x, gameTop, stacked and w or w - stopWidth - g,
        "Game: " .. data.gameName)
    local stopBottom = v:button("btnStopClear", stacked and x or x + w - stopWidth,
        stacked and gameBottom + g or gameTop, stacked and w or stopWidth,
        "■ Stop & Clear", "stopClear", false, "stop")
    y = math.max(gameBottom, stopBottom) + g
    local first = math.floor(w * 0.56)
    v:button("radGame", x, y, first, (isGame and "● " or "○ ") .. "Follow Game", "follow", true)
    y = v:button("radCustom", x + first, y, w - first,
        (d.mode == "custom" and "● " or "○ ") .. "Custom", "custom", true) + g

    -- [PSEUDO] Both columns must fit their actual labels at the current font size.
    if data.isExpanded and w >= 72 * c + 4 * g then
        local left = math.floor((w - 4 * g) * 0.54)
        local top = y
        y = math.max(basic(v, x, top, left, data),
            expanded(v, x + left + 4 * g, top, w - left - 4 * g, d))
        v:rule("sepExpanded", x + left + 2 * g, top, 1, y - top)
    else
        y = basic(v, x, y, w, data)
        if data.isExpanded then
            v:rule("sepExpanded", x, y + g, w)
            y = expanded(v, x, y + 2 * g, w, d)
        end
    end

    y = y + 2 * g
    local invite = math.floor((w - g) * 0.37)
    if w < 36 * c + 24 then
        y = v:button("btnInvite", x, y, w, "Open Invite", "invite") + g
        y = v:button("btnRestore", x, y, w, "Restore Game Values", "restore")
    else
        v:button("btnInvite", x, y, invite, "Open Invite", "invite")
        y = v:button("btnRestore", x + invite + g, y, w - invite - g, "Restore Game Values", "restore")
    end
    -- [PSEUDO] Leave room for every wrapped preview line, even at large print sizes.
    local top = y + 2 * g
    y = v:text("lblPreview", x + g, top + g, w - 2 * g, "Activity preview", "lb")
    v:rule("sepPreview", x, y, w)
    y = y + g
    for i, line in ipairs(data.preview) do
        y = v:text("outLine" .. i, x + g, y, w - 2 * g, line)
    end
    if #data.preview == 0 then y = y + 4 * (v.line + 2) end
    y = y + g
    v:rule("sepTop", x, top, w)
    v:rule("sepLeft", x, top, 1, y - top)
    v:rule("sepRight", x + w - 1, top, 1, y - top)
    v:rule("sepBottom", x, y, w)
    y = y + 2 * g
    local actions = math.min(w, 18 * c + 2 * g)
    local statusWidth = w - actions - g
    if statusWidth < 22 * c or #data.message * c + 6 > statusWidth then
        y = v:text("lblStatus", x, y, w, data.message) + g
    else
        v:text("lblStatus", x, y + math.floor(g / 2), statusWidth, data.message)
    end
    y = math.max(y, v.height - v.row - 2 * g)
    y = v:buttons(x + w - actions, y, actions, {
        {"btnCancel", "Cancel", "cancel"}, {"btnApply", "Apply", "apply"},
    }, d.mode == "cleared")
    v:put("lblEnd", "label", x, y, 1, g, "")
    v:finish()
end
return mainWindow
-- [PSEUDO] END PROGRAM
