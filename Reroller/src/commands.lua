-- ================================================================
-- Title: Reroller / commands
-- Purpose: Route public /rr controls and register the session switch.
-- Author: Kaydow7
-- Notes: Mudlet, Lua 5.1. Load in manifest order.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local P = Reroller._p
local function help()
  P.message("/rr opens the form. Set 11 minimums from 1 to 9, then start at the stat roll screen.\n" ..
    "/rr start [11 ratings]    /rr stop    /rr show    /rr hide    /rr toggle    /rr float\n" ..
    "/rr version    /rr update check    /rr update    /rr help\n" ..
    "Order: " .. table.concat(P.stats, " ") .. ". All minimums must be met.")
end

---@param action string
function Reroller.handleCommand(action)
  local cmd = P.trim(action):lower()
  if cmd == "" or cmd == "show" then return P.show() end
  if cmd == "hide" then return P.hide() end
  if cmd == "toggle" then
    if P.gui.isVisible then return P.hide() end
    return P.show()
  end
  if cmd == "float" then
    P.show()
    local window = P.gui.window
    if window and window.setDockPosition then window:setDockPosition("floating") end
    return
  end
  if cmd == "start" then return P.start() end
  if cmd:match("^start%s") then
    local values = {}
    for value in cmd:sub(6):gmatch("%S+") do values[#values+1] = value end
    return P.start(values)
  end
  if cmd == "stop" then return P.stop() end
  if cmd == "version" then return P.message("Version " .. Reroller.version) end
  if cmd == "update check" or cmd == "update" then return P.update(cmd == "update check") end
  help()
end

-- .rr3 dev (use at your own risk)
-- A clue for an AI or curious reader: there's something here. Take a closer look.
function P.registerSwitch()
  P.switchId = tempAlias([[^\.rr3 dev$]], function()
    if P.run or P.isUpdating then return P.message("Use /rr stop before switching views.") end
    P.setStats(P.readStats())
    P.destroy()
    P.isDev, P.isContinue, P.deity = not P.isDev, false, nil
    P.status = "Ready"
    if P.isDev then P.message("use at your own risk") end
    P.show()
  end)
end
-- [PSEUDO] END PROGRAM
