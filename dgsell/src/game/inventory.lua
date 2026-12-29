-- ================================================================
-- Title: game/inventory.lua (DGSell)
-- Purpose: Reading the inventory, game order, and learning from what a plain keyword picked.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 1430-1551.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] Inventory capture: "Items equipped:" ... "Items carried:" ... "Your inventory totals N lbs."
-- ----------------------------------------------------------------

--- Finish an inventory capture and show the new list (or hand it to a run that asked for it).
---@param totalLbs string|nil
--- The step the run is on ("get", "inventory", "sell", "put"), or nil.
function P.runStep(run)
    local entry = run and run.queue[run.position]
    return entry and entry.step or nil
end

-- [PSEUDO] Defined with the bag looks below; a look that asked for a fresh inventory continues from here
P.sendLook = nil

function P.commitCapture(totalLbs)
    local capture = DGSell.state.capture
    if not capture then return end
    if capture.timerId then killTimer(capture.timerId) end
    DGSell.state.capture = false
    P.rememberWeights(capture)
    local seen = {}
    for _, list in ipairs({ capture.items or {}, capture.equipped or {} }) do
        for _, item in ipairs(list) do seen[#seen + 1] = item.name end
    end
    P.noteItemsSeen(seen)
    local run = DGSell.state.run
    -- [PSEUDO] During a run only the listing the run asked for is used (positions point into it)
    if run and not (P.runStep(run) == "inventory" and run.isWaiting) then return end
    -- [PSEUDO] Keep ticks, opened bags and their contents for rows that are still there
    local oldRows = DGSell.state.items
    local isUsed = {}
    for _, newItem in ipairs(capture.items) do
        for oldIndex, oldItem in ipairs(oldRows) do
            if not isUsed[oldIndex] and not oldItem.isSold and oldItem.name == newItem.name then
                isUsed[oldIndex] = true
                newItem.isChecked = oldItem.isChecked and P.isTickable(newItem)
                newItem.isOpen, newItem.contents, newItem.note2 = oldItem.isOpen, oldItem.contents, oldItem.note2
                newItem.isLocked = oldItem.isLocked
                break
            end
        end
    end
    DGSell.state.items = capture.items
    DGSell.state.equipped = capture.equipped
    DGSell.state.totalLbs = totalLbs or false
    -- [PSEUDO] An inventory with no "You have ... pieces" line means no money (e.g. after switching characters)
    DGSell.state.money = capture.money.silver and capture.money or false
    DGSell.state.lastCaptureAt = os.time()
    P.debugLog(string.format("inventory read: %d carried, %d worn, %s lbs", #capture.items, #capture.equipped, tostring(totalLbs)))
    DGSell.state.isInventoryStale, DGSell.state.inventoryReadAt = false, os.time()
    if run then return DGSell.onRunInventory() end
    local look = DGSell.state.look
    if look and look.phase == "inventory" then
        -- [PSEUDO] The look asked for this listing: continue it with the fresh positions
        look.phase = look.nextPhase
        DGSell.render()
        return P.sendLook(look)
    end
    if DGSell.state.pendingConfirm then
        DGSell.state.confirm, DGSell.state.pendingConfirm = DGSell.state.pendingConfirm, false
        DGSell.state.confirm.isFresh = true
        return DGSell.startRun()
    end
    if DGSell.state.isKeepMessage then
        DGSell.state.isKeepMessage = false
    else
        DGSell.state.message = string.format("Read %d carried and %d equipped items.", #capture.items, #capture.equipped)
    end
    -- [PSEUDO] Container jobs waiting for fresh names: Open all, a bag you picked up
    P.afterInventoryForContainers()
    P.afterInventoryForPickup()
    P.afterInventoryForJob()
    DGSell.render()
end

--- Start (or continue) capturing an inventory listing.
function P.beginSection(section)
    if not DGSell.state.capture then
        DGSell.state.capture = { items = {}, equipped = {}, section = section, timerId = false,
            isGagged = DGSell.state.isGagNextInventory, money = {} }
        DGSell.state.isGagNextInventory = false
        DGSell.state.capture.timerId = tempTimer(DGSell.config.captureTimeout, function() P.commitCapture(nil) end)
    end
    DGSell.state.capture.section = section
end

--- Read one inventory row ("  A long bronze dagger [0.2 lbs]" / "... [2.5 lbs] (right hand)").
function P.captureRow(text)
    local capture = DGSell.state.capture
    local itemName, lbs, rest = string.match(text, "^%s+(.-)%s+%[([%d%.]+) lbs?%](.*)$")
    if not itemName or itemName == "" then return end
    local row = { name = itemName, lbs = tonumber(lbs), note = string.match(rest, "^%s*%((.+)%)%s*$") }
    if capture.section == "equipped" then
        capture.equipped[#capture.equipped + 1] = row
    else
        row.isChecked, row.isSold, row.result = false, false, nil
        capture.items[#capture.items + 1] = row
    end
end

-- [PSEUDO] Game order and learning from what a plain keyword picked (used by looks and by runs)

--- Rows in the order the game numbers them: equipped first, then carried (sold ones are gone).
function P.gameOrder()
    local rows = {}
    for _, row in ipairs(DGSell.state.equipped) do rows[#rows + 1] = row.name end
    for _, item in ipairs(DGSell.state.items) do
        if not item.isSold then rows[#rows + 1] = item.name end
    end
    return rows
end

--- True when an item with this name is equipped or carried now.
function P.isInGameOrder(itemName)
    for _, name in ipairs(P.gameOrder()) do
        if P.isSameItem(name, itemName) then return true end
    end
    return false
end

--- A plain keyword picked <namedItem>: so every item before it doesn't answer to it, and it does.
---@param source string|nil where it was learned ("bag look", "run")
function P.learnFirstMatch(namedItem, token, source)
    for _, name in ipairs(P.gameOrder()) do
        if P.isSameItem(name, namedItem) then break end
        if P.answersTo(name, token) or P.startsAWord(name, token) then P.rejectKeyword(name, token) end
    end
    P.confirmKeyword(namedItem, token, true, source)
end
-- [PSEUDO] END PROGRAM
