-- ================================================================
-- Title: game/lists.lua (DGSell)
-- Purpose: No-sell and refusal lookups, the shared keyword API, tickability, carrying space, sales, appraisals, offers and weights.
-- Author: Kaydow7, with Claude, Dragon's Gate Mudlet project
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 865-1151.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] No-sell list (yours) and refusal lists (per shop)
-- ----------------------------------------------------------------

--- The shop you're in: GMCP room name, else the last "[Room Title]" line seen.
function P.currentShop()
    local info = gmcp and gmcp.Room and gmcp.Room.Info
    if type(info) == "table" and type(info.name) == "string" and info.name ~= "" then return info.name end
    return DGSell.state.roomTitle or "unknown shop"
end

--- Your own reason never to sell or take out an item, or nil. An entry is a full name or a keyword
--- ("backpack" covers every backpack).
---@param itemName string
---@return string|nil reason
function P.personalNoSell(itemName)
    local noSell = DGSell.state.noSell
    local reason = noSell[P.comparableName(itemName)] or noSell[P.keyName(itemName)]
    if reason then return reason end
    for _, keyword in ipairs(P.usableKeywords(itemName)) do
        if noSell[keyword] then return noSell[keyword] end
    end
    return nil
end

-- [PSEUDO] Shared keyword API (version 1) for other packages, such as containers (.getall, .strip).
-- [PSEUDO] They read and learn through these functions, so DGSell stays the only writer of keywords.json.
DGSell.keywords = {
    apiVersion = 1,
    candidates = P.keywordCandidates,   -- (name) -> keywords to try, best first
    answersTo = P.answersTo,            -- (name, token) -> would the game count this item for token
    isRejected = P.isRejected,          -- (name, token) -> the game turned token down for this item
    confirm = P.confirmKeyword,         -- (name, token, isForced, source) the game took token for this item
    reject = P.rejectKeyword,           -- (name, token) a plain token found nothing for this item
    isNoSell = function(itemName) return P.personalNoSell(itemName) ~= nil end,
    isBusy = function() return DGSell.state.run and true or false end,
}

--- Why an item must not be sold here (your list, or this shop refused it), or nil.
---@param itemName string
---@return string|nil reason
function P.noSellReason(itemName)
    local reason = P.personalNoSell(itemName)
    if reason then return reason end
    local shopRefusals = DGSell.state.refusals[P.currentShop()]
    local name = P.comparableName(itemName)
    if shopRefusals and shopRefusals[name] then return P.currentShop() .. " " .. shopRefusals[name] end
    return nil
end

--- True when a carried row can be ticked.
function P.isTickable(item)
    if item.isSold or P.personalNoSell(item.name) then return false end
    return DGSell.config.isBagSellAllowed or not P.isContainerName(item.name)
end

--- True when a ticked carried row may be sold here (a shop refusal only stops selling).
function P.isSellable(item)
    return P.isTickable(item) and not P.noSellReason(item.name)
end

--- True when an item inside a bag can be ticked.
function P.isChildSellable(child)
    return not child.isTaken and not P.isCoinName(child.name) and not P.isContainerName(child.name)
        and not P.noSellReason(child.name)
end

--- True when an item inside a bag can be ticked for [Get]: anything but your no-sell items
--- (coins and nested bags included; a shop refusal doesn't stop you taking it out).
function P.isChildGettable(child)
    return not child.isTaken and not P.personalNoSell(child.name)
end

--- True when an item inside a bag can be dropped or appraised (taken out first; coins can't be).
function P.isChildActionable(child)
    return P.isChildGettable(child) and not P.isCoinName(child.name)
end

--- Items you carry: equipped plus carried (what's inside bags doesn't count).
---@return number count
function P.carryCount()
    local count = #DGSell.state.equipped
    for _, item in ipairs(DGSell.state.items) do
        if not item.isSold then count = count + 1 end
    end
    return count
end
DGSell.carryCount = P.carryCount

--- Weight carried and the most you can carry, in pounds. GMCP Char.Vitals sends both ("carry",
--- "carry_max"); without GMCP the carried weight comes from "Your inventory totals" and the max is unknown.
---@return number|nil current
---@return number|nil maximum
function P.carryWeights()
    local vitals = type(gmcp) == "table" and type(gmcp.Char) == "table" and gmcp.Char.Vitals or nil
    local current = type(vitals) == "table" and tonumber(vitals.carry) or nil
    local maximum = type(vitals) == "table" and tonumber(vitals.carry_max) or nil
    return current or tonumber(DGSell.state.totalLbs), maximum
end
DGSell.carryWeights = P.carryWeights

--- Colour for what's left: red at 25% or less of the max, yellow at 50% or less, else green.
---@param left number
---@param maximum number
---@return string colourTag
function P.shareColour(left, maximum)
    if not maximum or maximum <= 0 then return "<white>" end
    local share = left / maximum
    if share <= DGSell.config.redShare then return "<red>" end
    if share <= DGSell.config.yellowShare then return "<yellow>" end
    return "<green>"
end

--- Print "[Inventory] ALERT *** N SPACES LEFT ***" in red when spaces run low (once per new count).
function P.checkSpaceAlert()
    if #DGSell.state.items == 0 and #DGSell.state.equipped == 0 then return end
    local spacesLeft = DGSell.config.carryLimit - P.carryCount()
    if spacesLeft > DGSell.config.alertSpaces then
        DGSell.state.alertedSpaces = false
        return
    end
    if DGSell.state.alertedSpaces == spacesLeft then return end
    DGSell.state.alertedSpaces = spacesLeft
    cecho(string.format("<red>[Inventory] ALERT *** %d SPACES LEFT ***<reset>\n", math.max(0, spacesLeft)))
end
DGSell.checkSpaceAlert = P.checkSpaceAlert

--- no-sell.json: { "items": { "<item name or keyword>": "<reason>" }, "keywords": { "<item name>": "<keyword>" } }
--- (never sold, never taken out of bags). An item name with a keyword (0.18.0) covers only that item;
--- a keyword alone covers every item that answers to it.
function P.saveNoSell()
    local keywords = {}
    for name, keyword in pairs(DGSell.state.noSellKeywords or {}) do
        if DGSell.state.noSell[name] then keywords[name] = keyword end
    end
    P.writeJson("no-sell.json", { version = 1, items = DGSell.state.noSell, keywords = keywords })
end

--- shop-refusals.json: { "shops": { "<shop>": { "<item name>": "<what the shop said>" } } }
function P.saveRefusals()
    P.writeJson("shop-refusals.json", { version = 1, shops = DGSell.state.refusals })
end


--- Remember that the shop you're in won't take an item.
function P.recordRefusal(itemName, reason)
    local shop = P.currentShop()
    DGSell.state.refusals[shop] = DGSell.state.refusals[shop] or {}
    DGSell.state.refusals[shop][P.comparableName(itemName)] = reason
    P.saveRefusals()
end

--- Load your own reply lines: "<kind>: <Lua pattern>" with kind sold, refuse, missing or stop.
function P.loadCustom()
    local custom = { sold = {}, refuse = {}, missing = {}, stop = {} }
    for _, text in ipairs(P.readLines(P.dataFolder() .. "/sell-patterns.txt")) do
        local kind, pattern = string.match(text, "^(%a+):%s*(.+)$")
        if kind and custom[kind] then table.insert(custom[kind], pattern) end
    end
    DGSell.state.custom = custom
end

--- Remember the shop's offer for an item and add it to appraisals.jsonl (one offer per line: date, shop, item, offer).
---@param itemName string
---@param offer string The words after "initial offer of", as the game wrote them.
function P.recordAppraisal(itemName, offer)
    local shop, name = P.currentShop(), P.comparableName(itemName)
    DGSell.state.appraisals[shop] = DGSell.state.appraisals[shop] or {}
    DGSell.state.appraisals[shop][name] = offer
    P.appendJsonLine("appraisals.jsonl", { date = os.date("%Y-%m-%d %H:%M"), shop = shop, item = name, offer = offer })
end

--- Silver value of "1gp+82sp", "14sp", "2 gold and 5 silver" (1 gold = 100 silver), or nil.
---@param amount string
---@return number|nil silver
local function silverValue(amount)
    local text = string.lower(tostring(amount or ""))
    local gold = tonumber(string.match(text, "(%d+)%s*gp") or string.match(text, "(%d+)%s*gold"))
    local silver = tonumber(string.match(text, "(%d+)%s*sp") or string.match(text, "(%d+)%s*silver"))
    if not gold and not silver then return nil end
    return (gold or 0) * 100 + (silver or 0)
end
DGSell.silverValue = silverValue

--- Add one sale to sales.jsonl: date, shop, item, paid (as the merchant said it), silver, mode, keyword.
function P.recordSale(when, shop, itemName, amount, mode, keyword)
    P.appendJsonLine("sales.jsonl", { date = when, shop = shop, item = P.comparableName(itemName), paid = tostring(amount),
        silver = silverValue(amount), mode = mode, keyword = keyword })
end

--- Latest offer per shop and item from appraisals.jsonl.
function P.loadAppraisals()
    local appraisals = {}
    for _, row in ipairs(P.readJsonLines("appraisals.jsonl")) do
        if type(row.shop) == "string" and type(row.item) == "string" and row.item ~= "" then
            appraisals[row.shop] = appraisals[row.shop] or {}
            appraisals[row.shop][P.comparableName(row.item)] = tostring(row.offer or "")
        end
    end
    DGSell.state.appraisals = appraisals
end

--- Remember the weight of one of each item an inventory listed (worn and carried; not bags, whose weight changes
--- with what's in them; not coins), in keywords.json, so the same item inside a bag can show its weight.
---@param capture table a finished inventory read
function P.rememberWeights(capture)
    local book, isChanged = DGSell.state.keywords, false
    book.weights = book.weights or {}
    for _, list in ipairs({ capture.items or {}, capture.equipped or {} }) do
        for _, item in ipairs(list) do
            local key = P.keyName(item.name)
            if item.lbs and not P.isContainerName(item.name) and not P.isCoinName(item.name) and book.weights[key] ~= item.lbs then
                book.weights[key], isChanged = item.lbs, true
            end
        end
    end
    if isChanged then P.saveKeywords() end
end

--- The weight of one, if an inventory has ever listed this item; else nil.
function P.weightOf(itemName)
    local weights = DGSell.state.keywords.weights
    return weights and weights[P.keyName(itemName)] or nil
end

--- Silver as the game writes money: 36 -> "36sp", 180 -> "1gp+80sp", 400 -> "4gp".
---@param silver number
---@return string text
function P.formatSilver(silver)
    local gold, rest = math.floor(silver / 100), silver % 100
    if gold == 0 then return rest .. "sp" end
    return rest == 0 and (gold .. "gp") or (gold .. "gp+" .. rest .. "sp")
end
DGSell.formatSilver = P.formatSilver

--- The last offer this shop made for an item, or nil.
local function offerHere(itemName)
    local shopOffers = DGSell.state.appraisals[P.currentShop()]
    return shopOffers and shopOffers[P.comparableName(itemName)] or nil
end

--- Another shop's offer when it pays strictly more than this one (or this shop hasn't offered), else nil.
---@param itemName string
---@return string|nil offer, string|nil shop
local function bestOfferElsewhere(itemName)
    local here, name = P.currentShop(), P.comparableName(itemName)
    local bestValue = silverValue(offerHere(itemName) or "") or -1
    local bestOffer, bestShop
    for shop, offers in pairs(DGSell.state.appraisals) do
        local offer = shop ~= here and offers[name]
        local value = offer and silverValue(offer)
        if value and value > bestValue then bestValue, bestOffer, bestShop = value, offer, shop end
    end
    return bestOffer, bestShop
end

--- " offer 36sp x5 = 1gp+80sp (best 52sp at Southgate Smithy)": this shop's offer (and the total for copies),
--- and in yellow a better offer elsewhere when there is one. Goes inside a <gray> run of text.
---@param itemName string
---@param count number|nil copies (default 1)
---@return string tag
function P.offerTag(itemName, count)
    count = count or 1
    local here = offerHere(itemName)
    local text = ""
    if here then
        local value = silverValue(here)
        text = (count > 1 and value) and string.format(" offer %s x%d = <white>%s<gray>", P.plain(here), count, P.formatSilver(value * count))
            or (" offer " .. P.plain(here))
    end
    local better, shop = bestOfferElsewhere(itemName)
    if better then text = text .. string.format(" <yellow>(best %s at %s)<gray>", P.plain(better), P.plain(shop)) end
    return text
end

--- What this shop's offers add up to for a set of items: silver, how many had an offer, how many didn't.
---@param names table item names (one per copy)
---@return number silver, number appraised, number missing
function P.offersTotal(names)
    local silver, appraised, missing = 0, 0, 0
    for _, name in ipairs(names) do
        local value = silverValue(offerHere(name) or "")
        if value then silver, appraised = silver + value, appraised + 1 else missing = missing + 1 end
    end
    return silver, appraised, missing
end
-- [PSEUDO] END PROGRAM
