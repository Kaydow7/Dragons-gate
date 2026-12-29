-- ================================================================
-- Title: game/bagprices.lua (DGSell)
-- Purpose: Bag appraisals and what they tell: a bag's worth at this shop, the bag's own price, item prices worked
--          out from a bag, the 2-gold haggle marks, and this character's haggle results per shop.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). A bag's appraisal is the bag plus everything in it (Kaydow7's log, 2026-12-18: the same
--        sack went 1gp+76sp -> 2gp+76sp when a torch was swapped for a whip; an empty pouch was 1sp; a closed bag
--        appraises the same as open). Every bag appraisal is kept with its contents in appraisals.jsonl
--        (bag = true, contents = [...]) and replayed on load, so the worked-out prices are never stored twice.
--        Rules: empty bag -> its own price; every item priced -> own price = offer - items; own price known and one
--        kind of item unpriced -> that item = (offer - own - rest) / copies. Direct appraisals always win.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- [PSEUDO] A bag's own price before any appraisal tells it (silver)
P.bagGuessSilver = 2
-- [PSEUDO] "N short of haggling" shows from this value up (silver); below it, no mark
P.haggleNearSilver = 150

--- A bag's name without "open"/"closed", so both states share one record.
---@param bagName string
---@return string
function P.bagKey(bagName)
    local text = P.comparableName(bagName)
    text = string.gsub(text, "^open ", "")
    text = string.gsub(text, "^closed ", "")
    return text
end

--- t[shop], made when missing.
local function forShop(root, shop)
    root[shop] = root[shop] or {}
    return root[shop]
end

--- One text for a list of names, order ignored (so the same contents compare equal).
local function contentsKey(names)
    local sorted = {}
    for index, name in ipairs(names) do sorted[index] = name end
    table.sort(sorted)
    return table.concat(sorted, "|")
end

--- An item's price at a shop: that shop's offer, else one worked out from a bag there. Silver and its source.
---@return number|nil silver, string|nil source "appraised" or "bag"
local function priceAt(shop, itemName)
    local name = P.comparableName(itemName)
    local offers = DGSell.state.appraisals[shop]
    local direct = offers and offers[name] and DGSell.silverValue(offers[name])
    if direct then return direct, "appraised" end
    local derived = DGSell.state.derivedPrices and DGSell.state.derivedPrices[shop]
    if derived and derived[name] then return derived[name], "bag" end
    return nil
end

--- An item's price at the shop you're in (see priceAt).
function P.priceHere(itemName)
    return priceAt(P.currentShop(), itemName)
end

--- Learn what one bag appraisal tells: the bag's own price, or one unpriced item's price.
local function learnFromBag(shop, key, offer, contents)
    local own = forShop(DGSell.state.bagOwn, shop)
    if #contents == 0 then
        own[key] = offer
        return
    end
    local sum, unpriced, kinds = 0, {}, 0
    for _, name in ipairs(contents) do
        local price = priceAt(shop, name)
        if price then
            sum = sum + price
        else
            if not unpriced[name] then kinds = kinds + 1 end
            unpriced[name] = (unpriced[name] or 0) + 1
        end
    end
    if kinds == 0 then
        if offer - sum >= 0 then own[key] = offer - sum end
        return
    end
    -- [PSEUDO] Only with the bag's own price known (never the guess) and one kind of item left to explain
    if own[key] and kinds == 1 then
        local name, copies = next(unpriced)
        local value = offer - own[key] - sum
        if value >= 0 then forShop(DGSell.state.derivedPrices, shop)[name] = math.floor(value / copies + 0.5) end
    end
end

--- Keep one bag appraisal (contents nil when DGSell didn't know what was inside) and learn from it.
local function keepBagAppraisal(shop, bagName, offer, contents, date)
    local key = P.bagKey(bagName)
    forShop(DGSell.state.bagAppraisals, shop)[key] = { offer = offer, contents = contents, date = date }
    if contents then learnFromBag(shop, key, offer, contents) end
end

--- The comparable names of what's in a carried bag now, or nil when it hasn't been looked in.
function P.bagContentNames(item)
    if not item or not item.contents then return nil end
    local names = {}
    for _, child in ipairs(item.contents) do
        if not child.isSold and not child.isGot then names[#names + 1] = P.comparableName(child.name) end
    end
    return names
end

--- Record the shop's offer for a bag, with what's in it, and learn prices from it.
---@param bagName string
---@param offerText string as the game wrote it ("2gp+76sp")
---@param contents table|nil names of what's inside (nil = not known)
function P.recordBagAppraisal(bagName, offerText, contents)
    local shop, offer = P.currentShop(), DGSell.silverValue(offerText)
    if not offer then return end
    local today = os.date("%Y-%m-%d")
    keepBagAppraisal(shop, bagName, offer, contents, today)
    P.notePrice(bagName, shop, offerText)
    P.appendJsonLine("appraisals.jsonl", { date = os.date("%Y-%m-%d %H:%M"), shop = shop, item = P.comparableName(bagName),
        offer = offerText, bag = true, contents = contents })
end

--- Replay saved bag appraisals (oldest first) after the item offers are loaded.
---@param rows table appraisals.jsonl rows with bag = true
function P.replayBagAppraisals(rows)
    DGSell.state.bagAppraisals, DGSell.state.bagOwn, DGSell.state.derivedPrices = {}, {}, {}
    for _, row in ipairs(rows) do
        local offer = DGSell.silverValue(row.offer)
        if offer and type(row.shop) == "string" and type(row.item) == "string" then
            local contents = type(row.contents) == "table" and row.contents or nil
            keepBagAppraisal(row.shop, row.item, offer, contents, string.sub(tostring(row.date or ""), 1, 10))
        end
    end
end

--- What a carried bag is worth at this shop, or nil when nothing is known.
--- { silver, isExact, date, bagSilver, isGuess, count, unpriced, isUnlooked }
---@param item table a carried bag
function P.bagWorth(item)
    local shop, key = P.currentShop(), P.bagKey(item.name)
    local saved = (DGSell.state.bagAppraisals[shop] or {})[key]
    local own = (DGSell.state.bagOwn[shop] or {})[key]
    local names = P.bagContentNames(item)
    if not names then
        if saved then return { silver = saved.offer, isExact = true, date = saved.date, isUnlooked = true } end
        return nil
    end
    local sum, unpriced = 0, 0
    for _, name in ipairs(names) do
        local price = priceAt(shop, name)
        if price then sum = sum + price else unpriced = unpriced + 1 end
    end
    local worth = { count = #names, unpriced = unpriced, bagSilver = own or P.bagGuessSilver, isGuess = own == nil }
    if saved and saved.contents and contentsKey(saved.contents) == contentsKey(names) then
        worth.silver, worth.isExact, worth.date = saved.offer, true, saved.date
    else
        worth.silver, worth.isExact = worth.bagSilver + sum, false
    end
    return worth
end

--- The haggle mark for one item's value here: " can haggle " (2 gold or more) or "Nsp short of haggling".
---@param silver number|nil
---@param isShortKnown boolean|nil false when unpriced items could still add to it
---@return string cecho text ("" when no mark)
function P.haggleMark(silver, isShortKnown)
    if not silver then return "" end
    if silver >= P.haggleMinimum then return "  <black:green> can haggle <reset>" end
    if isShortKnown ~= false and silver >= P.haggleNearSilver then
        return string.format("  <yellow>%s short of haggling<reset>", P.formatSilver(P.haggleMinimum - silver))
    end
    return ""
end

-- ----------------------------------------------------------------
-- [PSEUDO] This character's haggle results, per shop (each Mudlet profile has its own sales.jsonl)
-- ----------------------------------------------------------------

--- Count one haggle (won or failed) against the shop's offer then.
local function addHaggle(shop, result, paidSilver, offerSilver)
    if not (shop and paidSilver and offerSilver and offerSilver > 0) then return end
    if result ~= "won" and result ~= "failed" then return end
    local stats = DGSell.state.haggleStats
    stats[shop] = stats[shop] or { won = 0, wonPercent = 0, failed = 0, failedPercent = 0 }
    local percent = (paidSilver - offerSilver) * 100 / offerSilver
    stats[shop][result] = stats[shop][result] + 1
    stats[shop][result .. "Percent"] = stats[shop][result .. "Percent"] + percent
end
P.addHaggle = addHaggle

--- Read the haggle results from sales.jsonl.
function P.loadHaggleStats()
    DGSell.state.haggleStats = {}
    for _, row in ipairs(P.readJsonLines("sales.jsonl")) do
        if row.mode == "haggle" then addHaggle(row.shop, row.haggle, tonumber(row.silver), tonumber(row.offerSilver)) end
    end
end

--- "Your haggles here: 2 (1 won +10%, 1 failed -10%)." or nil.
function P.haggleSummaryHere()
    local stats = DGSell.state.haggleStats and DGSell.state.haggleStats[P.currentShop()]
    if not stats or stats.won + stats.failed == 0 then return nil end
    local parts = {}
    for _, result in ipairs({ "won", "failed" }) do
        local count = stats[result]
        if count > 0 then
            local exact = stats[result .. "Percent"] / count
            local average = exact >= 0 and math.floor(exact + 0.5) or -math.floor(-exact + 0.5)
            parts[#parts + 1] = string.format("%d %s %s%d%%", count, result, average >= 0 and "+" or "", average)
        end
    end
    return string.format("Your haggles here: %d (%s).", stats.won + stats.failed, table.concat(parts, ", "))
end
-- [PSEUDO] END PROGRAM
