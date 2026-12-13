-- ================================================================
-- Title: actions/unlock.lua (DGSell)
-- Purpose: Unlocking a locked bag at a shop (shop unlock <bag>).
-- Author: Kaydow7, with Claude, Dragon's Gate Mudlet project
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 1916-2022.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] Unlocking a locked bag at a shop: "shop unlock <bag>" (costs silver, so it asks first)
-- ----------------------------------------------------------------

--- Stop waiting for the locksmith; note is shown under the bag (or as the message).
local function endUnlock(note)
    local unlock = DGSell.state.unlock
    if not unlock then return end
    if unlock.timerId then killTimer(unlock.timerId) end
    DGSell.state.unlock = false
    local index = P.findCarried(unlock.name, false, true)
    if index and note then DGSell.state.items[index].note2 = note end
    if not index and note then DGSell.state.message = unlock.name .. ": " .. note end
    DGSell.render()
end

--- Ask before unlocking: [Yes] [No] at the top of the window.
---@param index number a locked carried bag
function DGSell.askUnlock(index)
    local item = DGSell.state.items[index]
    if not item or not item.isLocked then return end
    if DGSell.state.run or DGSell.state.look or DGSell.state.unlock then
        DGSell.state.message = "Wait for DGSell to finish first."
        return DGSell.render()
    end
    DGSell.state.confirm = false
    DGSell.state.unlockAsk = { name = item.name }
    DGSell.render()
end

--- [Yes]: send "shop unlock <bag>" (live mode only) and wait for the locksmith.
function DGSell.unlock()
    local ask = DGSell.state.unlockAsk
    DGSell.state.unlockAsk = false
    if not ask then return end
    local index = P.findCarried(ask.name, false, true)
    local target = index and P.containerTargetFor(index)
    if not target then
        DGSell.state.message = ask.name .. ": not in your inventory list, or no keyword for it."
        return DGSell.render()
    end
    -- [PSEUDO] It spends silver: dry-run only says what it would send
    if not DGSell.config.isLive then
        DGSell.state.message = "Dry run: would send 'shop unlock " .. target .. "'. Type dgsell live on to do it."
        return DGSell.render()
    end
    DGSell.state.items[index].note2 = nil
    DGSell.state.unlock = { name = ask.name, timerId = false }
    DGSell.state.unlock.timerId = tempTimer(DGSell.config.lookTimeout + DGSell.config.replyTimeout, function()
        endUnlock("no answer to the unlock (it only works at a shop)")
    end)
    DGSell.render()
    DGSell.sendGame("shop unlock " .. target)
end

--- A line while waiting for the locksmith. "The locksmith accepts your 3sp, pulls out ... and unlocks the
--- closed blood-stained gold box with a small 'click' sound." Then open and look inside. Returns true when used.
---@param text string
function P.onUnlockLine(text)
    local unlock = DGSell.state.unlock
    local cost, unlocked = string.match(text, "^The locksmith accepts your ([^,]+), .- unlocks (.-) with a small 'click' sound%.")
    if not cost then return false end
    if not P.isSameContainer(unlocked, unlock.name) then
        endUnlock("the locksmith unlocked " .. unlocked .. " instead")
        return true
    end
    local name = unlock.name
    local index = P.findCarried(name, false, true)
    if index then DGSell.state.items[index].isLocked = false end
    endUnlock("unlocked for " .. cost)
    -- [PSEUDO] Then open and look inside, as you asked for in the first place
    tempTimer(DGSell.config.gapSeconds, function()
        local nowIndex = P.findCarried(name, false, true)
        if nowIndex and not DGSell.state.run and not DGSell.state.look then DGSell.lookInside(nowIndex, true) end
    end)
    return true
end

--- Tick or untick an item inside a bag.
function DGSell.toggleChild(index, childIndex)
    local item = DGSell.state.items[index]
    local child = item and item.contents and item.contents[childIndex]
    if not child or DGSell.state.run or not P.isChildGettable(child) then return end
    child.isChecked = not child.isChecked
    DGSell.state.confirm = false
    DGSell.render()
end

--- A condensed row inside a bag: ticks every copy that can be ticked, or unticks them all when they're all ticked.
---@param index number the bag's place in the list
---@param childIndexes table the copies' places in the bag
function DGSell.toggleChildGroup(index, childIndexes)
    local item = DGSell.state.items[index]
    if not item or not item.contents or DGSell.state.run then return end
    local isAllTicked = true
    for _, childIndex in ipairs(childIndexes) do
        local copy = item.contents[childIndex]
        if copy and P.isChildGettable(copy) and not copy.isChecked then isAllTicked = false end
    end
    for _, childIndex in ipairs(childIndexes) do
        local copy = item.contents[childIndex]
        if copy and P.isChildGettable(copy) then copy.isChecked = not isAllTicked end
    end
    DGSell.state.confirm = false
    DGSell.render()
end
-- [PSEUDO] END PROGRAM
