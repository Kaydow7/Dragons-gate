-- ================================================================
-- Title: game/names.lua (DGSell)
-- Purpose: Item name helpers: comparable names, articles, containers.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 340-402.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] Item names
-- ----------------------------------------------------------------

--- Name used to compare items: lower case, no article, no "pair of", no end punctuation.
--- (A container lists "a pair of X"; the game's other lines say "the X".)
---@param itemName string
---@return string comparable
function P.comparableName(itemName)
    local text = string.lower(P.trim(itemName))
    text = string.gsub(text, "^your%s+", "")
    text = string.gsub(text, "^an?%s+", "")
    text = string.gsub(text, "^the%s+", "")
    text = string.gsub(text, "^some%s+", "")
    text = string.gsub(text, "^%d+%s+", "")
    text = string.gsub(text, "^pair of%s+", "")
    text = string.gsub(text, "[%.,;:!]+$", "")
    return text
end

--- True when two names are the same item.
function P.isSameItem(firstName, secondName)
    return P.comparableName(firstName) == P.comparableName(secondName)
end

--- Same container even if it has been opened or closed since ("closed X" / "open X").
function P.isSameContainer(firstName, secondName)
    local first = string.gsub(P.comparableName(firstName), "^open%s+", "")
    first = string.gsub(first, "^closed%s+", "")
    local second = string.gsub(P.comparableName(secondName), "^open%s+", "")
    second = string.gsub(second, "^closed%s+", "")
    return first == second
end

--- Words of an item name.
function P.nameWords(itemName)
    local words = {}
    for word in string.gmatch(P.comparableName(itemName), "%S+") do words[#words + 1] = word end
    return words
end

--- True when the token starts one of the name's words.
function P.startsAWord(itemName, token)
    for _, word in ipairs(P.nameWords(itemName)) do
        if string.sub(word, 1, #token) == token then return true end
    end
    return false
end

-- [PSEUDO] Words that name a container. A container's keyword is always this word, the last of its name
-- [PSEUDO] (Kaydow7, 2026-12-29: "all containers should have the same keyword ... box"). Inside a bag the game
-- [PSEUDO] lists a bag without "open"/"closed", so this goes by the word, not the prefix.
P.containerNouns = {
    bag = true, sack = true, pouch = true, purse = true, satchel = true, sachet = true, backpack = true,
    knapsack = true, rucksack = true, pack = true, ["carry-all"] = true, beltpouch = true, box = true, crate = true,
    case = true, casket = true, chest = true, trunk = true, strongbox = true, footlocker = true, coffer = true,
    toolbox = true, tacklebox = true, basket = true,
}

--- The container word that ends an item's name ("box" for "polished gold box"), or nil.
---@param itemName string
---@return string|nil noun
function P.containerNoun(itemName)
    local lastWord = string.match(P.comparableName(itemName), "([^%s]+)$")
    if lastWord and P.containerNouns[lastWord] then return lastWord end
    return nil
end

--- The not-a-bag entry that covers an item ("journal" covers "open thick leather bound journal"), or nil.
--- Entries are a word (any whole word of the name, without open/closed) or a full name. Things like journals and
--- books open and close but hold nothing, so DGSell never opens, looks in or appraises them as bags.
---@param itemName string
---@return string|nil entry
function P.notBagEntry(itemName)
    local notBags = DGSell.state.notBags
    if not notBags or next(notBags) == nil then return nil end
    local text = string.gsub(string.gsub(P.comparableName(itemName), "^open ", ""), "^closed ", "")
    if notBags[text] then return text end
    for word in string.gmatch(text, "[^%s]+") do
        if notBags[word] then return word end
    end
    return nil
end

--- Containers show as "open ..." or "closed ..." in the inventory (unless the not-a-bag list says otherwise).
function P.isContainerName(itemName)
    local text = P.comparableName(itemName)
    if string.find(text, "^open ") == nil and string.find(text, "^closed ") == nil then return false end
    return P.notBagEntry(itemName) == nil
end

function P.isClosedName(itemName)
    return string.find(P.comparableName(itemName), "^closed ") ~= nil
end

function P.isCoinName(itemName)
    return string.find(P.comparableName(itemName), "coins?$") ~= nil
end
-- [PSEUDO] END PROGRAM
