-- ================================================================
-- Title: editor.lua
-- Purpose: Exercise the built installer with Mudlet's Geyser classes offline.
-- Author: Kc and project contributors
-- Notes: Run from the project directory with LuaJIT. No network or profile I/O.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local base = arg[1] or os.getenv("MUDLET_LUA") or "/Applications/Mudlet.app/Contents/Resources/mudlet-lua/lua/"
local controls, events, timers, output = {}, {}, {}, {}
local serial, now, writes, invites = 0, 1800000000, 0, 0
local main, help = "frmDiscordPresence", "frmDiscordPresenceHelp"
local font, size, cw, ch = "Menlo", 12, 9, 18
local discord = {details = "", state = "", size = 0, max = 0, start = 0, finish = 0}
local function nextId() serial = serial + 1; return serial end
function registerAnonymousEventHandler(event, callback)
    local id = nextId()
    events[id] = {event, callback}
    return id
end
function killAnonymousEventHandler(id) events[id] = nil end
local function fire(event, ...)
    local callbacks = {}
    for _, record in pairs(events) do
        if record[1] == event then callbacks[#callbacks + 1] = record[2] end
    end
    for _, cb in ipairs(callbacks) do cb(event, ...) end
end
function tempTimer(delay, callback)
    local id = nextId()
    timers[id] = {delay, callback}
    return id
end
function killTimer(id) timers[id] = nil end
local function run(delay)
    for id, t in pairs(timers) do
        if t[1] == delay then timers[id] = nil; t[2](); return end
    end
    error("No pending timer with delay " .. delay)
end
os.time = function() return now end
function send() error("Game command attempted") end
function openUrl(url) assert(url == "https://discord.gg/example"); invites = invites + 1 end
function getDiscordDetail() return discord.details end
function getDiscordState() return discord.state end
function getDiscordParty() return discord.size, discord.max end
function getDiscordTimeStamps() return discord.start, discord.finish end
function setDiscordDetail(a) writes = writes + 1; discord.details = a; return true end
function setDiscordState(a) writes = writes + 1; discord.state = a; return true end
function setDiscordParty(a, b) writes = writes + 1; discord.size, discord.max = a, b; return true end
function setDiscordElapsedStartTime(a) writes = writes + 1; discord.start, discord.finish = a, 0; return true end
function setDiscordRemainingEndTime(a) writes = writes + 1; discord.start, discord.finish = 0, a; return true end

-- [PSEUDO] Supply only the native primitives used by the installed Geyser Lua classes.
local function noop() return true end
local function create(kind, parent, name, x, y, w, h)
    assert(not controls[name], "Duplicate widget " .. name)
    controls[name] = {kind = kind, parent = parent, x = x, y = y, w = w, h = h, value = ""}
    return true
end
function createLabel(...) return create("label", ...) end
function createTextEdit(...) return create("textedit", ...) end
function createScrollBox(...) return create("scrollbox", ...) end
function openUserWindow(name) return create("userwindow", "main", name, 0, 0, 500, 500) end
function windowType(name) return controls[name] and controls[name].kind end
function windowVisible(name) return controls[name] and not controls[name].hidden end
function hideWindow(name) if controls[name] then controls[name].hidden = true end end
function showWindow(name) if controls[name] then controls[name].hidden = false end end
function moveWindow(name, x, y)
    if controls[name] then controls[name].x, controls[name].y = x, y end
end
function resizeWindow(name, w, h)
    if controls[name] then controls[name].w, controls[name].h = w, h end
end
function getMainWindowSize() return 1600, 1000 end
function getUserWindowSize(name) return controls[name].w, controls[name].h end
function getFont(name) if name == "main" then return font end; return controls[name].font end
function getFontSize(name) assert(name == "main"); return size end
function calcFontSize(name) assert(name == "main"); return cw, ch end
function setFont(name, f) controls[name].font = f; return true end
function setFontSize(name, value) controls[name].size = value; return true end
setTextEditFont, setTextEditFontSize = setFont, setFontSize
function setTextEditText(name, value)
    local c = controls[name]
    c.value, c.edits = value, (c.edits or 0) + 1
end
function getTextEditText(name) return controls[name].value end
function setTextEditTabMovesFocus(name, value) controls[name].tab = value end
function setLabelClickCallback(name, cb) controls[name].click = cb end
function setLabelStyleSheet(name, css) controls[name].css = css end
setTextEditStyleSheet, setUserWindowStyleSheet = setLabelStyleSheet, setLabelStyleSheet
function echo(name, text)
    if text then controls[name].html = text else output[#output + 1] = name end
end
function deleteLabel(name) controls[name] = nil; return true end
deleteScrollBox, deleteTextEdit, deleteMiniConsole = deleteLabel, deleteLabel, deleteLabel
setUserWindowTitle, disableScrollBar = noop, noop
function setLabelAccessibleName(name, label) controls[name].accessibleName = label; return true end
setBackgroundColor, setFgColor, setBgColor, setMiniConsoleFontSize = noop, noop, noop, setFontSize
debugc, printError = error, error
color_table = {black = {0,0,0}, white = {255,255,255}}
mudlet = {nameTakenByOtherKind = function() end, elementCreated = noop}
dofile(base .. "TableUtils.lua")
for _, class in ipairs({"Geyser", "Util", "Color", "SetConstraints", "Container", "Window",
    "Label", "MiniConsole", "ScrollBox", "UserWindow", "TextEdit"}) do
    dofile(base .. "geyser/Geyser" .. class .. ".lua")
end

local file = assert(io.open("discord-presence.xml"))
local xml = file:read("*a")
file:close()
local loadPackage = assert(loadstring(assert(xml:match("<script><!%[CDATA%[(.-)%]%]></script>"))))
local alias = assert(loadstring(assert(xml:match("<Alias .-<script>(.-)</script>"))))
local function command(action)
    matches = {".discord", action}
    alias()
    matches = nil
end
local function control(key, root)
    return assert(controls[(root or main) .. "." .. key], key .. " missing. " .. tostring(output[#output]))
end
local function click(key, root)
    local c = control(key, root)
    assert(not c.hidden, key .. " is hidden")
    c.click()
end
local function resize(root, width, height)
    resizeWindow(root, width, height)
    Geyser.parentWindows[root .. ".scrContent"]:reposition()
    fire("sysUserWindowResizeEvent", width, height, root)
    assert(controls[root].w == width and controls[root].h == height, "Window forced back to fixed size")
    assert(control("scrContent", root).w == width and control("scrContent", root).h == height)
end
local layouts = 0
local function checkLayout(root)
    local visible = {}
    if root == main then
        local stop, game = control("btnStopClear"), control("lblGame")
        assert(stop.accessibleName == "■ Stop & Clear" and stop.w >= 14 * cw + 8)
        assert(stop.css:find("border:2px solid", 1, true))
        if controls[root].w == 320 then assert(stop.y >= game.y + game.h) end
        if controls[root].w >= 1440 then assert(stop.y == game.y and stop.x > game.x) end
    end
    for id, c in pairs(controls) do
        if c.parent == root .. ".scrContent" and not c.hidden then
            assert(c.x >= 0 and c.y >= 0 and c.w > 0 and c.h > 0, id)
            assert(c.font == font and c.css:find("font-size:" .. size .. "pt", 1, true) or
                c.css:find("border:0;", 1, true) and id:find("%.sep"), "Wrong style for " .. id)
            if c.kind == "textedit" then assert(c.tab and c.size == size, id) end
            if c.w > 1 and c.h > 1 then
                if root == main and id:find("%.txt") then assert(c.h >= ch + 12, id) end
                if controls[root].w >= 34 * cw + 40 then assert(c.x + c.w <= controls[root].w, id) end
                for other, r in pairs(visible) do
                    assert(c.x >= r.x + r.w or r.x >= c.x + c.w or c.y >= r.y + r.h or r.y >= c.y + c.h,
                        id .. " overlaps " .. other)
                end
                visible[id] = c
            end
        end
    end
    layouts = layouts + 1
end

-- [PSEUDO] Test the exact XML, including simultaneous profile and geometry changes.
loadPackage()
run(3)
assert(writes == 0 and not next(controls) and not next(timers))
command()
assert(control("chkExpanded").html:find("☐ Expanded", 1, true))
assert(not controls[main .. ".txtMinutes"])
click("btnApply")
assert(writes == 0)
gmcp = {External = {Discord = {Info = {applicationid = "12345",
    inviteurl = "https://discord.gg/example"}, Status = {game = "Dragon's Gate",
    details = "", state = "", starttime = 0, largeimage = {"dragons-gate-icon"}}}}}
fire("gmcp.External.Discord.Info")
fire("gmcp.External.Discord.Status")
click("radCustom")
control("txtDetails").value = "Playing as Example <test> & friends"
click("btnExploring")
assert(control("outLine2").html:find("&lt;test&gt;", 1, true))
click("chkExpanded")
click("chkParty")
control("txtCurrent").value, control("txtMaximum").value = "2", "5"
click("chkCountdown")
control("txtMinutes").value = "18"
click("chkExpanded")
assert(control("txtMinutes").hidden)
click("chkExpanded")
assert(control("txtMinutes").value == "18")
click("mnuHelp")
assert(control("lblHeading10", help).html:find("Stop &amp; Clear", 1, true))
assert(control("lblHeading11", help).html:find("Closing the editor", 1, true))
local edits = control("txtDetails").edits
local profiles = {{"Menlo", 12, 9, 18}, {"Consolas", 16, 12, 24},
    {"Ubuntu Mono", 22, 16, 34}, {"Monaco", 9, 7, 14}}
local dimensions = {{320,230}, {460,640}, {700,800}, {920,560}, {1440,920}, {1900,1200}}
for _, profile in ipairs(profiles) do
    font, size, cw, ch = unpack(profile)
    run(0.35)
    assert(control("txtActivity").font == font and control("lblTitle", help).font == font)
    for _, dims in ipairs(dimensions) do
        resize(main, unpack(dims))
        resize(help, unpack(dims))
        checkLayout(main)
        checkLayout(help)
        click("chkExpanded")
        checkLayout(main)
        assert(control("chkParty").hidden and control("txtMinutes").hidden)
        click("chkExpanded")
        assert(control("txtMinutes").value == "18" and not control("txtMinutes").hidden)
        if dims[1] == 320 then
            assert(control("chkParty").y > control("btnRestart").y)
            assert(control("lblHeading6", help).y > control("lblHeading5", help).y)
            assert(control("btnApply").y > dims[2], "Expected vertical scrolling")
        elseif dims[1] == 1900 then
            assert(control("chkParty").x > control("txtDetails").x + control("txtDetails").w)
            assert(control("lblHeading6", help).x > control("lblHeading5", help).x)
        end
    end
end
assert(control("txtDetails").edits == edits and control("txtMinutes").value == "18")
assert(writes == 0 and invites == 0)
click("btnBack", help)
click("btnInvite")
assert(invites == 1)
control("txtCurrent").value = "8"
click("btnApply")
assert(writes == 0)
control("txtCurrent").value = "2"
click("btnApply")
assert(discord.state == "Exploring" and discord.size == 2 and discord.max == 5)
local deadline = now + 18 * 60
assert(discord.finish == deadline)
now = now + 40
control("txtActivity").value = "Unapplied"
discord.state = "Game update"
gmcp.External.Discord.Status = {state = "Game update"}
fire("gmcp.External.Discord.Status")
run(0)
assert(discord.state == "Exploring" and discord.finish == deadline)
assert(control("txtActivity").value == "Unapplied")
click("btnCancel")
assert(control("txtActivity").value == "Exploring")
click("btnRestore")
assert(control("txtActivity").value == "Game update" and discord.state == "Exploring")
click("btnApply")
assert(discord.state == "Game update" and discord.finish == 0 and discord.max == 0)
click("btnRestart")
click("btnApply")
assert(discord.start == now)
local reader = getDiscordDetail
getDiscordDetail = function() return nil, "disabled" end
click("btnCrafting")
local beforeDenial = writes
click("btnApply")
assert(writes == beforeDenial and control("lblStatus").html:find("Discord unavailable", 1, true))
getDiscordDetail = reader
click("btnCancel")
local original = setDiscordState
setDiscordState = function() return nil, "declined" end
control("txtDetails").value = "New details"
click("btnCrafting")
click("btnApply")
assert(discord.details == "" and discord.state == "Game update", "Rollback failed")
setDiscordState = original
click("btnCancel")
click("mnuClose")
assert(not next(timers))
discord.state = "New game state"
gmcp.External.Discord.Status = {state = discord.state}
fire("gmcp.External.Discord.Status")
run(0)
assert(discord.state == "Game update" and not next(timers))
command()
assert(control("txtActivity").value == "Game update")
gmcp.External.Discord.Info = {inviteurl = "https://discord.gg.evil.invalid/fake"}
fire("gmcp.External.Discord.Info")
click("btnInvite")
assert(invites == 1)
command("off")
assert(not next(timers))
local beforeStop = writes
fire("gmcp.External.Discord.Status")
assert(not next(timers) and beforeStop == writes)

-- [PSEUDO] Stop during a queued reapply, with a hidden countdown and an unsaved edit.
local function checkCleared()
    for _, id in ipairs({"txtDetails", "txtActivity", "txtCurrent", "txtMaximum", "txtMinutes"}) do
        assert(control(id).value == "", id .. " retained old text")
    end
    for id, c in pairs(controls) do
        if id:match("%.outLine%d+$") then assert(c.hidden and c.html == "", id .. " retained preview") end
    end
    assert(not control("lblGame").html:find("Dragon", 1, true))
    assert(not control("lblClock").html:find("timer:", 1, true))
    assert(control("radGame").html:find("○ Follow Game", 1, true))
    assert(control("radCustom").html:find("○ Custom", 1, true))
    if not control("chkParty").hidden then
        assert(control("chkParty").html:find("☐ Show party size", 1, true))
        assert(control("chkCountdown").html:find("☐ Show return countdown", 1, true))
    end
    assert(control("btnApply").accessibleName == "Apply (disabled)")
    assert(control("btnCancel").accessibleName == "Cancel (disabled)")
    assert(control("sepBottom").y - control("sepPreview").y >= 4 * ch)
    for _, t in pairs(timers) do assert(t[1] ~= 0, "Override reapply still pending") end
end
command()
control("txtDetails").value = "Playing as Example"
click("btnHunting")
click("chkParty")
click("chkCountdown")
control("txtCurrent").value, control("txtMaximum").value, control("txtMinutes").value = "2", "6", "8"
click("btnApply")
assert(discord.size == 2 and discord.finish == now + 480 and not control("outLine5").hidden)
click("chkExpanded")
control("txtDetails").value = "Unapplied draft"
gmcp.External.Discord.Status = {state = "Game packet", starttime = now - 500}
fire("gmcp.External.Discord.Status")
local queued
for _, t in pairs(timers) do if t[1] == 0 then queued = t[2] end end
assert(queued)
click("btnStopClear")
assert(windowVisible(main) and control("txtMinutes").hidden)
assert(control("lblStatus").html:find("Stopped and cleared", 1, true))
assert(discord.details == "" and discord.state == "" and discord.size == 0 and discord.max == 0)
assert(discord.start == 0 and discord.finish == 0)
checkCleared()
local afterClear = writes
queued()
gmcp.External.Discord.Status = {details = "Latest game details"}
fire("gmcp.External.Discord.Status")
fire("gmcp.External.Discord.Info")
now = now + 20
run(0.35)
click("btnApply")
click("btnCancel")
command("close")
assert(not next(timers))
command()
checkCleared()
assert(control("txtMinutes").hidden and afterClear == writes)
for _, profile in ipairs(profiles) do
    font, size, cw, ch = unpack(profile)
    run(0.35)
    for _, dims in ipairs(dimensions) do
        resize(main, unpack(dims))
        for i = 1, 2 do
            checkLayout(main)
            checkCleared()
            click("chkExpanded")
        end
    end
end
assert(afterClear == writes)
click("chkExpanded")
click("btnRestore")
assert(control("txtDetails").value == "Latest game details" and control("txtActivity").value == "Game packet")
assert(control("btnApply").accessibleName == "Apply" and afterClear == writes)
click("btnCancel")
checkCleared()
click("btnExploring")
click("btnApply")
assert(discord.state == "Exploring" and discord.start == 0, "Restored a timer without a request")
click("btnGameTime")
click("btnApply")
assert(discord.start == now - 520)
click("btnStopClear")
assert(not control("txtMinutes").hidden and discord.start == 0)
checkCleared()

-- [PSEUDO] A denied field must not undo successful clears or keep an override alive.
click("btnRestore")
click("btnApply")
assert(discord.state == "Game packet" and discord.start > 0)
setDiscordState = function() return nil, "disabled" end
click("btnStopClear")
checkCleared()
assert(discord.details == "" and discord.state == "Game packet" and discord.start == 0)
assert(control("lblStatus").html:find("could not clear activity", 1, true))
setDiscordState = original
command("clear")
assert(discord.state == "" and control("lblStatus").html:find("Stopped and cleared", 1, true))
click("btnCrafting")
click("btnApply")
command("close")
fire("gmcp.External.Discord.Status")
command("clear")
assert(not next(timers) and not windowVisible(main) and discord.state == "")
command()
checkCleared()
local clearDetail = setDiscordDetail
setDiscordDetail = nil
command("clear")
checkCleared()
assert(control("lblStatus").html:find("could not clear details", 1, true))
setDiscordDetail = clearDetail
command("clear")
control("txtActivity").value = "Just typed"
click("btnApply")
assert(discord.state == "Just typed" and discord.start == 0)
click("btnStopClear")
fire("sysDisconnectionEvent")
command()
checkCleared()
gmcp.External.Discord.Status = {game = "Dragon's Gate", details = "Reconnected", state = "Back"}
fire("gmcp.External.Discord.Status")
checkCleared()
click("radGame")
click("btnApply")
assert(discord.details == "Reconnected" and discord.state == "Back")
fire("sysDisconnectionEvent")
assert(not next(timers))
loadPackage()
command("help")
click("btnBack", help)
fire("sysUninstallPackage", "discord-presence")
assert(not next(events) and not next(timers) and not next(controls))
local testHome = os.getenv("DISCORD_TEST_HOME")
if testHome then
    -- [PSEUDO] Render a real update offer, then verify guardrails through the UI.
    function getMudletHomeDir() return testHome end
    yajl = {to_value = function() return {updateSource = testHome .. "/discord-presence-update"} end}
    local config = assert(io.open(testHome .. "/discord-presence-data/settings.json", "w"))
    config:write("{}")
    config:close()
    function getPackages() return {"discord-presence"} end
    function getModules() return {} end
    local removals = 0
    function uninstallPackage() removals = removals + 1; return false, "busy" end
    local previous = xml:match("<script><!%[CDATA%[(.-)%]%]></script>")
    previous = previous:gsub('modules.version = "[%d.]+"', 'modules.version = "0.9.9"', 1)
    assert(loadstring(previous))()
    run(3)
    command()
    assert(control("btnUpdate").html:find("[Update to ", 1, true))
    resize(main, 320, 230)
    checkLayout(main)
    resize(main, 1440, 920)
    checkLayout(main)
    control("txtActivity").value = "Pending"
    click("btnUpdate")
    assert(output[#output]:find("cancel your edits", 1, true))
    click("btnApply")
    command("update")
    assert(output[#output]:find("stop custom", 1, true))
    click("btnStopClear")
    click("btnUpdate")
    assert(removals == 0)
    run(0.1)
    assert(removals == 1 and output[#output]:find("Could not remove", 1, true))
    fire("sysUninstallPackage", "discord-presence")
    assert(not next(events) and not next(timers) and not next(controls))
    os.remove(testHome .. "/discord-presence-data/settings.json")
end
print("PASS: " .. layouts .. " layouts, Stop & Clear, drafts, GMCP, Discord, validation, rollback, reload and cleanup")
-- [PSEUDO] END PROGRAM
