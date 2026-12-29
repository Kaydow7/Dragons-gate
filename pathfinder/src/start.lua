-- ================================================================
-- Title: src/start.lua (Pathfinder)
-- Purpose: Start-up: load settings and shortcuts, register the event handlers once, say hello.
-- Author: Kaydow7
-- Notes: Loads last. Re-running it (a profile reload or "pfdev reload") replaces the old handlers.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = Pathfinder._p

--- Remove every handler Pathfinder registered.
local function unregisterHandlers()
    for _, handlerId in pairs(Pathfinder.state.handlerIds or {}) do killAnonymousEventHandler(handlerId) end
    Pathfinder.state.handlerIds = {}
end

--- Register the handlers (old ones are removed first).
function Pathfinder.start()
    unregisterHandlers()
    Pathfinder.state.handlerIds = {
        roomInfo = registerAnonymousEventHandler("gmcp.Room.Info", function() P.onRoomInfo() end),
        wrongDir = registerAnonymousEventHandler("gmcp.Room.WrongDir", function() P.onWrongDirection() end),
        sent = registerAnonymousEventHandler("sysDataSendRequest", function(_, command) P.onCommandSent(command) end),
        uninstall = registerAnonymousEventHandler("sysUninstallPackage", function(_, packageName)
            if packageName == Pathfinder.packageName then Pathfinder.shutdown() end
        end),
    }
end

--- Stop everything: the walk, the window, the handlers (uninstall).
function Pathfinder.shutdown()
    if Pathfinder.state.walk then Pathfinder.stopWalk("Pathfinder was switched off") end
    Pathfinder.hideWindow()
    unregisterHandlers()
end

P.loadSettings()
P.applyTheme("classic")
P.loadShortcuts()
Pathfinder.start()
-- [PSEUDO] Where you are now, if the game already told us
if gmcp and gmcp.Room and type(gmcp.Room.Info) == "table" and not Pathfinder.state.walk then P.onRoomInfo() end
P.say(string.format("%s loaded: %d shortcuts, %s. Type /walk help, or /walk gui for the window.", Pathfinder.version,
    #Pathfinder.state.shortcuts, Pathfinder.config.isLive and "LIVE" or "dry-run"))
if type(DGMapper) == "table" then
    P.say("DGMapper is installed here too. Pathfinder answers only /walk; if your DGMapper also has /walk, keep one of them.")
end
-- [PSEUDO] END PROGRAM
