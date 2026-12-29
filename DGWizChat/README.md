# DGWiz Chat

A Mudlet package that copies Dragon's Gate chat into its own window, styled after the
**Thoughts** window of the Dragon's Gate Wizard (Ledbetter Associates, 2001).
It is the chat half of the Dragon's Gate Wizard interface. It works on its own, or beside the
[DGateWizardPanel](../DGateWizardPanel/README.md) graphics panel.

**[Download DGWizChat.xml](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/DGWizChat/dist/DGWizChat.xml)** (right-click and choose **Save Link As**)

- **Author:** Kaydow7, using chat code by the
  [Dragons Gate HUD contributors](#credits)
- **Current version:** 1.5.3
- **Commands:** see [cmdList.md](cmdList.md)
- **History:** see [CHANGELOG.md](CHANGELOG.md)

---

## What it does

- Watches every game line and copies chat into a separate chat window, sorted into tabs.
- Saves chat to disk, one file per day, and reloads recent history when the profile starts.
- Records your own `contact` messages, so both sides of a conversation appear.
- Plays an optional sound for each tab.
- Display only: it never sends commands to the game.

### Tabs

| Tab | What lands there |
|---|---|
| ALL | Every source switched on with `dgchat all` |
| ROOM | Speech in the room: says, asks, exclaims, yells and so on |
| PRIVATE | Direct conversation: whispers both ways, thoughts sent to you (`You <- Name`), and contacts you send to a named person |
| LINK | MENTAL, DRAGON, PSYCIAN and SECIAN links merged into one tab |
| STAFF | Elder, GM and Guide messages, and staff notices |
| WORLD | World-wide notices |

LINK can be split back into its four channels with `dgchat links off`.

---

## Install

1. Save `DGWizChat.xml` from the link above. Keep the file name.
2. In Mudlet, open **Package Manager**, choose **Install** and select the file.
3. The **Thoughts** window opens straight away. Type `dgchat help` for the commands.

- Don't run it alongside the Dragons Gate HUD's own chat box. Both would save every line.

## The window

- A grey framed window like the Wizard's Thoughts window. From top to bottom it has:
  - the window bar
  - a row of Windows-style tabs
  - the chat text, white on black
  - the command bar
- **The window bar shows your character**, read from GMCP (`gmcp.Char.Status`):
  **Name Surname the Race Class**, e.g. *Kaydow7 Example the Human Fighter*.
  - Parts the game reports as `none` are left out. With no class it reads
    *Name Surname the Race*.
  - It updates when you change character, and stays blank until GMCP arrives.
- **Check boxes on the window bar**, at the right end:
  - **Mute arrivals** hides arrivals and departures in the ALL tab. They still show in the
    WORLD tab and the Arrivals window.
  - **Time** shows or hides time stamps.
- **Floating:** it's a Mudlet user window. Drag its strip to float it anywhere, even onto a
  second monitor, or drop it on a side of the Mudlet window to dock it. Mudlet remembers
  where you left it.
  - Mudlet always draws a thin strip above the window. The package leaves its text blank,
    so "DGWiz Chat" doesn't appear anywhere.
- **Sizing:** widths are percentages of the window, so everything stretches sideways. The
  window bar, tabs and command bar keep fixed heights (22, 28 and 26 px), like the Wizard.
  The chat text takes the rest of the height.
- **Wrapping:** lines wrap to the window's real width and font, and re-wrap when the window
  is resized, as in the HUD chat box.

## Options window

Type `dgchat options` to change settings with check boxes instead of commands. It's black
with white borders and text, and has three pages:

| Page | What's on it |
|---|---|
| Chat | Chat and Arrivals windows, command bar, time stamps, own contacts, LINK tab, what ALL shows, sounds and volume, Clear window, Delete saved logs |
| Appearance | The five theme settings: window bar (two colors), background, text, font and size, plus Wizard defaults |
| Panel | DGateWizardPanel: top or bottom, full-screen mode, size, bar numbers, compass walking, religion lookup |

- **Changes show right away** and are saved as you make them. **OK** keeps them.
- **Cancel** (or the white `x`) puts everything back to how it was when you opened the window.
  Clear window and Delete saved logs can't be undone. Delete needs a second click.
- Closing it with the `x` on Mudlet's own strip keeps the changes, like OK.
- Each tab under Sounds has two buttons: **Play** lets you hear its sound, and **Change**
  switches to the next one and plays it. Tick the tab to turn its sound on.
- "Arrivals and departures" under "The ALL tab shows" is the same setting as **Mute arrivals**
  on the chat window, the other way round.
- Commands still work while it's open, and the window follows them.
- The Panel page needs the DGateWizardPanel package. Without it, the page says so.
- The greyed-out Wizard options aren't built yet.

## Arrivals window

A second small Wizard-style window, titled **Arrivals**, that lists logins and logouts:

```
[00:06] Fighter Kaydow7 just arrived in the world.     (green)
[00:07] Fighter Kaydow7 has left the world.            (red)
```

- It reads the WORLD lines the chat already saves (`** Name just arrived in the world.`,
  `** Name has left the world.`, `...left the world unexpectedly.`). The `**` is dropped.
- Saved history fills it when the profile loads, so earlier logins show up too. It shows
  up to the newest 200.
- The time is always shown here, as in the Wizard.
- It floats or docks like the chat window, and uses the same theme (bar, background, font,
  size).
- Show or hide it with `dgchat arrivals on|off`.
- The WORLD tab still works. To keep logins out of the ALL tab, tick **Mute arrivals** on the
  chat window or use `dgchat all world off`.

## Command bar

- A one-line input at the bottom of the window. Anything typed there goes to the game exactly
  as if typed in Mudlet's main command line, with your aliases working as normal.
- **`Name: message`** is the Dragon's Gate Wizard shortcut. It's sent as
  `contact Name message`. The name can be up to 25 letters, and spaces around the colon are
  fine.
  - The contact is then recorded like any other: `You -> Name (outgoing request): message`.
- It's on by default. Turn it off with `dgchat bar off` when the window is docked.
- Needs Mudlet 4.10 or newer. On older Mudlet the bar simply isn't shown.

---

## Chat format

Speech, thoughts and links are shortened to who said it and what they said. Saved logs
keep the full game line; only the display changes.

| Game line | Shown as |
|---|---|
| `Kaydow7 says, "Wait"` / `exclaims` / `asks` / `shouts` / `yells` | `ROOM Kaydow7: "Wait"` |
| `Kaydow7 says to Friend, "Yes"` | `ROOM Kaydow7 to Friend: "Yes"` |
| `Kaydow7 says in Elvish, "Hi"` | `ROOM Kaydow7 (Elvish): "Hi"` |
| `You say I'm new.` | `ROOM You: "I'm new."` |
| `Kaydow7 thinks to you, "hi"` | `MENTAL You <- Kaydow7: "hi"` |
| `Kaydow7 whispers to you, "hi"` | `WHISPER Kaydow7 -> You: "hi"` |
| `You whisper to Kaydow7, "hi"` | `WHISPER You -> Kaydow7: "hi"` |
| `You pick up Kaydow7's mental link, "hi"` | `LINK Kaydow7: "hi"` |
| `Kaydow7 (ESP): "hello"` and other broadcasts | `LINK Kaydow7: "hello"` |
| `contact kaydow7 hi` (sent by you) | `MENTAL You -> kaydow7 (outgoing request): hi` (unchanged) |

Staff, world and custom lines show the game line as it was sent.

- **COMBAT is removed.** Combat lines aren't captured or saved, and there's no COMBAT tab.
  Combat lines saved by older versions stay in the log files but aren't shown.

- The time stamp is grey. To show or hide it, click the **Time** check box at the right end
  of the window bar, or type `dgchat timestamps on|off`.
- The tag has its own color: your own speech is green, other speech is light grey, and
  LINK and MENTAL are lavender.
- World arrivals ("just arrived in the world.") are green, and departures ("has left the
  world.") are red, using the HUD's text-style colors.
- Up to 1,000 recent lines are shown.

## Theme settings

Five parts of the look can be changed from the command line. Each change shows straight
away and is saved.

| Setting | What it changes | Wizard default | Command |
|---|---|---|---|
| Window bar | Title bar color: one color, or two for a left-to-right fade | `#0a246a` to `#a6caf0` | `dgchat theme bar` |
| Background color | Behind the chat text | `#000000` (black) | `dgchat theme background` |
| Foreground color | Chat text without a channel color | `#ffffff` (white) | `dgchat theme foreground` |
| Font | Font used for the chat text | `Fixedsys`, then fallbacks | `dgchat theme font` |
| Font size | Text size in points, 8 to 24 | `12` | `dgchat theme size` |

- Colors can be `#RRGGBB` hex or a Mudlet color name such as `navy` or `white`.
- `dgchat theme reset` puts back the Wizard defaults: all of them, or just one setting.
- Defaults come from the original Wizard's `Default.Dat`: Fixedsys, white on black, with
  standard Windows 2000 title bars.
- macOS has no Fixedsys. Until a Fixedsys-style font is bundled, the chat uses the first of
  these that is installed: Fixedsys Excelsior, Monaco, Menlo, Courier New, Courier.
  `dgchat theme` shows which font is actually in use.
- `dgchat theme font` only accepts fonts installed on your computer.
- Channel colors (ROOM, MENTAL and so on) aren't theme settings and keep their own colors.

The theme is built so that more settings, and complete named themes, can be added later
without rewriting the window code (see [Architecture](#architecture)).

---

## Updates

The updater reads a file on your computer. It does not download from GitHub. Save the new
`DGWizChat.xml` in the update folder first, then:

- `dgchat version`: shows your version and the version in the update file.
- `dgchat update`: removes the installed package and installs the update file in its place.
  Your settings and saved chat are kept.
- `dgchat path [file or folder]`: sets where to look. The default is
  `DGWizChat-update/DGWizChat.xml` inside your Mudlet profile folder. A folder is fine;
  `DGWizChat.xml` is added to it.
- Two seconds after the package loads, it checks quietly and tells you if the update file
  holds a different version.

## Custom capture from your own triggers

- Any Mudlet trigger can add a line to the chat:
  `DGChat.capture("CATEGORY", line)`.
- A new category gets its own tab. For example, a trigger on group chat could call
  `DGChat.capture("GROUP", line)`.
- This is the same call the HUD offered as `DGHUD.chat.capture`.

## Data files

Everything is kept in your Mudlet profile folder:

| Path | Contents |
|---|---|
| `DGChatData/chat-settings.json` | All settings: tabs, sounds, font size, theme, command bar and update path |
| `DGChatData/chat/<character>/YYYY-MM-DD.jsonl` | Saved chat, one file per character per day |
| `DGChatData/chat-sounds-v1/` | Alert sound files |

- `dgchat clear` empties the window but keeps the saved logs.
- `dgchat clear saved confirm` deletes the saved logs for good.

---

## Architecture

```
game line ──> line trigger ──> chat_parser ──> chat_controller ──> chat_history (in memory)
                                                    │                └─> chat_storage (JSONL files)
your "contact" sends ──> chat_outgoing ─────────────┤
                                                    └─> View (window, tabs, console) + chat_sounds
```

| Module | Job |
|---|---|
| DGChat Loader | Private module loader, so this package can't collide with other packages |
| chat_channels | Channel names, tab order, the LINK merge, the PRIVATE rules |
| chat_parser | Turns a game line into a chat entry (channel, speaker, message) |
| chat_outgoing | Captures your own `contact` commands |
| chat_controller | Takes in entries, applies tab filters, feeds the view |
| chat_history | Holds recent entries in memory, removes duplicates |
| chat_storage | Reads and writes the daily JSONL logs |
| chat_sounds | Per-tab alert sounds and volume |
| color_styles, color_preferences, output_colorizer, travel_highlights | Recognize and color game text (used by the parser) |
| DGChat Runtime | Mudlet glue: trigger, events, settings, window, and the `dgchat` command |
| DGChat Options | The Options window. Uses the helpers the runtime shares in `DGChat._p` |

### Theme layer

All colors and fonts live in two tables at the top of the **DGChat Runtime** script:

| Table | Holds | Changed by |
|---|---|---|
| `chrome` | The fixed Wizard frame: face grey, bevel edges, tab colors, title text color, UI font, time-stamp color, window title | Editing the script |
| `defaultTheme` | Defaults for the five theme settings | `dgchat theme`, saved per profile |

- The window code itself never names a color or font. Change a value in one of these tables
  and every part of the window that uses it follows.
- `fontFallbacks` (just below them) lists the fonts to try when the theme font is missing.
- A `dgchat theme` command checks the value, saves it, and calls `View:applyTheme()`. That
  restyles the existing widgets without rebuilding them, then the chat is redrawn.
- Making a new setting user-changeable means adding it to `defaultTheme`, to
  `normalizeSettings()` (the check on load), and to `themeCommand()`.
- This is the first step toward a theme shared with the panel, and themes stored as files.

### UI naming: Hungarian notation

Every UI element name starts with a short prefix that says what kind of widget it is.
These are the same prefixes the panel uses.

| Prefix | Widget |
|---|---|
| `win` | Window (Geyser.UserWindow or Adjustable.Container) |
| `cmd` | Command line (Geyser.CommandLine) |
| `cnt` | Geyser.Container used for grouping |
| `pnl` | Background or panel label |
| `lbl` | Text label |
| `tab` | Tab label |
| `btn` | Clickable label used as a button |
| `con` | MiniConsole (scrolling text) |
| `sep` | Separator line |
| `ico` | Icon or image label |
| `chk` | On/off toggle label |

| Element | Name | 1.0.0 name |
|---|---|---|
| Chat window | `DGChat.winChat` | `DGChat.Window` |
| Grey frame | `DGChat.pnlFrame` | (none) |
| Window bar | `DGChat.lblTitleBar` | (none) |
| Tab strip | `DGChat.pnlTabBar` | `DGChat.TabBar` |
| Tabs (pool of 16) | `DGChat.tabChat1` to `DGChat.tabChat16` | `DGChat.Tab.1` to `DGChat.Tab.16` |
| Chat text | `DGChat.conChat` | `DGChat.Console` |
| Command bar | `DGChat.cmdChat` | (none) |
| Arrivals window | `DGChat.winArrivals` | (new in 1.4.0) |
| Arrivals frame | `DGChat.pnlArrivalsFrame` | (new in 1.4.0) |
| Arrivals bar | `DGChat.lblArrivalsBar` | (new in 1.4.0) |
| Arrivals text | `DGChat.conArrivals` | (new in 1.4.0) |
| Time check box | `DGChat.chkTime`, `DGChat.lblTime` | (new in 1.3.3) |
| Mute arrivals check box | `DGChat.chkMuteArrivals`, `DGChat.lblMuteArrivals` | (new in 1.5.1) |
| Options window | `DGChat.winOptions` | (new in 1.5.0) |
| Options hex color box | `DGChat.cmdOptHex` | (new in 1.5.0) |

The widgets are kept in `DGChat._widgetsV3` under the same names, for example
`DGChat._widgetsV3.conChat`. The widths (percent) and bar heights (px) live in the
`layout` table at the top of the DGChat Runtime script.

---

## Roadmap

**Done**
- 1.1.0: Wizard look, the `dgchat theme` command, and Hungarian notation names.
- 1.2.0: character title from GMCP, percentage layout, the command bar with the
  `Name: message` shortcut, HUD-style wrapping and world colors, and the updater.
- 1.4.0: the Arrivals window.
- 1.5.0: the Options window.
- 1.5.1: Mute arrivals on the chat window, and sound buttons in the Options window.

**Next**
- Custom triggers in the Options window: list, add and remove your own capture rules
  without editing Mudlet triggers.
- Ship in one package with DGateWizardPanel.

**Later**
- **Arrivals filter:** the Wizard's "Only Show Arrival of Players in my Highlight List"
  option, and an optional sound when a listed friend arrives. The remaining steps are in the
  ARRIVALS section at the top of the DGChat Runtime script.
- Wizard options: "Compress Thought Messages" (`[Name] "msg"`) and "Ignore Yells".
- Named themes (wizard, rose, hud) stored as files, plus `dgchat theme list`.

---

## Credits

- The chat capture, parsing, history, storage, sound and text-color modules come from
  [Dragons Gate Player HUD](https://github.com/wizzydizzy-ctrl/dragons-gate-player-hud)
  0.3.111, by the **Dragons Gate HUD contributors** (git author: **wizzydizzy**). MIT License,
  Copyright (c) 2026 Dragons Gate HUD contributors. Every module taken from it carries this
  credit in its header. The full notice is in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
- Look based on Dragon's Gate Wizard 1.05 BETA 7, © 2001 Ledbetter Associates.
- Packaged by Kaydow7.

## Building from source

Edit the Lua files in `src/`, then run these from this folder:

```sh
python3 tools/build.py            # check only
python3 tools/build.py --release  # write dist/DGWizChat.xml
```
