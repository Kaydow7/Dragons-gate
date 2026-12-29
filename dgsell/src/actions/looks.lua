-- ================================================================
-- Title: actions/looks.lua (DGSell)
-- Purpose: Looking inside bags, and learning keywords from your own gets.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 1552-1915.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] Looking inside bags
-- ----------------------------------------------------------------

--- "some silver coins, a closed journal, and a closed canvas sack" -> list of child rows.
local function parseContents(contentsText)
    local text = string.gsub(contentsText, ",%s+and%s+", ", ")
    local parts = {}
    if not string.find(text, ",") and string.find(text, " and ") then
        for part in string.gmatch(text .. " and ", "(.-) and ") do parts[#parts + 1] = part end
    else
        for part in string.gmatch(text .. ",", "(.-),") do parts[#parts + 1] = part end
    end
    local children = {}
    for _, part in ipairs(parts) do
        local name = P.trim(part)
        if name ~= "" then children[#children + 1] = { name = name, isChecked = false } end
    end
    return children
end

--- The one carried container with this name (open or closed), or nil when none or several match.
---@param containerName string
---@return number|nil index
local function uniqueCarriedContainer(containerName)
    local foundIndex = nil
    for index, item in ipairs(DGSell.state.items) do
        if not item.isSold and P.isContainerName(item.name) and P.isSameContainer(item.name, containerName) then
            if foundIndex then return nil end
            foundIndex = index
        end
    end
    return foundIndex
end

--- Replace a bag's contents with a fresh listing, keeping ticks on items that are still there.
---@param item table carried container row
---@param children table new child rows
local function setContents(item, children)
    local oldChildren, isUsed = item.contents or {}, {}
    for _, child in ipairs(children) do
        for oldIndex, oldChild in ipairs(oldChildren) do
            if not isUsed[oldIndex] and P.isSameItem(oldChild.name, child.name) then
                isUsed[oldIndex] = true
                child.isChecked = oldChild.isChecked and P.isChildGettable(child)
                break
            end
        end
    end
    item.contents = children
    local names = {}
    for _, child in ipairs(children) do names[#names + 1] = child.name end
    P.noteItemsSeen(names)
end

--- Forget a bag's saved list so the next [+] looks again.
local function markContentsChanged(item)
    item.contents, item.isOpen = nil, false
    item.note2 = "contents changed; click [+] to look again"
end

-- [PSEUDO] Your own "get" commands (or another package's), oldest first, waiting for the game's reply.
-- [PSEUDO] Bounded and short-lived, so a get that got no reply can't be matched to a later one.
local pendingGets = {}
local pendingGetLimit, pendingGetSeconds = 10, 15

--- Note a "get" sent outside a DGSell run ("get mouse", "get 2 mouse", "get dagger from chest"),
--- so the game's reply can teach which word the item answers to. "get all" and multi-word targets are skipped.
---@param command string What Mudlet sent to the game.
function P.noteOwnGet(command)
    -- [PSEUDO] A coins or strip job learns from its own gets (source "strip"), not as your get
    if DGSell.state.run or DGSell.state.containerJob or not DGSell.state.isLearnGets then return end
    local text = string.lower(P.trim(command))
    local target, container = string.match(text, "^get%s+(.-)%s+from%s+(.+)$")
    target = target or string.match(text, "^get%s+(.+)$")
    if not target then return end
    -- [PSEUDO] One word, optionally numbered: "mouse", "2 mouse", "2.mouse"
    local token = string.match(target, "^%d+%s+(%a[%w%-']*)$") or string.match(target, "^%d+%.(%a[%w%-']*)$")
        or string.match(target, "^(%a[%w%-']*)$")
    if not token or token == "all" then return end
    local pending = { token = token, isFromBag = container ~= nil }
    pendingGets[#pendingGets + 1] = pending
    while #pendingGets > pendingGetLimit do table.remove(pendingGets, 1) end
    -- [PSEUDO] Forget it if no reply comes in time
    tempTimer(pendingGetSeconds, function()
        for position, waiting in ipairs(pendingGets) do
            if waiting == pending then table.remove(pendingGets, position) return end
        end
    end)
end
DGSell.noteOwnGet = P.noteOwnGet

--- A reply to your own get: "You pick up a dead grey mouse." (ground) or "You remove the short carbide dagger
--- from your open handmade steelwood chest." (bag). The item answers to the word you used, so it goes in
--- keywords.txt. The word must start one of the item's words; a pending get that doesn't fit got no reply
--- (it missed) and is dropped, so a miss is never learned as a match.
---@param text string
function P.learnFromOwnGet(text)
    if #pendingGets == 0 then return end
    local itemName, isFromBag = string.match(text, "^You pick up (.-)%.%s*$"), false
    if not itemName then
        itemName = string.match(text, "^You remove (.-) from your .-%.%s*$")
        isFromBag = itemName ~= nil
    end
    if not itemName then return end
    for position, pending in ipairs(pendingGets) do
        if pending.isFromBag == isFromBag and P.startsAWord(itemName, pending.token) then
            for _ = 1, position do table.remove(pendingGets, 1) end
            if not P.isCoinName(itemName) then P.confirmKeyword(itemName, pending.token, true, "your get") end
            return
        end
    end
end

--- Bag lines you (or another package, such as containers) caused outside a DGSell run:
--- keep the window's bag lists current. Only a bag whose name matches one carried bag is updated.
---@param text string
---@return boolean isHandled
function P.onBagLine(text)
    -- [PSEUDO] Moving things yourself changes positions DGSell counts with: ask for a refresh before selling
    if string.find(text, "^You remove .- from your .-%.%s*$") or string.find(text, "^You place .- within your .-%.%s*$")
        or string.find(text, "^You drop .-%.%s*$") or string.find(text, "^You pick up .-%.%s*$")
    then
        if not DGSell.state.isInventoryStale then
            DGSell.state.isInventoryStale = true
            DGSell.state.message = "Inventory changed: it will be re-read before the next run."
            DGSell.render()
        end
    end
    local container, contentsText = string.match(text, "^Inside (.-) you see (.-)%.%s*$")
    if container then
        local index = uniqueCarriedContainer(container)
        if not index then return false end
        local item = DGSell.state.items[index]
        setContents(item, parseContents(contentsText))
        item.note2 = nil
        DGSell.render()
        return true
    end
    local removed, fromName = string.match(text, "^You remove (.-) from your (.-)%.%s*$")
    if removed then
        local index = uniqueCarriedContainer(fromName)
        local item = index and DGSell.state.items[index]
        if not item or not item.contents then return false end
        -- [PSEUDO] Same-named items are interchangeable, so drop the first one with that name
        for childIndex, child in ipairs(item.contents) do
            if P.isSameItem(child.name, removed) then
                table.remove(item.contents, childIndex)
                DGSell.render()
                return true
            end
        end
        markContentsChanged(item)
        DGSell.render()
        return true
    end
    local placed, intoName = string.match(text, "^You place (.-) within your (.-)%.%s*$")
    if placed then
        local index = uniqueCarriedContainer(intoName)
        local item = index and DGSell.state.items[index]
        if not item or not item.contents then return false end
        -- [PSEUDO] Where the game puts it in the list isn't known, and numbering depends on it
        markContentsChanged(item)
        DGSell.render()
        return true
    end
    return false
end

--- Stop waiting for a look reply.
local function endLook(note)
    local look = DGSell.state.look
    if not look then return end
    if look.timerId then killTimer(look.timerId) end
    DGSell.state.look = false
    local index = P.findCarried(look.name, false, true)
    if index and note then DGSell.state.items[index].note2 = note end
    if not index and note then DGSell.state.message = look.name .. ": " .. note end
    DGSell.render()
    -- [PSEUDO] Open all / a picked-up bag: carry on with the next bag (does nothing during a run)
    if not DGSell.state.preparing then
        -- [PSEUDO] Looked in at a shop: appraise the bag (hidden) before going on
        -- [PSEUDO] Not after a look for Get all, coins or an unlock: you're taking things out, not pricing the bag
        local isForPricing = not (look.isNoAppraise or DGSell.state.getAllAfterLook or DGSell.state.containerJob)
        if not note and isForPricing and P.queueBagAppraise(look.name, look.target) then
            P.startBagAppraiseSoon()
        else
            P.afterLook()
        end
    end
    -- [PSEUDO] This look was for selling a bag: go back to starting the run (it looks at the next bag, or starts)
    local preparing = DGSell.state.preparing
    if preparing then
        DGSell.state.preparing = false
        tempTimer(DGSell.config.gapSeconds, function()
            if DGSell.state.run then return end
            preparing.isFresh = true
            DGSell.state.confirm = preparing
            DGSell.startRun()
        end)
    end
end

-- [PSEUDO] Defined further down (the keyword question); looks use it too
P.askForKeyword = nil

-- [PSEUDO] A look learns its keyword the way a sale does: "2 bag" found nothing, so try plain "bag";
-- [PSEUDO] the reply names the bag the word picked ("Inside X you see ..."), which is a read-only check.

--- Next keyword for the looked-at bag; the plain/numbered checks start over.
local function nextLookKeyword(look)
    look.attempt = look.attempt + 1
    look.isPlainCheck, look.hadNumberedMiss = false, false
end

--- Send the look (or open) for the current keyword, or end the look when none is left.
P.sendLook = function(look)
    look.tries = look.tries + 1
    if look.tries > DGSell.config.maxKeywordTries + DGSell.config.maxChecks then
        return endLook("couldn't tell which bag the game means")
    end
    while look.candidates[look.attempt] and P.isRejected(look.name, look.candidates[look.attempt]) do
        look.attempt = look.attempt + 1
    end
    local token = look.candidates[look.attempt]
    local index = P.findCarried(look.name, false, true)
    if not token or look.attempt > DGSell.config.maxKeywordTries then
        look.keywordAsks = (look.keywordAsks or 0) + 1
        if look.keywordAsks > DGSell.config.maxKeywordAsks then return endLook("the game couldn't find it by any keyword") end
        if look.timerId then killTimer(look.timerId); look.timerId = false end
        local lookName = look.name
        return P.askForKeyword(lookName, "looking inside it",
            function(word)
                look.candidates, look.attempt, look.tries = P.withWordFirst(P.keywordCandidates(lookName), word), 1, 0
                look.isPlainCheck, look.hadNumberedMiss = false, false
                P.sendLook(look)
            end,
            function() endLook("the game couldn't find it by any keyword") end)
    end
    if not index then return endLook("it's no longer in your inventory") end
    look.token = token
    look.target = look.isPlainCheck and token or P.targetFor(index, token)
    if look.timerId then killTimer(look.timerId) end
    look.timerId = tempTimer(DGSell.config.lookTimeout, function() endLook("no answer from the game") end)
    DGSell.sendGame((look.phase == "opening" and "open " or "l in ") .. look.target)
end

--- Send a look (or open) for a carried container; read-only apart from an open you clicked.
---@param index number
---@param isOpenFirst boolean
function DGSell.lookInside(index, isOpenFirst)
    local item = DGSell.state.items[index]
    if not item or DGSell.state.run then return end
    if DGSell.state.look then
        DGSell.state.message = "Still waiting to look inside " .. DGSell.state.look.name .. "."
        return DGSell.render()
    end
    local candidates = P.keywordCandidates(item.name)
    if #candidates == 0 then
        item.note2 = "no keyword for this container"
        return DGSell.render()
    end
    item.isOpen, item.note2 = true, nil
    local nextPhase = isOpenFirst and "opening" or "looking"
    DGSell.state.look = {
        name = item.name, phase = nextPhase, nextPhase = nextPhase, candidates = candidates, attempt = 1,
        tries = 0, isPlainCheck = false, hadNumberedMiss = false, timerId = false, token = false, target = false,
    }
    -- [PSEUDO] Bag numbers come from the inventory list: read it again first when it may be out of date,
    -- [PSEUDO] so a look never aims at (or learns from) a bag that was moved or put away
    local readAt = DGSell.state.inventoryReadAt
    if DGSell.state.isInventoryStale or not readAt or os.time() - readAt > P.inventoryTrustSeconds then
        local look = DGSell.state.look
        look.phase = "inventory"
        look.timerId = tempTimer(DGSell.config.captureTimeout + DGSell.config.lookTimeout,
            function() endLook("no inventory listing from the game") end)
        DGSell.state.message = "Reading inventory before looking inside..."
        DGSell.render()
        return DGSell.sendGame("inventory")
    end
    DGSell.render()
    P.sendLook(DGSell.state.look)
end

--- Handle a line while a look is pending. Returns true when the line was the answer.
function P.onLookLine(text)
    local isAnswer = DGSell.onLookAnswer(text)
    if isAnswer and DGSell.state.isGagOn then P.gagLine() end
    return isAnswer
end

--- Handle a line while a look is pending. Returns true when the line was the answer.
function DGSell.onLookAnswer(text)
    local look = DGSell.state.look
    if look.phase == "inventory" then return false end
    local index = P.findCarried(look.name, false, true)
    local item = index and DGSell.state.items[index]
    local isPlain = look.target == look.token
    if look.phase == "opening" then
        local opened = string.match(text, "^You open (.-)%.%s*$")
        if opened and not P.isSameContainer(opened, look.name) then
            endLook("the game opened " .. opened .. " instead")
            return true
        end
        if opened or string.find(text, "^But it's already opened!") then
            if opened then P.confirmKeyword(look.name, look.token, nil, "bag look") end
            if item then item.name = string.gsub(item.name, "([Cc])losed", function(c) return c == "C" and "Open" or "open" end, 1) end
            look.name = item and item.name or look.name
            look.phase = "looking"
            P.sendLook(look)
            return true
        end
        if string.find(text, "^It's locked%.") then
            -- [PSEUDO] Remember it's locked: the bag row offers [Unlock] (a shop's locksmith, for silver)
            if item then item.isLocked = true end
            endLook("locked: a shop's locksmith can unlock it, for silver")
            return true
        end
    end
    local container, contentsText = string.match(text, "^Inside (.-) you see (.-)%.%s*$")
    if container then
        if item and P.isSameContainer(container, look.name) then
            if isPlain then P.learnFirstMatch(item.name, look.token, "bag look") else P.confirmKeyword(look.name, look.token, nil, "bag look") end
            setContents(item, parseContents(contentsText))
            endLook(nil)
            return true
        end
        -- [PSEUDO] Another bag answered: keep its list, learn from it, then try again
        local otherIndex = uniqueCarriedContainer(container)
        if otherIndex then setContents(DGSell.state.items[otherIndex], parseContents(contentsText)) end
        if not isPlain then
            look.isPlainCheck = true
        elseif not P.isInGameOrder(container) then
            endLook("the game showed " .. container .. ", which isn't in your inventory list; re-reading it")
            DGSell.state.isInventoryStale = true
            tempTimer(DGSell.config.gapSeconds, function() DGSell.refresh() end)
            return true
        else
            P.learnFirstMatch(container, look.token, "bag look")
            -- [PSEUDO] "2 bag" found nothing and plain "bag" is another bag: only one bag answers, not this one
            if look.hadNumberedMiss and not P.isRejected(look.name, look.token) then P.rejectKeyword(look.name, look.token) end
            if P.isRejected(look.name, look.token) then nextLookKeyword(look) else look.isPlainCheck = false end
        end
        P.sendLook(look)
        return true
    end
    if string.find(text, "^There is nothing inside that%.") then
        if item then setContents(item, {}) end
        endLook(nil)
        return true
    end
    if string.find(text, "^I don't see what you are referring to%.") then
        if not isPlain then
            -- [PSEUDO] A numbered miss proves nothing about the keyword: check the plain word next
            look.isPlainCheck, look.hadNumberedMiss = true, true
        else
            P.rejectKeyword(look.name, look.token)
            nextLookKeyword(look)
        end
        P.sendLook(look)
        return true
    end
    return false
end

--- Expand or collapse a bag in the window; every expand looks inside again.
function DGSell.toggleOpen(index)
    local item = DGSell.state.items[index]
    if not item or DGSell.state.run then return end
    if item.isOpen then
        item.isOpen = false
        return DGSell.render()
    end
    item.isOpen = true
    -- [PSEUDO] Every expand looks again (read-only), so the list matches the game; ticks are kept
    if not P.isClosedName(item.name) then return DGSell.lookInside(index, false) end
    DGSell.render()
end
-- [PSEUDO] END PROGRAM
