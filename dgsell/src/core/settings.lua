-- ================================================================
-- Title: core/settings.lua (DGSell)
-- Purpose: settings.json, loading every data file, and the one-time .txt to JSON conversion.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 1152-1320.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- [PSEUDO] settings.json switches: name in the file -> where the value lives
local settingSwitches = { bags = "isBagSellAllowed", gag = "isGagOn", debug = "isDebug", debugEcho = "isDebugEcho",
    debugFile = "isDebugFile", quiet = "isQuiet", sort = "isSorted", learnGets = "isLearnGets",
    lookPickups = "isLookPickups", appraiseBags = "isAppraiseBags" }

--- Put one setting from the file in place (on/off switches, delay, font size, update folder).
local function applySetting(key, value)
    if settingSwitches[key] then
        local target = key == "bags" and DGSell.config or DGSell.state
        if type(value) == "boolean" then target[settingSwitches[key]] = value end
        if type(value) == "string" then target[settingSwitches[key]] = value == "on" end
    end
    if key == "delay" and tonumber(value) then DGSell.config.gapSeconds = tonumber(value) end
    if key == "fontSize" and tonumber(value) then DGSell.state.fontSize = tonumber(value) end
    if key == "updateSource" and type(value) == "string" and value ~= "" then DGSell.state.updateSource = value end
    if key == "salesImported" then DGSell.state.isSalesImported = value == true or value == "yes" end
    -- [PSEUDO] "off" (normal list) or "items" (copies on one line); "all" is reserved for later
    if key == "condense" and (value == "off" or value == "items") then DGSell.state.condense = value end
end

--- settings.json -> the switches, delay, font size and update folder (defaults first).
local function loadSettings()
    -- [PSEUDO] Defaults for the switches saved below (a saved value replaces them)
    DGSell.config.isBagSellAllowed, DGSell.state.isGagOn, DGSell.state.isSorted = true, true, true
    DGSell.state.isLearnGets, DGSell.state.condense, DGSell.state.isLookPickups = true, "off", true
    DGSell.state.isAppraiseBags = true
    DGSell.state.isDebug, DGSell.state.isDebugEcho, DGSell.state.isDebugFile, DGSell.state.isQuiet = false, true, false, false
    for key, value in pairs(P.readJson("settings.json") or {}) do applySetting(key, value) end
end

function P.saveSettings()
    local settings = { version = 1, delay = DGSell.config.gapSeconds, fontSize = DGSell.state.fontSize,
        updateSource = DGSell.state.updateSource or nil, salesImported = DGSell.state.isSalesImported or nil,
        condense = DGSell.state.condense or "off" }
    for key, field in pairs(settingSwitches) do
        settings[key] = (key == "bags" and DGSell.config or DGSell.state)[field] and true or false
    end
    P.writeJson("settings.json", settings)
end

--- 0.16.0: turn the old .txt files into .json / .jsonl once. Each is converted only when the new file isn't there
--- yet; the .txt files are left as they were (a backup). keywords get cleaned on the way, and everything dropped
--- is listed in DGSell-data/converted-to-json.txt.
local function convertOldFiles()
    local folder, report, today = P.dataFolder(), {}, os.date("%Y-%m-%d")
    local function needs(oldName, newName) return P.fileExists(folder .. "/" .. oldName) and not P.fileExists(folder .. "/" .. newName) end
    if needs("keywords.txt", "keywords.json") then
        local book = P.readOldKeywords()
        for key, list in pairs(book.items) do
            book.learned[key] = {}
            for _, keyword in ipairs(list) do book.learned[key][keyword] = { from = "keywords.txt", on = today } end
        end
        local dropped = P.cleanKeywords(book)
        -- [PSEUDO] A word your sales history shows the item sold with can't be turned down for it
        for _, text in ipairs(P.readLines(folder .. "/sales.txt")) do
            local parts = {}
            for part in string.gmatch(text .. "|", "%s*(.-)%s*|") do parts[#parts + 1] = part end
            local key, token = P.keyName(parts[3] or ""), string.lower(parts[7] or "")
            if book.nots[key] and string.match(token, "^[%a'%-]+$") then
                local kept = {}
                for _, keyword in ipairs(book.nots[key]) do
                    if keyword == token then
                        dropped[#dropped + 1] = key .. ": turned-down '" .. keyword .. "', but sales.txt shows it sold as '" .. token .. "'"
                    else
                        kept[#kept + 1] = keyword
                    end
                end
                book.nots[key] = #kept > 0 and kept or nil
            end
        end
        DGSell.state.keywords = book
        P.saveKeywords()
        report[#report + 1] = string.format("keywords.txt -> keywords.json (%d changes)", #dropped)
        for _, line in ipairs(dropped) do report[#report + 1] = "    " .. line end
    end
    if needs("no-sell.txt", "no-sell.json") then
        local items = {}
        for _, text in ipairs(P.readLines(folder .. "/no-sell.txt")) do
            local name, reason = string.match(text, "^(.-)%s*|%s*(.-)$")
            if name and name ~= "" then items[P.comparableName(name)] = reason ~= "" and reason or "listed" end
        end
        P.writeJson("no-sell.json", { version = 1, items = items })
        report[#report + 1] = "no-sell.txt -> no-sell.json"
    end
    if needs("shop-refusals.txt", "shop-refusals.json") then
        local shops = {}
        for _, text in ipairs(P.readLines(folder .. "/shop-refusals.txt")) do
            local shop, name, reason = string.match(text, "^(.-)%s*|%s*(.-)%s*|%s*(.-)$")
            if shop and name ~= "" then
                shops[shop] = shops[shop] or {}
                shops[shop][P.comparableName(name)] = reason
            end
        end
        P.writeJson("shop-refusals.json", { version = 1, shops = shops })
        report[#report + 1] = "shop-refusals.txt -> shop-refusals.json"
    end
    if needs("appraisals.txt", "appraisals.jsonl") then
        local count = 0
        for _, text in ipairs(P.readLines(folder .. "/appraisals.txt")) do
            local date, shop, name, offer = string.match(text, "^(.-)%s*|%s*(.-)%s*|%s*(.-)%s*|%s*(.-)$")
            if shop and name ~= "" then
                P.appendJsonLine("appraisals.jsonl", { date = date, shop = shop, item = P.comparableName(name), offer = offer })
                count = count + 1
            end
        end
        report[#report + 1] = string.format("appraisals.txt -> appraisals.jsonl (%d offers)", count)
    end
    if needs("sales.txt", "sales.jsonl") then
        local count = 0
        for _, text in ipairs(P.readLines(folder .. "/sales.txt")) do
            local parts = {}
            for part in string.gmatch(text .. "|", "%s*(.-)%s*|") do parts[#parts + 1] = part end
            if #parts >= 4 then
                P.appendJsonLine("sales.jsonl", { date = parts[1], shop = parts[2], item = parts[3], paid = parts[4],
                    silver = tonumber(parts[5] or ""), mode = parts[6] ~= "" and parts[6] or nil,
                    keyword = parts[7] ~= "" and parts[7] or nil })
                count = count + 1
            end
        end
        report[#report + 1] = string.format("sales.txt -> sales.jsonl (%d sales)", count)
    end
    if needs("settings.txt", "settings.json") then
        for _, line in ipairs(P.readLines(folder .. "/settings.txt")) do
            local key, value = string.match(line, "^(%w+)%s*=%s*(.-)$")
            if key then applySetting(key, value) end
        end
        P.saveSettings()
        report[#report + 1] = "settings.txt -> settings.json"
    end
    if #report == 0 then return end
    -- [PSEUDO] Tell you once, and keep the list of what was dropped
    local handle = io.open(folder .. "/converted-to-json.txt", "a")
    if handle then
        handle:write(os.date("%Y-%m-%d %H:%M") .. "  DGSell " .. DGSell.version .. " converted (the .txt files are kept as a backup):\n")
        for _, line in ipairs(report) do handle:write("  " .. line .. "\n") end
        handle:close()
    end
    P.say("Your DGSell-data files are now JSON; the old .txt files are kept as a backup. What changed is in "
        .. "DGSell-data/converted-to-json.txt.")
end

function P.loadData()
    convertOldFiles()
    local noSell, refusals = {}, {}
    local noSellData = P.readJson("no-sell.json") or {}
    for name, reason in pairs(type(noSellData.items) == "table" and noSellData.items or {}) do
        noSell[P.comparableName(name)] = tostring(reason) ~= "" and tostring(reason) or "listed"
    end
    local noSellKeywords = {}
    for name, keyword in pairs(type(noSellData.keywords) == "table" and noSellData.keywords or {}) do
        if type(keyword) == "string" and keyword ~= "" then noSellKeywords[P.comparableName(name)] = string.lower(keyword) end
    end
    DGSell.state.noSellKeywords = noSellKeywords
    local refusalData = P.readJson("shop-refusals.json") or {}
    for shop, names in pairs(type(refusalData.shops) == "table" and refusalData.shops or {}) do
        refusals[shop] = {}
        for name, reason in pairs(type(names) == "table" and names or {}) do refusals[shop][P.comparableName(name)] = tostring(reason) end
    end
    -- [PSEUDO] First run: the only built-in exclusion is your backpack
    if not P.fileExists(P.dataFolder() .. "/no-sell.json") then
        noSell["backpack"] = "default: keep your backpack"
        DGSell.state.noSell = noSell
        P.saveNoSell()
    end
    DGSell.state.noSell, DGSell.state.refusals = noSell, refusals
    -- [PSEUDO] Things that open and close but hold nothing (first run: journal and book, from Kaydow7)
    local notBags = {}
    local notBagData = P.readJson("not-bags.json") or {}
    for name, reason in pairs(type(notBagData.items) == "table" and notBagData.items or {}) do
        notBags[P.comparableName(name)] = tostring(reason) ~= "" and tostring(reason) or "listed"
    end
    DGSell.state.notBags = notBags
    if not P.fileExists(P.dataFolder() .. "/not-bags.json") then
        notBags["journal"], notBags["book"] = "default: opens but holds nothing", "default: opens but holds nothing"
        P.saveNotBags()
    end
    P.loadCustom()
    loadSettings()
    P.loadAppraisals()
    P.loadHaggleStats()
    P.loadKeywords()
end
-- [PSEUDO] END PROGRAM
