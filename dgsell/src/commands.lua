-- ================================================================
-- Title: commands.lua (DGSell)
-- Purpose: The dgsell command: help text and every sub-command.
-- Author: Kaydow7
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 4138-4382.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] Alias entry point and start-up
-- ----------------------------------------------------------------

local helpText = [[
dgsell                     open the sell window (click a bag's [+] to see inside)
dgsell refresh             send 'inventory' and re-read the list
dgsell live on|off         live selling (off = dry-run, the default every session)
dgsell stop                stop a run (kill switch)
dgsell open all  (or .open)  open every closed bag you carry; locked ones get [Unlock] (.stopopen stops)
dgsell getall <bag>  (or .getall <bag>)  take everything out of a bag, except your no-sell items (dry-run as [Get])
dgsell coins  (or .getcoin)  take the coins out of every bag (opens closed ones; .stopgetcoin stops)
.strip <target>  (or .search)  strip a body, then pick up each thing found (.stopsearch stops)
dgsell yes|no              answer a question the run is asking (e.g. "no room ... sell it anyway?")
dgsell keyword <word>      when DGSell asks for an item's keyword: try <word> (also: dgsell kw <word>)
dgsell skip                when DGSell asks for a keyword: give up on that item
dgsell nosell              list your no-sell items
dgsell nosell add <kw>     never sell any item that answers to <kw> (e.g. dgsell nosell add backpack)
dgsell nosell add <kw> = <name>   never sell just this item; <kw> is saved as its keyword
dgsell nosell remove <n>   take entry <n> off the no-sell list
dgsell notbag              things that open and close but aren't bags (never opened or looked in)
dgsell notbag add <word>   e.g. dgsell notbag add journal (any item with that word); a full name covers one item
dgsell notbag remove <n>   take entry <n> off the not-a-bag list
dgsell refused             what each shop has refused
dgsell refused remove <n>  forget refusal <n>
dgsell reload              re-read the files in DGSell-data
dgsell bags on|off         allow ticking and selling a bag itself (on by default)
dgsell gag on|off          hide DGSell's own inventory / look commands and their output (on by default)
dgsell delay [seconds]     show or set the pause between commands (the game's [N sec. delay] is always obeyed)
dgsell quiet on|off        hide DGSell's normal messages (the space alert always shows)
dgsell debug on|off        record what DGSell sends, what replies meant, and what it learned
dgsell debug echo on|off   show debug lines in the main window
dgsell debug file on|off   also write messages and debug lines to DGSell-data/debug.log
dgsell options             open the options screen (changes apply when you click Save)
dgsell lists               open Lists and keywords (no-sell list, refusals, offers, keywords)
dgsell condense on|off      copies on one line: dagger x5 (on), or every copy on its own line (off)
dgsell sort on|off         list the backpack, bags, then A-Z (on), or in the game's order (off)
dgsell size <n>            text size (from the window's starting size up to 20)
dgsell offers              offers recorded at this shop (from [Appraise])
dgsell keywords            what DGSell knows (DGSell-data/keywords.json; after editing it, dgsell reload)
dgsell reset keywords      start the keyword list over (the old file is kept as keywords.json.old)
dgsell update              install a newer DGSell from the update folder ('force' reinstalls)
dgsell update check        look for a newer version now
dgsell update from <path>  set the update folder (holds DGSell.mpackage + DGSell-version.txt)
dgsell status              show the current mode and counts
]]

--- Numbered list of (shop, name, reason) refusals.
local function refusalRows()
    local rows = {}
    for shop, names in pairs(DGSell.state.refusals) do
        for name, reason in pairs(names) do rows[#rows + 1] = { shop, name, reason } end
    end
    table.sort(rows, function(a, b) return a[1] .. a[2] < b[1] .. b[2] end)
    return rows
end

--- "dgsell nosell ..." and "dgsell refused ..." sub-commands.
local function handleLists(verb, rest)
    local action, argument = string.match(rest, "^(%S*)%s*(.-)$")
    if verb == "nosell" then
        local rows = P.noSellRows()
        if action == "add" and argument ~= "" then
            -- [PSEUDO] "war = heavy iron war axe" (keyword, then name), "war" (keyword alone), or an old-style full name
            local keyword, name = string.match(argument, "^(.-)%s*=%s*(.-)$")
            if not keyword and not string.find(P.trim(argument), "%s") then keyword, name = argument, "" end
            if keyword then
                local isAdded, message = P.addNoSell(keyword, name)
                P.say((isAdded and "No-sell: " or "Not added: ") .. message)
            else
                DGSell.state.noSell[P.comparableName(argument)] = "added by you"
                P.saveNoSell()
                P.say("No-sell: " .. P.comparableName(argument)
                    .. "  (dgsell nosell add <keyword> = <name> also saves the keyword)")
            end
        elseif action == "remove" and tonumber(argument) and rows[tonumber(argument)] then
            local row = rows[tonumber(argument)]
            P.removeNoSell(row)
            P.say("Removed from no-sell: " .. P.noSellLabel(row))
        elseif action == "" then
            if #rows == 0 then P.say("The no-sell list is empty.") end
            for index, row in ipairs(rows) do P.say(string.format("%d. %s  (%s)", index, P.noSellLabel(row), row.reason)) end
        else
            return P.say("Usage: dgsell nosell | dgsell nosell add <keyword> [= <full name>] | dgsell nosell remove <n>")
        end
    else
        local rows = refusalRows()
        if action == "remove" and tonumber(argument) and rows[tonumber(argument)] then
            local row = rows[tonumber(argument)]
            DGSell.state.refusals[row[1]][row[2]] = nil
            P.saveRefusals()
            P.say("Forgot: " .. row[1] .. " / " .. row[2])
        elseif action == "" then
            if #rows == 0 then P.say("No shop has refused anything yet.") end
            for index, row in ipairs(rows) do P.say(string.format("%d. %s: %s  (%s)", index, row[1], row[2], row[3])) end
        else
            return P.say("Usage: dgsell refused | dgsell refused remove <n>")
        end
    end
    DGSell.render()
end

--- Parse "dgsell ..." input.
function DGSell.handleCommand(inputText)
    local text = string.lower(P.trim(inputText))
    local verb, rest = string.match(text, "^(%S*)%s*(.-)$")
    -- [PSEUDO] "dgsell open all" opens every closed bag (0.19.0); plain "dgsell open" still opens the window
    if verb == "open" and rest == "all" then return DGSell.openAll() end
    if verb == "" or verb == "open" then
        P.ensureWindow()
        DGSell.window:show()
        P.noticeUpdate(false)
        DGSell.render()
        if #DGSell.state.items == 0 and not DGSell.state.capture then DGSell.refresh() end
    elseif verb == "update" then
        local option = string.match(P.trim(inputText or ""), "^%S+%s+from%s+(.+)$")
        if option then
            -- [PSEUDO] Accept "quoted paths" and a path to DGSell.mpackage / DGSell-version.txt: keep the folder
            option = string.gsub(P.trim(option), "^[\"']", "")
            option = string.gsub(option, "[\"']$", "")
            option = string.gsub(option, "[/\\]DGSell%.mpackage$", "")
            option = string.gsub(option, "[/\\]DGSell%-version%.txt$", "")
            option = string.gsub(option, "[/\\]+$", "")
            DGSell.state.updateSource = P.trim(option)
            P.saveSettings()
            P.say("Update folder: " .. DGSell.state.updateSource)
            P.noticeUpdate(true)
        elseif rest == "check" then
            local available, problem = P.checkForUpdate()
            if not available then
                P.say("Can't check: " .. problem .. ".")
            elseif DGSell.state.availableVersion then
                P.noticeUpdate(true)
            else
                P.say(string.format("You have the latest version (%s). Update folder: %s", DGSell.version, P.updateFolder()))
            end
            DGSell.render()
        else
            DGSell.update(rest == "force")
        end
    elseif verb == "refresh" then
        P.ensureWindow()
        DGSell.refresh()
    elseif verb == "live" and (rest == "on" or rest == "off") then
        if DGSell.state.run then return P.say("Wait for the run to finish (or 'dgsell stop').") end
        DGSell.config.isLive = rest == "on"
        P.say(DGSell.config.isLive and "LIVE: Sell/Haggle will send real commands after you confirm." or "Dry-run: nothing will be sold.")
        DGSell.render()
    elseif (verb == "keyword" or verb == "kw") and rest ~= "" then
        DGSell.answerKeyword(rest)
    elseif verb == "skip" then
        DGSell.skipKeyword()
    elseif verb == "yes" or verb == "no" then
        DGSell.answerPrompt(verb == "yes")
    elseif verb == "getall" then
        DGSell.getAllWord(rest)
    elseif verb == "coins" then
        DGSell.getCoins()
    elseif verb == "stop" then
        DGSell.stopOpenAll("stopped by you")
        DGSell.stopContainerJob("by you")
        DGSell.stop("Stopped by you.")

    elseif verb == "nosell" or verb == "refused" then
        handleLists(verb, rest)
    elseif verb == "notbag" then
        local action, argument = string.match(rest, "^(%S*)%s*(.-)$")
        local rows = P.notBagRows()
        if action == "add" and P.trim(argument) ~= "" then
            local entry = string.gsub(string.gsub(P.comparableName(P.trim(argument)), "^open ", ""), "^closed ", "")
            DGSell.state.notBags[entry] = "added by you"
            P.saveNotBags()
            P.say("Not a bag: " .. entry .. " (never opened, looked in or appraised as a bag)")
        elseif action == "remove" and tonumber(argument) and rows[tonumber(argument)] then
            local row = rows[tonumber(argument)]
            DGSell.state.notBags[row.key] = nil
            P.saveNotBags()
            P.say("Removed from not-a-bag: " .. row.key)
        elseif action == "" then
            if #rows == 0 then P.say("The not-a-bag list is empty.") end
            for index, row in ipairs(rows) do P.say(string.format("%d. %s  (%s)", index, row.key, row.reason)) end
        else
            return P.say("Usage: dgsell notbag | dgsell notbag add <word or full name> | dgsell notbag remove <n>")
        end
        DGSell.render()
    elseif verb == "reload" then
        P.loadData()
        P.say("Reloaded DGSell-data (keywords, lists, settings).")
        DGSell.render()
    elseif verb == "reset" and rest == "keywords" then
        if DGSell.state.run then return P.say("Wait for the run to finish first.") end
        local filePath = P.dataFolder() .. "/keywords.json"
        os.remove(filePath .. ".old")
        os.rename(filePath, filePath .. ".old")
        DGSell.state.keywords = { items = {}, nots = {}, rules = {}, learned = {}, weights = {} }
        P.say("Keyword list cleared (the old one is keywords.json.old). DGSell will guess and learn again.")
        DGSell.render()
    elseif verb == "keywords" then
        local book = DGSell.state.keywords
        local counts = { 0, 0, 0 }
        for _ in pairs(book.items) do counts[1] = counts[1] + 1 end
        for _ in pairs(book.nots) do counts[2] = counts[2] + 1 end
        for _ in pairs(book.rules) do counts[3] = counts[3] + 1 end
        P.say(string.format("%d items with their own keywords, %d with turned-down keywords, %d rules. Everything else is "
            .. "guessed (the nouns of the name, last first; then DGSell asks you). File: %s/keywords.json", counts[1], counts[2], counts[3], P.dataFolder()))
    elseif verb == "offers" then
        local shopOffers = DGSell.state.appraisals[P.currentShop()] or {}
        local rows = {}
        for name, offer in pairs(shopOffers) do rows[#rows + 1] = name .. ": " .. offer end
        table.sort(rows)
        P.say(string.format("%s: %d appraised item%s (full history in DGSell-data/appraisals.jsonl)", P.currentShop(), #rows,
            #rows == 1 and "" or "s"))
        for _, row in ipairs(rows) do P.say("  " .. row) end
    elseif verb == "gag" and (rest == "on" or rest == "off") then
        DGSell.state.isGagOn = rest == "on"
        P.saveSettings()
        P.say("Hiding DGSell's inventory / look output is now " .. rest .. ".")
    elseif verb == "quiet" and (rest == "on" or rest == "off") then
        DGSell.state.isQuiet = false
        P.say("Quiet is now " .. rest .. (rest == "on" and " (normal DGSell messages are hidden)." or "."))
        DGSell.state.isQuiet = rest == "on"
        P.saveSettings()
    elseif verb == "debug" then
        local option, value = string.match(rest, "^(%a*)%s*(%a*)$")
        if option == "on" or option == "off" then
            DGSell.state.isDebug = option == "on"
        elseif option == "echo" and (value == "on" or value == "off") then
            DGSell.state.isDebugEcho = value == "on"
        elseif option == "file" and (value == "on" or value == "off") then
            DGSell.state.isDebugFile = value == "on"
        elseif option ~= "" then
            return P.say("Usage: dgsell debug on|off | dgsell debug echo on|off | dgsell debug file on|off")
        end
        P.saveSettings()
        P.say(string.format("Debug %s, on screen %s, to file %s%s", DGSell.state.isDebug and "on" or "off",
            DGSell.state.isDebugEcho and "on" or "off", DGSell.state.isDebugFile and "on" or "off",
            DGSell.state.isDebugFile and (" (" .. P.dataFolder() .. "/debug.log)") or ""))
    elseif verb == "delay" then
        local seconds = tonumber(rest)
        if seconds then
            DGSell.config.gapSeconds = math.max(0.3, math.min(10, seconds))
            P.saveSettings()
        end
        P.say(string.format("Pause between commands: %.1fs (when the game reports [N sec. delay], DGSell waits N + %.1fs).",
            DGSell.config.gapSeconds, DGSell.config.delayPadding))
    elseif verb == "size" and tonumber(rest) then
        P.ensureWindow()
        DGSell.setFontSize(tonumber(rest))
    elseif verb == "options" or verb == "settings" then
        DGSell.openOptions("options")
    elseif verb == "lists" then
        DGSell.openOptions("lists")
    elseif verb == "condense" and (rest == "on" or rest == "off") then
        DGSell.setCondense(rest == "on" and "items" or "off")
    elseif verb == "sort" and (rest == "on" or rest == "off") then
        DGSell.setSorted(rest == "on")
    elseif verb == "sort" then
        P.say(DGSell.state.isSorted and "Sort is on: backpack, bags, then A-Z. 'dgsell sort off' shows the game's order."
            or "Sort is off: the game's order. 'dgsell sort on' lists bags first, then A-Z.")
    elseif verb == "bags" and (rest == "on" or rest == "off") then
        DGSell.config.isBagSellAllowed = rest == "on"
        P.saveSettings()
        P.say("Ticking and selling a bag itself is now " .. rest .. ".")
        DGSell.render()
    elseif verb == "status" then
        local keywordCount = 0
        for _ in pairs(DGSell.state.keywords.items) do keywordCount = keywordCount + 1 end
        local noSellCount = 0
        for _ in pairs(DGSell.state.noSell) do noSellCount = noSellCount + 1 end
        P.say(string.format("v%s | %s | %d carried, %d equipped, %d ticked | run: %s | keywords: %s | %d no-sell, %d refusals | shop: %s",
            DGSell.version, DGSell.config.isLive and "LIVE" or "dry-run", #DGSell.state.items, #DGSell.state.equipped,
            P.checkedCount(), DGSell.state.run and "running" or "idle",
            keywordCount .. " own keyword entries",
            noSellCount, #refusalRows(), P.currentShop()))
    else
        P.say("DGSell " .. DGSell.version .. " commands:")
        echo(helpText)
        P.noticeUpdate(true)
    end
end
-- [PSEUDO] END PROGRAM
