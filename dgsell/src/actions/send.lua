-- ================================================================
-- Title: actions/send.lua (DGSell)
-- Purpose: Sending DGSell's own commands, hiding them and their answers when asked.
-- Author: Kaydow7, with Claude, Dragon's Gate Mudlet project
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 1403-1429.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] Sending: DGSell's own inventory / look / open commands are hidden, with their answers
-- ----------------------------------------------------------------

--- Send a game command. With gagging on, "inventory", "l in ..." and "open ..." are not echoed and the
--- game's answer to them is deleted from the main window (your own typed commands are never hidden).
---@param command string
function DGSell.sendGame(command)
    local isQuietCommand = command == "inventory" or string.find(command, "^l in ") ~= nil or string.find(command, "^open ") ~= nil
    local isHidden = DGSell.state.isGagOn and isQuietCommand
    if isHidden and command == "inventory" then
        DGSell.state.isGagNextInventory = true
        local stamp = os.time()
        DGSell.state.gagStamp = stamp
        tempTimer(DGSell.config.captureTimeout + 3, function()
            if DGSell.state.gagStamp == stamp then DGSell.state.isGagNextInventory = false end
        end)
    end
    P.debugLog("send: " .. command .. (isHidden and "  (hidden)" or ""))
    send(command, not isHidden)
end

--- Remove the current line from the main window (inside a trigger).
function P.gagLine()
    if deleteLine then pcall(deleteLine) end
end
-- [PSEUDO] END PROGRAM
