# DGSell — bulk selling for Mudlet (Dragon's Gate)

**[Download DGSell.mpackage](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/dgsell/dist/DGSell.mpackage)** · [Version file](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/dgsell/dist/DGSell-version.txt) · [Update guide](docs/howToUpdate.md)

Install the package in Mudlet’s **Package Manager**, then enter `dgsell` to open the window. Check `dgsell status` before selling. Every session begins in **dry-run**. Use `dgsell stop` to cancel a run.

**Author** Kaydow7 · **Download** 0.18.2 · [Changelog](Changelog%20before%20live.md)

The source in `src/` is 0.19.0 and is still in testing. Use the download above for regular play.

**Standalone:** DGSell starts with an empty keyword list, guesses, checks and learns on its own. It never reads getDB. Out of the box, the only exclusion is `backpack`. It contains no Merlin content. Every game line it recognises comes from Kaydow7's own logs.

## What it does

1. **Reads your inventory:** `Items equipped:` → `Items carried:` → rows with `[n lbs]` → `Your inventory totals`. Equipped rows are only used for counting. Carried rows go in a docked window.
2. **Bags have a `[+]`.** Clicking it (or the bag's name) sends `l in <bag>` and lists what's inside, indented.
   - **Bag lists stay current (0.9.2):** every time you expand a bag it looks again, so the list matches the game, and ticks on items still there are kept. Any `Inside <bag> you see …` line also updates that bag, including one you typed yourself (`l in back`) or one another package sent. Outside a run, `You remove …` takes that item off the list, and `You place …` marks the bag "contents changed; click [+] to look again", since where the game puts it changes the numbering. If you carry two bags with the same name, DGSell can't tell which one a line is about, so it only updates them when you click [+].
   - **Looking learns keywords too (0.9.3):** if `l in 2 bag` finds nothing, DGSell tries plain `l in bag`. The reply names the bag that word picked, so DGSell learns from it the same way the `shop appraise` check does, and moves to the next keyword (for example `buckskin`) when this bag doesn't answer. It takes at most 4 keywords and 8 looks. What it learns fixes the numbering for selling, getting and the containers package too.
   - **Moving things yourself (0.9.4):** `You place … within your …`, `You remove … from your …`, `You drop …` and `You pick up …` outside a DGSell run mark your inventory list out of date, because numbers like `2 bag` depend on what you carry. Since 0.10.0 the next Sell, Haggle, Get, Drop or Appraise run re-reads the inventory by itself first (your ticks are kept). A bag's [+] reads the inventory again first whenever the list is out of date or more than a minute old, so it never looks for, or learns from, a bag you've put away.
   - **Closed bags:** you get **[open & look]**, which sends `open` then `l in`, and only when you click it.
   - **Can't be ticked:** your no-sell items. Items this shop refused can be ticked for Get but aren't sold.
3. **Tick carried items and/or items inside bags,** then **Sell N** / **Haggle N** → **Yes**. Buttons always come first on their line, because the window doesn't wrap long lines: [Yes] [No] before the question (with any warning, such as too few free slots, on the line below), [Stop] during a run, and a bag's [Get N] right after its [+].
   - **[Get N]** (top bar = every bag; next to a bag = that bag only) takes ticked items out without selling. Coins and bags inside bags can be ticked for Get; selling skips them.
   - **[Appraise N]** sends `shop appraise <item>` for each ticked item. Bag items are taken out first and put back after. The reply `The merchant examines your <item> and makes an initial offer of <amount>.` is saved to `DGSell-data/appraisals.jsonl` (one JSON object per line: date, shop, item, and the offer exactly as the merchant said it). The latest offer at this shop is shown next to the item, and `dgsell offers` lists them. Refusals are recorded like a sale refusal.
   - **[Drop N]** (second line of the top bar) sends `drop <item>` (bag items are taken out first) and waits for `You drop <item>.`. If that names a different item, the run stops. The confirmation says the items will be left on the ground.
   - **Carry summary at the bottom of the window:**
     - `Carrying N of 30 items (S spaces left)`, where N = equipped + carried items, not what's inside bags.
     - `Weight: Current X of Max Y lbs`, taken live from GMCP `Char.Vitals` (`carry`, `carry_max`). Until GMCP sends them, it shows the inventory total and "max not known yet".
     - Both lines are **green** with plenty left, **yellow** when 50% or less is left, and **red** at 25% or less (for items: 15 and 7 spaces).
   - **Space alert:** at 4 spaces or fewer, the main window prints `[Inventory] ALERT *** N SPACES LEFT ***` in red. It prints once per new count, not on every redraw. Get also warns before a run when there aren't enough free spaces.
   - Items a shop refused can be ticked for Drop/Appraise/Get but are skipped by Sell. Your own no-sell items can't be ticked at all.
   - **[Font Size: N]** opens a row of text sizes, from the size the window starts at up to 20. The window uses Bitstream Vera Sans Mono, and the size is remembered in `DGSell-data/settings.json` (or type `dgsell size <n>`).
4. **The run:**
   - Carried items are sold from the bottom of the list up.
   - Bag items go one at a time:
     1. `get <item> from <bag>`
     2. re-read `inventory`
     3. sell
     4. if it didn't sell, `put <item> in <bag>`
5. **Numbering follows the game's keywords.** `2 dagger` is the 2nd item whose keyword is dagger, counting equipped items first. A *parrying dagger* (keyword `parrying`) and a *close-faced helm* (keyword `close-faced`) are not counted as dagger/helm.
   - **Items in `keywords.json`:** only their keywords count, and only those are tried.
   - **Everything else:** the item's last noun (or a `rule`), unless the game has turned that word down for this item.
6. **Replies:**

| Game line | Result |
|---|---|
| `… the merchant hands you <amount> for <item>.` | sold, but only if `<item>` is the one meant. If not, **the run stops**. |
| `You remove <item> from your <bag>.` / `You place <item> within your <bag>.` | taken out / put back (item checked the same way) |
| `Sorry, not interested.  We don't buy that kind of thing used.` | this **shop** won't buy it: saved to the shop's refusal list, and put back if it came from a bag |
| `That's not worth anything to me. …` | same as above |
| `After an unsuccessful bargaining session, …` (no payment) | kept, or put back |
| `I don't see what you are referring to.` / `I don't see any "x" in there!` | next keyword (at most 3), then skip |
| `It's closed!` | skip that item |
| `No room in your inventory for that!` | run stops |
| `… You need to unready that item so I can look at it.` | skipped |
| `[N sec. delay]` | waits N + 0.3 s |
| nothing recognised for 8 s | **run stops** |

**New in 0.18.2:** the 0.18.0 layout again; grey buttons use `<dim_grey>`. (0.18.1's single settings screen was withdrawn.)

**New in 0.18.0: a menu bar, and no-sell entries with a keyword**

- **Menu bar** at the top of every screen: **[Settings]** opens **[Options]** and **[Lists and keywords]** under it, then **[Help]** and **[Close]**.
  - **[Options]** (or `dgsell options`): Selling, List, Main window, Debug and Updates, as before.
  - **[Lists and keywords]** (or `dgsell lists`): its own page now, with the no-sell list on screen (a **[Remove]** on each row), shop refusals, offers and keywords. The page you're on is lit, and so is **[Settings]**.
  - **[Help]** opens help on the Lists and keywords page (how the appraise check works, and the commands); **[Close]** closes it. On the other screens they're grey for now.
  - **[Save]** covers both pages; no-sell entries are saved the moment you add or remove them.
- **No-sell entries: keyword first, then the full name if you want only one item.**
  - `war = heavy iron war axe` keeps only the war axe. `war` is saved as the axe's keyword (in `keywords.json`, "you typed it"), so before another item is sold as `war`, DGSell runs `shop appraise N war` and checks the name the merchant gives. `look` isn't used: it counts the floor and worn gear, so its numbers can differ from `sell`'s.
  - `war` alone keeps every item that answers to "war" (like `backpack`).
  - **[Add]** opens two input boxes (Mudlet 4.10+): **Keyword** and **Full name (optional)**. Press Enter in a box to see what the entry will cover and which carried items still sell; **[Add]** saves it. A keyword that doesn't start any word of the name is refused. Before Mudlet 4.10, **[Add]** types `dgsell nosell add ` for you.
  - Typing: `dgsell nosell add war` or `dgsell nosell add war = heavy iron war axe`. An old-style full name with no `=` still works.
- **[Font Size: N]** lost its "v".

**New in 0.17.0: condensed copies, prices with totals**

- **Copies** (in **[Options]** → List, or `dgsell condense on|off`):
  - **Normal:** every copy on its own line, as before.
  - **Condense:** copies on one line with the count on the item: `A long bronze dagger x3`, and `x1` for a single item. Inside each bag too, where each bag counts its own items (`a long bronze dagger x3` in the coffer is apart from the ones you carry). Bags are never merged. Ticking a line ticks every copy that can be sold; `[~]` means some are ticked. After a run the line counts the results: `x2 sold 44sp, x1 won't buy`.
  - **Condense all** (one count per item wherever it is) is shown but greyed until it's designed.
- **Selling is unchanged:** a condensed line ticks the real items, and the run takes each one out of its bag and sells it on its own, as before.
- **Prices:** every row shows this shop's offer; copies show `offer 36sp x3 = 1gp+8sp`. A total for the ticked items sits next to [Sell]/[Haggle], and the bottom shows what everything sellable here would fetch (and how many items haven't been appraised). In yellow, `(best 52sp at <shop>)` when another shop has offered more.
- **Weights inside bags:** `keywords.json` keeps the weight of one of each item from every inventory DGSell reads, so the same item inside a bag shows its weight (blank when DGSell hasn't seen it outside a bag).

**New in 0.16.0: JSON data files, cleaner keywords, nouns-only guessing**

- **JSON:** `keywords.json`, `no-sell.json`, `shop-refusals.json`, `settings.json`, and `sales.jsonl` / `appraisals.jsonl` (one entry per line). Converted once from your `.txt` files, which are kept as a backup; what changed is listed in `DGSell-data/converted-to-json.txt`. Saves can't leave half a file, and a file that won't read is never saved over.
- **Where each keyword came from:** every keyword records its source and date, so a wrong one can be traced.
- **Cleaner learning:** no keywords for coins; a word must start one of the item's words (unless you typed it); shortened forms are one keyword (`dag, dagger` → `dagger`); a shortened form of a keyword the game took can't be refused. The conversion applies the same rules to your list, and clears a refusal your sales history contradicts.
- **Guessing:** only nouns, from the last one backwards; plural → singular; then DGSell asks you.
- **Update folder:** defaults to `DGSell-update` in your profile (your saved folder still wins).

**New in 0.15.1: money follows the character**

- **Fixed:** after switching to a character with no money, the window still showed the last character's silver and gold. An inventory with no `You have … pieces` line now clears the money shown.

**New in 0.15.0: an options screen, no-sell items on top, and unlocking at a shop**

- **Options screen:** **[Options]** on the top line (or `dgsell options`) opens panels over the list: Options, Selling, List, Main window, Lists and keywords, Debug, Updates and Save. Black background, white text, white borders (real Geyser panels; they scroll when the window is short, on Mudlet 4.13+).
  - **Saving:** changes are a draft until **[Save]** or **[Save & exit]**. **[Exit]** or **[< Back to list]** with unsaved changes asks: **[Save & exit] [Discard] [Keep editing]**.
  - **Live mode** isn't part of Save: **[LIVE]** asks **[Yes] [No]** and switches at once; **[DRY-RUN]** switches back at once.
  - **New setting:** "Learn keywords from your own gets" (on by default; `learnGets` in `settings.json`).
  - **Lists:** **[View]** prints the no-sell list, refusals, offers or keywords in the main window; **[Add]** and **[Change]** put `dgsell nosell add ` / `dgsell update from ` on your command line to finish typing.
- **No-sell items on top:** in the main list and inside bags, sort on or off. Grey, with only their weight and "(no sell)" (the reason is in `dgsell nosell`). With sorting on, the backpack comes first among them.
- **Unlocking:** when open & look finds a bag locked (`It's locked.`), the bag shows **[Unlock] (locked)**. Clicking asks **[Yes] [No]**, then sends `shop unlock <bag>`. The locksmith's line (`The locksmith accepts your 3sp, ... unlocks the closed ... with a small 'click' sound.`) clears the lock, notes the cost, and DGSell opens and looks inside. Live mode only; in dry-run it says what it would send. Only works at a shop: with no answer in 14 seconds it gives up and says so.

**New in 0.14.0: your own gets build the keyword list, and a two-line top bar**

- **Learning from your own gets:** when you (or another package) send `get mouse`, `get 2 mouse` or `get dagger from chest` outside a DGSell run, the game's reply teaches DGSell which word the item answers to, and it's saved in `keywords.txt`:
  - `You pick up a dead grey mouse.` (off the ground)
  - `You remove the short carbide dagger from your open handmade steelwood chest.` (out of a bag)
- **What it skips:** `get all`, targets of more than one word, coins, and a word that doesn't start one of the item's words. A get with no reply within 15 seconds is forgotten, so a miss is never matched to a later item. Your own failed gets never turn a word down.
- **Top bar, line 1:** mode, **[Refresh] [All] [None]**, and **[Update to x]** in yellow only when an update is waiting (`dgsell update check` looks again).
- **Top bar, line 2:** **[Sort: …]**, **[Drop N]** (grey **[Drop]** until something is ticked) and **[Font Size: N v]**.
- **Removed:** the one-time import of `learned-keywords.txt` from 0.6.0 and older.

**New in 0.13.2: backpack first, no-sell bags greyed out**

- **Backpack first:** with sorting on, backpacks come first, then the other bags, then everything else, each group A–Z (in the main list and inside bags).
- **Grey no-sell bags:** a bag on your no-sell list (your backpack, by default) is drawn grey like every other no-sell item. Clicking its name still opens it.

**New in 0.13.1: one keyword answer covers look-alikes**

- **The bug:** with two of the same item in one run (two short carbide daggers), DGSell asked for the keyword, sold the first with your word, then asked again for the second. Your word was saved in `keywords.txt`, but each item's list of words to try was made when you clicked Sell, before you answered.
- **The fix:** each item re-reads its keywords when its turn starts, so a word you gave (or one learned from an earlier sale or check in the same run) is used straight away.

**New in 0.13.0: bags first, then A–Z**

- **The order:** the window lists bags at the top, then everything else A–Z. Inside an opened bag it's the same: bags first, then A–Z. "a/an/the" and "open/closed" are ignored, and look-alikes (two daggers) stay in the game's order.
- **Only the drawing changes:** each row keeps its real place in the game's order, so numbering (`2 dagger`, `2 sack`), ticks, `[+]`, `[Get N]` and the run order (carried items sold from the bottom of the game's list up) are exactly as before.
- **On and off:** the **[Sort: bags, A-Z]** / **[Sort: game order]** button in the top bar, or `dgsell sort on|off` (`dgsell sort` shows the setting). On by default, saved in `DGSell-data/settings.json`.

**New in 0.12.0: it asks you when it can't work out a keyword**

When none of DGSell's guesses work for an item, it pauses and asks:

> I can't work out the keyword for the rusty brass widget (…). Type **dgsell keyword <word>** or **[Skip]**

- **When it asks:** while selling (all guesses turned down, or a check couldn't tell which item a word picks), taking something out of a bag, or looking inside a bag.
- **What happens to your word:** `dgsell keyword gizmo` (or `dgsell kw gizmo`) tries it next. It doesn't have to be a word of the item's name, and the usual look-alike check still applies. When it works it is saved in `keywords.txt`; when the game turns it down, that's remembered too.
- **How often it asks:** at most twice per item per run (or per look), then the item is skipped. **[Skip]** / `dgsell skip` skips it at once, and `dgsell stop` ends the run.
- **What waits:** the run waits while the question is open, and nothing else is sent. Dry-run never asks; it notes "would ask you for a keyword".

**New in 0.11.0: selling a bag empties it first**

Tick a bag and click Sell or Haggle. DGSell looks inside it first (hidden, and fresh, opening it if it's closed), then handles what's inside **one item at a time**, so only one free space is ever needed:

| Inside the bag | What happens |
|---|---|
| Something this shop is known not to buy (refused it, or said it's worthless) | **Stays in.** It's sold with the bag. |
| Coins | Taken out to your purse (they don't use a space) |
| Your no-sell items, bags inside the bag | Taken out and **kept** |
| Anything else | Taken out, then sold. If the shop refuses it now, it goes **back in** and is sold with the bag. If it doesn't sell for another reason, it's kept. |

- **No free space before taking something out:** the run pauses with "There is no room to sell the items in the <bag>. Sell it anyway?" and [Yes] / [No], in the window and the main window, or `dgsell yes` / `dgsell no`. Yes sells the bag with what's still in it; No keeps the bag.
- **Something that wouldn't come out:** you get "N things couldn't be taken out of the <bag>. Sell it anyway?" before the bag is sold.
- **Last step:** DGSell re-reads the inventory and sells the bag itself.

**New in 0.10.0**
- **Bags:** they can be ticked and sold by default. The backpack stays protected by the no-sell list. Each bag row says whether you looked inside ("not looked inside" / "N inside" / "empty"). The confirmation warns under the question when a ticked bag isn't known to be empty, because it is sold as it is. `dgsell bags off` turns this off.
- **Hidden inventory and look:** the `inventory`, `l in …` and `open …` commands DGSell sends itself are not echoed, and the game's answer to them is deleted from the main window. That covers the inventory listing (from the blank line before it to "Your inventory totals") and each look/open reply, including the extra looks 0.9.3 uses to learn keywords. What you type yourself is never hidden. `dgsell gag off` shows everything.
- **Money:** "You have N silver pieces and N gold piece(s)." and the net-worth line from the inventory are shown under the weight line.
- **No more "click Refresh":**
  - opening the window reads the inventory by itself;
  - a run re-reads it first when it's out of date (you moved something) or older than 15 seconds;
  - a safety stop, or a look that names a bag not on the list, re-reads it too.
- **Debug and quiet:**
  - `dgsell debug on` records what's sent, what each reply meant and what was learned.
  - `dgsell debug echo on|off` shows or hides those lines on screen.
  - `dgsell debug file on|off` also writes them, plus DGSell's normal messages, to `DGSell-data/debug.log` with timestamps.
  - `dgsell quiet on` hides DGSell's normal messages; the red space alert still shows.
- **Delay:** `dgsell delay <seconds>` sets the pause between commands (0.3–10 s, default 1). A `[N sec. delay]` from the game is always obeyed (N + 0.3 s).
- **Update folder:** `dgsell update from` accepts a quoted path, or a path to `DGSell.mpackage` / `DGSell-version.txt`, and keeps just the folder.
- All of these switches are saved in `DGSell-data/settings.json`.

**Safety:** every session starts in **dry-run**. It may still send `inventory`, `l in`, and `open` when you click **[open & look]**, but it never gets, sells or puts. Selling needs `dgsell live on` plus **Yes** for each batch. **[Stop]** / `dgsell stop` cancels the rest.

## Lists — `<Mudlet home>/DGSell-data/` (kept across upgrades)

| File | Contents | Commands |
|---|---|---|
| `no-sell.json` | your own never-sell list: `"items": { "<name or keyword>": "<reason>" }`, and `"keywords": { "<name>": "<keyword>" }` for entries added with a keyword (0.18.0). A keyword alone (`backpack`) covers every item that answers to it; a name covers only that item. These items are never taken out of bags either. | **[Settings]** → **[Lists and keywords]**, `dgsell nosell`, `nosell add <kw> [= <name>]`, `nosell remove <n>` |
| `shop-refusals.json` | `"shops": { "<shop>": { "<item>": "<what it said>" } }`. An item is greyed only in the shop that refused it. The shop is the GMCP room name, else the last `[Room Title]` seen. | `dgsell refused`, `refused remove <n>` |
| `keywords.json` | **DGSell's keyword database**, one record per item: `"keywords"` (words the game took, first used first), `"turnedDown"` (words it refused), `"learned"` (where each keyword came from: `your get`, `bag look`, `run`, `you typed it`, `another package` or `keywords.txt`, and the date), and `"weight"` (lbs of one, from the last inventory that listed it; not bags or coins). Plus `"rules"` (every name ending that way). The game takes any shortened form of a keyword (`dag` for dagger), so one form is kept per word: the longest the game accepted. Bags are stored without open/closed. A plain (unnumbered) "I don't see…" marks a word turned down; a numbered miss like `2 helm` proves nothing, so it isn't recorded. | `dgsell keywords`, `dgsell reload` |
| `sales.jsonl` | every sale, one JSON object per line: `date`, `shop`, `item`, `paid`, `silver` (1 gold = 100 silver), `mode`, `keyword` | — |
| `appraisals.jsonl` | every offer, one per line: `date`, `shop`, `item`, `offer` | `dgsell offers` |
| `settings.json` | the switches, delay, font size and update folder | `dgsell options` |
| `sell-patterns.txt` | optional extra reply lines: `sold:` / `refuse:` / `missing:` / `stop:` + Lua pattern | `dgsell reload` |

**Safe saving:** each save writes a temporary file and then puts it in place, so a crash can't leave half a file. If a file won't read (broken JSON), DGSell says so, leaves it exactly as it is and never saves over it; fix or remove it, then `dgsell reload`.

**From 0.15.1 and older:** the first time 0.16.0 starts, it converts each `.txt` file to its `.json` / `.jsonl` file (only when the new file isn't there yet) and leaves the `.txt` files as a backup. It cleans the keywords on the way and lists every change in `DGSell-data/converted-to-json.txt`.

## Project layout

```
src/            the code, one file per topic, loaded in the order of src/manifest.lua
  core/         init (namespace, defaults), json, settings and data files, update
  game/         item names, keywords, no-sell and shop lists, inventory, no-sell entries
  actions/      sending, bag looks, unlocking, game replies, runs (sell, haggle, get, drop, appraise)
  ui/           the item list window, the settings screen
  commands.lua  the dgsell command        start.lua  start-up (runs last)
dev/loader.lua  runs src/ in Mudlet with no package installed (type dgdev reload after a change)
tests/          replay tests: tests/run.sh
tools/build.py  checks src/; --release builds dist/DGSell.mpackage
dist/           the released package and version file; older builds stay in the local release archive
docs/           howToUpdate.md (how dgsell update works)
```

Nothing is packaged while you work: the dev loader reads `src/` directly. A package only exists after `python3 tools/build.py --release`.

The download is v0.18.2. The source in `src/` is 0.19.0, which is still being tested and adds commands this guide doesn't cover yet; see [Changelog before live.md](Changelog%20before%20live.md). Run `LUA=lua bash tests/run.sh` from the `dgsell/` folder with Lua 5.3 or newer to test the source offline.

## Install / upgrade

Package Manager → uninstall `DGSell` → install `dist/DGSell.mpackage` (Mudlet 4.11+). Then `dgsell status` shows the version.

0.2.0 put a shop refusal (bread) on the personal no-sell list. Check `dgsell nosell` and remove it if you'd rather it went by shop.

## Shared keywords (0.9.1)

Other packages can use DGSell's keyword list through `DGSell.keywords` (API version 1), so there is one keyword database:

| Function | Does |
|---|---|
| `candidates(name)` | keywords to try for an item, best first |
| `answersTo(name, token)` | whether the game counts this item for `token` (for "2 dagger" numbering) |
| `isRejected(name, token)` | whether the game turned `token` down for this item |
| `confirm(name, token, isForced, source)` | the game took `token` for this item (`source` is saved with it; without one it says `another package`) |
| `reject(name, token)` | a plain `token` found nothing for this item |
| `isNoSell(name)` | the item is on your no-sell list |
| `isBusy()` | a DGSell run is going |

DGSell stays the only writer of `keywords.json`. Other packages learn through `confirm`/`reject`, so a later DGSell save never overwrites what they learned. The containers package (1.1.0+: `.getall`, `.strip`/`.search`, `.open`, `.getcoin`) uses it.

## How keywords are guessed (no database needed)

1. **Known items** (in `keywords.json`) use what's there.
2. **Everything else gets guesses: the nouns of the name, from the last one backwards** (0.16.0).
   - *bone handled bronze morning star* → `star`, `morning`, `bronze`, `bone`
   - *large barrel of water* → `water`, `barrel`
   - after a plural, its singular: *quiver of birch arrows* → `arrows`, `arrow`, `birch`, `quiver`
   - **Skipped as describing words:** colours, size and weight, age and condition (*small, large, light, heavy, old, dirty, rusty, wooden*…), words ending in `-ed` / `-ly` / `-ing` (*handled, finely, throwing*), and hyphenated ones (*double-edged*). A few nouns with those endings are kept (*ring, earring, morning, string, reed*…).
   - **When the nouns run out, DGSell asks you** (`dgsell keyword <word>`). An item whose keyword is a describing word (*parrying* dagger, *frying* pan) is asked about once; your word is saved and used from then on.
3. **A guess no other item you carry could answer to** is used straight away. The worst case is "I don't see…", which marks that word as turned down and moves to the next guess (at most 4).
4. **A guess another item could also answer to** (two daggers, or a helm you wear) is checked first with `shop appraise <target>`. Nothing is sold, and the merchant's reply names the item the word picked:
   - **the right item:** the keyword is confirmed and saved, the offer goes into `appraisals.jsonl`, and the sale goes ahead with that exact target;
   - **another item:** every item listed before that one is marked as not answering to the word. If "2 dagger" found nothing and plain "dagger" was another item, this item doesn't answer to it either, so DGSell moves to its next guess. At most 4 checks per item.
5. **Drop never guesses between look-alikes.** It says "not sure which item 'dagger' means; sell or appraise it once first".

`dgsell reset keywords` starts the list over (the old file is kept as `keywords.json.old`).

## Updates

`dist/` holds `DGSell.mpackage` plus `DGSell-version.txt`; `python3 tools/build.py --release` writes both. DGSell reads `DGSell-version.txt` from the update folder at these times:
- when the package loads
- 5 s after you connect (or log in)
- when you type `dgsell` or `dgsell help`

If that version is newer than the one installed, it prints **"Version X is available (you have Y). Type dgsell update"**. The `dgsell update` there can be clicked. It says this once per session, and `dgsell help` always repeats it.

| Command / button | Does |
|---|---|
| **[Update to X]** in the window (shown only when one is waiting), `dgsell update` | uninstall DGSell, then install `DGSell.mpackage` from the update folder, the same way getDB updates. `DGSell-data` (lists, offers, settings) is kept. Refused during a run. |
| `dgsell update force` | reinstall even if it isn't newer |
| `dgsell update check` | look again now |
| `dgsell update from <folder>` | use another folder (saved in `settings.json`) |

**Default update folder (0.16.0):** `DGSell-update` in your Mudlet profile, next to `DGSell-data`. DGSell makes it the first time it's needed. Put a new `DGSell.mpackage` and `DGSell-version.txt` in it, then `dgsell update`. A folder you set with `dgsell update from` still wins. (Before 0.16.0 the default was Kaydow7's project folder on his Mac and through Parallels; on a computer whose settings don't name a folder, set it once with `dgsell update from <folder>`.)

## Rollback

`dgsell stop` · `dgsell live off` · uninstall. To roll back, reinstall a previous `.mpackage` you saved locally.

## Still to come

- Excluded button and edit mode in the window.
- Sale totals.
