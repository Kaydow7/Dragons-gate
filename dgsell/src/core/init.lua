-- ================================================================
-- Title: core/init.lua (DGSell)
-- Purpose: Bulk selling for Dragon's Gate: tick carried items, or items inside your bags, then sell or haggle
--          them one at a time. Items taken out of a bag that don't sell are put back. [Get] takes ticked
--          items (nested bags and coins too) out of a bag without selling. [Drop] drops ticked items.
--          [Appraise] asks the shop's offer and records it per shop in DGSell-data/appraisals.txt.
-- Author: Kaydow7
-- Notes: Mudlet 4.11+ (UserWindow, function links), Lua 5.1.
--        Starts in DRY-RUN every session: it only shows what it would send until "dgsell live on".
--        Standalone: DGSell keeps its own keyword list (DGSell-data/keywords.txt) and sales log (sales.txt).
--        It starts empty and guesses: the word before "of", then the last word, then the other words right to
--        left. A guess another carried item could also answer to is checked with "shop appraise" before selling.
--        Numbering follows the game: "2 dagger" is the 2nd item whose KEYWORD is dagger, counting equipped
--        items first, then carried ones. A "parrying dagger" (keyword parrying) is not a dagger.
--        Game lines are the ones seen in Kaydow7's own play; anything else waits for the timeout
--        and stops the run. Kill switch: "dgsell stop" (or the Stop link).
--        Saved data lives in <Mudlet home>/DGSell-data/ so upgrades keep it.
--        0.9.1: DGSell.keywords shares the keyword list with other packages (containers: .getall, .strip,
--        .open, .getcoin). They read and learn through it, so DGSell stays the only writer of keywords.txt.
--        0.9.2: bag lists stay current: any "Inside X you see ..." (yours, or another package's) updates bag X,
--        "You remove"/"You place" outside a run update it too, and expanding a bag always looks again.
--        0.9.3: looking in a bag learns its keyword like a sale does: a numbered miss ("2 bag") checks the plain
--        word, and the bag the game names teaches which items answer to it; then the next keyword is tried.
--        0.9.4: moving things yourself (put, remove, drop, pick up) marks the list out of date: selling waits for
--        [Refresh], and a bag look reads the inventory again first (also when the list is over a minute old).
--        0.9.5: buttons come first on their line (the window doesn't wrap): [Yes]/[No] with any warning below,
--        [Stop] during a run, and a bag's [Get N] right after its [+].
--        0.10.0: bags sellable by default; DGSell's own inventory / look / open are hidden with their output
--        ("dgsell gag"); debug to screen and/or DGSell-data/debug.log, and "dgsell quiet"; runs re-read an old or
--        out-of-date inventory by themselves instead of asking; money under the weight line; "dgsell delay".
--        0.11.0: selling a bag empties it first, one item at a time: sellable things are sold, things this shop won't
--        buy stay in and go with the bag, coins / your no-sell items / inner bags are kept. No free space, or things
--        that wouldn't come out, ask "Sell it anyway?" with [Yes] / [No] before the bag goes.
--        0.12.0: when no guess works for an item, DGSell asks you: "dgsell keyword <word>" tries your word next
--        (saved once it works), [Skip] gives up on that item. At most two questions per item per run or look.
--        Updates: the update folder holds DGSell.mpackage and DGSell-version.txt. DGSell compares that version with
--        its own on load, on connect and on "dgsell"/"dgsell help", and says so when a newer one is there.
--        "dgsell update" (or [Update to x]) uninstalls and reinstalls from that folder, the same way getDB updates.
--        0.13.0: the window lists bags first, then everything A-Z, in the carried list and inside each bag
--        ("dgsell sort on|off", or the [Sort] button; on by default). Only the drawing order changes: each row keeps
--        its real place in the game's order, which numbering ("2 bag"), ticks, buttons and runs still use.
--        0.13.1: each item re-reads its keywords when its turn in a run starts, so a word you gave with
--        "dgsell keyword" (or one learned from an earlier sale) is used for look-alikes in the same run.
--        0.13.2: sorting puts backpacks first, then the other bags, then everything else (each A-Z), and a bag on
--        your no-sell list is drawn grey like every other no-sell item (its name still opens it).
--        0.14.0: your own "get" commands teach keywords: "get mouse" then "You pick up a dead grey mouse." (or
--        "get dagger from chest" then "You remove ... from your ...") saves that the item answers to the word.
--        The top bar is two lines: mode, [Refresh] [All] [None] and a yellow [Update to x] only when one waits;
--        then [Sort], [Drop N] (grey [Drop] until something is ticked) and [Font Size: N].
--        The 0.6.0 learned-keywords.txt import is gone.
--        0.15.0: [Options] (or "dgsell options") opens an options screen of Geyser panels (black, white text, white
--        borders) over the list; changes are a draft until [Save], and leaving with unsaved changes asks first. Live
--        mode switches at once, after [Yes]. New setting: learn keywords from your own gets (on by default).
--        No-sell items are always listed first (sort on or off, inside bags too), grey, with only "(no sell)" and
--        their weight. A bag the game says is locked gets [Unlock]: "shop unlock <bag>" after [Yes] (live mode only;
--        the locksmith charges silver), then DGSell opens it and looks inside.
--        0.15.1: an inventory with no money line clears the money shown (it kept the last character's coins).
--        0.16.0: DGSell-data is JSON (keywords.json, no-sell.json, shop-refusals.json, settings.json, sales.jsonl,
--        appraisals.jsonl), converted once from the .txt files (kept as a backup; changes listed in converted-to-json.txt).
--        Safe saves; a file that won't read is never saved over. Keywords record where they came from; no keywords
--        for coins; a word must start one of the item's words (unless you typed it); one form per word (the longest).
--        Guessing tries only nouns, last first (singular after a plural), then asks. Update folder defaults to
--        DGSell-update in the profile.
--        0.17.0: copies: Normal (every copy on its own line) or Condense ("a long bronze dagger x3", x1 for singles,
--        in the list and in each bag; bags never merged), in [Options] or "dgsell condense on|off"; ticking a condensed
--        line ticks every copy. Prices: offer each, "x N = total" for copies, a total for the ticked items and one for
--        everything sellable here, and "(best 52sp at <shop>)" when another shop pays more. keywords.json keeps one
--        item's weight from each inventory, shown for the same item inside a bag. "Condense all" is shown, greyed.
--        0.19.0: the code is split into src/ by topic (this file is core/init.lua); shared helpers live in P.
--        0.18.2: 0.18.0 again (0.18.1's single settings screen is withdrawn), with grey buttons in <dim_grey>:
--        cecho takes colour names only and printed the RGB code as text.
--        0.18.0: a menu bar on every screen: [Settings] opens [Options] and [Lists and keywords] (each its own page of
--        the settings screen; the current one is lit), then [Help] and [Close] (help so far on Lists and keywords).
--        No-sell entries take a keyword first, then an optional full name: "war = heavy iron war axe" keeps only the
--        axe and saves "war" as its keyword (the appraise check then runs before another "war" item is sold); "war"
--        alone keeps every item that answers to it. [Add] opens two input boxes (Mudlet 4.10+), or types
--        "dgsell nosell add war = <name>" for you. [Font Size: N] lost its "v".
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

DGSell = DGSell or {}
-- [PSEUDO] Helpers shared between the source files (fresh on every load, like locals were)
DGSell._p = {}
local P = DGSell._p
DGSell.version = "0.19.0"
DGSell.packageName = "DGSell"
DGSell.windowName = "DGSellWindow"
DGSell.fontName = "Bitstream Vera Sans Mono"
DGSell.maxFontSize = 20
DGSell.config = DGSell.config or {}
DGSell.state = DGSell.state or {}

-- [PSEUDO] Defaults (kept across script reloads; live mode is always reset to dry-run)
local defaultConfig = {
    replyTimeout = 8,          -- seconds to wait for a recognised reply before stopping the run
    settleSeconds = 0.4,       -- wait after a reply so a following payment or delay line is seen too
    gapSeconds = 1.0,          -- pause between commands when the game reports no delay
    delayPadding = 0.3,        -- extra time after a reported "[N sec. delay]"
    dryRunStep = 0.6,          -- pace of a dry run
    maxQueue = 60,             -- most items one run may handle
    maxKeywordTries = 4,       -- keywords tried per item when the game can't find it
    maxChecks = 4,             -- "shop appraise" checks per item before giving up on it
    maxKeywordAsks = 2,        -- times DGSell asks you for an item's keyword before skipping it
    captureTimeout = 3,        -- seconds an inventory listing may take
    lookTimeout = 6,           -- seconds to wait for a look-inside reply
    isBagSellAllowed = true,   -- bags can be ticked and sold ("dgsell bags off" to stop that)
    freshSeconds = 15,         -- a run re-reads the inventory first when the last read is older than this
    isRefreshAfterRun = true,  -- send "inventory" once after a live run to show what really sold
    carryLimit = 30,           -- items you can carry (equipped + carried, not counting what's inside bags)
    alertSpaces = 4,           -- "[Inventory] ALERT" in red when this many spaces or fewer are left
    yellowShare = 0.50,        -- weight / spaces turn yellow when this share (or less) is left
    redShare = 0.25,           -- ... and red at this share (or less)
}
for key, value in pairs(defaultConfig) do
    if DGSell.config[key] == nil then DGSell.config[key] = value end
end
DGSell.config.isLive = false
local defaultState = {
    items = {}, equipped = {}, totalLbs = false, capture = false, run = false, confirm = false, look = false,
    triggerIds = {}, keywords = { items = {}, nots = {}, rules = {}, learned = {}, weights = {} }, noSell = {}, noSellKeywords = {}, refusals = {}, custom = {},
    message = "", roomTitle = false, isSalesImported = false, brokenFiles = {},
    fontSize = false, baseFontSize = false, isSizeMenuOpen = false, carrying = false, appraisals = {},
    updateSource = false, availableVersion = false, notifiedVersion = false, alertedSpaces = false, lastVitals = "",
    isInventoryStale = false, inventoryReadAt = false,
    isGagOn = true, isGagNextInventory = false, isDebug = false, isDebugEcho = true, isDebugFile = false, isQuiet = false,
    money = false, lastCaptureAt = 0, pendingConfirm = false, isSorted = true,
    unlock = false, unlockAsk = false, isLearnGets = true, isLookPickups = true, openAll = false, options = false, condense = "off",
    bagAppraisals = {}, bagOwn = {}, derivedPrices = {}, haggleStats = {}, knownShops = {}, bagAppraise = false,
    bagAppraiseQueue = {}, isAppraiseBags = true, sellThem = false, notBags = {},
}
for key, value in pairs(defaultState) do
    if DGSell.state[key] == nil then DGSell.state[key] = value end
end
-- [PSEUDO] Seconds a read inventory is trusted before a bag look reads it again
P.inventoryTrustSeconds = 60

-- [PSEUDO] Reply kinds, strongest first wins when several lines arrive together
P.priority = {
    wrongItem = 9, stop = 8, full = 7, sold = 6, removed = 6, placed = 6, dropped = 6, appraised = 6,
    refused = 5, worthless = 5, equipped = 4, notInside = 3, closed = 3, missing = 2, haggleFailed = 1,
    tooCheap = 5, refusedKeep = 5,
}
-- [PSEUDO] Shops haggle only over items worth this much (silver): 2 gold
P.haggleMinimum = 200

--- Print a DGSell message in the main window (never sent to the game).
---@param message string
function P.say(message)
    if DGSell.writeDebugFile then DGSell.writeDebugFile("[DGSell] " .. tostring(message)) end
    if DGSell.state.isQuiet then return end
    cecho("<orange>[DGSell]<reset> ")
    echo(tostring(message) .. "\n")
end

--- Debug detail: what was sent, what a reply meant, what was learned. Shown and/or written to debug.log.
---@param message string
function P.debugLog(message)
    if not DGSell.state.isDebug then return end
    if DGSell.writeDebugFile then DGSell.writeDebugFile("[debug] " .. tostring(message)) end
    if DGSell.state.isDebugEcho then
        cecho("<dim_grey>[DGSell debug]<reset> ")
        echo(tostring(message) .. "\n")
    end
end
DGSell.debugLog = P.debugLog

--- Folder for saved lists; survives package upgrades.
---@return string folderPath
function P.dataFolder()
    local folderPath = getMudletHomeDir() .. "/DGSell-data"
    if lfs and lfs.attributes and not lfs.attributes(folderPath) and lfs.mkdir then lfs.mkdir(folderPath) end
    return folderPath
end

--- Append one line to DGSell-data/debug.log when "dgsell debug file on" is set.
function DGSell.writeDebugFile(message)
    if not DGSell.state.isDebugFile then return end
    local handle = io.open(P.dataFolder() .. "/debug.log", "a")
    if not handle then return end
    handle:write(os.date("%Y-%m-%d %H:%M:%S") .. "  " .. tostring(message) .. "\n")
    handle:close()
end

--- Make text safe for cecho (no colour tags inside item names).
function P.plain(inputText)
    return (string.gsub(tostring(inputText or ""), "<", "("))
end

--- Trim spaces at both ends.
function P.trim(inputText)
    return (string.gsub(tostring(inputText or ""), "^%s*(.-)%s*$", "%1"))
end

--- Read a text file into a list of non-empty, non-comment lines.
---@param filePath string
---@return table lines
function P.readLines(filePath)
    local lines = {}
    local handle = io.open(filePath, "r")
    if not handle then return lines end
    for rawLine in handle:lines() do
        local text = P.trim(rawLine)
        if text ~= "" and string.sub(text, 1, 1) ~= "#" then lines[#lines + 1] = text end
    end
    handle:close()
    return lines
end

--- True when a file exists (the handle is closed again).
function P.fileExists(filePath)
    local handle = io.open(filePath, "r")
    if handle then handle:close() end
    return handle ~= nil
end

--- Write lines to a file in DGSell-data.
---@param fileName string
---@param header string
---@param lines table
local function writeLines(fileName, header, lines)
    local handle = io.open(P.dataFolder() .. "/" .. fileName, "w")
    if not handle then
        P.say("Could not save " .. fileName .. ".")
        return
    end
    handle:write(header)
    for _, text in ipairs(lines) do handle:write(text .. "\n") end
    handle:close()
end
-- [PSEUDO] END PROGRAM
