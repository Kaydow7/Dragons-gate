-- ================================================================
-- Title: game/names.lua (DGSell)
-- Purpose: Item name helpers: comparable names, articles, containers.
-- Author: Kaydow7, with Claude, Dragon's Gate Mudlet project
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

--- Containers show as "open ..." or "closed ..." in the inventory.
function P.isContainerName(itemName)
    local text = P.comparableName(itemName)
    return string.find(text, "^open ") ~= nil or string.find(text, "^closed ") ~= nil
end

function P.isClosedName(itemName)
    return string.find(P.comparableName(itemName), "^closed ") ~= nil
end

function P.isCoinName(itemName)
    return string.find(P.comparableName(itemName), "coins?$") ~= nil
end
-- [PSEUDO] END PROGRAM
