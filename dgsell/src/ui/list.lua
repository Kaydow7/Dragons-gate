-- ================================================================
-- Title: ui/list.lua (DGSell)
-- Purpose: The checklist window: rows, sorting, condensed copies, prices, top bar and menu bar.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 2023-2597.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] The checklist window
-- ----------------------------------------------------------------

--- Apply the font and size to the window (Mudlet ships Bitstream Vera Sans Mono).
function P.applyFont()
    local size = DGSell.state.fontSize or DGSell.state.baseFontSize
    pcall(setFont, DGSell.windowName, DGSell.fontName)
    if size then pcall(setFontSize, DGSell.windowName, size) end
end

function P.ensureWindow()
    if DGSell.window then return end
    DGSell.window = Geyser.UserWindow:new({
        name = DGSell.windowName, titleText = "Sell (DGSell)", docked = true, dockPosition = "right",
    })
    -- [PSEUDO] The size the window opens at is the smallest choice in the size menu
    local isOk, size = pcall(getFontSize, DGSell.windowName)
    DGSell.state.baseFontSize = (isOk and tonumber(size)) or 8
    if DGSell.state.fontSize then
        DGSell.state.fontSize = math.max(DGSell.state.baseFontSize, math.min(DGSell.maxFontSize, DGSell.state.fontSize))
    end
    P.applyFont()
end

--- Choose the window's font size (from the starting size up to 20); remembered in DGSell-data.
---@param size number
function DGSell.setFontSize(size)
    local base = DGSell.state.baseFontSize or 8
    size = math.floor(tonumber(size) or base)
    DGSell.state.fontSize = math.max(base, math.min(DGSell.maxFontSize, size))
    DGSell.state.isSizeMenuOpen = false
    P.saveSettings()
    P.applyFont()
    DGSell.render()
end

--- Count ticked items that can be sold (carried and inside bags).
function P.checkedCount()
    local count = 0
    for _, item in ipairs(DGSell.state.items) do
        if item.isChecked and P.isSellable(item) then count = count + 1 end
        for _, child in ipairs(item.contents or {}) do
            if child.isChecked and P.isChildSellable(child) then count = count + 1 end
        end
    end
    return count
end

--- Count ticked items [Drop] / [Appraise] would handle (carried, and inside bags except coins).
function P.actionCount()
    local count = 0
    for _, item in ipairs(DGSell.state.items) do
        if item.isChecked and P.isTickable(item) then count = count + 1 end
        for _, child in ipairs(item.contents or {}) do
            if child.isChecked and P.isChildActionable(child) then count = count + 1 end
        end
    end
    return count
end

--- Count ticked items inside bags that [Get] would take out (one bag, or all bags when containerName is nil).
function P.getCount(containerName)
    local count = 0
    for _, item in ipairs(DGSell.state.items) do
        if not containerName or item.name == containerName then
            for _, child in ipairs(item.contents or {}) do
                if child.isChecked and P.isChildGettable(child) then count = count + 1 end
            end
        end
    end
    return count
end

local function link(text, action, hint)
    cechoLink(DGSell.windowName, text, action, hint, true)
end

--- The order rows are drawn in. Your no-sell items always come first (sort on or off). With sorting on, then
--- backpacks, other bags and everything else, each group A-Z by name (no "a/the", no "open/closed"); with it off,
--- the game's order. Equal names keep the game's order. Only the drawing changes: each row keeps its real
--- position in the list, which numbering ("2 bag"), ticks, buttons and runs use.
---@param list table rows in the game's order
---@return table order positions into list, in drawing order
local function displayOrder(list)
    local order, keys = {}, {}
    local isSorted = DGSell.state.isSorted
    -- [PSEUDO] Group 0 = no-sell, 1 = backpacks, 2 = other bags, 3 = everything else (backpack first inside group 0)
    for position, row in ipairs(list) do
        local name = P.keyName(row.name)
        local isBackpack = string.find(" " .. name .. " ", "[%s%-]backpacks?[%s%-]") ~= nil
        local group = isBackpack and 1 or (P.isContainerName(row.name) and 2 or 3)
        local isNoSell = P.personalNoSell(row.name) ~= nil
        order[position] = position
        keys[position] = {
            group = isNoSell and 0 or (isSorted and group or 3),
            subgroup = (isNoSell and isSorted and not isBackpack) and 1 or 0,
            name = isSorted and name or "",
        }
    end
    -- [PSEUDO] By group, then by name, then by game position (keeps look-alikes in game order)
    table.sort(order, function(first, second)
        local firstKey, secondKey = keys[first], keys[second]
        if firstKey.group ~= secondKey.group then return firstKey.group < secondKey.group end
        if firstKey.subgroup ~= secondKey.subgroup then return firstKey.subgroup < secondKey.subgroup end
        if firstKey.name ~= secondKey.name then return firstKey.name < secondKey.name end
        return first < second
    end)
    return order
end

--- The main list's rows in drawing order, as groups of positions. With condensing on ("items"), copies of the same
--- item (not bags) share one group, drawn as "long bronze dagger x5"; otherwise every row is a group of one.
--- Each position is still the item's real place in the game's order.
---@param list table rows in the game's order
---@return table groups { {position, ...}, ... }
local function displayGroups(list)
    local groups, byName = {}, {}
    local isCondensing = DGSell.state.condense == "items"
    for _, position in ipairs(displayOrder(list)) do
        local row = list[position]
        local key = isCondensing and not P.isContainerName(row.name) and P.comparableName(row.name) or nil
        if key and byName[key] then
            table.insert(byName[key], position)
        else
            local group = { position }
            groups[#groups + 1] = group
            if key then byName[key] = group end
        end
    end
    return groups
end

--- "x2 sold 6sp, x1 won't buy": the results of a group's copies, counted, in the order they first appear.
---@param results table result texts
---@return string text (empty when there are none)
--- " here 2gp+76sp  can haggle " for a bag: its worth at this shop (exact when appraised with these contents,
--- "~" when estimated, "?" when nothing inside is priced), with the 2-gold mark. Goes inside a <gray> run.
local function bagWorthTag(worth)
    if not worth then return "" end
    local isAllUnknown = worth.count and worth.count > 0 and worth.unpriced == worth.count and worth.isGuess
    if isAllUnknown then return " here <white>?<gray>" end
    local text = string.format(" here %s<white>%s<gray>", worth.isExact and "" or "~", P.formatSilver(worth.silver))
    local mark = P.haggleMark(worth.silver, worth.isExact or worth.unpriced == 0)
    return mark ~= "" and (text .. mark .. "<gray>") or text
end

--- The line under a bag that says where its worth came from.
local function bagWorthDetail(worth)
    local when = worth.date == os.date("%Y-%m-%d") and "today" or (worth.date ~= "" and worth.date or "before")
    if worth.isUnlooked then return string.format("appraised %s (not looked inside)", when) end
    local items = string.format("%d item%s", worth.count, worth.count == 1 and "" or "s")
    local priced = worth.unpriced == 0 and ", all priced" or string.format(", %d unpriced", worth.unpriced)
    if worth.count == 0 then items, priced = "nothing inside", "" end
    if worth.isExact then
        local bag = worth.isGuess and "bag ?" or ("bag " .. P.formatSilver(worth.bagSilver))
        return string.format("appraised %s: %s + %s%s", when, bag, items, priced)
    end
    local bag = worth.isGuess and string.format("bag %s (guess)", P.formatSilver(worth.bagSilver)) or ("bag " .. P.formatSilver(worth.bagSilver))
    return string.format("estimate: %s + %s%s", bag, items, priced)
end

local function resultSummary(results)
    if #results == 0 then return "" end
    local counts, order = {}, {}
    for _, result in ipairs(results) do
        if not counts[result] then order[#order + 1] = result end
        counts[result] = (counts[result] or 0) + 1
    end
    local parts = {}
    for _, result in ipairs(order) do parts[#parts + 1] = string.format("x%d %s", counts[result], P.plain(result)) end
    return "  <yellow>" .. table.concat(parts, ", ") .. "<reset>"
end

--- Draw the rows inside one opened bag.
local function renderContents(window, index, item)
    local isBusy = DGSell.state.run
    if DGSell.state.look and P.isSameContainer(DGSell.state.look.name, item.name) then
        cecho(window, "      <gray>looking inside...<reset>\n")
        return
    end
    if item.note2 then cecho(window, "      <gray>" .. P.plain(item.note2) .. "<reset>\n") end
    if not item.contents then
        if P.isClosedName(item.name) and not isBusy then
            if item.isLocked then
                cecho(window, "      ")
                link("<cyan>[Unlock]<reset>", function() DGSell.askUnlock(index) end,
                    "Have this shop's locksmith unlock it (costs silver), then open and look inside")
                cecho(window, " <gray>(locked)<reset>\n")
            else
                cecho(window, "      ")
                link("<cyan>[open & look]<reset>", function() DGSell.lookInside(index, true) end,
                    "Send 'open' then 'l in' for this container")
                cecho(window, " <gray>(closed)<reset>\n")
            end
        end
        return
    end
    if #item.contents == 0 then
        cecho(window, "      <gray>(empty)<reset>\n")
        return
    end
    local isCondensing = DGSell.state.condense == "items"
    -- [PSEUDO] One item in the bag. Its weight shows when an inventory has listed the same item ("l in" gives none).
    local function drawChild(childIndex)
        local child = item.contents[childIndex]
        local personal = P.personalNoSell(child.name)
        local refused = not personal and P.noSellReason(child.name)
        local kindTag = P.isCoinName(child.name) and " (coins: Get only)"
            or (P.isContainerName(child.name) and " (bag: Get only)") or ""
        local lbs = P.weightOf(child.name)
        -- [PSEUDO] A no-sell item shows only "(no sell)"
        local tag = (lbs and string.format("  %.1f lbs", lbs) or "") .. (personal and " (no sell)"
            or ((refused and (" (" .. P.plain(refused) .. ")") or "") .. kindTag .. P.offerTag(child.name)))
        local resultText = child.result and ("  <yellow>" .. P.plain(child.result) .. "<reset>") or ""
        local box = personal and "[-]" or (child.isChecked and "[x]" or "[ ]")
        local shownName = P.plain(child.name) .. ((isCondensing and not P.isContainerName(child.name)) and " x1" or "")
        if personal or child.isTaken or isBusy then
            cecho(window, string.format("      <gray>%s %s%s<reset>%s\n", box, shownName, tag, resultText))
        else
            local candidates = P.keywordCandidates(child.name)
            local hint = candidates[1] and ("Tick / untick  (get " .. P.childTargetFor(item, childIndex, candidates[1])
                .. " from " .. tostring(P.containerTargetFor(index)) .. ")") or "Tick / untick  (no usable keyword)"
            cecho(window, "      ")
            link(string.format("%s%s %s<reset>", P.isChildSellable(child) and "<white>" or "<gray>", box, shownName),
                function() DGSell.toggleChild(index, childIndex) end, hint)
            cecho(window, "<gray>" .. tag .. "<reset>" .. resultText .. "\n")
        end
    end
    -- [PSEUDO] Copies of one item in this bag on one line: "a long bronze dagger x3", one tick box for all of them
    local function drawChildGroup(childIndexes)
        local first = item.contents[childIndexes[1]]
        local count, checked, tickable, results = #childIndexes, 0, 0, {}
        for _, childIndex in ipairs(childIndexes) do
            local copy = item.contents[childIndex]
            if copy.isChecked then checked = checked + 1 end
            if P.isChildGettable(copy) then tickable = tickable + 1 end
            if copy.result then results[#results + 1] = copy.result end
        end
        local personal, refused = P.personalNoSell(first.name), not P.personalNoSell(first.name) and P.noSellReason(first.name)
        local lbs = P.weightOf(first.name)
        local tag = (lbs and string.format("  %.1f lbs", lbs * count) or "") .. (personal and " (no sell)"
            or ((refused and (" (" .. P.plain(refused) .. ")") or "") .. P.offerTag(first.name, count)))
        local box = personal and "[-]" or (checked == 0 and "[ ]" or (checked == count and "[x]" or "[~]"))
        local label = string.format("%s x%d", P.plain(first.name), count)
        if personal or tickable == 0 or isBusy then
            cecho(window, string.format("      <gray>%s %s%s<reset>%s\n", box, label, tag, resultSummary(results)))
        else
            local candidates = P.keywordCandidates(first.name)
            local hint = string.format("Tick / untick all %d", count) .. (candidates[1] and ("  (get "
                .. P.childTargetFor(item, childIndexes[1], candidates[1]) .. " from " .. tostring(P.containerTargetFor(index))
                .. ", and so on for each)") or "  (no usable keyword)")
            cecho(window, "      ")
            link(string.format("%s%s %s<reset>", P.isChildSellable(first) and "<white>" or "<gray>", box, label),
                function() DGSell.toggleChildGroup(index, childIndexes) end, hint)
            cecho(window, "<gray>" .. tag .. "<reset>" .. resultSummary(results) .. "\n")
        end
    end
    for _, childIndexes in ipairs(displayGroups(item.contents)) do
        if #childIndexes == 1 then drawChild(childIndexes[1]) else drawChildGroup(childIndexes) end
    end
end

--- The size control: "[Font Size: 12]", and when opened, every size from the starting size to 20.
local function renderSizeMenu(window)
    local current = DGSell.state.fontSize or DGSell.state.baseFontSize or 8
    link(string.format("<cyan>[Font Size: %d]<reset>", current), function()
        DGSell.state.isSizeMenuOpen = not DGSell.state.isSizeMenuOpen
        DGSell.render()
    end, "Choose the text size")
    if not DGSell.state.isSizeMenuOpen then return end
    cecho(window, "\n  ")
    for size = DGSell.state.baseFontSize or 8, DGSell.maxFontSize do
        local label = size == current and string.format("<yellow>[%d]<reset>", size) or string.format("<cyan>%d<reset>", size)
        link(label, function() DGSell.setFontSize(size) end, "Text size " .. size)
        cecho(window, " ")
    end
end

--- Line 0 of the list: [Settings] [Help] [Close]. [Settings] opens [Options] [Lists and keywords] under it.
--- [Help] and [Close] are grey here: only Lists and keywords has help so far.
local function renderMenuBar(window)
    local isOpen = DGSell.state.isSettingsMenuOpen
    link(isOpen and "<black:white>[Settings]<reset>" or "<white>[Settings]<reset>", function()
        DGSell.state.isSettingsMenuOpen = not DGSell.state.isSettingsMenuOpen
        DGSell.render()
    end, "Options, or Lists and keywords")
    cecho(window, "  <dim_grey>[Help]  [Close]<reset>\n")
    if not isOpen then return end
    cecho(window, "    ")
    link("<white>[Options]<reset>", function()
        DGSell.state.isSettingsMenuOpen = false
        DGSell.openOptions("options")
    end, "Selling, list, window, debug and update settings")
    cecho(window, " ")
    link("<white>[Lists and keywords]<reset>", function()
        DGSell.state.isSettingsMenuOpen = false
        DGSell.openOptions("lists")
    end, "No-sell list, shop refusals, offers and keywords")
    cecho(window, "\n")
end

--- Redraw the whole window.
function DGSell.render()
    P.checkSpaceAlert()
    if not DGSell.window then return end
    local window = DGSell.windowName
    local state = DGSell.state
    clearWindow(window)
    renderMenuBar(window)
    cecho(window, DGSell.config.isLive and "<red>LIVE<reset>  " or "<green>DRY-RUN<reset>  ")
    link("<cyan>[Refresh]<reset>", function() DGSell.refresh() end, "Send 'inventory' and re-read the list")
    cecho(window, " ")
    link("<cyan>[All]<reset>", function() DGSell.checkAll(true) end, "Tick every sellable carried item")
    cecho(window, " ")
    link("<cyan>[None]<reset>", function() DGSell.checkAll(false) end, "Untick everything")
    cecho(window, " ")
    link("<cyan>[Options]<reset>", function() DGSell.openOptions() end, "Settings, lists and updates")
    -- [PSEUDO] Line 1 ends with the update, only when one is waiting (dgsell update check looks again)
    if DGSell.state.availableVersion then
        cecho(window, " ")
        link("<yellow>[Update to " .. DGSell.state.availableVersion .. "]<reset>", function() DGSell.update() end,
            "Install DGSell " .. DGSell.state.availableVersion .. " from the update folder")
    end
    -- [PSEUDO] Line 2: sort, drop, font size
    cecho(window, "\n")
    link(state.isSorted and "<cyan>[Sort: bags, A-Z]<reset>" or "<cyan>[Sort: game order]<reset>",
        function() DGSell.setSorted(not DGSell.state.isSorted) end,
        state.isSorted and "Show the game's order" or "Show the backpack, bags, then A-Z")
    cecho(window, " ")
    local dropCount = (state.run or state.confirm) and 0 or P.actionCount()
    if dropCount > 0 then
        link(string.format("<red>[Drop %d]<reset>", dropCount), function() DGSell.askConfirm("drop") end,
            "Drop the ticked items on the ground")
    else
        cecho(window, "<gray>[Drop]<reset>")
    end
    cecho(window, " ")
    renderSizeMenu(window)
    -- [PSEUDO] Bags line (0.19.0): open every closed bag; [Stop] while it runs
    cecho(window, "\n<gray>Bags:<reset> ")
    if state.openAll then
        cecho(window, "<black:white>[Open all]<reset> ")
        link("<red>[Stop]<reset>", function() DGSell.stopOpenAll("stopped by you") end, "Stop after this bag")
    else
        link("<cyan>[Open all]<reset>", function() DGSell.openAll() end, "Open every closed bag you carry (never pays to unlock)")
    end
    cecho(window, " ")
    if state.containerJob then
        cecho(window, "<black:white>[" .. (state.containerJob.kind == "coins" and "Get coins" or "Strip") .. "]<reset> ")
        link("<red>[Stop]<reset>", function() DGSell.stopContainerJob("by you") end, "Stop after this step")
    else
        link("<cyan>[Get coins]<reset>", function() DGSell.getCoins() end, "Take the coins out of every bag you carry")
    end
    cecho(window, "\n<gray>" .. P.plain(P.currentShop()) .. "<reset>\n")
    local count, gettable = P.checkedCount(), P.getCount(nil)
    if state.keywordAsk then
        link("<cyan>[Skip]<reset>", function() DGSell.skipKeyword() end, "Give up on this item")
        cecho(window, "  <yellow>Keyword for the " .. P.plain(P.keyName(state.keywordAsk.name))
            .. "? Type: dgsell keyword <word><reset>\n")
    end
    if state.run and state.run.prompt then
        link("<green>[Yes]<reset>", function() DGSell.answerPrompt(true) end, "Yes")
        cecho(window, " ")
        link("<cyan>[No]<reset>", function() DGSell.answerPrompt(false) end, "No")
        cecho(window, "  <yellow>" .. P.plain(state.run.prompt.text) .. "<reset>\n")
    end
    if state.run then
        local run = state.run
        local verb = ({ get = "Taking out", haggle = "Haggling", drop = "Dropping", appraise = "Appraising" })[run.kind] or "Selling"
        link("<red>[Stop]<reset>", function() DGSell.stop("Stopped by you.") end, "Cancel the items not sent yet")
        cecho(window, string.format("  <yellow>%s: %d of %d done<reset>\n", verb, run.doneCount, #run.queue))
    elseif state.unlockAsk then
        link("<green>[Yes]<reset>", function() DGSell.unlock() end, "Send 'shop unlock' (costs silver)")
        cecho(window, " ")
        link("<cyan>[No]<reset>", function() DGSell.state.unlockAsk = false; DGSell.render() end, "Cancel")
        cecho(window, string.format("  <yellow>Unlock %s? The shop's locksmith charges silver.<reset>\n",
            P.plain(state.unlockAsk.name)))
    elseif state.unlock then
        cecho(window, string.format("<yellow>Unlocking %s...<reset>\n", P.plain(state.unlock.name)))
    elseif state.confirm then
        local verb = ({ get = "Take out", haggle = "Haggle and sell", drop = "Drop", appraise = "Appraise" })[state.confirm.kind] or "Sell"
        -- [PSEUDO] Buttons first: the window doesn't wrap, so anything after a long line is cut off
        link("<green>[Yes]<reset>", function() DGSell.startRun() end, "Start")
        cecho(window, " ")
        link("<cyan>[No]<reset>", function() DGSell.state.confirm = false; DGSell.render() end, "Cancel")
        cecho(window, string.format("  <yellow>%s %s?<reset>\n", verb, state.confirm.text))
        if state.confirm.note then cecho(window, "<yellow>" .. P.plain(state.confirm.note) .. "<reset>\n") end
    elseif count > 0 or gettable > 0 or P.actionCount() > 0 then
        local actions = P.actionCount()
        if count > 0 then
            link(string.format("<green>[Sell %d]<reset>", count), function() DGSell.askConfirm("sell") end, "Sell the ticked items")
            cecho(window, " ")
            link(string.format("<green>[Haggle %d]<reset>", count), function() DGSell.askConfirm("haggle") end, "Bargain, then sell")
            cecho(window, " ")
        end
        if actions > 0 then
            link(string.format("<cyan>[Appraise %d]<reset>", actions), function() DGSell.askConfirm("appraise") end,
                "Ask this shop's offer for the ticked items (nothing is sold; bag items go back in)")
            cecho(window, " ")
        end
        if gettable > 0 then
            link(string.format("<green>[Get %d]<reset>", gettable), function() DGSell.askConfirm("get") end,
                "Take every ticked item out of its bag (no selling)")
            cecho(window, " ")
        end
        -- [PSEUDO] What the ticked items would fetch here, by this shop's offers
        if count > 0 then
            local names = {}
            for _, item in ipairs(state.items) do
                if item.isChecked and P.isSellable(item) and not P.isContainerName(item.name) then names[#names + 1] = item.name end
                for _, child in ipairs(item.contents or {}) do
                    if child.isChecked and P.isChildSellable(child) and not P.personalNoSell(child.name) then names[#names + 1] = child.name end
                end
            end
            local silver, appraised, missing = P.offersTotal(names)
            if appraised > 0 then
                cecho(window, string.format(" <gray>offers: <white>%s<gray>%s<reset>", P.formatSilver(silver),
                    missing > 0 and string.format(" (%d not appraised)", missing) or ""))
            end
        end
        cecho(window, "\n")
    else
        cecho(window, "<gray>Tick items to sell. Click a bag's [+] to see inside.<reset>\n")
    end
    if state.message ~= "" then cecho(window, "<gray>" .. P.plain(state.message) .. "<reset>\n") end
    if state.sellThem and not state.run and not state.confirm then
        cecho(window, string.format("<yellow>%d under 2 gold, not haggled:<reset> ", #state.sellThem))
        link("<cyan>[Sell them]<reset>", function() DGSell.sellAtNormalPrice(state.sellThem) end, "Sell them at the shop's normal price")
        cecho(window, "\n")
    end
    cecho(window, "\n")
    if #state.items == 0 then
        cecho(window, "<gray>Reading your inventory...<reset>\n")
        return
    end
    -- [PSEUDO] One row: an item (or bag) as it is, with its bag's rows under it when open
    local function drawRow(index)
        local item = state.items[index]
        local reason = P.noSellReason(item.name)
        local isBag = P.isContainerName(item.name)
        local resultText = item.result and ("  <yellow>" .. P.plain(item.result) .. "<reset>") or ""
        local weight = item.lbs and string.format("%5.1f", item.lbs) or "    ?"
        -- [PSEUDO] Buttons go before the name: the window doesn't wrap, so a button after a long name is cut off
        local bagGets = isBag and not state.run and not state.confirm and P.getCount(item.name) or 0
        if isBag then
            link(item.isOpen and "<cyan>[-]<reset>" or "<cyan>[+]<reset>", function() DGSell.toggleOpen(index) end,
                item.isOpen and "Hide what's inside" or "Show what's inside")
            cecho(window, " ")
            if bagGets > 0 then
                link(string.format("<green>[Get %d]<reset>", bagGets), function() DGSell.askConfirm("get", item.name) end,
                    "Take the ticked items out of this bag (no selling)")
                cecho(window, " ")
            elseif item.isOpen and item.contents and not item.isLocked and not state.run and not state.confirm then
                link("<cyan>[Get all]<reset>", function() DGSell.getAllFrom(index) end,
                    "Take everything out of this bag (not your no-sell items)")
                cecho(window, " ")
            end
        else
            cecho(window, "    ")
        end
        local personal = P.personalNoSell(item.name)
        local isRowTickable = P.isTickable(item) and not state.run
        local box = personal and "[-]" or (item.isChecked and "[x]" or "[ ]")
        -- [PSEUDO] Condensed: every item (not a bag) carries its count, x1 included
        local shownName = P.plain(item.name) .. ((state.condense == "items" and not isBag) and " x1" or "")
        local bagNote = ""
        if isBag and not personal then
            bagNote = not item.contents and " (bag: not looked inside)"
                or (#item.contents > 0 and string.format(" (bag: %d inside)", #item.contents) or " (bag: empty)")
        end
        -- [PSEUDO] A no-sell item shows only its weight and "(no sell)"; the reason is in "dgsell nosell"
        local worth = isBag and not personal and not item.isSold and P.bagWorth(item) or nil
        local tag = personal and " (no sell)" or (((reason and (" (" .. P.plain(reason) .. ")")) or "") .. bagNote
            .. (isBag and bagWorthTag(worth) or P.offerTag(item.name)))
        if isRowTickable then
            local candidates = P.keywordCandidates(item.name)
            local hint = candidates[1] and ("Tick / untick  (would send: " .. P.targetFor(index, candidates[1]) .. ")")
                or "Tick / untick  (no usable keyword)"
            link(string.format("%s%s %s<reset>", P.isSellable(item) and "<white>" or "<gray>", box, shownName),
                function() DGSell.toggle(index) end, hint)
            cecho(window, string.format(" <gray>%s lbs%s<reset>%s", weight, tag, resultText))
        elseif isBag and not item.isSold then
            -- [PSEUDO] A bag you can't tick: grey when it's on your no-sell list, still clickable to open
            link(string.format("%s%s<reset>", personal and "<gray>" or "<white>", P.plain(item.name)),
                function() DGSell.toggleOpen(index) end,
                personal and "Show / hide what's inside  (on your no-sell list)" or "Show / hide what's inside")
            cecho(window, string.format(" <gray>%s lbs%s<reset>%s", weight, tag, resultText))
        else
            cecho(window, string.format("<gray>%s %s %s lbs%s<reset>%s", box, shownName, weight, tag, resultText))
        end
        cecho(window, "\n")
        if worth then
            cecho(window, "<gray>          " .. P.plain(bagWorthDetail(worth)) .. "<reset>")
            if not worth.isExact and not state.run and not state.confirm and not state.bagAppraise then
                cecho(window, "  ")
                link("<cyan>[Appraise bag]<reset>", function() DGSell.appraiseBag(index) end,
                    "Ask this shop what the bag and everything in it is worth (hidden)")
            end
            cecho(window, "\n")
        end
        if isBag and item.isOpen then renderContents(window, index, item) end
    end
    -- [PSEUDO] A condensed row: copies of one item as "name xN", their total weight, one tick box for all of them
    local function drawGroup(positions)
        local first = state.items[positions[1]]
        local count, totalLbs, checked, tickable, results = #positions, 0, 0, 0, {}
        for _, index in ipairs(positions) do
            local copy = state.items[index]
            totalLbs = totalLbs + (copy.lbs or 0)
            if copy.isChecked then checked = checked + 1 end
            if P.isTickable(copy) then tickable = tickable + 1 end
            if copy.result then results[#results + 1] = copy.result end
        end
        local personal, reason = P.personalNoSell(first.name), P.noSellReason(first.name)
        local box = personal and "[-]" or (checked == 0 and "[ ]" or (checked == count and "[x]" or "[~]"))
        local label = string.format("%s x%d", P.plain(first.name), count)
        local tag = personal and " (no sell)" or (((reason and (" (" .. P.plain(reason) .. ")")) or "") .. P.offerTag(first.name, count))
        local weight = string.format("%5.1f", totalLbs)
        cecho(window, "    ")
        if tickable > 0 and not state.run then
            local candidates = P.keywordCandidates(first.name)
            local hint = string.format("Tick / untick all %d", count) .. (candidates[1]
                and ("  (would send: " .. P.targetFor(positions[1], candidates[1]) .. ", and so on for each)") or "  (no usable keyword)")
            link(string.format("%s%s %s<reset>", P.isSellable(first) and "<white>" or "<gray>", box, label),
                function() DGSell.toggleGroup(positions) end, hint)
            cecho(window, string.format(" <gray>%s lbs%s<reset>%s\n", weight, tag, resultSummary(results)))
        else
            cecho(window, string.format("<gray>%s %s %s lbs%s<reset>%s\n", box, label, weight, tag, resultSummary(results)))
        end
    end
    for _, positions in ipairs(displayGroups(state.items)) do
        if #positions == 1 then drawRow(positions[1]) else drawGroup(positions) end
    end
    -- [PSEUDO] What everything sellable here would fetch by this shop's offers (bags themselves not counted)
    local sellableNames = {}
    for _, item in ipairs(state.items) do
        if P.isSellable(item) and not P.isContainerName(item.name) then sellableNames[#sellableNames + 1] = item.name end
        for _, child in ipairs(item.contents or {}) do
            if P.isChildSellable(child) and not P.personalNoSell(child.name) then sellableNames[#sellableNames + 1] = child.name end
        end
    end
    local haggles = P.haggleSummaryHere()
    if haggles then cecho(window, "\n<gray>" .. P.plain(haggles) .. "<reset>") end
    local shopSilver, shopAppraised, shopMissing = P.offersTotal(sellableNames)
    if shopAppraised > 0 then
        cecho(window, string.format("\n<gray>Offers at this shop for everything sellable: <white>%s<gray> (%d appraised%s)<reset>",
            P.formatSilver(shopSilver), shopAppraised, shopMissing > 0 and string.format("; %d not yet", shopMissing) or ""))
    end
    -- [PSEUDO] Carry summary at the bottom: items (equipped + carried) and weight, coloured by what's left
    local count, limit = P.carryCount(), DGSell.config.carryLimit
    local spacesLeft = limit - count
    cecho(window, string.format("\n%sCarrying %d of %d items (%d space%s left)<reset>\n", P.shareColour(spacesLeft, limit),
        count, limit, spacesLeft, spacesLeft == 1 and "" or "s"))
    local current, maximum = P.carryWeights()
    if current and maximum then
        cecho(window, string.format("%sWeight: Current %.1f of Max %.1f lbs<reset>\n", P.shareColour(maximum - current, maximum),
            current, maximum))
    elseif current then
        cecho(window, string.format("<white>Weight: Current %.1f lbs<reset> <gray>(max not known yet: needs GMCP Char.Vitals)<reset>\n", current))
    end
    local money = state.money
    if money and money.silver then
        cecho(window, string.format("<white>You have %d silver piece%s and %d gold piece%s.<reset>\n", money.silver,
            money.silver == 1 and "" or "s", money.gold or 0, money.gold == 1 and "" or "s"))
        if money.worth then
            cecho(window, string.format("<white>You are carrying a total net worth of %d silver.<reset>\n", money.worth))
        end
    end
end

--- Tick or untick one carried item.
function DGSell.toggle(index)
    local item = DGSell.state.items[index]
    if not item or DGSell.state.run or not P.isTickable(item) then return end
    item.isChecked = not item.isChecked
    DGSell.state.confirm = false
    DGSell.render()
end

--- A condensed row's box: ticks every copy that can be ticked, or unticks them all when they're all ticked.
---@param positions table the copies' real places in the list
function DGSell.toggleGroup(positions)
    if DGSell.state.run then return end
    local isAllTicked = true
    for _, index in ipairs(positions) do
        local copy = DGSell.state.items[index]
        if copy and P.isTickable(copy) and not copy.isChecked then isAllTicked = false end
    end
    for _, index in ipairs(positions) do
        local copy = DGSell.state.items[index]
        if copy and P.isTickable(copy) then copy.isChecked = not isAllTicked end
    end
    DGSell.state.confirm = false
    DGSell.render()
end

--- Show copies as they are ("off") or as one line each ("items"). Saved straight away.
---@param mode string
function DGSell.setCondense(mode)
    if mode ~= "off" and mode ~= "items" then return end
    DGSell.state.condense = mode
    P.saveSettings()
    P.say(mode == "items" and "Condense: copies are shown as one line (dagger x5)." or "Condense: every item on its own line.")
    DGSell.render()
end

--- Turn sorting on or off (drawing only; numbering and runs follow the game's order either way).
---@param isSorted boolean
function DGSell.setSorted(isSorted)
    DGSell.state.isSorted = isSorted and true or false
    P.saveSettings()
    P.say(DGSell.state.isSorted and "Sort: backpack, bags, then A-Z." or "Sort: the game's order.")
    DGSell.render()
end

--- Tick or untick every sellable carried item (bag contents are ticked one by one; [None] clears them too).
function DGSell.checkAll(isChecked)
    if DGSell.state.run then return end
    for _, item in ipairs(DGSell.state.items) do
        if P.isSellable(item) then item.isChecked = isChecked elseif not isChecked then item.isChecked = false end
        if not isChecked then
            for _, child in ipairs(item.contents or {}) do child.isChecked = false end
        end
    end
    DGSell.state.confirm = false
    DGSell.render()
end

--- Ask for the inventory (read-only; also used in dry-run so the list is real).
function DGSell.refresh()
    if DGSell.state.run then return end
    DGSell.state.message = "Reading inventory..."
    DGSell.render()
    DGSell.sendGame("inventory")
end
-- [PSEUDO] END PROGRAM
