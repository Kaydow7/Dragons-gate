-- ================================================================
-- Title: game/nosell.lua (DGSell)
-- Purpose: No-sell entries: a keyword first, then an optional full name.
-- Author: Kaydow7, with Claude, Dragon's Gate Mudlet project
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 3492-3576.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] No-sell entries (0.18.0): a keyword first, then an optional full name.
-- [PSEUDO] "war = heavy iron war axe" keeps only the axe; "war" alone keeps every item that answers to it.
-- [PSEUDO] A named entry also saves its keyword in keywords.json, so the existing appraise check runs before
-- [PSEUDO] another "war" item is sold ("shop appraise N war" names the item; look counts floor and worn gear).
-- ----------------------------------------------------------------

--- The no-sell list in a fixed order: { key, reason, keyword } (keyword set when key is an item name).
---@return table rows
function P.noSellRows()
    local rows = {}
    for key, reason in pairs(DGSell.state.noSell) do
        rows[#rows + 1] = { key = key, reason = reason, keyword = DGSell.state.noSellKeywords[key] }
    end
    table.sort(rows, function(first, second) return first.key < second.key end)
    return rows
end

--- How an entry reads: "war = heavy iron war axe", or just "backpack".
function P.noSellLabel(row)
    return row.keyword and (row.keyword .. " = " .. row.key) or row.key
end

--- Check a keyword and optional full name before adding them.
---@param keyword string
---@param itemName string|nil
---@return boolean isOk
---@return string message what the entry would cover, or what's wrong
---@return string detail which carried items it touches
function P.checkNoSell(keyword, itemName)
    local word = string.lower(P.trim(keyword or ""))
    local name = P.comparableName(itemName or "")
    if word == "" then return false, "Type the keyword first.", "" end
    if string.find(word, "%s") then return false, "A keyword is one word, like the one you type after sell.", "" end
    if name ~= "" and not P.startsAWord(name, word) then
        return false, "No word in \"" .. name .. "\" starts with \"" .. word .. "\", so the game won't find it that way.", ""
    end
    if (name ~= "" and DGSell.state.noSell[name] and DGSell.state.noSellKeywords[name] == word)
        or (name == "" and DGSell.state.noSell[word]) then
        return false, "Already on the list.", ""
    end
    -- [PSEUDO] Carried items that could answer to the word (each name once)
    local others, seen = {}, {}
    for _, item in ipairs(DGSell.state.items) do
        local key = P.keyName(item.name)
        if not item.isSold and key ~= P.keyName(name) and not seen[key] and P.startsAWord(key, word) then
            seen[key] = true
            others[#others + 1] = key
        end
    end
    if name ~= "" then
        return true, "Only the " .. name .. ". \"" .. word .. "\" is saved as its keyword.",
            #others > 0 and ("Still sells, after an appraise check: " .. table.concat(others, ", "))
                or ("Nothing else you carry answers to \"" .. word .. "\".")
    end
    return true, "Every item that answers to \"" .. word .. "\" won't be sold.",
        #others > 0 and ("That's " .. table.concat(others, ", ")) or "Nothing you carry now answers to it."
end

--- Add a checked entry: a name with its keyword (also saved in keywords.json), or a keyword alone.
---@return boolean isAdded
---@return string message
function P.addNoSell(keyword, itemName)
    local isOk, message = P.checkNoSell(keyword, itemName)
    if not isOk then return false, message end
    local word, name = string.lower(P.trim(keyword)), P.comparableName(itemName or "")
    if name ~= "" then
        DGSell.state.noSell[name] = "added by you"
        DGSell.state.noSellKeywords[name] = word
        P.confirmKeyword(name, word, true, "you typed it")
    else
        DGSell.state.noSell[word] = "added by you"
    end
    P.saveNoSell()
    P.debugLog("no-sell added: " .. (name ~= "" and (word .. " = " .. name) or word))
    return true, message
end

--- Take a row off the list. The keyword it taught stays learned in keywords.json.
function P.removeNoSell(row)
    DGSell.state.noSell[row.key] = nil
    DGSell.state.noSellKeywords[row.key] = nil
    P.saveNoSell()
end
-- [PSEUDO] END PROGRAM
