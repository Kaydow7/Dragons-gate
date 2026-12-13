-- ================================================================
-- Title: main.lua
-- Purpose: Start one Discord Presence editor and release all owned resources.
-- Author: Kc and project contributors
-- Notes: Updates are announced on load. Only an explicit request installs one.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local modules = ...
MudletProject = MudletProject or {}
local previous = MudletProject.discordPresence
if previous and previous.shutdown then previous.shutdown() end

local app = modules.controller.new()
local handlers, dispose = {}, app.shutdown
app.version = modules.version
MudletProject.discordPresence = app
local updater = modules.update.new(app.setAvailableVersion)
app.setUpdateSource = updater.setSource
local command, action = app.handleCommand, app.action

function app.handleCommand(input)
    if updater.command(input) then return end
    local option = (input or ""):lower():match("^%s*(.-)%s*$")
    if option == "" or option == "show" or option == "help" then updater.notice(option == "help") end
    command(input)
end

function app.action(choice)
    if choice == "update" then updater.install(false); return end
    if choice == "help" then updater.notice(true) end
    action(choice)
end

local function listen(event, callback)
    handlers[#handlers + 1] = registerAnonymousEventHandler(event, callback)
end

function app.shutdown()
    updater.shutdown()
    for _, id in ipairs(handlers) do killAnonymousEventHandler(id) end
    handlers = {}
    dispose()
    if MudletProject.discordPresence == app then MudletProject.discordPresence = nil end
end

listen("gmcp.External.Discord.Info", app.updated)
listen("gmcp.External.Discord.Status", app.updated)
listen("sysUserWindowResizeEvent", app.resized)
listen("sysDisconnectionEvent", app.disconnect)
listen("sysConnectionEvent", function() updater.schedule(5) end)
listen("sysUninstallPackage", function(_, name)
    if name == modules.packageName then app.shutdown() end
end)
listen("sysExitEvent", app.shutdown)
updater.schedule(3)
echo("[Discord Presence] " .. app.version .. " loaded. Use .discord to open.\n")
-- [PSEUDO] END PROGRAM
