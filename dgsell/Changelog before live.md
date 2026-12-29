# DGSell changelog

Newest first. Developers keep older packages locally in `dist/releases/<version>/` (before 0.19.0: `package/_old-<version>/`) (rollback: `README.md`). Dates are build dates. For 0.1.0–0.9.0 they come from each archived package; their notes are only as detailed as the package description of that time.

## 2026-12-29 | Author credit

- The source, tests, build tools and 0.18.2 download now credit Kaydow7. The download keeps the same commands and behavior.

## 0.19.0 — in testing, not released

In `src/` only. The download in `dist/` is still 0.18.2.

- **Item book:** every item DGSell sees gets a record in `keywords.json`, alongside its keywords and weight: `firstSeen`, `lastSeen`, `daysSeen` (one change per item per day), `kind` (from `look at`), and `prices` per shop (first offer ever and the latest, with dates; a new item's first price is always kept). Sources: inventory (carried and worn), bag looks, your own `look at`, pick-ups, `shop appraise`.
- **Learning from your own `look at`:** `l at 2 dagger` → `It looks like a long bronze dagger.` confirms "dagger" for it (source `your look`); the next line `It is a one-handed sharp weapon` (period or not) is saved as its kind.
- **Open all** (`[Open all]` on the new **Bags:** line, `dgsell open all`, or `.open`; `.stopopen` / `[Stop]` / `dgsell stop` stop it): opens and looks in every closed bag you carry, one at a time, through the existing open & look (inventory read first, keyword tries, numbering). Locked bags are **unlocked** (`shop unlock <bag>`, the shop's locksmith, costs silver), then opened and looked in (Kaydow7, 2026-12-20); a bag already known to be locked goes straight to the unlock. Not in dry-run, not with no silver or gold, and after one unlock nobody answers (not a shop) no more unlocks that run. Ends with "Opened N bags (M unlocked first). K still locked: [Unlock] at a shop (costs silver), not unlocked here: <why>." At most 50 bags per run. Fixed: a locked bag that had been shown expanded in the list was skipped without a try (Kaydow7's "Opened 0 bags. 4 are locked"). Plain `dgsell open` still opens the window.
- **Bags you pick up are opened and looked in, hidden** (`You pick up <bag>.`, outside a run): DGSell reads the inventory to number it, then opens and looks, so the list already shows what's inside. Setting: Selling → "Open and look in bags you pick up" (`lookPickups`, on by default). At most 5 waiting.
- **[Unlock] needs no confirmation** (no [Yes]/[No]): it sends `shop unlock <bag>` at once, then opens and looks inside. It still checks money first: with no silver or gold in the last inventory, it says so and sends nothing; with no inventory read yet, it asks for [Refresh]. Dry-run still only says what it would send.
- **Get all** (`[Get all]` on an open bag that's been looked in, `.getall <bag>`, `dgsell getall <bag>`; `2 sack` works): ticks everything in the bag except your no-sell items and starts DGSell's own get run (same numbering, keyword tries and dry-run rule as `[Get]`). A bag never looked in is looked in first.
- **Get coins** (`[Get coins]` on the Bags line, `.getcoin`, `dgsell coins`; `.stopgetcoin`): for each bag (not locked), `get coin from <bag>` until `I don't see any "coin" in there!`. Closed bags are opened and looked in first; a bag looked in with no coins is skipped; at most 50 gets per bag. The inventory is re-read before the next run (money changed).
- **Strip** (`.strip <target>` or `.search <target>`; `.stopsearch`; no `dgsell` version): `strip <target>`, collects each `You find its <item>.`, waits out the game's `[N sec. delay]`, then `get <word>` for each find (silver coins: `coin`), trying the next word on `I see no "<word>" in the room!` (at most 8 tries per item, 100 items). Words that work are learned (source `strip`). Stops on a full inventory or anything it didn't find.
- **Jobs obey the game's delay:** a `[N sec. delay]` that arrives after the reply re-times the waiting step. Taking things into your inventory (Open all, coins, strip) isn't held back by dry-run; selling, haggling, dropping, unlocking and `[Get]`/Get all still are.
- **Dot commands:** `.open .stopopen .getall .stopgetall .getcoin .stopgetcoin .strip .search .stopsearch` (skipped, with a note, while an older package named `containers` is installed).
- **Haggling's 2-gold minimum:** shops only haggle over items worth 2 gold. `That's not worth enough to make up for my time haggling.` is now recognised at once (before: the step waited and timed out); the item is kept and marked "under 2 gold to haggle", and the shop's answer is remembered for this session. A haggle run doesn't send items known to be under 2 gold here (that answer, or this shop's appraisal under 2gp); bags are always tried, since their offer changes with what's inside. An item inside a bag being sold goes back in and is sold with the bag.
- **[Sell them]** after a haggle run lists the items under 2 gold; it ticks only those and asks to sell them at the normal price. Nothing is sold without that click.
- **Haggle results:** `sales.jsonl` now records `haggle` (`won` / `failed`, from "After a(n) (un)successful bargaining session") and `offerSilver` (this shop's appraisal then). The run summary adds "Haggling paid X for N items this shop offered Y for (+Z%)." Results depend on charm; each character's profile keeps its own file.
- **Bag prices** (new `src/game/bagprices.lua`): a bag's appraisal is the bag plus everything in it, so each one is kept in `appraisals.jsonl` with what was inside (`bag: true`, `contents`) and replayed on load. From them DGSell works out the **bag's own price** (empty bag = its offer; every item priced = offer − items) and an **item's price** when it's the only kind unpriced in a bag whose own price is known (offer − bag − the rest, split over copies). Worked-out prices show as `offer ~4sp (from a bag)`; a direct appraisal always wins. Open and closed share one record (closed bags appraise the same).
- **Bag worth in the list:** each bag shows `here 2gp+76sp` (appraised with these contents), `here ~2gp+72sp` (estimate: bag's own price, or a 2sp guess, plus the items' prices) or `here ?`, and a line under it saying where that came from, with **[Appraise bag]** on estimates.
- **2-gold marks:** green **can haggle** at 2 gold or more here; yellow **"14sp short of haggling"** from 1gp+50sp up (not claimed while a bag still has unpriced items). On items and bags.
- **Hidden bag appraisals** (new `src/actions/bagappraise.lua`): after DGSell looks in a bag (Open all, a picked-up bag, [+]) in a known shop (one where a merchant has answered, or with saved offers/refusals), it sends `shop appraise <bag>` hidden and keeps the offer with the contents. One at a time, at most 20 waiting, 6 s each, never during a run; Open all waits for it. Setting: Selling → "Appraise a bag after looking in it at a shop" (`appraiseBags`, on). Bags on your no-sell list (your backpack) are not appraised automatically.
- **Your haggles here:** under the list, this character's haggle results at this shop from `sales.jsonl` ("2 (1 won +10%, 1 failed −10%)"). **[Sell them]** also shows in the window after a haggle run.
- Known limit: the sums assume a bag's offer is exactly bag + items (fits Kaydow7's sack log; not proven yet). When appraisals disagree, the latest one wins.
- **Not-a-bag list** (`not-bags.json`): things that open and close but hold nothing (journals, books) are never treated as bags: no [+], no Open all, no look on pick-up, no bag appraisal; they tick and sell like any item. An entry is a word (any whole word of the name: `journal` covers "open thick leather bound journal") or a full name (just that item). Starts with `journal` and `book`. `dgsell notbag`, `dgsell notbag add <word or full name>`, `dgsell notbag remove <n>`; shown under Settings → Lists and keywords with [View].
- **Fixed: a one-word no-sell entry missed items that had learned a shorter keyword** (Kaydow7: `scythe` didn't cover the oak shafted bronze scythe, learned as `scy`). A one-word entry now also covers any item with that whole word in its name.
- **"Sorry, we don't buy or repair that type of item."** (Kaydow7's log, 2026-12-28) is now a refusal: before, the run waited 8 s and stopped. It is remembered as this shop's refusal, the item is unticked and left in your inventory (not put back in its bag), and the run goes on to the next item.
- **A container's keyword is always its container word** (Kaydow7, 2026-12-29): `box` for "polished gold box", also inside a bag where the game lists it without open/closed. Words: bag, sack, pouch, purse, satchel, sachet, backpack, knapsack, rucksack, pack, carry-all, beltpouch, box, crate, case, casket, chest, trunk, strongbox, footlocker, coffer, toolbox, tacklebox, basket. That word is tried first and is never turned down (a miss means the number was off); other words that worked or that you typed come after it.
- **The word you give with `dgsell keyword <word>` is tried first** (before, the list was rebuilt and your word could come later).
- **No hidden bag appraisal right after Get all, Get coins or an unlock**: those looks are for taking things out. The shop's greeting ("You step forward and speak with the proprietor...") before a hidden appraisal is now hidden too.
- Tests: `tests/test_dgsell_0190.lua` (23 checks), `tests/test_dgsell_0191.lua` (20 checks: get all, coins, strip), `tests/test_dgsell_0192.lua` (15 checks: haggling), `tests/test_dgsell_0193.lua` (26 checks: bag prices), `tests/test_dgsell_0194.lua` (13 checks: not-a-bag list), `tests/test_dgsell_0195.lua` (13 checks: Open all with unlocking), `tests/test_dgsell_0196.lua` (8 checks: the "don't buy or repair" refusal), `tests/test_dgsell_0197.lua` (11 checks: container keywords, no appraisal after an unlock; `test_dgsell_0190.lua` turns the bag appraisal off to test Open all alone); the mock records `cechoLink` in `Mock.links`; the mock has `tempAlias`, `killAlias`, `getPackages` and `Mock.typeCommand`. Two older checks now look for "no keyword learned" instead of "name not in keywords.json" (the item book notes every item).

- **Code split into `src/`, by topic** (18 files, `src/manifest.lua` gives the load order): `core/` (init, json, settings, update), `game/` (names, keywords, lists, inventory, nosell), `actions/` (send, looks, unlock, replies, runs), `ui/` (list, settings), `commands.lua`, `start.lua`. Moved unchanged from DGSell.lua 0.18.2; each file's header says which lines it came from.
- **Shared helpers** used by more than one file live on a private table, `P = DGSell._p` (92 of them, such as `P.say`, `P.confirmKeyword`, `P.render…`). Helpers used in one file stay `local`. `P` is fresh on every load, as the old file's locals were.
- **No package while developing:** `dev/loader.lua` (one `dofile` line in a Mudlet script item) loads `src/` directly, adds the `dgsell` alias, and refuses if the DGSell package is installed too. `dgdev reload` re-reads the files.
- **Build:** `tools/build.py` checks `src/` (missing or unlisted files); `--release` writes `dist/DGSell.mpackage` with one Mudlet script item per source file, plus `dist/DGSell-version.txt`, and keeps the previous release in `dist/releases/<version>/`. It won't overwrite a released version without `--force`. Replaces `tools/build_dgsell.py`.
- **Tests:** `tests/run.sh` loads `src/` through the manifest, each file as its own chunk like Mudlet does, so a helper missing from `P` shows up as a failure. Same results as 0.18.2's single file. The stale 0.7.0 test moved to `tests/old/`.

## 0.18.2 — 2026-12-09

- **Back to 0.18.0's layout:** 0.18.1's single settings screen is withdrawn (to be mocked up first). The menu bar, the two settings pages and the [Settings] sub-menu are as in 0.18.0.
- **Kept from 0.18.1:** grey buttons use `<dim_grey>` printed as text ([Help], [Close], [Condense all]).
- Tests: `tests/test_dgsell_0180.lua` (0.18.0's, plus a check that no RGB colour codes are drawn).

## 0.18.1 — 2026-12-09 (withdrawn in 0.18.2)

- **Lists and keywords is back on the settings screen**, with the other panels. No sub-menu: **[Settings]** no longer opens [Options] / [Lists and keywords]. `dgsell lists` now opens the settings screen.
- **Menu bar only on the settings screen:** **[<- Back to list]** (moved from the Options panel, renamed from [< Back to list]), **[Settings]** (lit), **[Help]**, **[Close]**. The list itself has no menu bar; **[Options]** on its top line opens the settings.
- **[Help]** works on the settings screen; the help panel has no [Close] of its own (use **[Close]** on the menu bar).
- **Fixed:** grey buttons printed `<90,90,90>` as text (`cecho` only takes colour names). They use `<dim_grey>`: [Close], [Condense all].
- Tests: `tests/test_dgsell_0180.lua` updated (one page, menu bar, no RGB colour codes).

## 0.18.0 — 2026-12-09

- **Menu bar** on the list and the settings screen: **[Settings]** (opens **[Options]** / **[Lists and keywords]**), **[Help]**, **[Close]**. Designed on the canvas first (boards "Menu bar", "No-sell screen").
- **Settings pages:** the options screen has two pages. **Options** keeps Selling, List, Main window, Debug, Updates; **Lists and keywords** (`dgsell lists`) gets the learn-from-gets switch, the no-sell list on screen with **[Remove]**, refusals, offers and keywords. The current page and **[Settings]** are lit. **[Save]** covers both.
- **[Help] / [Close]:** help panel on Lists and keywords (the appraise check, the commands). Grey on the other screens for now.
- **No-sell entries take a keyword first, then an optional full name.** `war = heavy iron war axe` covers only that item and saves `war` as its keyword (`learned.from = "you typed it"`), so the existing appraise check runs before another `war` item is sold. `war` alone covers every item that answers to it. Checks: one word; it must start a word of the name; duplicates refused.
- **[Add]** opens two `Geyser.CommandLine` input boxes (Mudlet 4.10+); Enter in a box shows what the entry covers and which carried items still sell. Older Mudlet: **[Add]** puts `dgsell nosell add ` on the command line.
- `dgsell nosell add <kw> [= <name>]`; the old full-name form still works. `no-sell.json` gains `"keywords"` (the file version stays 1; older DGSell ignores it).
- Look is not used for checks: `look` counts floor and worn gear, so its numbers can differ from `sell`'s.
- **[Font Size: N]** without the "v".
- Tests: `tests/test_dgsell_0180.lua`; `test_dgsell_0150.lua` checks the Debug panel title (Lists and keywords moved to its own page).

## 0.17.0 — 2026-12-08

- **Copies setting** in [Options] (List panel) and `dgsell condense on|off`: Normal or Condense; Condense all shown greyed (to be designed). Saved as `condense` in `settings.json`.
- **Condense:** "name xN" (x1 for singles) in the main list and inside each bag; each bag counts its own items; bags never merged. One tick box per line ticks every sellable copy (`[~]` = some ticked); results counted on the line.
- **Prices:** offer per row, `x N = total` for copies; a total for the ticked items; a total for everything sellable at this shop (with how many aren't appraised yet); `(best … at <shop>)` in yellow when another shop has offered more.
- **Weights:** `keywords.json` records `weight` (one of each item, from every inventory; not bags or coins); items inside bags show it when known.
- Selling unchanged: condensed lines tick the real items; runs handle each copy as before.
- Tests: `tests/test_dgsell_0170.lua`.

## 0.16.0 — 2026-12-08

- **JSON data files:** `keywords.json`, `no-sell.json`, `shop-refusals.json`, `settings.json`; `sales.jsonl` and `appraisals.jsonl` (one JSON object per line, so a sale never rewrites the history). Written with sorted keys and indents; read with Mudlet's `yajl`.
- **One-time conversion** from the `.txt` files (each only when its new file isn't there yet). The `.txt` files are kept as a backup; every change is listed in `DGSell-data/converted-to-json.txt`.
- **Safe saving:** temporary file, then replace (also on Windows). A file that won't read is reported, left as it is, and never saved over.
- **Keyword records** say where each keyword came from (`your get`, `bag look`, `run`, `you typed it`, `another package`, `keywords.txt`) and when.
- **Learning rules:** no keywords for coins; a word must start one of the item's words (unless you typed it); the longest accepted form of a word is kept (`dag` → `dagger`); a shortened form of a keyword the game took can't be refused.
- **Guessing:** only the nouns of the name, from the last one backwards, with the singular after a plural; then DGSell asks you. The "word before 'of'" rule is gone.
- **Update folder** defaults to `DGSell-update` in the player's own profile; the built-in Mac and Parallels paths are gone (a saved folder still wins).
- `DGSell.keywords.confirm` takes an optional `source`.
- Tests: `tests/test_dgsell_0160.lua`; other tests read the JSON files now, and expect DGSell to ask where it used to guess a describing word ("parrying"). The test mock's JSON reader now fails on broken JSON like `yajl` does.

## 0.15.1 — 2026-12-07

- **Fixed:** switching to a character with no money kept showing the last character's silver and gold. An inventory with no `You have … pieces` line now clears the money shown.
- Tests: `tests/test_dgsell_money.lua` (two inventories, with and without money).

## 0.15.0 — 2026-12-07

- **Options screen** ([Options] on the top line, or `dgsell options`): Geyser panels over the list (black, white text, white borders) for Selling, List, Main window, Lists and keywords, Debug and Updates. Changes are a draft until [Save] / [Save & exit]; leaving with unsaved changes asks [Save & exit] [Discard] [Keep editing]. Live mode switches at once after [Yes].
- **New setting:** learn keywords from your own gets (`learnGets`, on by default).
- **No-sell items always first** (main list and inside bags, sort on or off), grey, showing only their weight and "(no sell)".
- **[Unlock] for locked bags:** "It's locked." on open & look → [Unlock] → [Yes] → `shop unlock <bag>` (live mode only) → on the locksmith's line, open and look inside. Gives up after 14 seconds with no answer. `dgsell stop` cancels it.
- Tests: `tests/test_dgsell_0150.lua`; the test mock now has Geyser panels.

## 0.14.0 — 2026-12-07

- **Your own gets build the keyword list.** A `get` you (or another package) send outside a DGSell run teaches the keyword from the game's reply and saves it in `keywords.txt`:
  - `get mouse` / `get 2 mouse` → `You pick up a dead grey mouse.`
  - `get dagger from chest` → `You remove the short carbide dagger from your open handmade steelwood chest.`
  - Skipped: `get all`, multi-word targets, coins, and a word that doesn't start one of the item's words. Gets with no reply in 15 seconds are forgotten; your own misses never turn a word down.
- **Two-line top bar.** Line 1: mode, [Refresh] [All] [None], and a yellow [Update to x] only when an update is waiting (the plain [Update] button is gone; `dgsell update check` still looks). Line 2: [Sort], [Drop N] (grey [Drop] until something is ticked; moved here from the action line) and [Font Size: N v] (was [Size N v]).
- **Removed** the one-time import of `learned-keywords.txt` from 0.6.0 and older.
- Tests: `tests/test_dgsell_pickup.lua`.

## 0.13.2 — 2026-12-06

- Sorting puts backpacks first, then the other bags, then everything else, each A–Z (main list and inside bags).
- A bag on your no-sell list (the backpack, by default) is drawn grey like every other no-sell item; its name still opens it.

## 0.13.1 — 2026-12-06

- **Fixed:** with two look-alikes in one run (two short carbide daggers), DGSell asked for the keyword, sold the first with your word, then asked again for the second. Each item now re-reads its keywords when its turn starts.
- Tests: `tests/test_dgsell_askonce.lua`.

## 0.13.0 — 2026-12-06

- The window lists bags first, then everything A–Z, in the carried list and inside each bag. Drawing only: numbering (`2 dagger`), ticks, buttons and the run order still follow the game's order.
- [Sort: bags, A-Z] / [Sort: game order] button and `dgsell sort on|off`, saved in `settings.txt` (on by default).
- Tests: `tests/test_dgsell_sort.lua`.

## 0.12.0 — 2026-12-04

- When no guess works for an item, DGSell asks you: `dgsell keyword <word>` tries your word next (saved once it works); [Skip] gives up on that item. At most two questions per item per run or look.

## 0.11.0 — 2026-12-04

- Selling a bag empties it first, one item at a time: sellable things are sold, things this shop won't buy stay in and go with the bag, coins / no-sell items / inner bags are kept. No free space, or things that wouldn't come out, ask "Sell it anyway?" with [Yes] / [No].

## 0.10.0 — 2026-12-04

- Bags sellable by default (`dgsell bags on|off`).
- DGSell's own inventory / look / open are hidden with their output (`dgsell gag`).
- Debug to screen and/or `DGSell-data/debug.log`; `dgsell quiet`; `dgsell delay`.
- Runs re-read an old or out-of-date inventory by themselves; money shown under the weight line.

## 0.9.5 — 2026-12-04

- Buttons come first on their line (the window doesn't wrap): [Yes]/[No] with any warning below, [Stop] during a run, a bag's [Get N] right after its [+].

## 0.9.4 — 2026-12-04

- Moving things yourself (put, remove, drop, pick up) marks the list out of date: selling waits for [Refresh], and a bag look reads the inventory again first (also when the list is over a minute old).

## 0.9.3 — 2026-12-04

- Looking in a bag learns its keyword like a sale does: a numbered miss checks the plain word, and the bag the game names teaches which items answer to it.

## 0.9.2 — 2026-12-04

- Bag lists stay current: any "Inside X you see …" (yours or another package's) updates bag X, "You remove" / "You place" outside a run update it too, and expanding a bag always looks again.

## 0.9.1 — 2026-12-04

- `DGSell.keywords` shares the keyword list with other packages (containers: .getall, .strip, .open, .getcoin), so DGSell stays the only writer of `keywords.txt`.

## 0.9.0 — 2026-12-03

- No change recorded in the package description (details not kept).

## 0.8.0 — 2026-12-03

- Standalone keyword learning: guesses keywords, checks look-alikes with `shop appraise`, and learns its own keyword list.

## 0.7.0 — 2026-12-03

- Standalone: keeps its own keyword list and sales log; no longer uses getDB's keywords.

## 0.6.0 — 2026-12-03

- Learned keywords kept in `learned-keywords.txt` (folded into `keywords.txt` by later versions until 0.14.0).

## 0.5.0 — 2026-12-03

- [Drop] drops ticked items; [Appraise] records each shop's offer.

## 0.4.0 — 2026-12-02

- [Get] takes ticked items out of a bag without selling.

## 0.3.0 — 2026-12-01

- Items inside your bags can be ticked and sold; unsold bag items are put back.

## 0.2.0 — 2026-12-01

- Uses getDB keywords when installed.

## 0.1.0 — 2026-12-01

- First version: tick items in a window, confirm, and sell or haggle one at a time. Dry-run every session until `dgsell live on`.
