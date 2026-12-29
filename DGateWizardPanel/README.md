# DGateWizardPanel

A Mudlet recreation of the graphics panel from the Dragon's Gate Wizard (Ledbetter Associates,
2001), with its original look and colors.

**[Download DGateWizardPanel.mpackage](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/DGateWizardPanel/dist/DGateWizardPanel.mpackage)**

- **Author:** Kaydow7, with roundtime code adapted from the
  [Dragons Gate HUD contributors](#credits)
- **Current version:** 1.13.1
- **History:** see [CHANGELOG.md](CHANGELOG.md)

## What it shows

- Bars for health, fatigue, weight, psi and web, plus roundtime and pause countdowns
- A compass of the room's exits. Click an arrow to walk (you can turn this off)
- Posture, and whether your weapon and shield are ready. Click the sword or shield to ready or
  sheathe it
- Gold, silver and room number
- Your character's name, race, religion and class

It docks at the top or bottom of the window, or floats, and comes in six sizes.

## Install

1. In Mudlet, open **Package Manager**, choose **Install** and select `DGateWizardPanel.mpackage`.
2. Type `dgInterface help` for the commands, or `dgInterface options` for the options window.
3. To use the sword and shield icons, name your gear first, for example `dgInterface set weapon saber`.

Needs Mudlet 4.10 or newer. The panel reads the game's GMCP data. It pairs with
[DGWiz Chat](../DGWizChat/README.md): drag the chat window onto the panel's bottom edge to dock it there.

## What it sends to the game

- A compass, sword or shield click sends that command. `dgInterface dryrun on` prints it instead.
- Religion lookup sends `inf rel` when a character loads, with the output hidden. Turn it off with
  `dgInterface autoreligion off`.
- The roundtime check is off by default. `dgInterface rtcheck on` makes the panel send `delay` after
  roundtime starts, to correct the countdown.

## Commands

| Command | What it does |
| --- | --- |
| `dgInterface help` | Show this help: title, version, and commands |
| `dgInterface options` | Open the options window (or click the icon at the panel's left end) |
| `dgInterface size classic\|1\|2\|3\|4\|5` | Change the panel size: classic, or 1 to 5 for bigger text |
| `dgInterface size` | List the sizes and show which one is in use |
| `dgInterface top` | Dock the panel at the top of the window |
| `dgInterface bottom` | Dock the panel at the bottom of the window |
| `dgInterface float on\|off` | Float the panel so you can drag it anywhere, or dock it again (off by default) |
| `dgInterface show` | Show the panel |
| `dgInterface hide` | Hide the panel and give the space back |
| `dgInterface compass on\|off` | Turn walking by clicking compass arrows on or off |
| `dgInterface dryrun on\|off` | Print compass, weapon, and shield commands instead of sending them |
| `dgInterface rtcheck on\|off` | Quietly send 'delay' after roundtime starts and correct the RT bar to the game's count |
| `dgInterface numbers on\|off` | Show current/max numbers beside the bars (on by default) |
| `dgInterface religion` | Look up religion now (runs inf rel, output hidden) |
| `dgInterface autoreligion on\|off` | Look up religion automatically when a character loads |
| `dgInterface posture stand\|sit\|kneel\|lie\|dead\|clear` | Set the posture figure (GMCP and the kneel message update it automatically) |
| `dgInterface set weapon [name]` | Set the weapon the sword icon readies and sheathes when clicked |
| `dgInterface set shield [name]` | Set the shield the shield icon readies and sheathes when clicked |
| `dgInterface set weapon\|shield` | Show the name that is set (add clear to remove it) |
| `dgInterface weapon on\|off` | Test: light or grey out the sword icon (GMCP updates it automatically) |
| `dgInterface shield on\|off` | Test: light or grey out the shield icon (GMCP updates it automatically) |
| `dgInterface version` | Show your version and check the update file for a newer one |
| `dgInterface update` | Install the package found at the update path |
| `dgInterface path [file or folder]` | Set where to look for the update (.mpackage file or its folder) |
| `dgInterface path` | Show the current update path |
| `dgInterface pause debug on\|off` | Print the timing of commands, prompts, delay lines, and GMCP updates |
| `dgInterface test` | Fill the panel with sample values |
| `dgInterface preview` | Show everything on and at its largest values to check the layout |
| `dgInterface refresh` | Re-read the current GMCP data (also clears preview values) |
| `dgInterface remove` | Stop the panel until the profile reloads |

## Updates

The updater reads a file on your computer. It does not download from GitHub.

1. Save the new `DGateWizardPanel.mpackage` in a folder named `DGateWizardPanel-update` inside your
   Mudlet profile folder, or choose another place with `dgInterface path <folder>`.
2. Type `dgInterface version` to check it, then `dgInterface update` to install it. Your settings are kept.

## Building from source

Edit the Lua files in `src/`, then run these from this folder:

```sh
python3 tools/build.py            # check only
python3 tools/build.py --release  # write dist/DGateWizardPanel.mpackage
```

## Credits

- The roundtime tracker and roundtime check are adapted from
  [Dragons Gate Player HUD](https://github.com/wizzydizzy-ctrl/dragons-gate-player-hud), by the
  **Dragons Gate HUD contributors** (git author: **wizzydizzy**). MIT License, Copyright (c) 2026
  Dragons Gate HUD contributors.
- Layout, colors and art come from Dragon's Gate Wizard 1.05 BETA 7, © 2001 Ledbetter Associates.
  The art is not covered by this repository's MIT License.
- Full notices: [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
