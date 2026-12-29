-- ================================================================
-- Title: start.lua (DGSell)
-- Purpose: Start-up: the line listener and event handlers, then load the data files.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 4383-4424.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

--- Register the one line listener once (re-running replaces it).
function DGSell.start()
    for key, triggerId in pairs(DGSell.state.triggerIds) do
        killTrigger(triggerId)
        DGSell.state.triggerIds[key] = nil
    end
    DGSell.state.triggerIds.lines = tempRegexTrigger("^", function() DGSell.onLine(line) end)
    if DGSell.uninstallHandler then killAnonymousEventHandler(DGSell.uninstallHandler) end
    DGSell.uninstallHandler = registerAnonymousEventHandler("sysUninstallPackage", function(_, packageName)
        if packageName == DGSell.packageName then
            DGSell.stop("Package removed.")
            DGSell.keywords = nil
            if DGSell.sendHandler then killAnonymousEventHandler(DGSell.sendHandler) end
            DGSell.sendHandler = nil
            for key, aliasId in pairs(DGSell.state.aliasIds or {}) do
                killAlias(aliasId)
                DGSell.state.aliasIds[key] = nil
            end
            for key, triggerId in pairs(DGSell.state.triggerIds) do
                killTrigger(triggerId)
                DGSell.state.triggerIds[key] = nil
            end
        end
    end)
    if DGSell.vitalsHandler then killAnonymousEventHandler(DGSell.vitalsHandler) end
    DGSell.vitalsHandler = registerAnonymousEventHandler("gmcp.Char.Vitals", function()
        local current, maximum = P.carryWeights()
        local key = tostring(current) .. "/" .. tostring(maximum)
        if key ~= DGSell.state.lastVitals then
            DGSell.state.lastVitals = key
            DGSell.render()
        end
    end)
    if DGSell.sendHandler then killAnonymousEventHandler(DGSell.sendHandler) end
    DGSell.sendHandler = registerAnonymousEventHandler("sysDataSendRequest", function(_, command)
        P.noteOwnGet(command)
        P.noteOwnLook(command)
    end)
    if DGSell.connectHandler then killAnonymousEventHandler(DGSell.connectHandler) end
    DGSell.connectHandler = registerAnonymousEventHandler("sysConnectionEvent", function()
        tempTimer(5, function() P.noticeUpdate(false) end)
    end)
    P.loadData()
    P.registerContainerAliases()
    tempTimer(3, function() P.noticeUpdate(false) end)
end

DGSell.start()
-- [PSEUDO] END PROGRAM
