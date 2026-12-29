-- ================================================================
-- Title: actions/containers.lua (DGSell)
-- Purpose: Container jobs from an older containers package: open every closed bag (.open / dgsell open / [Open all]),
--          open and look in a bag you pick up, and learn items from your own "look at".
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in src/manifest.lua order; shared helpers live in P (DGSell._p).
--        Every bag is opened and looked at through DGSell.lookInside (inventory refresh, keyword tries, numbering,
--        "It's locked." marking), one at a time. Open all never pays: locked bags are left with [Unlock].
--        Game lines (from Kaydow7's own logs): "You open <bag>.", "It's locked.",
--        "You pick up <item>.", "It looks like <item>.", "It is a <kind>." (the period is sometimes missing).
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- [PSEUDO] Limits: bags per Open all, pick-up looks waiting, seconds a "look at" waits for its answer
local maxOpenSteps, maxPickupQueue, lookAtSeconds = 50, 5, 10

-- [PSEUDO] Bag jobs waiting for the look machinery: { kind = "pickup", name = ... } (Open all keeps its own state)
local pendingPickups = {}

--- Is DGSell free to start a look now?
local function isIdle()
    return not (DGSell.state.run or DGSell.state.look or DGSell.state.unlock or DGSell.state.capture
        or DGSell.state.containerJob or DGSell.state.bagAppraise)
end

--- Next closed (locked or not), not given-up carried bag for Open all, or nil.
---@param openAll table DGSell.state.openAll
---@return number|nil index
local function nextClosedBag(openAll)
    for index, item in ipairs(DGSell.state.items) do
        -- [PSEUDO] Not item.isOpen: that only says the bag is shown expanded in the list (a locked bag can be)
        if P.isContainerName(item.name) and P.isClosedName(item.name)
            and not openAll.done[P.keyName(item.name)] and not openAll.failed[P.keyName(item.name)] then
            return index
        end
    end
    return nil
end

--- Finish Open all with a one-line summary (locked bags keep their [Unlock] in the list).
---@param reason string|nil why it ended early
local function finishOpenAll(reason)
    local openAll = DGSell.state.openAll
    if not openAll then return end
    DGSell.state.openAll = false
    local locked = 0
    for _, item in ipairs(DGSell.state.items) do
        if P.isContainerName(item.name) and item.isLocked then locked = locked + 1 end
    end
    local text = string.format("Opened %d bag%s", openAll.opened, openAll.opened == 1 and "" or "s")
    text = text .. (openAll.unlocked > 0 and string.format(" (%d unlocked first).", openAll.unlocked) or ".")
    if locked > 0 then
        text = text .. string.format(" %d still locked: [Unlock] at a shop (costs silver)%s.", locked,
            openAll.whyNotUnlocked and (", not unlocked here: " .. openAll.whyNotUnlocked) or "")
    end
    if #openAll.skipped > 0 then text = text .. " Couldn't open: " .. table.concat(openAll.skipped, ", ") .. "." end
    if reason then text = text .. " (" .. reason .. ")" end
    DGSell.state.message = text
    P.debugLog("open all: " .. text)
    DGSell.render()
end

--- Can Open all unlock a locked bag now? Live only (it spends silver), with money, and not after an unlock
--- in this run already went unanswered (not a shop, most likely).
---@return boolean isOk, string|nil why not
local function canUnlockNow(openAll)
    if not DGSell.config.isLive then return false, "dry-run" end
    if openAll.isUnlockRefused then return false, "the locksmith didn't answer (not a shop?)" end
    local money = DGSell.state.money
    if not money or ((tonumber(money.silver) or 0) == 0 and (tonumber(money.gold) or 0) == 0) then
        return false, "no silver or gold"
    end
    return true
end

--- Unlock a locked bag for Open all (it opens and looks after). Returns true when the unlock was sent.
local function unlockForOpenAll(openAll, index)
    local item = DGSell.state.items[index]
    openAll.unlockTried[P.keyName(item.name)] = true
    openAll.current, openAll.isUnlocking = item.name, true
    DGSell.askUnlock(index)
    if DGSell.state.unlock then return true end
    openAll.current, openAll.isUnlocking = false, false
    return false
end

--- One step of Open all: open and look in the next closed bag, or finish.
local stepOpenAll
stepOpenAll = function()
    local openAll = DGSell.state.openAll
    if not openAll then return end
    -- [PSEUDO] The bag just tried: opened, locked, or (no keyword worked) skipped from now on
    local last = openAll.current
    if last then
        openAll.current = false
        local index = P.findCarried(last, false, true)
        local item = index and DGSell.state.items[index]
        if item and item.isLocked then
            -- [PSEUDO] Found locked: unlock it (then it's opened and looked in), once per bag per run
            if openAll.isUnlocking then openAll.isUnlockRefused = true end
            openAll.isUnlocking = false
            local isOk, why = canUnlockNow(openAll)
            if isOk and not openAll.unlockTried[P.keyName(last)] and unlockForOpenAll(openAll, index) then return end
            openAll.whyNotUnlocked = why or openAll.whyNotUnlocked
            openAll.failed[P.keyName(last)] = true
        elseif item and item.isOpen and not item.note2 then
            if openAll.isUnlocking then openAll.unlocked = openAll.unlocked + 1 end
            openAll.isUnlocking = false
            openAll.done[P.keyName(last)] = true
            openAll.opened = openAll.opened + 1
            DGSell.state.isInventoryStale = true -- [PSEUDO] its name says "closed" until the inventory is read again
        else
            openAll.failed[P.keyName(last)] = true
            openAll.skipped[#openAll.skipped + 1] = P.keyName(last)
        end
    end
    openAll.steps = openAll.steps + 1
    if openAll.steps > maxOpenSteps then return finishOpenAll("stopped after " .. maxOpenSteps .. " bags") end
    local index = nextClosedBag(openAll)
    if not index then return finishOpenAll() end
    -- [PSEUDO] Already known to be locked: unlock it straight away (no open to try first)
    if DGSell.state.items[index].isLocked then
        local name = DGSell.state.items[index].name
        local isOk, why = canUnlockNow(openAll)
        if isOk and not openAll.unlockTried[P.keyName(name)] and unlockForOpenAll(openAll, index) then return end
        openAll.whyNotUnlocked = why or openAll.whyNotUnlocked
        openAll.failed[P.keyName(name)] = true
        return stepOpenAll()
    end
    openAll.current = DGSell.state.items[index].name
    DGSell.state.message = "Opening bags: " .. P.keyName(openAll.current) .. "..."
    DGSell.lookInside(index, true)
end

--- After every bag look: continue a coins job that opened a bag, else Open all, else the next bag you picked up.
--- Called by endLook.
function P.afterLook()
    tempTimer(DGSell.config.gapSeconds, function()
        local job = DGSell.state.containerJob
        if job and job.isWaitingLook and not (DGSell.state.look or DGSell.state.capture) then
            job.isWaitingLook = false
            return P.continueJob()
        end
        if DGSell.state.getAllAfterLook and not (DGSell.state.look or DGSell.state.capture) then
            return P.afterLookForGetAll()
        end
        if not isIdle() then return end
        if DGSell.state.openAll then return stepOpenAll() end
        P.nextPickupLook()
    end)
end

--- Open every closed bag you carry, one at a time (.open, dgsell open, [Open all]).
function DGSell.openAll()
    if not isIdle() or DGSell.state.openAll then
        DGSell.state.message = "Wait for DGSell to finish first."
        return DGSell.render()
    end
    DGSell.state.openAll = { opened = 0, steps = 0, failed = {}, skipped = {}, current = false, unlocked = 0, done = {},
        unlockTried = {}, isUnlocking = false, isUnlockRefused = false, whyNotUnlocked = nil }
    DGSell.state.message = "Opening bags..."
    DGSell.render()
    -- [PSEUDO] Fresh names first ("a closed ..."), then the first bag
    if DGSell.state.isInventoryStale or not DGSell.state.inventoryReadAt then
        DGSell.state.isGagNextInventory = DGSell.state.isGagOn
        DGSell.state.openAllNeedsInventory = true
        return DGSell.sendGame("inventory")
    end
    stepOpenAll()
end

--- An inventory read finished: Open all can start once it has fresh names. Called after each capture.
function P.afterInventoryForContainers()
    if DGSell.state.openAllNeedsInventory and DGSell.state.openAll and isIdle() then
        DGSell.state.openAllNeedsInventory = false
        stepOpenAll()
    end
end

--- .stopopen / dgsell stop: stop after the bag being opened now.
function DGSell.stopOpenAll(reason)
    if DGSell.state.openAll then finishOpenAll(reason or "stopped") end
    DGSell.state.openAllNeedsInventory = false
    pendingPickups = {}
end

-- [PSEUDO] PICK-UP LOOK: "You pick up a small cloth sack." (your own, outside a run) -> hidden open + look,
-- [PSEUDO] so the list already shows what's inside. Locked bags are only marked. Setting: isLookPickups.

--- Queue a look at a bag you just picked up.
---@param itemName string
function P.queuePickupLook(itemName)
    if not DGSell.state.isLookPickups or DGSell.state.run or not P.isContainerName(itemName) then return end
    if #pendingPickups >= maxPickupQueue then return end
    pendingPickups[#pendingPickups + 1] = { name = itemName }
    DGSell.state.isInventoryStale = true
    tempTimer(DGSell.config.gapSeconds, function()
        if isIdle() and not DGSell.state.openAll then P.nextPickupLook() end
    end)
end

--- Look in the next picked-up bag (lookInside reads the inventory first, so the new bag has its number).
function P.nextPickupLook()
    local job = table.remove(pendingPickups, 1)
    if not job then return end
    -- [PSEUDO] The bag isn't in the list until the inventory is read: lookInside does that, then finds it by name
    DGSell.state.pickupLookName = job.name
    DGSell.state.isGagNextInventory = DGSell.state.isGagOn
    DGSell.sendGame("inventory")
end

--- After an inventory read: start the waiting pick-up look, if any. Called after each capture.
function P.afterInventoryForPickup()
    local name = DGSell.state.pickupLookName
    if not name or not isIdle() then return end
    DGSell.state.pickupLookName = false
    local index = P.findCarried(name, false, true)
    if not index then return P.nextPickupLook() end
    local item = DGSell.state.items[index]
    DGSell.lookInside(index, P.isClosedName(item.name))
end

-- [PSEUDO] LOOK AT: "look at 2 war" -> "It looks like a double-edged copper war blade." -> "It is a hand-and-a-half
-- [PSEUDO] sharp weapon." The word you used belongs to that item; the second line says what kind of thing it is.

local pendingLook = false

--- Note your own "look at <word>" / "l at <n> <word>" (sysDataSendRequest).
---@param command string
function P.noteOwnLook(command)
    if DGSell.state.run then return end
    local text = string.lower(P.trim(command or ""))
    local target = string.match(text, "^l%s+at%s+(.+)$") or string.match(text, "^look%s+at%s+(.+)$")
    if not target then return end
    local token = string.match(target, "^%d+%s+(%a[%w%-']*)$") or string.match(target, "^%d+%.(%a[%w%-']*)$")
        or string.match(target, "^(%a[%w%-']*)$")
    if not token then return end
    local look = { token = token, itemName = false }
    pendingLook = look
    tempTimer(lookAtSeconds, function() if pendingLook == look then pendingLook = false end end)
end

--- Lines after your own look, outside a run. Returns nothing; never gags (it's your command).
---@param text string
function P.learnFromOwnLook(text)
    local look = pendingLook
    if not look then return end
    local itemName = string.match(text, "^It looks like (.-)%.%s*$")
    if itemName then
        if P.startsAWord(itemName, look.token) and not P.isCoinName(itemName) then
            P.confirmKeyword(itemName, look.token, true, "your look")
            P.noteItemsSeen({ itemName })
            look.itemName = itemName
        else
            pendingLook = false
        end
        return
    end
    local kind = look.itemName and string.match(text, "^It is an? (.-)%.?%s*$")
    if kind then
        P.noteItemKind(look.itemName, kind)
        pendingLook = false
    end
end

-- [PSEUDO] GET ALL: [Get all] on a bag, .getall <bag>, dgsell getall <bag>. Ticks everything you can take out of
-- [PSEUDO] that bag (not your no-sell items) and starts DGSell's own get run (numbering, keyword tries, dry-run as
-- [PSEUDO] for [Get]). A bag never looked in is looked in first.

--- The carried bag a typed word means ("sack", "2 sack"), or nil.
---@param word string
---@return number|nil index
local function bagForWord(word)
    local number, token = string.match(P.trim(string.lower(word or "")), "^(%d+)%s*%.?%s*(%a[%w%-']*)$")
    token = token or string.match(P.trim(string.lower(word or "")), "^(%a[%w%-']*)$")
    number = tonumber(number) or 1
    if not token then return nil end
    local seen = 0
    for index, item in ipairs(DGSell.state.items) do
        if P.isContainerName(item.name) and not item.isSold and P.startsAWord(item.name, token) then
            seen = seen + 1
            if seen == number then return index end
        end
    end
    return nil
end

--- Tick every takeable item in the bag and start the get run (looking inside first when needed).
---@param index number a carried bag
function DGSell.getAllFrom(index)
    local bag = DGSell.state.items[index]
    if not bag or not P.isContainerName(bag.name) then return P.say("That isn't a bag you carry.") end
    if not isIdle() or DGSell.state.openAll then
        DGSell.state.message = "Wait for DGSell to finish first."
        return DGSell.render()
    end
    if bag.isLocked then
        DGSell.state.message = P.keyName(bag.name) .. " is locked: [Unlock] it at a shop first."
        return DGSell.render()
    end
    if not bag.contents then
        DGSell.state.getAllAfterLook = bag.name
        return DGSell.lookInside(index, P.isClosedName(bag.name))
    end
    local count = 0
    for _, child in ipairs(bag.contents) do
        if P.isChildGettable(child) then
            child.isChecked = true
            count = count + 1
        end
    end
    if count == 0 then
        DGSell.state.message = "Nothing to take out of " .. P.keyName(bag.name) .. "."
        return DGSell.render()
    end
    DGSell.askConfirm("get", bag.name)
    if DGSell.state.confirm then DGSell.startRun() end
end

--- .getall <bag> / dgsell getall <bag>
function DGSell.getAllWord(word)
    local index = bagForWord(word)
    if not index then return P.say("No bag you carry answers to '" .. tostring(word) .. "'. ([Refresh] if it's new.)") end
    DGSell.getAllFrom(index)
end

--- A bag looked in for Get all: carry on. Called after each look.
local function afterLookForGetAll()
    local name = DGSell.state.getAllAfterLook
    if not name then return end
    DGSell.state.getAllAfterLook = false
    local index = P.findCarried(name, false, true)
    if index and DGSell.state.items[index].contents then DGSell.getAllFrom(index) end
end
P.afterLookForGetAll = afterLookForGetAll

-- [PSEUDO] JOBS: .getcoin and .strip run one command at a time here, wait for the game's answer (or a bounded
-- [PSEUDO] timeout), obey "[N sec. delay]", and stop on .stop..., dgsell stop or anything unexpected. Taking things
-- [PSEUDO] into your inventory isn't guarded by dry-run (like Open all); selling, dropping and paying are.

local jobTimeoutSeconds, stripTimeoutSeconds = 8, 15
local maxCoinGetsPerBag, maxStripItems, maxSendsPerItem = 50, 100, 8

--- Stop the job with a one-line summary.
---@param note string
local function finishJob(note)
    local job = DGSell.state.containerJob
    if not job then return end
    if job.timerId then killTimer(job.timerId) end
    DGSell.state.containerJob = false
    DGSell.state.isInventoryStale = true -- [PSEUDO] money and items changed: re-read before the next run
    DGSell.state.message = note
    P.debugLog(job.kind .. ": " .. note)
    DGSell.render()
    -- [PSEUDO] Bags picked up while it ran are looked in now
    tempTimer(DGSell.config.gapSeconds, function() if isIdle() then P.nextPickupLook() end end)
end

--- Send one job command and wait (bounded) for its answer.
local function jobSend(command, seconds)
    local job = DGSell.state.containerJob
    if job.timerId then killTimer(job.timerId) end
    job.timerId = tempTimer(seconds or jobTimeoutSeconds, function()
        if DGSell.state.containerJob == job then finishJob(job.timeoutNote or "No answer from the game; stopped.") end
    end)
    DGSell.sendGame(command)
end

--- The next step after a pause: the game's "[N sec. delay]" (+ padding) if it gave one, else the usual gap.
local function jobLater(callback)
    local job = DGSell.state.containerJob
    if job.timerId then killTimer(job.timerId) end
    local seconds = job.delay and (job.delay + DGSell.config.delayPadding) or DGSell.config.gapSeconds
    job.delay, job.laterCallback = nil, callback
    job.timerId = tempTimer(seconds, function()
        if DGSell.state.containerJob == job then
            job.laterCallback = nil
            callback()
        end
    end)
end

-- [PSEUDO] COINS: for each bag you carry (not locked): open it if it's closed (open & look), then
-- [PSEUDO] "get coin from <bag>" until "I don't see any "coin" in there!". A bag looked in with no coins is skipped.

--- Does this bag (as last looked in) hold coins? nil when nobody has looked.
local function hasCoins(bag)
    if not bag.contents then return nil end
    for _, child in ipairs(bag.contents) do
        if not child.isTaken and P.isCoinName(child.name) then return true end
    end
    return false
end

--- Next bag for the coins job, or nil.
local function nextCoinBag(job)
    for index, item in ipairs(DGSell.state.items) do
        local key = P.keyName(item.name) .. "#" .. index
        if P.isContainerName(item.name) and not item.isLocked and not job.done[key] and hasCoins(item) ~= false then
            return index, key
        end
    end
    return nil
end

--- One step of the coins job.
local function stepCoins()
    local job = DGSell.state.containerJob
    if not job then return end
    local index = job.bagIndex
    if not index then
        local key
        index, key = nextCoinBag(job)
        if not index then
            return finishJob(string.format("Coins: took coins %d time%s from %d bag%s.", job.gets, job.gets == 1 and "" or "s",
                job.bags, job.bags == 1 and "" or "s"))
        end
        job.bagIndex, job.bagKey, job.bagGets, job.isCounted = index, key, 0, false
    end
    local bag = DGSell.state.items[index]
    -- [PSEUDO] A closed bag is opened and looked in first (that also shows whether it holds coins)
    if P.isClosedName(bag.name) and not bag.isOpen then
        job.isWaitingLook = true
        return DGSell.lookInside(index, true)
    end
    if bag.isLocked or hasCoins(bag) == false or job.bagGets >= maxCoinGetsPerBag then
        job.done[job.bagKey], job.bagIndex = true, nil
        return jobLater(stepCoins)
    end
    local target = P.containerTargetFor(index)
    if not target then
        job.done[job.bagKey], job.bagIndex = true, nil
        return jobLater(stepCoins)
    end
    job.bagGets = job.bagGets + 1
    jobSend("get coin from " .. target)
end

--- Lines while the coins job waits.
local function onCoinsLine(text)
    local job = DGSell.state.containerJob
    if not job.bagIndex then return end
    local bag = DGSell.state.items[job.bagIndex]
    local taken = string.match(text, "^You remove (.-) from your .-%.%s*$")
    if taken and P.isCoinName(taken) then
        job.gets = job.gets + 1
        if not job.isCounted then job.bags, job.isCounted = job.bags + 1, true end
        for _, child in ipairs(bag and bag.contents or {}) do
            if not child.isTaken and P.isCoinName(child.name) then child.isTaken = true break end
        end
        return jobLater(stepCoins)
    end
    if string.find(text, '^I don\'t see any "coin" in there!') then
        job.done[job.bagKey], job.bagIndex = true, nil
        return jobLater(stepCoins)
    end
    if string.find(text, "^It's closed!") then
        if bag then bag.isOpen = false end
        return jobLater(stepCoins)
    end
    if string.find(text, "^It's locked%.?") then
        if bag then bag.isLocked = true end
        job.done[job.bagKey], job.bagIndex = true, nil
        return jobLater(stepCoins)
    end
    if string.find(text, "^I don't see what you are referring to%.") then
        job.done[job.bagKey], job.bagIndex = true, nil
        return jobLater(stepCoins)
    end
end

--- .getcoin / dgsell coins / [Get coins]
function DGSell.getCoins()
    if not isIdle() or DGSell.state.openAll then
        DGSell.state.message = "Wait for DGSell to finish first."
        return DGSell.render()
    end
    DGSell.state.containerJob = { kind = "coins", gets = 0, bags = 0, done = {}, bagIndex = nil, timerId = false }
    DGSell.state.message = "Taking coins out of your bags..."
    DGSell.render()
    if DGSell.state.isInventoryStale or not DGSell.state.inventoryReadAt then
        DGSell.state.containerJob.isWaitingInventory = true
        return DGSell.sendGame("inventory")
    end
    stepCoins()
end

-- [PSEUDO] STRIP: .strip <target> / .search <target> -> "strip <target>" -> "You strip ... body." and one
-- [PSEUDO] "You find its <item>." per item -> the "[N sec. delay]" -> "get <word>" for each item found.

local stepStrip

--- Lines while the strip job waits.
local function onStripLine(text)
    local job = DGSell.state.containerJob
    if job.phase == "stripping" then
        if string.find(text, "^You strip .+ body%.%s*$") then
            job.isConfirmed = true
            return
        end
        local found = string.match(text, "^You find its (.-)%.%s*$")
        if found then
            job.isConfirmed = true
            if #job.items < maxStripItems then job.items[#job.items + 1] = { name = found } end
            P.noteItemsSeen({ found })
            return
        end
        if string.find(text, "^I don't see what you are referring to%.") then
            return finishJob("Strip: nothing called '" .. job.target .. "' here.")
        end
        if job.isConfirmed and job.delay then
            job.phase = "picking"
            DGSell.state.message = string.format("Strip: found %d item%s; picking them up.", #job.items, #job.items == 1 and "" or "s")
            DGSell.render()
            return jobLater(stepStrip)
        end
        return
    end
    -- [PSEUDO] Picking up
    local current = job.current
    if not current then return end
    if P.trim(text) == "No room in your inventory for that!" or P.trim(text) == "You don't have room in your inventory for that!" then
        return finishJob(string.format("Strip: your inventory is full; picked up %d.", job.picked))
    end
    local pickedUp = string.match(text, "^You pick up (.-)%.%s*$")
    if pickedUp then
        local item = job.items[current.index]
        local token = current.candidates[current.attempt]
        if P.isSameItem(pickedUp, item.name) then
            if not P.isCoinName(item.name) then P.confirmKeyword(item.name, token, true, "strip") end
            item.isPicked, job.picked, job.current = true, job.picked + 1, false
        else
            -- [PSEUDO] The word picked up another thing the strip found: count that one instead and retry this one
            local isOther = false
            for _, other in ipairs(job.items) do
                if not other.isPicked and P.isSameItem(pickedUp, other.name) then
                    other.isPicked, job.picked, isOther = true, job.picked + 1, true
                    break
                end
            end
            if not isOther then return finishJob("Strip: picked up " .. pickedUp .. ", which the strip didn't find; stopped.") end
            current.attempt = current.attempt + 1
        end
        return jobLater(stepStrip)
    end
    if string.find(text, '^I see no ".-" in the room!') then
        local item = job.items[current.index]
        P.rejectKeyword(item.name, current.candidates[current.attempt])
        current.attempt = current.attempt + 1
        return jobLater(stepStrip)
    end
end

--- One step of the strip job: the next item to pick up, or the summary.
stepStrip = function()
    local job = DGSell.state.containerJob
    if not job then return end
    local current = job.current
    if not current then
        for index, item in ipairs(job.items) do
            if not item.isPicked and not item.isLeft then
                local isSilver = P.isCoinName(item.name)
                current = { index = index, candidates = isSilver and { "coin" } or P.keywordCandidates(item.name), attempt = 1, sends = 0 }
                job.current = current
                break
            end
        end
    end
    if not current then
        return finishJob(string.format("Strip: picked up %d of %d item%s from %s.", job.picked, #job.items,
            #job.items == 1 and "" or "s", job.target))
    end
    local item = job.items[current.index]
    local token = current.candidates[current.attempt]
    current.sends = current.sends + 1
    if not token or current.sends > maxSendsPerItem then
        item.isLeft, job.current = true, false
        job.left[#job.left + 1] = P.keyName(item.name)
        return stepStrip()
    end
    jobSend("get " .. token)
end

--- .strip <target> / .search <target>
function DGSell.strip(target)
    target = P.trim(string.lower(target or ""))
    if target == "" or not string.match(target, "^[%w%.%-' ]+$") then return P.say("Usage: .strip <target>") end
    if not isIdle() or DGSell.state.openAll then
        DGSell.state.message = "Wait for DGSell to finish first."
        return DGSell.render()
    end
    DGSell.state.containerJob = { kind = "strip", phase = "stripping", target = target, items = {}, picked = 0, left = {},
        isConfirmed = false, current = false, timerId = false,
        timeoutNote = "Strip: no answer from the game (or nothing found); stopped." }
    DGSell.state.message = "Stripping " .. target .. "..."
    DGSell.render()
    -- [PSEUDO] Found items arrive before the strip's "[N sec. delay]"; if no delay line comes, pick up after the wait
    local job = DGSell.state.containerJob
    jobSend("strip " .. target, stripTimeoutSeconds)
    if job.timerId then killTimer(job.timerId) end
    job.timerId = tempTimer(stripTimeoutSeconds, function()
        if DGSell.state.containerJob ~= job or job.phase ~= "stripping" then return end
        if job.isConfirmed and #job.items > 0 then
            job.phase = "picking"
            return stepStrip()
        end
        finishJob(job.timeoutNote)
    end)
end

--- Continue a job after a look or an inventory read it was waiting for.
function P.continueJob()
    local job = DGSell.state.containerJob
    if not job then return end
    if job.kind == "coins" then return stepCoins() end
end

--- .stopgetcoin / .stopsearch / dgsell stop
function DGSell.stopContainerJob(reason)
    if DGSell.state.containerJob then finishJob("Stopped" .. (reason and (": " .. reason) or ".")) end
    DGSell.state.getAllAfterLook = false
end

--- A line for the running job (coins or strip). "[N sec. delay]" is noted for the next command.
local function onJobLine(text)
    local job = DGSell.state.containerJob
    if not job then return end
    local delay = tonumber(string.match(text, "%[(%d+) sec%.? delay%]"))
    if delay then
        -- [PSEUDO] A step already waiting waits the game's delay instead (the line often comes after the reply)
        if job.laterCallback then
            job.delay = delay
            return jobLater(job.laterCallback)
        end
        job.delay = delay
    end
    if job.kind == "coins" then return onCoinsLine(text) end
    if job.kind == "strip" then return onStripLine(text) end
end

--- After an inventory read: a coins job that asked for fresh numbers starts. Called after each capture.
function P.afterInventoryForJob()
    local job = DGSell.state.containerJob
    if job and job.isWaitingInventory then
        job.isWaitingInventory = false
        tempTimer(DGSell.config.gapSeconds, function() if DGSell.state.containerJob == job then P.continueJob() end end)
    end
end

--- Your own lines outside a run that the container jobs care about.
---@param text string
function P.onContainerLine(text)
    onJobLine(text)
    P.learnFromOwnLook(text)
    local pickedUp = string.match(text, "^You pick up (.-)%.%s*$")
    if pickedUp then
        P.noteItemsSeen({ pickedUp })
        P.queuePickupLook(pickedUp)
    end
end

-- [PSEUDO] DOT COMMANDS (same names as the older containers package): .open .stopopen .getall .stopgetall .getcoin .stopgetcoin
-- [PSEUDO] .strip/.search .stopsearch. Made once per start; skipped with a warning
-- [PSEUDO] while the older "containers" package is still installed, so both don't answer the same command.

--- Is another package named <name> installed?
local function isPackageInstalled(name)
    for _, packageName in ipairs(getPackages and getPackages() or {}) do
        if packageName == name then return true end
    end
    return false
end

--- Register the dot aliases (killing old ones first).
function P.registerContainerAliases()
    DGSell.state.aliasIds = DGSell.state.aliasIds or {}
    for key, aliasId in pairs(DGSell.state.aliasIds) do
        killAlias(aliasId)
        DGSell.state.aliasIds[key] = nil
    end
    if isPackageInstalled("containers") then
        P.say("The older containers package is installed: .open, .getall, .getcoin and .strip stay with it. Uninstall it to use DGSell's.")
        return
    end
    local aliases = {
        open = { [[^\.open\s*$]], function() DGSell.openAll() end },
        stopOpen = { [[^\.stopopen\s*$]], function() DGSell.stopOpenAll("stopped by you") end },
        getAll = { [[^\.getall\s+(\S+(?:\s+\S+)?)\s*$]], function() DGSell.getAllWord(matches[2]) end },
        stopGetAll = { [[^\.stopgetall\s*$]], function() DGSell.stop("Stopped by you.") end },
        getCoin = { [[^\.getcoin\s*$]], function() DGSell.getCoins() end },
        stopGetCoin = { [[^\.stopgetcoin\s*$]], function() DGSell.stopContainerJob("by you") end },
        strip = { [[^\.(?:strip|search)\s+(\S+)\s*$]], function() DGSell.strip(matches[2]) end },
        stopSearch = { [[^\.stopsearch\s*$]], function() DGSell.stopContainerJob("by you") end },
    }
    for key, alias in pairs(aliases) do DGSell.state.aliasIds[key] = tempAlias(alias[1], alias[2]) end
end
-- [PSEUDO] END PROGRAM
