# Changelog

All notable changes to DGWiz Chat are listed here.
The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions
follow [Semantic Versioning](https://semver.org/).
Planned work that isn't done yet is listed under Roadmap in [README.md](README.md).

## [1.5.3] - 2026-12-29

First version published on GitHub.

### Changed
- The default update file is now `DGWizChat-update/DGWizChat.xml` inside the Mudlet profile
  folder. A path you set with `dgchat path` still takes priority.
- The license notice for the Dragons Gate HUD code is included in the package itself.
- Examples in comments and guides use sample names.
- The XML package and player guide credit Kaydow7. The build takes the package version from the Lua source.

### Unchanged
- Chat capture, sorting, storage and the windows are the same as 1.5.2.

## [1.5.2] - 2026-12-25

### Fixed
- Tags that start with a letter from A to F lost their first letters: skill and training lines
  showed `LL` instead of `ALL`, and custom tabs such as FRIENDS were cut the same way. Mudlet
  read those letters as part of the color code in front of them. Saved chat was never affected,
  so older lines show correctly too.

## [1.5.1] - 2026-12-22

### Added
- **Mute arrivals** check box on the chat window bar, beside Time (`DGChat.chkMuteArrivals`
  plus `DGChat.lblMuteArrivals`). Ticked, arrivals and departures stay out of the ALL tab.
  They still show in the WORLD tab and the Arrivals window. It's saved, and stays in step with
  the Options window and `dgchat all world on|off`.
- **Play** and **Change** buttons for each tab's sound in the Options window. They replace
  clicking the sound's name.

### Changed
- "World" under "The ALL tab shows" in the Options window is now "Arrivals and departures".
- The check box captions on the window bar are black on a light bar and white on a dark one.

### Fixed
- Turning a source back on for the ALL tab could leave out its older lines until the next
  full redraw.
- After `dgchat update`, the Time check box kept running the old version's code until Mudlet
  was restarted. This takes effect from this update on.

### Unchanged
- Chat capture, sorting and storage are the same as 1.5.0.

## [1.5.0] - 2026-12-22

### Added
- **Options window** (`dgchat options`): black with white borders and text, with Chat,
  Appearance and Panel pages. Changes show right away. Cancel puts back everything changed
  since the window was opened.
- The Panel page controls DGateWizardPanel when it's installed.
- New script `DGChat Options`. The runtime shares its helpers with it through `DGChat._p`.

### Unchanged
- Chat capture, sorting and storage are the same as 1.4.0.

## [1.4.0] - 2026-12-22

### Added
- **Arrivals window** (`DGChat.winArrivals`), Wizard style, floating or docked. It lists
  `** Name just arrived in the world.` in green and `...has left the world.` /
  `...left the world unexpectedly.` in red, with the time and without the `**`.
  - It reads the WORLD entries the chat already saves, so it fills from history on load
    (newest 200).
  - It uses the chat's theme.
  - `dgchat arrivals on|off` shows or hides it; the choice is saved.
- Credit headers: every module taken from the HUD now names its source repository
  (github.com/wizzydizzy-ctrl/dragons-gate-player-hud v0.3.111) and its MIT license. The
  runtime header credits the parts adapted from it.

### Changed
- The `TODO: ARRIVALS` header section is now `ARRIVALS (built in 1.4.0)`. It lists what's
  left: the "only players in my list" filter and a friend-arrival sound.

## [1.3.3] - 2026-12-14

### Added
- **Time** check box at the right end of the window bar (`DGChat.chkTime` plus
  `DGChat.lblTime`). Click it to show or hide time stamps. It's saved, and it stays in step
  with `dgchat timestamps on|off`.

### Changed
- The selected tab is black with white text for now (`chrome.tabActive` /
  `chrome.tabActiveText`), until a final color is picked.

## [1.3.2] - 2026-12-14

### Changed
- Back to PRIVATE: the tab is called PRIVATE again, and whisper lines are tagged WHISPER.
  The 1.3.1 rename is undone. Typing `whispers` still selects PRIVATE.
- Short whisper lines, both directions, in PRIVATE:
  - `Kaydow7 whispers to you, "hi"` shows as `WHISPER Kaydow7 -> You: "hi"`
  - `You whisper to Kaydow7, "hi"` shows as `WHISPER You -> Kaydow7: "hi"`
- Tabs that aren't selected stay the darker grey from 1.3.1.

## [1.3.1] - 2026-12-14

### Changed
- PRIVATE is now called WHISPERS: in the tab, in line tags (whispers show
  `WHISPERS Name ...`), and in command replies. `dgchat tab whispers`,
  `dgchat sound whispers ...` and `dgchat all whispers ...` work. The old names
  `private` and `whisper` still work too.
- Tabs that aren't selected are a darker grey (`#9a9a9a`, was `#c0c0c0`). The color is
  `chrome.tabIdle` at the top of DGChat Runtime.
- Saved logs and settings still use PRIVATE internally, so nothing has to be migrated.

## [1.3.0] - 2026-12-14

### Changed
- Shorter chat lines. Saved logs keep the full game line; only the display changes.
  - Room speech: `Kaydow7 says, "Wait"` shows as `ROOM Kaydow7: "Wait"`, and the same for
    exclaims, asks, shouts and yells. Targets and languages show as `Kaydow7 to Friend:` and
    `Kaydow7 (Elvish):`. Your own speech shows as `You: "..."` under ROOM.
  - Direct thoughts: `Kaydow7 thinks to you, "hi"` shows as `MENTAL You <- Kaydow7: "hi"`.
  - Links and broadcasts: `You pick up Kaydow7's mental link, "hi"` shows as
    `LINK Kaydow7: "hi"`.
  - Outgoing contacts, whispers, staff and world lines are unchanged.

### Removed
- COMBAT. Combat lines are no longer captured or saved, and the COMBAT tab is gone.
  Older saved combat lines are hidden.

## [1.2.1] - 2026-12-06

### Fixed
- Chat window stayed blank even though lines were being written. The new scroll-restore
  code jumped past the last line. It's removed, and a full redraw now always ends on the
  newest line.
- Wrapping is measured again half a second after the window opens. A window that wasn't
  laid out yet could otherwise wrap at 20 characters.

### Changed
- Layout: widths stay in percent, but the window bar, tabs and command bar have fixed
  pixel heights again (22 / 28 / 26 px). The chat text takes the rest. This brings back
  the 1.1.0 look at any window size.
- The window bar text is a fixed 12 px again.
- Link lines ("X's mental link, ...") show the tag LINK instead of MENTAL. Direct thoughts
  keep MENTAL.

## [1.2.0] - 2026-12-06

### Added
- Character title in the window bar, from GMCP `Char.Status`:
  "Name Surname the Race Class". Parts reported as `none` are left out, and it updates
  when the character changes.
- Command bar (`DGChat.cmdChat`, Geyser.CommandLine, Mudlet 4.10+) at the bottom of the
  window, switched with `dgchat bar on|off`.
  - Text goes through your aliases like the main command line.
  - `Name: message` is sent as `contact Name message`.
- Updater:
  - `dgchat version`, `dgchat update` and `dgchat path [file or folder]`.
  - The update file is `DGWizChat.xml`, read for its `DGChat.version`.
  - A quiet check runs two seconds after loading.
- HUD chat-box wrapping: lines wrap to the window's real width and font, and re-wrap on
  resize.
- HUD world colors: arrivals green, departures red (color_styles `world_arrival` /
  `world_departure`).

### Changed
- "DGWiz Chat" removed. Mudlet's window strip is left blank, and the Wizard bar shows the
  character instead of "Thoughts".
- Layout is in percentages of the window (`layout` table) instead of fixed pixels, tab
  widths included.
- The console no longer uses Geyser's automatic wrap. The package sets the wrap itself.
- Local variables renamed to the project's `temp` / `output` naming rules.
- `DGChat.version` is "1.2.0". Widgets move from `DGChat._widgetsV2` to `_widgetsV3`, with
  the same widget names.

## [1.1.0] - 2026-12-05

New package file: `DGWizChat.xml` (package name `DGWizChat`).
Uninstall the old `chat` package before installing it. Settings and saved chat carry over.

### Added
- Wizard look: the chat window is drawn like the Dragon's Gate Wizard's Thoughts window.
  It has a grey raised frame, a navy "Thoughts" window bar, Windows 2000 style tabs, and
  white text on black.
- `dgchat theme` command with five settings: `bar` (one color or a two-color fade),
  `background` (`bg`), `foreground` (`fg`), `font` and `size`, plus `dgchat theme reset`.
  Colors take `#RRGGBB` or a Mudlet color name.
- The theme is saved in `chat-settings.json` under `"theme"`. Bad saved values fall back to
  the Wizard defaults.
- Font fallback: when the theme font isn't installed (Fixedsys on macOS), the first
  installed of Fixedsys Excelsior, Monaco, Menlo, Courier New or Courier is used.
- `chrome` and `defaultTheme` tables at the top of DGChat Runtime. They hold every color and
  font the window uses.
- `TODO: ARRIVALS` section in the header of DGChat Runtime. It lists the steps to build
  Arrivals capture, which doesn't work yet.
- Documentation: `README.md`, `CHANGELOG.md` and `cmdList.md`.

### Changed
- UI widgets renamed to Hungarian notation: `DGChat.Window` is now `DGChat.winChat`,
  `DGChat.TabBar` is `DGChat.pnlTabBar`, `DGChat.Tab.N` is `DGChat.tabChatN` and
  `DGChat.Console` is `DGChat.conChat`. `DGChat.pnlFrame` and `DGChat.lblTitleBar` are new.
- The Mudlet window title is now "DGWiz Chat" (was "DG Chat").
- `dgchat font <8-24>` now goes through the theme, the same as `dgchat theme size`.
- Time stamps and channel names are drawn on the theme background color.
- Package name `chat` is now `DGWizChat`, and `DGChat.version` is "1.1.0".

### Unchanged
- All capture, parsing, history, storage and sound modules are byte-for-byte the same as
  in 1.0.0.

## [1.0.0] - 2026-12-03

### Added
- First standalone package (`chat.xml`), extracted from the DragonsGateHUD 0.3.111 chat.
- Private module loader (`DGChat.require`), so the package can't collide with the old HUD.
- Chat window (Geyser.UserWindow) with a tab strip and a scrolling console.
- Tabs: ALL, ROOM, PRIVATE, LINK, STAFF, COMBAT and WORLD. LINK merges MENTAL, DRAGON,
  PSYCIAN and SECIAN.
- Capture of your own `contact` messages.
- Chat saved as daily JSONL files per character, with recent history reloaded on start.
- Per-tab alert sounds with a volume setting.
- Settings saved in `DGChatData/chat-settings.json`.
- `dgchat` command: show, hide, toggle, tab, status, clear, timestamps, outgoing, links, all,
  sound, sounds, volume, font, restart and help.
