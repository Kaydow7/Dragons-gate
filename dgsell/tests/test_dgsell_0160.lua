-- ================================================================
-- Title: test_dgsell_0160.lua
-- Purpose: Replay test for DGSell 0.16.0: JSON data files (converted once from .txt), safe saving, cleaner learning,
--          nouns-only guessing, and the update folder in the profile.
-- Author: Claude (for Kaydow7), Dragon's Gate Mudlet project
-- Notes: Usage: texlua tests/test_dgsell_0160.lua tests/mudlet_mock.lua src/manifest.lua
--        The sample data below represents the older text file formats.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
dofile(arg[1])
local failures, passes = 0, 0
local function check(label, condition, detail)
  if condition then passes = passes + 1; print("PASS  " .. label)
  else failures = failures + 1; print("FAIL  " .. label .. (detail ~= nil and ("  -> " .. tostring(detail)) or "")) end
end
local folder = Mock.home .. "/DGSell-data"
local function write(name, text)
  local handle = io.open(folder .. "/" .. name, "w")
  handle:write(text)
  handle:close()
end

-- [PSEUDO] A profile still on 0.15.1: only .txt files
os.execute("mkdir -p '" .. folder .. "'")
local oldKeywords = [[# DGSell keywords.
item | short carbide dagger | dag, dagger
item | silver coins | dagger, coin, carbide, monocle, piece
item | light crudely sharpened obsidian spike | spike, helm
item | steel tipped leather torture whip | tor, tort, torture
item | long bronze dagger | dag
not | long bronze dagger | dagger
not | short carbide dagger | carbide, short
not | bronze scimitar | helm
]]
write("keywords.txt", oldKeywords)
write("no-sell.txt", "# item name | reason\nbackpack | default: keep your backpack\ngold signet ring | heirloom\n")
write("shop-refusals.txt", "# shop | item name | what the shop said\nExample Shop | cold cherry tart | won't buy it\n")
write("appraisals.txt", "# date | shop | item | offer\n2026-01-01 12:00 | Example Shop | long bronze dagger | 36sp\n")
write("sales.txt", "# date | shop | item | paid | silver | mode | keyword\n"
  .. "2026-01-01 12:00 | Example Shop | long bronze dagger | 29sp | 29 | haggle | dagger\n"
  .. "2026-01-02 12:00 | Example Shop | wooden torch | 1gp+5sp | 105 | sell | torch\n")
write("settings.txt", "# DGSell settings\nfontSize = 15\nupdateSource = /Users/someone/updates\nsort = off\nlearnGets = on\ndelay = 1.5\n")

Mock.loadScript(arg[2])
Mock.onLine = function(text) Mock.fireLineTriggers(text) end

print("-- converted once, the .txt files kept")
for _, name in ipairs({ "keywords.json", "no-sell.json", "shop-refusals.json", "appraisals.jsonl", "sales.jsonl", "settings.json" }) do
  check(name .. " written", Mock.dataText(name) ~= "")
end
check("keywords.txt left as it was", Mock.dataText("keywords.txt") == oldKeywords)
local report = Mock.dataText("converted-to-json.txt")
check("the report lists what was dropped", report:find("silver coins: coins have no keyword", 1, true)
  and report:find("light crudely sharpened obsidian spike: 'helm' isn't the start", 1, true)
  and report:find("short carbide dagger: short forms merged (dag, dagger -> dagger)", 1, true)
  and report:find("long bronze dagger: turned-down 'dagger', but sales.txt shows it sold as 'dagger'", 1, true), report)
check("you're told once", Mock.echoSince(0):find("now JSON", 1, true) ~= nil)

print("-- what the keywords look like now")
local function keywordsOf(name) return Mock.joined(Mock.keywordRecord(name).keywords) end
local function refusedFor(name) return Mock.joined(Mock.keywordRecord(name).turnedDown) end
check("no record for coins", Mock.keywordRecord("silver coins").keywords == nil)
check("spike keeps only 'spike'", keywordsOf("light crudely sharpened obsidian spike") == "spike")
check("short forms merged: dagger, torture", keywordsOf("short carbide dagger") == "dagger" and keywordsOf("steel tipped leather torture whip") == "torture")
check("long bronze dagger no longer refuses 'dagger' (it sold as 'dagger')", refusedFor("long bronze dagger") == "")
check("turned-down 'helm' for the scimitar dropped (not in its name)", Mock.keywordRecord("bronze scimitar").turnedDown == nil)
check("each keyword says where it came from", Mock.keywordRecord("short carbide dagger").learned.dagger.from == "keywords.txt")

print("-- the other files")
check("no-sell list", DGSell.state.noSell["gold signet ring"] == "heirloom" and DGSell.state.noSell.backpack ~= nil)
check("refusals", DGSell.state.refusals["Example Shop"]["cold cherry tart"] == "won't buy it")
check("offers", DGSell.state.appraisals["Example Shop"]["long bronze dagger"] == "36sp")
local sales = Mock.dataLines("sales.jsonl")
check("sales: both, with silver as a number", #sales == 2 and sales[2].silver == 105 and sales[2].paid == "1gp+5sp" and sales[2].keyword == "torch")
check("settings: font, update folder, sort off, delay", DGSell.state.fontSize == 15 and DGSell.state.updateSource == "/Users/someone/updates"
  and DGSell.state.isSorted == false and DGSell.config.gapSeconds == 1.5)

print("-- a reload doesn't convert again")
DGSell.handleCommand("reload")
local _, blocks = string.gsub(Mock.dataText("converted-to-json.txt"), "converted %(the", "")
check("converted only once", blocks == 1, blocks)

print("-- a file DGSell can't read is never saved over")
write("no-sell.json", "{ this is not json")
local mark = #Mock.echoed
DGSell.handleCommand("reload")
check("warns about it", Mock.echoSince(mark):find("Can't read DGSell-data/no-sell.json", 1, true) ~= nil, Mock.echoSince(mark))
DGSell.handleCommand("nosell add rusty iron key")
check("left exactly as it was", Mock.dataText("no-sell.json") == "{ this is not json", Mock.dataText("no-sell.json"))
write("no-sell.json", '{ "items": { "backpack": "default" }, "version": 1 }\n')
DGSell.handleCommand("reload")
DGSell.handleCommand("nosell add rusty iron key")
check("once fixed, saving works again", (Mock.data("no-sell.json").items or {})["rusty iron key"] ~= nil, Mock.dataText("no-sell.json"))
check("no temporary file left behind", not io.open(folder .. "/no-sell.json.tmp"))

print("-- learning rules")
local api = DGSell.keywords
api.confirm("12 silver coins", "dagger", true)
check("never for coins", Mock.keywordRecord("silver coins").keywords == nil)
api.confirm("a vulture winged steel helm", "monocle", true)
check("not a word that isn't in the name", Mock.keywordRecord("vulture winged steel helm").keywords == nil)
api.confirm("a vulture winged steel helm", "gizmo", true, "you typed it")
check("unless you typed it", keywordsOf("vulture winged steel helm") == "gizmo")
api.confirm("a long bronze dagger", "dagger", true, "run")
check("a longer form replaces the short one", keywordsOf("long bronze dagger") == "dagger")
api.reject("a long bronze dagger", "dag")
check("a short form of a keyword that worked can't be refused", refusedFor("long bronze dagger") == "")
check("learned through another package says so", Mock.keywordRecord("short carbide dagger").learned.dagger.from == "keywords.txt"
  and (api.confirm("a jagged quartz rock", "quartz", true) or true) and Mock.keywordRecord("jagged quartz rock").learned.quartz.from == "another package")

print("-- nouns only, the last noun first")
local function guesses(name) return table.concat(DGSell.guessKeywords(name), ", ") end
check("parrying shield: shield, ebony, battle", guesses("A light battle scarred ebony parrying shield") == "shield, ebony, battle", guesses("A light battle scarred ebony parrying shield"))
check("arrows, then the singular", guesses("a quiver of birch arrows") == "arrows, arrow, birch, quiver", guesses("a quiver of birch arrows"))
check("morning star: star, morning, bronze, bone", guesses("a bone handled bronze morning star") == "star, morning, bronze, bone", guesses("a bone handled bronze morning star"))
check("barrel of water: water, barrel", guesses("a large barrel of water") == "water, barrel", guesses("a large barrel of water"))
check("a signet ring is still a ring", guesses("a gold signet ring") == "ring, signet, gold", guesses("a gold signet ring"))
check("double-edged sword: sword, copper", guesses("a double-edged copper short sword") == "sword, copper", guesses("a double-edged copper short sword"))
check("glass isn't made singular", guesses("a glass marble") == "marble, glass", guesses("a glass marble"))
check("nor canvas or tiger's", guesses("a sturdy canvas pouch") == "pouch, canvas" and guesses("a gleaming tiger's eye quartz marble") == "marble, quartz, eye, tiger's",
  guesses("a sturdy canvas pouch") .. " / " .. guesses("a gleaming tiger's eye quartz marble"))
check("throwing dagger: dagger only", guesses("A short simple wooden throwing dagger") == "dagger", guesses("A short simple wooden throwing dagger"))

print("-- the update folder")
DGSell.state.updateSource = nil
check("defaults to DGSell-update in this profile", DGSell.updateFolder() == Mock.home .. "/DGSell-update", DGSell.updateFolder())
check("and it's made for you", io.open(Mock.home .. "/DGSell-update/.") ~= nil or os.rename(Mock.home .. "/DGSell-update", Mock.home .. "/DGSell-update"))

print(string.format("\n%d passed, %d failed", passes, failures))
-- [PSEUDO] END PROGRAM
