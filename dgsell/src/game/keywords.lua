-- ================================================================
-- Title: game/keywords.lua (DGSell)
-- Purpose: DGSell's own keyword list: guessing (nouns only), learning, numbering, keywords.json.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 403-864.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] Keywords and numbering: DGSell's own list, DGSell-data/keywords.json
-- ----------------------------------------------------------------
-- [PSEUDO] One record per item:
-- [PSEUDO]   "items": { "<name>": { "keywords": [...], "turnedDown": [...], "learned": { "<kw>": { "from", "on" } } } }
-- [PSEUDO]   "rules": { "<ending>": "<kw>" }   names ending in <ending> answer to <kw>
-- [PSEUDO] keywords: words the game took (first is used first); turnedDown: words it refused; learned: where each
-- [PSEUDO] keyword came from (your get, a bag look, a run, or you typed it) and when; weight: lbs of one, from the
-- [PSEUDO] last inventory that listed it (0.17.0; used for items inside bags, which "l in" lists without weights).
-- [PSEUDO] Names are stored without "a/the/some", "pair of", or "open/closed", so each bag is one record.
-- [PSEUDO] The game takes any shortened form of a keyword ("dag" for dagger), so one word is kept per keyword:
-- [PSEUDO] the longest form the game accepted.

--- Name used as the key in keywords.txt.
---@param itemName string
---@return string key
function P.keyName(itemName)
    local name = P.comparableName(itemName)
    name = string.gsub(name, "^open%s+", "")
    name = string.gsub(name, "^closed%s+", "")
    return name
end

--- "par, parrying" -> { "par", "parrying" } (lower case, no blanks, no repeats).
local function splitKeywords(listText)
    local list, seen = {}, {}
    for part in string.gmatch(tostring(listText or "") .. ",", "(.-),") do
        local keyword = string.lower(P.trim(part))
        if keyword ~= "" and not string.find(keyword, "%s") and not seen[keyword] then
            seen[keyword] = true
            list[#list + 1] = keyword
        end
    end
    return list
end

--- The old keywords.txt (0.15.1 and before), read once to convert it: item / not / rule lines.
---@return table book { items, nots, rules, learned }
function P.readOldKeywords()
    local book = { items = {}, nots = {}, rules = {}, learned = {}, weights = {} }
    for _, line in ipairs(P.readLines(P.dataFolder() .. "/keywords.txt")) do
        local kind, name, listText = string.match(line, "^(%a+)%s*|%s*(.-)%s*|%s*(.-)$")
        if (kind == "item" or kind == "not") and name ~= "" then
            local target = kind == "item" and book.items or book.nots
            local key = P.keyName(name)
            local merged = target[key] or {}
            for _, keyword in ipairs(splitKeywords(listText)) do merged[#merged + 1] = keyword end
            target[key] = splitKeywords(table.concat(merged, ","))
        elseif kind == "rule" and name ~= "" then
            book.rules[string.lower(P.trim(name))] = splitKeywords(listText)[1]
        end
    end
    return book
end

--- Keep the longest of the forms that are shortenings of each other ("dag, dagger" -> "dagger"),
--- at the place of the first one, so the order stays the same.
---@param list table keywords, best first
---@return table merged
local function mergeShortForms(list)
    local merged = {}
    for _, keyword in ipairs(list) do
        local isPlaced = false
        for position, kept in ipairs(merged) do
            if string.sub(kept, 1, #keyword) == keyword then
                isPlaced = true
                break
            elseif string.sub(keyword, 1, #kept) == kept then
                merged[position], isPlaced = keyword, true
                break
            end
        end
        if not isPlaced then merged[#merged + 1] = keyword end
    end
    return merged
end

--- Apply the keyword rules to a whole book and list what was dropped:
--- no records for coins; keywords must start a word of the name (unless you typed them); short forms merged;
--- turned-down words must start a word of the name and can't be a shortening of a keyword the game took.
---@param book table
---@return table dropped lines describing each removal
function P.cleanKeywords(book)
    local dropped = {}
    local names = {}
    for key in pairs(book.items) do names[key] = true end
    for key in pairs(book.nots) do names[key] = true end
    for key in pairs(names) do
        local learned = book.learned[key] or {}
        if P.isCoinName(key) then
            if book.items[key] then dropped[#dropped + 1] = key .. ": coins have no keyword (" .. table.concat(book.items[key], ", ") .. ")" end
            book.items[key], book.nots[key], book.learned[key] = nil, nil, nil
            if book.weights then book.weights[key] = nil end
        else
            local kept = {}
            for _, keyword in ipairs(book.items[key] or {}) do
                local isYours = learned[keyword] and learned[keyword].from == "you typed it"
                if isYours or P.startsAWord(key, keyword) then
                    kept[#kept + 1] = keyword
                else
                    dropped[#dropped + 1] = key .. ": '" .. keyword .. "' isn't the start of any word in the name"
                end
            end
            local merged = mergeShortForms(kept)
            if #merged < #kept then
                dropped[#dropped + 1] = key .. ": short forms merged (" .. table.concat(kept, ", ") .. " -> " .. table.concat(merged, ", ") .. ")"
            end
            book.items[key] = #merged > 0 and merged or nil
            local refused = {}
            for _, keyword in ipairs(book.nots[key] or {}) do
                local isShortOfTaken = false
                for _, taken in ipairs(merged) do
                    if string.sub(taken, 1, #keyword) == keyword then isShortOfTaken = true end
                end
                if isShortOfTaken then
                    dropped[#dropped + 1] = key .. ": turned-down '" .. keyword .. "' is a short form of a keyword the game took"
                elseif not P.startsAWord(key, keyword) then
                    dropped[#dropped + 1] = key .. ": turned-down '" .. keyword .. "' isn't in the name"
                else
                    refused[#refused + 1] = keyword
                end
            end
            book.nots[key] = #refused > 0 and refused or nil
            -- [PSEUDO] Sources only for keywords that are still there
            if book.learned[key] then
                local sources = {}
                for _, keyword in ipairs(merged) do sources[keyword] = learned[keyword] end
                book.learned[key] = next(sources) and sources or nil
            end
        end
    end
    table.sort(dropped)
    return dropped
end

--- keywords.json -> DGSell.state.keywords ({ items, nots, rules, learned }); the rules are applied on load too.
function P.loadKeywords()
    local book = { items = {}, nots = {}, rules = {}, learned = {}, weights = {}, info = {} }
    local data = P.readJson("keywords.json") or {}
    for name, record in pairs(type(data.items) == "table" and data.items or {}) do
        local key = P.keyName(name)
        if type(record.keywords) == "table" then book.items[key] = splitKeywords(table.concat(record.keywords, ",")) end
        if type(record.turnedDown) == "table" then book.nots[key] = splitKeywords(table.concat(record.turnedDown, ",")) end
        if type(record.learned) == "table" then book.learned[key] = record.learned end
        if tonumber(record.weight) then book.weights[key] = tonumber(record.weight) end
        -- [PSEUDO] Item book (0.19.0): kind, first/last seen, days seen, prices per shop
        local info = {}
        if type(record.kind) == "string" then info.kind = record.kind end
        if type(record.firstSeen) == "string" then info.firstSeen = record.firstSeen end
        if type(record.lastSeen) == "string" then info.lastSeen = record.lastSeen end
        if tonumber(record.daysSeen) then info.daysSeen = tonumber(record.daysSeen) end
        if type(record.prices) == "table" then info.prices = record.prices end
        if next(info) then book.info[key] = info end
        if book.items[key] and #book.items[key] == 0 then book.items[key] = nil end
        if book.nots[key] and #book.nots[key] == 0 then book.nots[key] = nil end
    end
    for ending, keyword in pairs(type(data.rules) == "table" and data.rules or {}) do
        book.rules[string.lower(P.trim(ending))] = splitKeywords(keyword)[1]
    end
    P.cleanKeywords(book)
    DGSell.state.keywords = book
end

--- DGSell.state.keywords -> keywords.json.
function P.saveKeywords()
    local book = DGSell.state.keywords
    local items = {}
    local function record(key)
        items[key] = items[key] or {}
        return items[key]
    end
    for key, list in pairs(book.items) do record(key).keywords = list end
    for key, list in pairs(book.nots) do record(key).turnedDown = list end
    for key, sources in pairs(book.learned) do
        if book.items[key] then record(key).learned = sources end
    end
    for key, lbs in pairs(book.weights or {}) do record(key).weight = lbs end
    for key, info in pairs(book.info or {}) do
        local item = record(key)
        item.kind, item.firstSeen, item.lastSeen = info.kind, info.firstSeen, info.lastSeen
        item.daysSeen, item.prices = info.daysSeen, info.prices
    end
    P.writeJson("keywords.json", { version = 1, items = items, rules = book.rules })
end

--- Keyword from the longest rule whose ending the name has, or nil.
local function ruleKeyword(itemName)
    local name, bestEnding, bestKeyword = P.keyName(itemName), nil, nil
    for ending, keyword in pairs(DGSell.state.keywords.rules) do
        local isMatch = name == ending or string.sub(name, -(#ending + 1)) == " " .. ending
        if isMatch and (not bestEnding or #ending > #bestEnding) then bestEnding, bestKeyword = ending, keyword end
    end
    return bestKeyword
end

-- [PSEUDO] Words that describe rather than name a thing: colours, size and weight, age and condition, finish.
-- [PSEUDO] Guessing skips them (and other describing words, by their endings), so only nouns are tried.
local describingWords = {}
for word in string.gmatch([[
    black white grey gray red green blue yellow brown purple orange pink violet crimson scarlet azure golden silvery
    dark pale bright light heavy small large tiny huge big little short long tall thin thick narrow wide fat slender
    old new ancient fresh rotten rotting rusty rusted dirty dusty filthy clean shiny dull worn tattered torn
    cracked broken damaged dented faded stained ugly pretty plain simple fine crude sturdy supple smooth rough soft
    hard sharp blunt delicate elegant fancy gleaming glittering glossy polished burnished smelly musty wilted frilly
    baggy slick swirled spotted striped twisted patched scorched discolored painted gilded crafted handmade glowing
    strange odd weird rare common cheap fine good bad great poor rich beautiful lovely nice sturdy flimsy sleek
    single double triple square round flat curved straight hollow solid empty full hot cold warm cool wet dry
    wooden golden woolen finely delicately crudely]], "%a+") do describingWords[word] = true end
-- [PSEUDO] Nouns that look like describing words by their ending
local nounExceptions = {}
for word in string.gmatch([[
    ring earring string wing sling king ceiling painting carving drawing clothing bedding offering pudding filling
    binding lining stocking morning evening awning sapling duckling gosling lightning herring shilling farthing
    steed seed reed bed sled shed weed deed breed jelly holly belly lily]], "%a+") do
    nounExceptions[word] = true
end
-- [PSEUDO] Small words that are never keywords
local fillerWords = { ["of"] = true, ["and"] = true, ["with"] = true, ["the"] = true, ["a"] = true, ["an"] = true }

--- True when a word of a name looks like a noun: not a describing word, not ending -ed / -ly / -ing,
--- not a hyphenated describing word ("double-edged"), not a number.
---@param word string lower case
---@return boolean isNoun
local function isNounWord(word)
    if nounExceptions[word] then return true end
    if fillerWords[word] or describingWords[word] or string.find(word, "^%d+$") then return false end
    local lastPart = string.match(word, "([^%-]+)$") or word
    if nounExceptions[lastPart] then return true end
    if describingWords[lastPart] then return false end
    if #lastPart >= 5 and (string.find(lastPart, "ed$") or string.find(lastPart, "ing$")) then return false end
    if #lastPart >= 6 and string.find(lastPart, "ly$") then return false end
    return true
end
DGSell.isNounWord = isNounWord

--- Words worth guessing, best first: the nouns of the name, from the last one backwards. After a plural, its
--- singular is tried too ("arrows" -> "arrow"). When these run out, DGSell asks you.
---@param itemName string
---@return table guesses
local function guessKeywords(itemName)
    local words = P.nameWords(P.keyName(itemName))
    local guesses, seen = {}, {}
    local function add(word)
        if word and word ~= "" and not seen[word] then
            seen[word] = true
            guesses[#guesses + 1] = word
        end
    end
    for index = #words, 1, -1 do
        local word = words[index]
        if isNounWord(word) then
            add(word)
            -- [PSEUDO] Plural -> singular ("arrows" -> "arrow"), but not "glass", "cactus", "iris", "canvas", "tiger's"
            if #word > 3 and string.find(word, "s$") and not string.find(word, "[suia']s$") then add(string.sub(word, 1, -2)) end
        end
    end
    return guesses
end
DGSell.guessKeywords = guessKeywords

--- The guess for an item nobody has confirmed: a rule, else the first word guessKeywords gives.
local function defaultKeyword(itemName)
    return ruleKeyword(itemName) or guessKeywords(itemName)[1] or ""
end

--- True when the game has turned this keyword down for this item.
function P.isRejected(itemName, token)
    if token == P.containerNoun(itemName) then return false end
    for _, keyword in ipairs(DGSell.state.keywords.nots[P.keyName(itemName)] or {}) do
        if keyword == token then return true end
    end
    return false
end

--- Keywords known for an item (its own line, else a rule), best first; empty when only the last word is a guess.
---@param itemName string
---@return table keywords
function P.knownKeywords(itemName)
    local list = {}
    for _, keyword in ipairs(DGSell.state.keywords.items[P.keyName(itemName)] or {}) do list[#list + 1] = keyword end
    if #list == 0 then
        local rule = ruleKeyword(itemName)
        if rule then list[1] = rule end
    end
    return list
end

--- Keywords to count and try for an item: known ones, else the default guess, minus turned-down ones.
function P.usableKeywords(itemName)
    local list = P.knownKeywords(itemName)
    if #list == 0 then list = { defaultKeyword(itemName) } end
    local noun = P.containerNoun(itemName)
    if noun then
        local hasNoun = false
        for _, keyword in ipairs(list) do if keyword == noun then hasNoun = true end end
        if not hasNoun then table.insert(list, 1, noun) end
    end
    local usable = {}
    for _, keyword in ipairs(list) do
        if keyword ~= "" and not P.isRejected(itemName, keyword) then usable[#usable + 1] = keyword end
    end
    return usable
end

--- True when the game would count this item for the keyword ("cof" counts a coffer).
---@param itemName string
---@param token string
---@return boolean isMatch
function P.answersTo(itemName, token)
    for _, keyword in ipairs(P.usableKeywords(itemName)) do
        if string.sub(keyword, 1, #token) == token then return true end
    end
    return false
end

--- Keywords to try for an item, best first: known ones, else the guesses not turned down yet.
---@param itemName string
---@return table candidates
function P.keywordCandidates(itemName)
    -- [PSEUDO] A container: its container word first, always (never turned down); then other words that worked
    -- [PSEUDO] before or that you typed ("po" for pouch, "cof" for coffer)
    local noun = P.containerNoun(itemName) and not P.notBagEntry(itemName) and P.containerNoun(itemName)
    if noun then
        local containerCandidates = { noun }
        for _, keyword in ipairs(P.knownKeywords(itemName)) do
            if keyword ~= noun and not P.isRejected(itemName, keyword) then
                containerCandidates[#containerCandidates + 1] = keyword
            end
        end
        return containerCandidates
    end
    local candidates = {}
    local list = P.knownKeywords(itemName)
    local isKnown = #list > 0
    if not isKnown then list = guessKeywords(itemName) end
    for _, keyword in ipairs(list) do
        -- [PSEUDO] A known keyword (one that worked, or one you gave) is used even when it isn't a word of the name
        if (isKnown or P.startsAWord(itemName, keyword)) and not P.isRejected(itemName, keyword) then
            candidates[#candidates + 1] = keyword
        end
    end
    return candidates
end

--- A keyword list with the word you just typed tried first.
---@param list table
---@param word string|nil
---@return table list
function P.withWordFirst(list, word)
    if not word or word == "" then return list end
    local ordered = { word }
    for _, keyword in ipairs(list) do
        if keyword ~= word then ordered[#ordered + 1] = keyword end
    end
    return ordered
end

--- True when the keyword is known to work for this item (in keywords.txt or a rule).
function P.isConfirmed(itemName, token)
    for _, keyword in ipairs(P.knownKeywords(itemName)) do
        if keyword == token then return true end
    end
    return false
end

--- The game took <token> for an item: remember it when the default guess wouldn't have found it
--- (or always, with isForced, when other items share the word and the count depends on it).
--- Never for coins; and the word must start a word of the name, unless you typed it yourself.
--- A shortened form of a keyword already known isn't added ("dag" when "dagger" is known); a longer form
--- replaces the shorter one.
---@param itemName string
---@param token string
---@param isForced boolean|nil
---@param source string|nil where it was learned: "your get", "bag look", "run", "you typed it"
function P.confirmKeyword(itemName, token, isForced, source)
    if not token or token == "" then return end
    local book, key, isChanged = DGSell.state.keywords, P.keyName(itemName), false
    if P.isCoinName(key) then return end
    if source ~= "you typed it" and not P.startsAWord(key, token) then
        P.debugLog("not learned: '" .. token .. "' isn't the start of any word in " .. key)
        return
    end
    -- [PSEUDO] Fold shortened forms: a known longer form stands for this one; a longer new form replaces it
    for _, keyword in ipairs(book.items[key] or {}) do
        if keyword ~= token and string.sub(keyword, 1, #token) == token then token = keyword break end
    end
    if book.items[key] then
        for position, keyword in ipairs(book.items[key]) do
            if keyword ~= token and string.sub(token, 1, #keyword) == keyword then book.items[key][position] = token end
        end
        book.items[key] = mergeShortForms(book.items[key])
    end
    if book.nots[key] then
        local kept = {}
        for _, keyword in ipairs(book.nots[key]) do
            -- [PSEUDO] The game took <token>, so it and its shortened forms can't stay refused
            if string.sub(token, 1, #keyword) ~= keyword then kept[#kept + 1] = keyword else isChanged = true end
        end
        book.nots[key] = #kept > 0 and kept or nil
    end
    local entry = book.items[key]
    if entry then
        if entry[1] ~= token then
            local reordered = { token }
            for _, keyword in ipairs(entry) do
                if keyword ~= token then reordered[#reordered + 1] = keyword end
            end
            book.items[key], isChanged = reordered, true
        end
    elseif isForced or string.sub(defaultKeyword(itemName), 1, #token) ~= token then
        book.items[key], isChanged = { token }, true
    end
    if book.items[key] then
        book.learned[key] = book.learned[key] or {}
        -- [PSEUDO] Where it was first learned (kept, so a wrong keyword can be traced back)
        if not book.learned[key][token] then
            book.learned[key][token], isChanged = { from = source or "another package", on = os.date("%Y-%m-%d") }, true
        end
    end
    if isChanged then
        P.saveKeywords()
        P.debugLog("learned: " .. key .. " answers to '" .. token .. "'")
    end
end

--- The game found nothing for a plain (unnumbered) <token>: this item doesn't answer to it.
--- (A numbered miss like "2 helm" proves nothing about the keyword, so it is never recorded.)
---@param itemName string
---@param token string
function P.rejectKeyword(itemName, token)
    local book, key = DGSell.state.keywords, P.keyName(itemName)
    if P.isCoinName(key) then return end
    -- [PSEUDO] A container's own word is never turned down: a miss means the number was off, not the word
    if token == P.containerNoun(itemName) then return end
    -- [PSEUDO] A shortened form of a keyword the game took can't be refused ("dag" when "dagger" worked)
    for _, keyword in ipairs(book.items[key] or {}) do
        if keyword ~= token and string.sub(keyword, 1, #token) == token then
            P.debugLog("ignored: '" .. token .. "' refused for " .. key .. ", but '" .. keyword .. "' worked")
            return
        end
    end
    book.nots[key] = splitKeywords(table.concat(book.nots[key] or {}, ",") .. "," .. token)
    if book.items[key] then
        local kept = {}
        for _, keyword in ipairs(book.items[key]) do
            if keyword ~= token then kept[#kept + 1] = keyword end
        end
        book.items[key] = #kept > 0 and kept or nil
    end
    P.saveKeywords()
    P.debugLog("learned: " .. key .. " does NOT answer to '" .. token .. "'")
end

--- "token" or "N token": this item's place among items the game counts for the token.
---@param before table list of names that come before it (only those still present)
---@param token string
---@return string target
local function numbered(before, token)
    local position = 1
    for _, name in ipairs(before) do
        if P.answersTo(name, token) then position = position + 1 end
    end
    return position > 1 and (tostring(position) .. " " .. token) or token
end

--- How the game names carried item [index] now: equipped items count first, then unsold carried ones.
---@param index number
---@param token string
---@return string target
function P.targetFor(index, token)
    local before = {}
    for _, row in ipairs(DGSell.state.equipped) do before[#before + 1] = row.name end
    for at = 1, index - 1 do
        local item = DGSell.state.items[at]
        if not item.isSold then before[#before + 1] = item.name end
    end
    return numbered(before, token)
end

--- How the game names child [childIndex] inside a container (children already taken out don't count).
function P.childTargetFor(container, childIndex, token)
    local before = {}
    for at = 1, childIndex - 1 do
        local child = container.contents[at]
        if not child.isTaken and not child.dryTaken then before[#before + 1] = child.name end
    end
    return numbered(before, token)
end

--- What to type for a carried container ("coffer", "2 coffer").
function P.containerTargetFor(index)
    local container = DGSell.state.items[index]
    local token = P.keywordCandidates(container.name)[1]
    return token and P.targetFor(index, token) or nil
end

--- Find a carried row by name. isLast picks the bottom-most unsold copy.
function P.findCarried(itemName, isLast, isContainerMatch)
    local foundIndex = nil
    for index, item in ipairs(DGSell.state.items) do
        local isMatch = isContainerMatch and P.isSameContainer(item.name, itemName) or P.isSameItem(item.name, itemName)
        if isMatch and not item.isSold then
            if not isLast then return index end
            foundIndex = index
        end
    end
    return foundIndex
end
-- [PSEUDO] END PROGRAM
