-- ================================================================
-- Title: actions/runs.lua (DGSell)
-- Purpose: Runs: selling, haggling, getting, dropping and appraising ticked items one at a time.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 2715-3491.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] The run: carried items are sold; bag items are taken out, sold, and put back if unsold
-- ----------------------------------------------------------------

--- The game command for a sale.
local function commandFor(kind, target)
    if kind == "haggle" then return "shop haggle sell " .. target .. " confirm" end
    return "shop sell " .. target .. " confirm"
end

--- The game command for the run's action on one target ("dagger", "2 dagger").
local function actionCommand(kind, target)
    if kind == "drop" then return "drop " .. target end
    if kind == "appraise" then return "shop appraise " .. target end
    return commandFor(kind, target)
end

local function clearRunTimers(run)
    if not run then return end
    for _, key in ipairs({ "timeoutId", "settleId", "nextId" }) do
        if run[key] then killTimer(run[key]); run[key] = false end
    end
end

--- Show a result on the window row for this entry.
local function setResult(entry, text)
    if entry.child then
        entry.child.result = text
    else
        local index = P.findCarried(entry.name, true)
        if index then DGSell.state.items[index].result = text end
    end
end

--- Send a command and wait for its reply.
local function sendAndWait(run, command, timeoutSeconds)
    run.best, run.delaySeconds, run.isWaiting, run.settleId = nil, nil, true, false
    run.lastCommand = command
    DGSell.sendGame(command)
    run.timeoutId = tempTimer(timeoutSeconds or DGSell.config.replyTimeout, function()
        DGSell.stop("No reply I recognise to '" .. command .. "' within " .. (timeoutSeconds or DGSell.config.replyTimeout)
            .. "s; stopped to be safe. If the game did answer, add that line to DGSell-data/sell-patterns.txt.")
    end)
end

--- Wait, then run the next step (uses a reported delay when there was one).
local function later(run, isAfterReply)
    local waitSeconds = (isAfterReply and run.delaySeconds) and (run.delaySeconds + DGSell.config.delayPadding)
        or DGSell.config.gapSeconds
    run.nextId = tempTimer(waitSeconds, function() DGSell.sendStep() end)
end

--- Finish the current entry and move to the next.
local function nextEntry(run)
    run.doneCount = run.doneCount + 1
    run.position = run.position + 1
    DGSell.render()
    later(run, true)
end

--- True when a not-yet-confirmed keyword could also pick another item you carry, so it needs checking.
---@param itemName string
---@param token string
---@return boolean isUnsure
local function needsCheck(itemName, token)
    if P.isConfirmed(itemName, token) then return false end
    local isSelfSeen = false
    for _, name in ipairs(P.gameOrder()) do
        if not isSelfSeen and P.isSameItem(name, itemName) then
            isSelfSeen = true
        elseif #P.knownKeywords(name) > 0 and P.answersTo(name, token) then
            return true
        elseif #P.knownKeywords(name) == 0 and P.startsAWord(name, token) and not P.isRejected(name, token) then
            return true
        end
    end
    return false
end

-- [PSEUDO] Defined below; sendStep can end an item the same way
local afterUnsold

--- Keep a shop's offer. A bag's offer is kept with what's inside (not during a sale: it's being emptied then).
local function recordOffer(entry, offerText, isCheck)
    if P.isContainerName(entry.name) and not entry.child then
        local index = P.findCarried(entry.name, true, true)
        local contents = (not isCheck and index) and P.bagContentNames(DGSell.state.items[index]) or nil
        return P.recordBagAppraisal(entry.name, offerText, contents)
    end
    P.recordAppraisal(entry.name, offerText)
end

--- Ask you for an item's keyword. Anything waiting (a run, a look) pauses until you answer:
--- "dgsell keyword <word>" calls onRetry after saving your word as the item's first keyword; [Skip] calls onSkip.
---@param itemName string
---@param reason string
---@param onRetry function
---@param onSkip function
P.askForKeyword = function(itemName, reason, onRetry, onSkip)
    DGSell.state.keywordAsk = { name = itemName, reason = reason, onRetry = onRetry, onSkip = onSkip }
    P.debugLog("asking for a keyword: " .. itemName .. " (" .. reason .. ")")
    cecho("<orange>[DGSell]<reset> <yellow>I can't work out the keyword for the " .. P.plain(P.keyName(itemName)) .. " ("
        .. P.plain(reason) .. ").<reset> Type <cyan>dgsell keyword <word><reset> or ")
    cechoLink("<cyan>[Skip]<reset>", function() DGSell.skipKeyword() end, "Give up on this item", true)
    echo("\n")
    DGSell.render()
end

--- Your answer: try <word> for the item DGSell asked about.
---@param word string
function DGSell.answerKeyword(word)
    local ask = DGSell.state.keywordAsk
    if not ask then return P.say("DGSell isn't waiting for a keyword.") end
    word = string.lower(P.trim(word or ""))
    if not string.match(word, "^[%w'%-]+$") then return P.say("Type one word, for example: dgsell keyword dagger") end
    DGSell.state.keywordAsk = false
    P.confirmKeyword(ask.name, word, true, "you typed it")
    P.say("Trying '" .. word .. "' for the " .. P.keyName(ask.name) .. ".")
    ask.onRetry(word)
end

--- Give up on the item DGSell asked about.
function DGSell.skipKeyword()
    local ask = DGSell.state.keywordAsk
    if not ask then return end
    DGSell.state.keywordAsk = false
    ask.onSkip()
end

--- Pause the run with a yes/no question (window buttons, clickable in the main window, or "dgsell yes|no").
---@param run table
---@param question string
---@param onYes function
---@param onNo function
local function askDuringRun(run, question, onYes, onNo)
    run.prompt = { text = question, onYes = onYes, onNo = onNo }
    P.debugLog("asking: " .. question)
    cecho("<orange>[DGSell]<reset> <yellow>" .. question .. "<reset> ")
    cechoLink("<green>[Yes]<reset>", function() DGSell.answerPrompt(true) end, "Yes", true)
    echo(" ")
    cechoLink("<cyan>[No]<reset>", function() DGSell.answerPrompt(false) end, "No", true)
    echo("\n")
    DGSell.render()
end

--- Answer the run's question.
---@param isYes boolean
function DGSell.answerPrompt(isYes)
    local run = DGSell.state.run
    if not run or not run.prompt then return end
    local prompt = run.prompt
    run.prompt = nil
    P.debugLog("answer: " .. (isYes and "yes" or "no"))
    if isYes then prompt.onYes() else prompt.onNo() end
end

--- Free spaces now, counting things taken out (and kept) since the last inventory read.
local function freeSlotsNow(run)
    return DGSell.config.carryLimit - P.carryCount() - (run.extraCarried or 0)
end

--- Skip the rest of a bag's queued items: "left" (sold with the bag) or "kept" (bag not sold either).
local function skipRestOfBag(run, bagName, isSellingBag)
    for index = run.position, #run.queue do
        local queued = run.queue[index]
        if queued.bagSale == bagName then
            if queued.isBagItself then
                queued.isSkipped = not isSellingBag
                queued.skipText = "kept"
            else
                queued.isSkipped = true
                if queued.child then queued.child.isLeftForBag = isSellingBag or nil end
                queued.skipText = isSellingBag and "left inside; sold with the bag" or "left inside"
            end
        end
    end
end

--- Things still in a bag that weren't meant to stay there (couldn't be taken out).
local function leftoversIn(bagName)
    local index = P.findCarried(bagName, false, true)
    local bag = index and DGSell.state.items[index]
    local count = 0
    for _, child in ipairs(bag and bag.contents or {}) do
        if not child.isTaken and not child.isLeftForBag and not child.isGoesWithBag then count = count + 1 end
    end
    return count
end

--- Short bag name for questions ("open faded bronze coffer" -> "faded bronze coffer").
local function bagLabel(bagName)
    return P.keyName(bagName)
end

--- Out of guesses for a run item: ask you (twice at most), else do what giveUp does.
local function askOrGiveUp(run, entry, reason, giveUp)
    entry.keywordAsks = (entry.keywordAsks or 0) + 1
    if not DGSell.config.isLive then
        setResult(entry, reason .. " (would ask you for a keyword)")
        return nextEntry(run)
    end
    if entry.keywordAsks > DGSell.config.maxKeywordAsks then return giveUp() end
    return P.askForKeyword(entry.name, reason,
        function(word)
            entry.candidates = P.withWordFirst(P.keywordCandidates(entry.name), word)
            entry.attempt, entry.checkCount = 1, 0
            entry.verifiedTarget, entry.isPlainCheck, entry.hadNumberedMiss = nil, false, false
            later(run, false)
        end,
        giveUp)
end

--- Send (or, in dry-run, show) the current step of the current entry.
function DGSell.sendStep()
    local run = DGSell.state.run
    if not run then return end
    run.nextId = false
    local entry = run.queue[run.position]
    if not entry then return DGSell.finishRun() end
    if run.prompt or DGSell.state.keywordAsk then return end
    if entry.isSkipped then
        setResult(entry, entry.skipText or "skipped")
        run.doneCount = run.doneCount + 1
        run.position = run.position + 1
        DGSell.render()
        return DGSell.sendStep()
    end
    -- [PSEUDO] Emptying a bag: each thing taken out (and kept) needs a free space; ask when there is none
    if DGSell.config.isLive and entry.bagSale and entry.step == "get" and entry.needsSlot and freeSlotsNow(run) < 1 then
        return askDuringRun(run, "There is no room to sell the items in the " .. bagLabel(entry.bagSale) .. ". Sell it anyway?",
            function()
                skipRestOfBag(run, entry.bagSale, true)
                DGSell.sendStep()
            end,
            function()
                skipRestOfBag(run, entry.bagSale, false)
                DGSell.sendStep()
            end)
    end
    if DGSell.config.isLive and entry.isBagItself and entry.step == "sell" and not entry.isLeftoverAsked then
        local leftovers = leftoversIn(entry.name)
        if leftovers > 0 then
            entry.isLeftoverAsked = true
            return askDuringRun(run, string.format("%d thing%s couldn't be taken out of the %s. Sell it anyway?", leftovers,
                leftovers == 1 and "" or "s", bagLabel(entry.name)),
                function() DGSell.sendStep() end,
                function()
                    entry.isSkipped, entry.skipText = true, "kept"
                    DGSell.sendStep()
                end)
        end
    end
    -- [PSEUDO] An item's first step re-reads its keywords: an earlier item in this run may have taught one
    -- [PSEUDO] (a sale, a check, or your "dgsell keyword"), so a look-alike doesn't ask you again
    if not entry.isKeywordFresh then
        entry.isKeywordFresh = true
        entry.candidates, entry.attempt = P.keywordCandidates(entry.name), 1
    end
    -- [PSEUDO] Skip guesses turned down since the queue was built (bounded by the candidate list)
    while entry.attempt < #entry.candidates and P.isRejected(entry.name, entry.candidates[entry.attempt]) do
        entry.attempt = entry.attempt + 1
    end
    local token = entry.candidates[entry.attempt]
    if (not token or P.isRejected(entry.name, token)) and (entry.step == "get" or entry.step == "sell") then
        return askOrGiveUp(run, entry, "no guess left to try", function()
            if entry.step == "get" then
                setResult(entry, "no keyword left to try; skipped")
                return nextEntry(run)
            end
            return afterUnsold(run, entry, "no keyword left to try")
        end)
    end
    local containerIndex = entry.from and P.findCarried(entry.from, false, true)
    if entry.from and not containerIndex then
        setResult(entry, "its bag is gone; skipped")
        return nextEntry(run)
    end
    if not DGSell.config.isLive then
        local command
        if entry.isBagItself then
            command = "(after emptying it) " .. actionCommand(run.kind, P.targetFor(P.findCarried(entry.name, true), token))
        elseif entry.isGetOnly then
            local container = DGSell.state.items[containerIndex]
            command = "get " .. P.childTargetFor(container, entry.childIndex, token) .. " from "
                .. P.containerTargetFor(containerIndex) .. (entry.bagSale and " (kept)" or "")
        elseif entry.from then
            local container = DGSell.state.items[containerIndex]
            command = "get " .. P.childTargetFor(container, entry.childIndex, token) .. " from "
                .. P.containerTargetFor(containerIndex) .. ", then " .. actionCommand(run.kind, token .. "...")
                .. " (number worked out after it's out)"
                .. (entry.bagSale and ", kept if unsold" or (run.kind == "drop" and "" or ", put back unless sold"))
        else
            command = actionCommand(run.kind, P.targetFor(P.findCarried(entry.name, true), token))
            if needsCheck(entry.name, token) then
                command = (run.kind == "drop") and ("nothing: not sure which item '" .. token .. "' means")
                    or ("shop appraise " .. P.targetFor(P.findCarried(entry.name, true), token) .. " first (to check the keyword), then " .. command)
            end
        end
        P.say("[dry-run] would send: " .. command)
        setResult(entry, "dry-run")
        if entry.child and (entry.isGetOnly or entry.bagSale) then entry.child.dryTaken = true end
        run.doneCount = run.doneCount + 1
        run.position = run.position + 1
        DGSell.render()
        run.nextId = tempTimer(DGSell.config.dryRunStep, function() DGSell.sendStep() end)
        return
    end
    if entry.step == "get" then
        local container = DGSell.state.items[containerIndex]
        setResult(entry, "taking it out...")
        DGSell.render()
        entry.lastTarget = P.childTargetFor(container, entry.childIndex, token)
        return sendAndWait(run, "get " .. entry.lastTarget .. " from "
            .. P.containerTargetFor(containerIndex))
    elseif entry.step == "inventory" then
        return sendAndWait(run, "inventory", DGSell.config.captureTimeout + DGSell.config.replyTimeout)
    elseif entry.step == "sell" then
        local index = P.findCarried(entry.name, true)
        if not index then
            setResult(entry, "not in your inventory; skipped")
            return nextEntry(run)
        end
        setResult(entry, run.kind == "drop" and "dropping..." or (run.kind == "appraise" and "appraising..." or "selling..."))
        DGSell.render()
        local isSaleKind = run.kind == "sell" or run.kind == "haggle" or run.kind == "appraise"
        if not entry.verifiedTarget and needsCheck(entry.name, token) then
            if not isSaleKind then
                return afterUnsold(run, entry, "not sure which item '" .. token .. "' means; sell or appraise it once first")
            end
            -- [PSEUDO] Ask the merchant first: the reply names the item this keyword picks; nothing is sold
            entry.isChecking = true
            entry.checkTarget = entry.isPlainCheck and token or P.targetFor(index, token)
            entry.lastTarget = entry.checkTarget
            setResult(entry, "checking '" .. entry.checkTarget .. "'...")
            DGSell.render()
            return sendAndWait(run, "shop appraise " .. entry.checkTarget)
        end
        entry.lastTarget = entry.verifiedTarget or P.targetFor(index, token)
        return sendAndWait(run, actionCommand(run.kind, entry.lastTarget))
    elseif entry.step == "put" then
        local index = P.findCarried(entry.name, true)
        if not index then
            setResult(entry, "not in your inventory to put back")
            return nextEntry(run)
        end
        return sendAndWait(run, "put " .. P.targetFor(index, token) .. " in " .. P.containerTargetFor(containerIndex))
    end
end

--- The run asked for an inventory listing and it arrived.
function DGSell.onRunInventory()
    local run = DGSell.state.run
    if not run or P.runStep(run) ~= "inventory" then return end
    run.isWaiting = false
    if run.timeoutId then killTimer(run.timeoutId); run.timeoutId = false end
    local entry = run.queue[run.position]
    entry.step = "sell"
    run.extraCarried = 0
    DGSell.render()
    later(run, false)
end

--- After a sale didn't happen: bag items go back in their bag, carried items just move on.
afterUnsold = function(run, entry, text, isRefusal)
    setResult(entry, text)
    if entry.bagSale and not entry.isBagItself then
        if isRefusal then
            -- [PSEUDO] This shop won't buy it: back in the bag, so it goes with the bag
            entry.step, entry.unsoldText, entry.isGoesWithBag = "put", text, true
            DGSell.render()
            return later(run, true)
        end
        setResult(entry, text .. "; kept")
        return nextEntry(run)
    end
    if not entry.from then
        local index = P.findCarried(entry.name, true)
        if index then DGSell.state.items[index].isChecked = false end
    end
    if entry.from then
        entry.step = "put"
        entry.unsoldText = text
        DGSell.render()
        return later(run, true)
    end
    return nextEntry(run)
end

--- Decide what the reply to the current step means, then continue.
function DGSell.resolveStep()
    local run = DGSell.state.run
    if not run or not run.isWaiting then return end
    run.isWaiting = false
    run.settleId = false
    if run.timeoutId then killTimer(run.timeoutId); run.timeoutId = false end
    local entry = run.queue[run.position]
    local outcome = run.best and run.best.kind
    local detail = run.best and run.best.detail
    if outcome == "wrongItem" then
        setResult(entry, "stopped")
        return DGSell.stop("The game named '" .. tostring(detail) .. "', not '" .. entry.name
            .. "'. Stopped; re-reading your inventory.", true)
    elseif outcome == "stop" or outcome == "full" then
        setResult(entry, "stopped")
        return DGSell.stop("The game said: " .. tostring(detail))
    end
    if entry.step == "get" then
        local getToken = entry.candidates[entry.attempt]
        if outcome == "removed" then P.confirmKeyword(entry.name, getToken, nil, "run") end
        if outcome == "notInside" and entry.lastTarget == getToken then P.rejectKeyword(entry.name, getToken) end
        if outcome == "removed" and entry.isGetOnly then
            entry.child.isTaken, entry.child.isGot = true, true
            if entry.needsSlot then run.extraCarried = (run.extraCarried or 0) + 1 end
            setResult(entry, entry.bagSale and "taken out (kept)" or "taken out")
            return nextEntry(run)
        elseif outcome == "removed" then
            entry.child.isTaken = true
            entry.step = "inventory"
            setResult(entry, "taken out")
            DGSell.render()
            return later(run, true)
        elseif outcome == "notInside" and entry.attempt < math.min(#entry.candidates, DGSell.config.maxKeywordTries) then
            entry.attempt = entry.attempt + 1
            return later(run, true)
        end
        if outcome == "closed" then
            setResult(entry, "bag is closed; skipped")
            return nextEntry(run)
        end
        return askOrGiveUp(run, entry, "the game didn't find it in the bag", function()
            setResult(entry, "couldn't take it out; skipped")
            return nextEntry(run)
        end)
    elseif entry.step == "sell" then
        local token = entry.candidates[entry.attempt]
        local function learnToken() P.confirmKeyword(entry.name, token, nil, "run") end
        if entry.isChecking then
            -- [PSEUDO] Reply to the "shop appraise" check
            entry.isChecking = false
            entry.checkCount = (entry.checkCount or 0) + 1
            local isPlain = entry.checkTarget == token
            local isOutOfChecks = entry.checkCount >= DGSell.config.maxChecks
            if outcome == "appraised" and P.isSameItem(detail, entry.name) then
                if isPlain then P.learnFirstMatch(detail, token, "run") else P.confirmKeyword(entry.name, token, true, "run") end
                recordOffer(entry, tostring(run.best.extra), true)
                if run.kind == "appraise" then
                    entry.isAppraised = true
                    return afterUnsold(run, entry, "offer: " .. tostring(run.best.extra))
                end
                entry.verifiedTarget = entry.checkTarget
                return later(run, true)
            elseif outcome == "appraised" then
                -- [PSEUDO] It picked another item: learn from that, then try again (plain keyword if numbered)
                if isPlain then
                    P.learnFirstMatch(detail, token, "run")
                    -- [PSEUDO] "2 x" found nothing and plain "x" is another item: only one item answers, not this one
                    if entry.hadNumberedMiss and not P.isRejected(entry.name, token) then P.rejectKeyword(entry.name, token) end
                else
                    entry.isPlainCheck = true
                end
                if P.isRejected(entry.name, token) then
                    -- [PSEUDO] The item came before the one the game picked, so this word isn't its keyword
                    entry.isPlainCheck, entry.hadNumberedMiss = false, false
                    if entry.attempt >= math.min(#entry.candidates, DGSell.config.maxKeywordTries) then
                        return askOrGiveUp(run, entry, "no guess picked it", function()
                            return afterUnsold(run, entry, "no keyword worked")
                        end)
                    end
                    entry.attempt = entry.attempt + 1
                elseif isPlain then
                    entry.isPlainCheck = false
                end
            elseif outcome == "missing" and isPlain then
                P.rejectKeyword(entry.name, token)
                entry.isPlainCheck, entry.hadNumberedMiss = false, false
                if entry.attempt >= math.min(#entry.candidates, DGSell.config.maxKeywordTries) then
                    return askOrGiveUp(run, entry, "the merchant didn't find it by any guess", function()
                        return afterUnsold(run, entry, "no keyword worked")
                    end)
                end
                entry.attempt = entry.attempt + 1
            elseif outcome == "missing" then
                entry.isPlainCheck, entry.hadNumberedMiss = true, true
            else
                return afterUnsold(run, entry, "the merchant wouldn't look at it")
            end
            if isOutOfChecks then
                return askOrGiveUp(run, entry, "couldn't tell which item '" .. token .. "' means", function()
                    return afterUnsold(run, entry, "couldn't tell which item '" .. token .. "' means")
                end)
            end
            return later(run, true)
        end
        if outcome == "missing" and entry.lastTarget == token then P.rejectKeyword(entry.name, token) end
        if outcome == "sold" or outcome == "dropped" then
            -- [PSEUDO] Sold or dropped: either way it is no longer carried
            local index = P.findCarried(entry.name, true)
            if index then DGSell.state.items[index].isSold, DGSell.state.items[index].isChecked = true, false end
            if entry.child then entry.child.isSold = true end
            entry.isSold = true
            learnToken()
            if outcome == "sold" then
                local paidText = tostring(run.best.extra or "")
                local offerSilver = run.kind == "haggle" and not P.isContainerName(entry.name)
                    and DGSell.silverValue(P.offerHere(entry.name) or "") or nil
                P.recordSale(os.date("%Y-%m-%d %H:%M"), P.currentShop(), entry.name, paidText, run.kind, token,
                    { haggle = run.best.haggle, offerSilver = offerSilver })
                local paidSilver = DGSell.silverValue(paidText)
                if offerSilver and paidSilver then
                    -- [PSEUDO] Haggled with a known offer: add both up for the summary
                    run.haggleOffer = (run.haggleOffer or 0) + offerSilver
                    run.hagglePaid = (run.hagglePaid or 0) + paidSilver
                    run.haggleCount = (run.haggleCount or 0) + 1
                end
            end
            setResult(entry, outcome)
            return nextEntry(run)
        elseif outcome == "appraised" then
            learnToken()
            recordOffer(entry, tostring(run.best.extra), false)
            entry.isAppraised = true
            return afterUnsold(run, entry, "offer: " .. tostring(run.best.extra))
        elseif outcome == "missing" and entry.attempt < math.min(#entry.candidates, DGSell.config.maxKeywordTries) then
            entry.attempt = entry.attempt + 1
            entry.verifiedTarget, entry.isPlainCheck = nil, false
            setResult(entry, "retrying as '" .. entry.candidates[entry.attempt] .. "'")
            DGSell.render()
            return later(run, true)
        elseif outcome == "refused" or outcome == "worthless" then
            P.recordRefusal(entry.name, detail)
            return afterUnsold(run, entry, P.currentShop() .. " " .. detail, true)
        elseif outcome == "refusedKeep" then
            -- [PSEUDO] Remembered as refused here; the item stays where it is now (out of its bag), unticked
            P.recordRefusal(entry.name, detail)
            local index = P.findCarried(entry.name, true)
            if index then DGSell.state.items[index].isChecked = false end
            if entry.child then entry.child.isGot, entry.child.isChecked = true, false end
            setResult(entry, P.currentShop() .. " " .. detail .. "; left in your inventory")
            return nextEntry(run)
        elseif outcome == "haggleFailed" then
            return afterUnsold(run, entry, "haggle failed; kept")
        elseif outcome == "tooCheap" then
            -- [PSEUDO] Under 2 gold: nothing sold. A bag's item goes back and is sold with the bag; others are offered after
            P.noteTooCheap(entry.name)
            if not entry.bagSale or entry.isBagItself then
                run.tooCheap = run.tooCheap or {}
                table.insert(run.tooCheap, entry.name)
            end
            return afterUnsold(run, entry, "under 2 gold to haggle", entry.bagSale ~= nil)
        elseif outcome == "equipped" then
            return afterUnsold(run, entry, "the game picked an equipped item")
        end
        return askOrGiveUp(run, entry, "the merchant didn't find it by any guess", function()
            return afterUnsold(run, entry, "not found by any keyword")
        end)
    elseif entry.step == "put" then
        if outcome == "placed" then
            local index = P.findCarried(entry.name, true)
            if index then table.remove(DGSell.state.items, index) end
            entry.child.isTaken = false
            entry.child.isChecked = false
            if entry.isGoesWithBag then entry.child.isGoesWithBag = true end
            setResult(entry, (entry.unsoldText or "unsold") .. (entry.isGoesWithBag and "; back in, sold with the bag" or "; put back"))
            return nextEntry(run)
        end
        return DGSell.stop("Couldn't put " .. entry.name .. " back; it is in your inventory.", true)
    end
end

--- Show "Sell N items?" / "Take out N items?" before anything happens.
---@param kind string "sell", "haggle" or "get"
---@param containerName string|nil For "get": only this bag (nil = every bag).
function DGSell.askConfirm(kind, containerName)
    if DGSell.state.run then return end
    local count = (kind == "get" and P.getCount(containerName))
        or ((kind == "drop" or kind == "appraise") and P.actionCount()) or P.checkedCount()
    if count == 0 then return end
    if count > DGSell.config.maxQueue then
        DGSell.state.message = string.format("Tick at most %d items per run.", DGSell.config.maxQueue)
        return DGSell.render()
    end
    local text = string.format("%d item%s", count, count == 1 and "" or "s")
    local note = nil
    local freeSlots = math.max(0, DGSell.config.carryLimit - P.carryCount())
    if kind == "get" and count > freeSlots then
        note = string.format("Only %d free slot%s: it stops when you're full.", freeSlots, freeSlots == 1 and "" or "s")
    end
    if kind == "drop" then note = "They're left on the ground." end
    if kind ~= "get" then
        local bagCount = 0
        for _, item in ipairs(DGSell.state.items) do
            if item.isChecked and P.isTickable(item) and P.isContainerName(item.name) and (not item.contents or #item.contents > 0) then
                bagCount = bagCount + 1
            end
        end
        if bagCount > 0 then
            local bagNote = (kind == "sell" or kind == "haggle")
                and "Bags are emptied first; what this shop won't buy stays in and goes with the bag."
                or string.format("%d bag%s not known to be empty: it goes as it is.", bagCount, bagCount == 1 and "" or "s")
            note = note and (note .. " " .. bagNote) or bagNote
        end
    end
    DGSell.state.confirm = { kind = kind, text = text, note = note, container = containerName }
    DGSell.render()
end

--- Say which items were under 2 gold to haggle, with [Sell them] (ticks only those, then asks as [Sell] does).
---@param names table item names
function P.offerNormalSale(names)
    DGSell.state.sellThem = names
    local count = #names
    cecho(string.format("<orange>[DGSell]<reset> %d item%s under 2 gold here, not haggled: ", count, count == 1 and "" or "s"))
    cechoLink("<cyan>[Sell them]<reset>", function() DGSell.sellAtNormalPrice(names) end, "Sell them at the shop's normal price", true)
    echo("\n")
end

--- Tick just these items (carried, or loose in a bag) and ask to sell them at the normal price.
---@param names table item names
function DGSell.sellAtNormalPrice(names)
    if DGSell.state.run then return end
    DGSell.state.sellThem = false
    local wanted = {}
    for _, name in ipairs(names) do wanted[P.comparableName(name)] = true end
    DGSell.checkAll(false)
    for _, item in ipairs(DGSell.state.items) do
        if wanted[P.comparableName(item.name)] and P.isSellable(item) then item.isChecked = true end
        for _, child in ipairs(item.contents or {}) do
            if wanted[P.comparableName(child.name)] and P.isChildSellable(child) then child.isChecked = true end
        end
    end
    DGSell.askConfirm("sell")
end

--- Build the queue and start: carried items bottom-up (numbers of waiting items stay valid), then bag items.
function DGSell.startRun()
    local confirm = DGSell.state.confirm
    if not confirm or DGSell.state.run then return end
    -- [PSEUDO] Numbers must match the game: re-read the inventory first when the last read is old
    local readAt = DGSell.state.inventoryReadAt or DGSell.state.lastCaptureAt or 0
    if not confirm.isFresh and (DGSell.state.isInventoryStale or os.time() - readAt > DGSell.config.freshSeconds) then
        DGSell.state.confirm, DGSell.state.pendingConfirm = false, confirm
        DGSell.state.message = "Checking your inventory first..."
        DGSell.render()
        DGSell.sendGame("inventory")
        tempTimer(DGSell.config.captureTimeout + DGSell.config.replyTimeout, function()
            if DGSell.state.pendingConfirm == confirm then
                DGSell.state.pendingConfirm = false
                DGSell.state.message = "The inventory didn't come back, so nothing was started."
                DGSell.render()
            end
        end)
        return
    end
    local isPlainSale = confirm.kind == "sell" or confirm.kind == "haggle"
    -- [PSEUDO] Selling a bag: look inside it first (fresh), one bag at a time, before anything is sent
    if isPlainSale then
        confirm.looked = confirm.looked or {}
        for index, item in ipairs(DGSell.state.items) do
            if item.isChecked and P.isSellable(item) and P.isContainerName(item.name) and not confirm.looked[item.name] then
                if DGSell.state.look then
                    DGSell.state.message = "Still looking inside a bag; try again in a moment."
                    return DGSell.render()
                end
                confirm.looked[item.name] = true
                DGSell.state.confirm, DGSell.state.preparing = false, confirm
                item.contents = nil
                DGSell.state.message = "Looking inside the " .. bagLabel(item.name) .. " first..."
                DGSell.lookInside(index, P.isClosedName(item.name))
                if DGSell.state.look then return end
                -- [PSEUDO] The look couldn't start (no keyword for the bag): carry on; the bag is reported, not sold
                DGSell.state.preparing, confirm.isFresh, DGSell.state.confirm = false, true, confirm
                return DGSell.startRun()
            end
        end
    end
    DGSell.state.confirm = false
    local queue, skipped = {}, {}
    if confirm.kind == "get" then
        -- [PSEUDO] Take ticked items out of their bags, top of each bag first; nothing is sold
        for _, item in ipairs(DGSell.state.items) do
            if not confirm.container or item.name == confirm.container then
                for childIndex, child in ipairs(item.contents or {}) do
                    if child.isChecked and P.isChildGettable(child) then
                        local candidates = P.keywordCandidates(child.name)
                        child.result = #candidates == 0 and "no usable keyword" or nil
                        do
                            queue[#queue + 1] = { name = child.name, from = item.name, child = child, childIndex = childIndex,
                                candidates = candidates, attempt = 1, step = "get", isGetOnly = true }
                        end
                    end
                end
            end
        end
    end
    for index = (confirm.kind == "get" and 0 or #DGSell.state.items), 1, -1 do
        local item = DGSell.state.items[index]
        local isBagForSale = isPlainSale and P.isContainerName(item.name)
        if item.isChecked and not isBagForSale and ((isPlainSale and P.isSellable(item)) or (not isPlainSale and P.isTickable(item))) then
            local candidates = P.keywordCandidates(item.name)
            item.result = #candidates == 0 and "no usable keyword" or nil
            if confirm.kind == "haggle" and P.isUnderHaggleMinimum(item.name) then
                item.result = "under 2 gold here; not haggled"
                skipped[#skipped + 1] = item.name
            else
                queue[#queue + 1] = { name = item.name, candidates = candidates, attempt = 1, step = "sell" }
            end
        end
    end
    for _, item in ipairs(DGSell.state.items) do
        local isBagBeingSold = isPlainSale and item.isChecked and P.isSellable(item) and P.isContainerName(item.name)
        for childIndex, child in ipairs((confirm.kind == "get" or isBagBeingSold) and {} or item.contents or {}) do
            if child.isChecked and ((isPlainSale and P.isChildSellable(child)) or (not isPlainSale and P.isChildActionable(child))) then
                local candidates = P.keywordCandidates(child.name)
                child.result = #candidates == 0 and "no usable keyword" or nil
                if confirm.kind == "haggle" and P.isUnderHaggleMinimum(child.name) then
                    child.result = "under 2 gold here; not haggled"
                    skipped[#skipped + 1] = child.name
                else
                    queue[#queue + 1] = { name = child.name, from = item.name, child = child, childIndex = childIndex,
                        candidates = candidates, attempt = 1, step = "get" }
                end
            end
        end
    end
    -- [PSEUDO] Bags being sold: empty each one first, then sell it
    for _, item in ipairs(isPlainSale and DGSell.state.items or {}) do
        if item.isChecked and P.isSellable(item) and P.isContainerName(item.name) then
            if not item.contents then
                item.result = "couldn't look inside" .. (item.note2 and (": " .. item.note2) or "") .. "; not sold"
            else
                for childIndex, child in ipairs(item.contents) do
                    child.isLeftForBag, child.isGoesWithBag, child.result = nil, nil, nil
                    local candidates = P.keywordCandidates(child.name)
                    local base = { name = child.name, from = item.name, bagSale = item.name, child = child, childIndex = childIndex,
                        candidates = candidates, attempt = 1, step = "get" }
                    local refusalHere = not P.personalNoSell(child.name) and P.noSellReason(child.name)
                    if refusalHere then
                        child.isLeftForBag, child.result = true, "stays in (" .. refusalHere .. "); sold with the bag"
                    elseif P.isCoinName(child.name) then
                        base.isGetOnly = true
                        queue[#queue + 1] = base
                    elseif P.isContainerName(child.name) or P.personalNoSell(child.name) then
                        base.isGetOnly, base.needsSlot = true, true
                        queue[#queue + 1] = base
                    else
                        base.needsSlot = true
                        queue[#queue + 1] = base
                    end
                end
                local candidates = P.keywordCandidates(item.name)
                item.result = #candidates == 0 and "no usable keyword" or nil
                do
                    queue[#queue + 1] = { name = item.name, bagSale = item.name, isBagItself = true, candidates = candidates,
                        attempt = 1, step = "inventory" }
                end
            end
        end
    end
    if #queue == 0 then
        DGSell.state.message = confirm.kind == "get" and "Nothing to take out." or "Nothing to sell."
        if #skipped > 0 then
            DGSell.state.message = string.format("Nothing haggled: %d under 2 gold here.", #skipped)
            P.offerNormalSale(skipped)
        end
        return DGSell.render()
    end
    DGSell.state.sellThem = false
    DGSell.state.run = {
        tooCheap = #skipped > 0 and skipped or nil,
        kind = confirm.kind, queue = queue, position = 1, doneCount = 0, extraCarried = 0, prompt = nil,
        isWaiting = false, best = nil, delaySeconds = nil, timeoutId = false, settleId = false, nextId = false,
    }
    DGSell.state.message = DGSell.config.isLive and "Working. Stop cancels the rest." or "Dry run: showing the commands only."
    DGSell.sendStep()
end

--- After a run, drop sold items from the bag lists.
local function tidyContents()
    for _, item in ipairs(DGSell.state.items) do
        if item.contents then
            local kept = {}
            for _, child in ipairs(item.contents) do
                child.dryTaken = nil
                if not child.isSold and not child.isGot and not item.isSold then kept[#kept + 1] = child end
            end
            item.contents = kept
        end
    end
end

--- End a run normally.
function DGSell.finishRun()
    local run = DGSell.state.run
    if not run then return end
    clearRunTimers(run)
    DGSell.state.run = false
    local soldCount, gotCount = 0, 0
    for _, entry in ipairs(run.queue) do
        if entry.isSold then soldCount = soldCount + 1 end
        if entry.child and entry.child.isGot then gotCount = gotCount + 1 end
    end
    tidyContents()
    local appraisedCount = 0
    for _, entry in ipairs(run.queue) do
        if entry.isAppraised then appraisedCount = appraisedCount + 1 end
    end
    local summaries = {
        get = string.format("Done: %d of %d taken out.", gotCount, #run.queue),
        drop = string.format("Done: %d of %d dropped.", soldCount, #run.queue),
        appraise = string.format("Done: %d of %d appraised (saved in DGSell-data/appraisals.jsonl).", appraisedCount, #run.queue),
    }
    DGSell.state.message = summaries[run.kind] or string.format("Done: %d of %d handled, %d sold.", run.doneCount, #run.queue, soldCount)
    if run.haggleCount then
        local change = run.haggleOffer > 0 and math.floor((run.hagglePaid - run.haggleOffer) * 100 / run.haggleOffer + 0.5) or 0
        DGSell.state.message = DGSell.state.message .. string.format(" Haggling paid %s for %d item%s this shop offered %s for (%s%d%%).",
            P.formatSilver(run.hagglePaid), run.haggleCount, run.haggleCount == 1 and "" or "s",
            P.formatSilver(run.haggleOffer), change >= 0 and "+" or "", change)
    end
    P.say(DGSell.state.message)
    if run.tooCheap then P.offerNormalSale(run.tooCheap) end
    DGSell.render()
    if DGSell.config.isLive and DGSell.config.isRefreshAfterRun then
        -- [PSEUDO] Re-read quietly so the window keeps showing the result line
        tempTimer(DGSell.config.gapSeconds, function()
            if not DGSell.state.run then
                DGSell.state.isKeepMessage = true
                DGSell.sendGame("inventory")
            end
        end)
    end
end

--- Kill switch: stop the run now; items not sent stay ticked.
---@param reason string
---@param isRefreshAfter boolean|nil Re-read the inventory afterwards (used when the game surprised us).
function DGSell.stop(reason, isRefreshAfter)
    local run = DGSell.state.run
    P.debugLog("stop: " .. tostring(reason))
    if isRefreshAfter and run and DGSell.config.isLive then
        tempTimer(DGSell.config.gapSeconds, function()
            if not DGSell.state.run then
                DGSell.state.isKeepMessage = true
                DGSell.sendGame("inventory")
            end
        end)
    end
    DGSell.state.confirm, DGSell.state.preparing, DGSell.state.keywordAsk = false, false, false
    -- [PSEUDO] The kill switch also stops waiting for a locksmith
    if DGSell.state.unlock and DGSell.state.unlock.timerId then killTimer(DGSell.state.unlock.timerId) end
    DGSell.state.unlock, DGSell.state.unlockAsk = false, false
    if run then
        clearRunTimers(run)
        DGSell.state.run = false
        tidyContents()
    end
    DGSell.state.message = tostring(reason or "Stopped.")
    P.say(DGSell.state.message)
    DGSell.render()
end
-- [PSEUDO] END PROGRAM
