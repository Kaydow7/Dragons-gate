-- ================================================================
-- Title: actions/replies.lua (DGSell)
-- Purpose: Recognising the game's replies to sell, haggle, get, put, drop and appraise.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 2598-2714.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] Replies
-- ----------------------------------------------------------------

--- True when a line matches any of your own patterns of one kind.
local function matchesCustom(kind, text)
    for _, pattern in ipairs(DGSell.state.custom[kind] or {}) do
        local isOk, found = pcall(string.find, text, pattern)
        if isOk and found then return true end
    end
    return false
end

--- What a game line says about the current step, or nil. Lines come from Kaydow7's own logs.
---@param text string One game line (prompt removed).
---@return string|nil kind
---@return string|nil detail
---@return string|nil extra
function DGSell.classifyReply(text)
    local paid, soldName = string.match(text, "[Tt]he merchant hands you%s+([%d%a%+ ]-)%s+for%s+(.-)%.%s*$")
    if soldName then
        -- [PSEUDO] A haggle pays through the same line, after "After a(n) (un)successful bargaining session,"
        local haggle = (string.find(text, "unsuccessful bargaining", 1, true) and "failed")
            or (string.find(text, "successful bargaining", 1, true) and "won") or nil
        return "sold", soldName, paid, haggle
    end
    local appraisedName, offer = string.match(text, "^The merchant examines your (.-) and makes an initial offer of (.-)%.%s*$")
    if appraisedName then return "appraised", appraisedName, offer end
    local droppedName = string.match(text, "^You drop (.-)%.%s*$")
    if droppedName then return "dropped", droppedName end
    local removed, fromContainer = string.match(text, "^You remove (.-) from your (.-)%.%s*$")
    if removed then return "removed", removed, fromContainer end
    local placed, intoContainer = string.match(text, "^You place (.-) within your (.-)%.%s*$")
    if placed then return "placed", placed, intoContainer end
    if string.find(text, "^Sorry, not interested%.%s+We don't buy that kind of thing used%.") then return "refused", "won't buy it" end
    if string.find(text, "^That's not worth anything to me%.") then return "worthless", "says it's worthless" end
    -- [PSEUDO] Kaydow7's log, 2026-12-28: this shop doesn't take this kind of item at all. Move on; don't put it back
    if string.find(text, "^Sorry, we don't buy or repair that type of item%.") then return "refusedKeep", "doesn't buy that type of item" end
    if string.find(text, "You need to unready that item so I can look at it", 1, true) then return "equipped", text end
    if string.find(text, "^I don't see any \"[^\"]+\" in there!") then return "notInside", text end
    if string.find(text, "^It's closed!") then return "closed", text end
    if text == "No room in your inventory for that!" or text == "You don't have room in your inventory for that!" then
        return "full", text
    end
    if string.find(text, "^I don't see what you are referring to%.") then return "missing", text end
    if string.find(text, "^After an unsuccessful bargaining session,") then return "haggleFailed", text end
    -- [PSEUDO] Haggling needs an item worth 2 gold; under that the shop says this and sells nothing
    if string.find(text, "^That's not worth enough to make up for my time haggling%.") then return "tooCheap", text end
    local delay = string.match(text, "%[(%d+) sec%.? delay%]")
    if delay then return "delay", delay end
    if matchesCustom("stop", text) then return "stop", text end
    if matchesCustom("sold", text) then return "sold", nil end
    if matchesCustom("refuse", text) then return "refused", "won't buy it" end
    if matchesCustom("missing", text) then return "missing", text end
    return nil
end

--- Record a reply for the current step; resolve shortly after so lines arriving together combine.
function DGSell.noteReply(kind, detail, extra, haggle)
    local run = DGSell.state.run
    if not run or not run.isWaiting then return end
    if kind == "delay" then
        run.delaySeconds = tonumber(detail) or run.delaySeconds
        return
    end
    local entry = run.queue[run.position]
    -- [PSEUDO] Payment, removal and put-back lines name the item: it must be the one we meant
    if (kind == "sold" and detail) or kind == "removed" or kind == "placed" or kind == "dropped" or kind == "appraised" then
        if not P.isSameItem(detail, entry.name) and not (kind == "appraised" and entry.isChecking) then kind = "wrongItem" end
    end
    P.debugLog("reply: " .. kind .. (detail and (" (" .. tostring(detail) .. ")") or ""))
    if not run.best or P.priority[kind] > P.priority[run.best.kind] then
        run.best = { kind = kind, detail = detail, extra = extra, haggle = haggle }
    end
    if not run.settleId then
        run.settleId = tempTimer(DGSell.config.settleSeconds, function() DGSell.resolveStep() end)
    end
end

--- Every game line passes through here (cheap checks first).
---@param rawLine string
function DGSell.onLine(rawLine)
    local text = string.gsub(tostring(rawLine or ""), "^>%s*", "")
    local title = string.match(text, "^%[([^%]]+)%]$")
    if title then DGSell.state.roomTitle = title end
    -- [PSEUDO] The blank line before an inventory DGSell asked for is hidden too
    if DGSell.state.isGagNextInventory and P.trim(text) == "" then return P.gagLine() end
    if string.find(text, "^Items equipped:") or string.find(text, "^Items carried:") then
        P.beginSection(string.find(text, "^Items equipped:") and "equipped" or "carried")
        if DGSell.state.capture.isGagged then P.gagLine() end
        return
    end
    local capture = DGSell.state.capture
    if capture then
        if capture.isGagged then P.gagLine() end
        local totalLbs = string.match(text, "^Your inventory totals%s+([%d%.]+)%s+lbs?")
        if totalLbs then return P.commitCapture(totalLbs) end
        local silver, gold = string.match(text, "^You have (%d+) silver pieces? and (%d+) gold pieces?%.")
        if silver then
            capture.money.silver, capture.money.gold = tonumber(silver), tonumber(gold)
            return
        end
        local worth = string.match(text, "^You are carrying a total net worth of (%d+) silver%.")
        if worth then
            capture.money.worth = tonumber(worth)
            return
        end
        if string.find(text, "lb", 1, true) then P.captureRow(text) end
        return
    end
    local carried, carryMax = string.match(text, "^Carrying (%d+) out of (%d+) items")
    if carried then
        DGSell.state.carrying = { tonumber(carried), tonumber(carryMax) }
        return
    end
    if string.find(text, "merchant", 1, true) then P.noteShopLine(text) end
    if DGSell.state.bagAppraise and P.onBagAppraiseLine(text) then return end
    if DGSell.state.unlock and P.onUnlockLine(text) then return end
    if DGSell.state.look and P.onLookLine(text) then return end
    if not DGSell.state.run then P.learnFromOwnGet(text) end
    if not DGSell.state.run then P.onContainerLine(text) end
    if not DGSell.state.run and P.onBagLine(text) then return end
    local run = DGSell.state.run
    if run and run.isWaiting and P.runStep(run) ~= "inventory" then
        local kind, detail, extra, haggle = DGSell.classifyReply(text)
        if kind then DGSell.noteReply(kind, detail, extra, haggle) end
    end
end
-- [PSEUDO] END PROGRAM
