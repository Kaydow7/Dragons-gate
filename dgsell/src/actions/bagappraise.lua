-- ================================================================
-- Title: actions/bagappraise.lua (DGSell)
-- Purpose: Hidden bag appraisals: after DGSell looks in a bag at a shop (Open all, a picked-up bag, [+]), it sends
--          "shop appraise <bag>" and keeps the offer with what's inside (game/bagprices.lua). [Appraise bag] does one.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Only in a known shop: a room where a merchant has answered before (an offer, a payment,
--        a haggle) or where DGSell has offers or refusals saved. Setting: Selling -> "Appraise a bag after looking in
--        it at a shop" (appraiseBags, on by default). One at a time, at most 20 waiting, 6 s each; never during a run.
--        Reply: "The merchant examines your <bag> and makes an initial offer of <money>." (Kaydow7's logs).
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

local maxWaiting = 20

--- True when the room you're in is a shop DGSell has seen a merchant answer in.
function P.isKnownShop()
    local shop, state = P.currentShop(), DGSell.state
    return (state.knownShops[shop] or state.appraisals[shop] or state.refusals[shop] or state.haggleStats[shop]) and true or false
end

--- A merchant's line ("The merchant ...", "After a(n) ... bargaining session, the merchant ...") marks this room a shop.
---@param text string
function P.noteShopLine(text)
    if string.find(text, "^The merchant ") or string.find(text, "^After an? %a+ bargaining session, the merchant ") then
        DGSell.state.knownShops[P.currentShop()] = true
    end
end

--- Add a bag to the waiting list. Automatic ones need the setting and a known shop; a click needs neither.
---@param bagName string
---@param target string the word that worked for it ("sack", "2 sack")
---@param isClicked boolean|nil
---@return boolean queued
function P.queueBagAppraise(bagName, target, isClicked)
    if DGSell.state.run or not target or target == "" then return false end
    if not isClicked and not (DGSell.state.isAppraiseBags and P.isKnownShop()) then return false end
    -- [PSEUDO] A bag on your no-sell list is never sold: no automatic appraisal for it
    if not isClicked and P.personalNoSell(bagName) then return false end
    local queue = DGSell.state.bagAppraiseQueue
    if #queue >= maxWaiting then return false end
    for _, waiting in ipairs(queue) do
        if waiting.name == bagName then return false end
    end
    queue[#queue + 1] = { name = bagName, target = target }
    return true
end

--- End the current appraisal and go on: the next bag, else whatever was waiting on the look (Open all, pick-ups).
local function finish(note)
    local current = DGSell.state.bagAppraise
    if not current then return end
    if current.timerId then killTimer(current.timerId) end
    DGSell.state.bagAppraise = false
    local index = P.findCarried(current.name, false, true)
    if index and note then DGSell.state.items[index].note2 = note end
    DGSell.render()
    if #DGSell.state.bagAppraiseQueue > 0 then
        tempTimer(DGSell.config.gapSeconds, function() P.nextBagAppraise() end)
    else
        P.afterLook()
    end
end

--- Send the next waiting appraisal (hidden while Hide is on). Waits while anything else is going on.
function P.nextBagAppraise()
    local state = DGSell.state
    if state.bagAppraise or state.run or state.look or state.capture or state.unlock or state.containerJob then return end
    local nextBag = table.remove(state.bagAppraiseQueue, 1)
    if not nextBag then return end
    if not P.findCarried(nextBag.name, false, true) then return P.nextBagAppraise() end
    state.bagAppraise = { name = nextBag.name, timerId = false }
    state.bagAppraise.timerId = tempTimer(DGSell.config.lookTimeout, function() finish("no appraisal from the shop") end)
    DGSell.sendGame("shop appraise " .. nextBag.target, true)
end

--- Start the waiting appraisals after the usual pause.
function P.startBagAppraiseSoon()
    tempTimer(DGSell.config.gapSeconds, function() P.nextBagAppraise() end)
end

--- Handle a line while a bag appraisal is waiting. Returns true when it was the answer.
---@param text string
function P.onBagAppraiseLine(text)
    local current = DGSell.state.bagAppraise
    -- [PSEUDO] The shop's greeting before its answer is part of DGSell's hidden appraisal too
    if string.find(text, "^You step forward and speak with the proprietor") then
        if DGSell.state.isGagOn then P.gagLine() end
        return true
    end
    local kind, detail, extra = DGSell.classifyReply(text)
    if kind == "appraised" and P.isSameContainer(detail, current.name) then
        if DGSell.state.isGagOn then P.gagLine() end
        local index = P.findCarried(current.name, false, true)
        P.recordBagAppraisal(current.name, extra, index and P.bagContentNames(DGSell.state.items[index]) or nil)
        finish(nil)
        return true
    end
    if kind == "missing" or kind == "refused" or kind == "worthless" then
        if DGSell.state.isGagOn then P.gagLine() end
        finish(kind == "missing" and "the shop couldn't find it to appraise" or "this shop won't appraise it")
        return true
    end
    return false
end

--- [Appraise bag]: appraise one carried bag now (works in any room; the shop answers or it times out).
---@param index number
function DGSell.appraiseBag(index)
    local item = DGSell.state.items[index]
    if not item or DGSell.state.run then return end
    local candidates = P.keywordCandidates(item.name)
    if not candidates[1] then
        item.note2 = "no keyword for this container"
        return DGSell.render()
    end
    if P.queueBagAppraise(item.name, P.targetFor(index, candidates[1]), true) then P.nextBagAppraise() end
    DGSell.render()
end
-- [PSEUDO] END PROGRAM
