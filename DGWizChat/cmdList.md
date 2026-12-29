# DGWiz Chat command list

Every command starts with `dgchat`. Type them in Mudlet's command line.
Typing `dgchat` on its own, or `dgchat help`, prints a short version of this list.

**Status:** **Now** means it works in every version, starting with 1.0.0 (`chat.xml`).
**1.1.0** or **1.2.0** means it needs that version of `DGWizChat.xml` or newer.

- Tab and channel names are not case-sensitive: `link`, `Link` and `LINK` all work.
- `on` also accepts `true` and `yes`; `off` also accepts `false` and `no`.
- Colors are `#RRGGBB` hex or a Mudlet color name, such as `navy`.

---

## Options window

### `dgchat options`
**Status:** 1.5.0
Opens the Options window: chat, appearance and graphics panel settings with check boxes.
Changes show right away. Cancel puts everything back; OK keeps it.
```
dgchat options
```

---

## Window

### `dgchat show`
**Status:** Now
Shows the chat window and redraws it. The choice is saved.
```
dgchat show
```

### `dgchat hide`
**Status:** Now
Hides the chat window. Chat is still captured and saved while it's hidden.
```
dgchat hide
```

### `dgchat toggle`
**Status:** Now
Shows the window if it's hidden, and hides it if it's showing.
```
dgchat toggle
```

---

## Tabs

### `dgchat tab <NAME>`
**Status:** Now
Switches to a tab. The built-in tabs are ALL, ROOM, PRIVATE, LINK, STAFF and WORLD.
With links split (`dgchat links off`), MENTAL, DRAGON, PSYCIAN and SECIAN are tabs too.
You can also click a tab.
```
dgchat tab link
dgchat tab private
dgchat tab all
```

### `dgchat links on|off`
**Status:** Now
- `on` (default): MENTAL, DRAGON, PSYCIAN and SECIAN share one LINK tab.
- `off`: each of them gets its own tab.
```
dgchat links off
dgchat links on
```

### `dgchat all <SOURCE> on|off`
**Status:** Now
Chooses what the ALL tab shows. The sources are ROOM, WHISPER, MENTAL, DRAGON, PSYCIAN,
SECIAN, STAFF and WORLD. All of them are on by default. COMBAT is still listed, but since
1.3.0 combat lines aren't captured, so it has no effect.

`dgchat all world off` hides arrivals and departures. Since 1.5.1 the **Mute arrivals** check
box on the chat window does the same thing, and the two stay in step.
```
dgchat all world off
dgchat all room off
```

---

## Display

### `dgchat timestamps on|off`
**Status:** Now
Shows or hides the `[HH:MM]` time at the start of each line. The **Time** check box at the
right end of the window bar does the same thing with one click, and the two stay in step.
```
dgchat timestamps off
```

### `dgchat font <8-24>`
**Status:** Now
Sets the chat text size in points. In 1.1.0 it's the same as `dgchat theme size`.
```
dgchat font 14
```

---

## Theme

The five theme settings are the window bar, the background color, the foreground color,
the font and the font size. Every change shows straight away and is saved in
`chat-settings.json`.

### `dgchat theme`
**Status:** 1.1.0
Lists the current value of all five theme settings. If the theme font isn't installed, it
also shows which fallback font is being used. `dgchat theme show` does the same.
```
dgchat theme
```

### `dgchat theme bar <color> [<color>]`
**Status:** 1.1.0
Sets the window bar (title bar) color. Give two colors for a left-to-right fade.
The Wizard default is `#0a246a` fading to `#a6caf0`.
```
dgchat theme bar #0a246a #a6caf0
dgchat theme bar navy
dgchat theme bar #404040
```

### `dgchat theme background <color>`
**Status:** 1.1.0
Sets the color behind the chat text. The default is black, `#000000`. `bg` is a short form.
```
dgchat theme background #000000
dgchat theme background #080b0a
dgchat theme bg black
```

### `dgchat theme foreground <color>`
**Status:** 1.1.0
Sets the color of chat text that has no channel color of its own. The default is white,
`#ffffff`. Channel colors (ROOM, MENTAL and so on) don't change. `fg` is a short form.
```
dgchat theme foreground #ffffff
dgchat theme foreground #d7d0bf
dgchat theme fg white
```

### `dgchat theme font <font name>`
**Status:** 1.1.0
Sets the font for the chat text. Use the font's name as your Mac shows it (Font Book);
capitals don't matter and names with spaces don't need quotes. Only installed fonts are
accepted. The default is Fixedsys, which macOS doesn't have, so a fallback is used until
you pick a font.
```
dgchat theme font Monaco
dgchat theme font Courier New
```

### `dgchat theme size <8-24>`
**Status:** 1.1.0
Sets the chat text size in points. `dgchat font <8-24>` does the same thing.
```
dgchat theme size 12
```

### `dgchat theme reset [bar|background|foreground|font|size]`
**Status:** 1.1.0
Puts the Wizard defaults back. With no setting named, it resets all five.
```
dgchat theme reset
dgchat theme reset bar
```

---

## Arrivals window

### `dgchat arrivals on|off`
**Status:** 1.4.0
Shows or hides the Arrivals window, which lists logins (green) and logouts (red) with the
time. It's on by default, and the choice is saved.
```
dgchat arrivals off
dgchat arrivals on
```

---

## Command bar

### `dgchat bar on|off`
**Status:** 1.2.0
Shows or hides the command bar at the bottom of the chat window. It's on by default.
- Typing in the bar works like Mudlet's main command line, and your aliases still work.
- `Name: message` is sent as `contact Name message`, the Dragon's Gate Wizard shortcut.

Needs Mudlet 4.10 or newer.
```
dgchat bar off
dgchat bar on
```
Typed in the bar:
```
Kaydow7: hi              sends: contact Kaydow7 hi
Kaydow7 : on my way      sends: contact Kaydow7 on my way
look                   sends: look (through your aliases, like the main command line)
```

---

## Capture

### `dgchat outgoing on|off`
**Status:** Now
Records (`on`, the default) or skips (`off`) your own `contact` messages, so you can see
both sides of a conversation.
```
dgchat outgoing off
```

---

## Sounds

### `dgchat sounds`
**Status:** Now
Lists the sound IDs you can use, and shows which tabs have an alert set.
```
dgchat sounds
```
Sound IDs:

| ID | Name |
|---|---|
| `all` | Soft Bell |
| `room` | Room Chime |
| `private` | Quiet Knock |
| `mental` | Mental Chime |
| `psycian` | Psycian Link |
| `esp` | Crystal Rise |
| `dragon` | Dragon Call |
| `secian` | Secian Twinkle |
| `contact` | Mind Echo |
| `staff` | Staff Three-Tone |
| `combat` | Combat Pulse |
| `world` | World Notice |

### `dgchat sound <TAB> on|off|<sound id>`
**Status:** Now
Turns a tab's alert on or off, or picks its sound. Picking a sound also turns the alert on.
The Options window has Play and Change buttons for the same sounds (1.5.1).
- Tabs: ALL, ROOM, PRIVATE, MENTAL, PSYCIAN, DRAGON, SECIAN, STAFF, WORLD.
- Only STAFF is on by default.
- LINK can't have an alert, because it only merges other channels for display. Set the
  alert on MENTAL, DRAGON, PSYCIAN or SECIAN instead.
```
dgchat sound private on
dgchat sound dragon dragon
dgchat sound staff off
```

### `dgchat volume <1-100>`
**Status:** Now
Sets the volume for all alert sounds.
```
dgchat volume 60
```

---

## Updates

### `dgchat version`
**Status:** 1.2.0
Shows your installed version and the update file's version, and says whether an update is
waiting. This also runs quietly two seconds after the package loads.
```
dgchat version
```

### `dgchat update`
**Status:** 1.2.0
Replaces the installed package with the `DGWizChat.xml` at the update path. Your settings
and saved chat are kept. When it finishes, it prints "Updated from version X to Y".
```
dgchat update
```

### `dgchat path [file or folder]`
**Status:** 1.2.0
With no path, it shows where updates are looked for and whether the file is there. With a
path, it sets a new place. A folder is fine; `DGWizChat.xml` is added. `~` means your
home folder.
```
dgchat path
dgchat path ~/Downloads
```

---

## Maintenance

### `dgchat status`
**Status:** Now
Shows the current tab, how many lines it holds, which character is active, and the last
storage error, if there was one.
```
dgchat status
```

### `dgchat clear`
**Status:** Now
Empties the chat window. Saved logs are kept.
```
dgchat clear
```

### `dgchat clear saved confirm`
**Status:** Now
**Deletes every saved chat log for good.** `dgchat clear saved` without `confirm` only
shows a warning and deletes nothing.
```
dgchat clear saved
dgchat clear saved confirm
```

### `dgchat restart`
**Status:** Now
Stops the chat, reloads its settings and history from disk, and starts it again.
Use it if the window stops updating. It's also the only command that works while the
chat is stopped.
```
dgchat restart
```

### `dgchat help`
**Status:** Now
Prints the short command list.
```
dgchat help
```

---

## For your own triggers (Lua)

### `DGChat.capture("CATEGORY", line)`
**Status:** Now
Not a typed command. Call it from a Mudlet trigger's script to put a line in the chat. A
new category gets its own tab.
```lua
DGChat.capture("GROUP", line)
```
