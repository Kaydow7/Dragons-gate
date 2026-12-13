-- ================================================================
-- Title: helpWindow.lua
-- Purpose: Present contextual help in one or two readable columns.
-- Author: Kc and project contributors
-- Notes: Uses the editor's profile measurements and shared palette.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local widgets = (...).widgets
local helpWindow = { name = "frmDiscordPresenceHelp" }
local topics = {
    {"Expanded", "Check Expanded for party size and a return countdown. Hiding the controls keeps their values and checkmarks."},
    {"Mode", "Follow Game uses Dragon's Gate updates. Custom keeps your applied values until you stop, switch back or disconnect."},
    {"Details and activity", "Describe your character and activity. Exploring, Hunting and Crafting fill the Activity field. Editing a game value selects Custom."},
    {"Session timer", "Use Game Time follows the game's start time. If none is supplied, choose Restart to start a timer on Apply."},
    {"Party size", "Check Show party size and enter Current and Maximum, such as 2 of 5. This only changes your Discord activity."},
    {"Return countdown", "Check Show return countdown and enter minutes. Apply starts the countdown in place of elapsed time. Uncheck it and apply to resume elapsed time."},
    {"Preview and restore", "Open Invite opens the game's Discord invite. Restore Game Values loads the latest values for review. Apply uses them. Cancel discards pending edits."},
    {"Window and text", "Resize the window to reflow the form. Both windows use your Mudlet profile font and size. Scroll when space is limited."},
    {"Discord settings", "Mudlet may show default text or new game updates on Discord after clearing. The preview stays blank. If a field fails to clear, check your profile's Discord settings and Lua API access."},
    {"Stop & Clear", "Stop custom updates and clear the entire form and preview immediately. Hidden fields are cleared too. New game updates leave the form blank. You can also use .discord clear."},
    {"Closing the editor", "Close discards pending edits but leaves applied Custom settings active. Use .discord off to stop updates and close. Restore Game Values and Apply return control to the game."},
    {"Updates", "Use .discord status to see your version and source. Choose .discord update from github or .discord update from <folder>. Finish editing and stop Custom before using .discord update. Checks never install updates automatically."},
}

function helpWindow.new(metrics, callback)
    return widgets.new(helpWindow.name, "Discord Presence Help", true, metrics, callback)
end

function helpWindow.render(v, metrics)
    if not v:begin(metrics) then return end
    local x, w, g = v.x, v.inner, v.gap
    local y = v:text("lblTitle", x, g, w, "Discord Presence Help", "cb") + g
    v:rule("sepTitle", 0, y, w + 2 * x)
    y = v:text("lblStart", x, y + g, w, "Select Custom, edit your activity, then choose Apply.", "c") + g
    v:rule("sepIntro", 0, y, w + 2 * x)
    y = y + g * 2
    local function column(left, top, width, first, last)
        for i = first, last do
            top = v:text("lblHeading" .. i, left, top, width, topics[i][1], "lb")
            top = v:text("lblText" .. i, left, top, width, topics[i][2]) + g * 2
        end
        return top
    end
    if w >= 80 * metrics.cell + 4 * g then
        local half, top = math.floor((w - 4 * g) / 2), y
        y = math.max(column(x, top, half, 1, 5), column(x + half + 4 * g, top, half, 6, #topics))
        v:rule("sepColumns", x + half + 2 * g, top, 1, y - top - g)
    else
        y = column(x, y, w, 1, #topics)
    end
    y = math.max(y, v.height - v.row - 3 * g)
    v:rule("sepFooter", 0, y, w + 2 * x)
    y = y + g
    local backWidth = math.min(w, 16 * metrics.cell + 12)
    local left = w - backWidth - g
    if left < 28 * metrics.cell then
        y = v:text("lblLocal", x, y, w, "No game commands are sent.") + g
    else
        v:text("lblLocal", x, y, left, "No game commands are sent.")
    end
    y = v:button("btnBack", x + w - backWidth, y, backWidth, "Back to Panel", "back")
    v:put("lblEnd", "label", x, y, 1, g, "")
    v:finish()
end
return helpWindow
-- [PSEUDO] END PROGRAM
