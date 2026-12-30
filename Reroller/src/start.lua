-- ================================================================
-- Title: Reroller / start
-- Purpose: Remove transient resources on unload and start with no active run.
-- Author: Kaydow7
-- Notes: Mudlet, Lua 5.1. Load in manifest order.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local P = Reroller._p
function P.shutdown()
  P.stop("Stopped", true)
  if P.switchId then killAlias(P.switchId); P.switchId = nil end
  if P.uninstallId then killAnonymousEventHandler(P.uninstallId); P.uninstallId = nil end
  P.destroy()
  P.isDev, P.isContinue, P.deity = false, false, nil
end

P.registerSwitch()
P.uninstallId = registerAnonymousEventHandler("sysUninstallPackage", function(_, name)
  if name == "Reroller" then P.shutdown() end
end)
P.message("Version " .. Reroller.version .. " loaded. Type /rr to open or /rr help for commands.")
-- [PSEUDO] END PROGRAM
