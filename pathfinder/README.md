# Pathfinder for Mudlet

**Author** [Kaydow7](https://github.com/Kaydow7) · **Version** 0.1.1 · [Changelog](CHANGELOG.md)

[Download Pathfinder.mpackage](https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/pathfinder/dist/Pathfinder.mpackage)

Use `/walk` to preview a route to a room number, a unique room name or a saved shortcut. Pathfinder uses the rooms and exits already in your Mudlet map. It leaves the map unchanged and works independently of DGMapper.

## Install

1. Download the package above and install it through Mudlet’s **Package Manager**.
2. Move or type `look` to receive your current room through GMCP. Run `/walk here` to check it.
3. Open `/walk gui` to manage shortcuts, or type `/walk help` for the command list.

You need a Mudlet map with connected rooms and GMCP `Room.Info` from the game. If another package handles `/walk`, disable its alias before using Pathfinder.

## Try a route

At a room you want to return to, type `/walk mark home`. Move a few rooms away and type `/walk home` to preview the route. Each profile load starts in dry-run mode.

To follow the route, enter `/walk live on` and then `/walk home`. Use `/walk stop` to interrupt a walk and `/walk live off` to return to previews.

## Commands

```
/walk <room number>          walk to that room                      /walk 6241
/walk <shortcut>             walk to a saved shortcut               /walk huntingspot
/walk <room name>            the one room with exactly that name    /walk Hunter's Square
/walk stop                   stop the walk
/walk live on|off            LIVE sends real moves; off = dry-run (only prints the route)
/walk limit on|off           step limit (Walking page); off lets a walk be any length
/walk mark <name> [room]     save a shortcut: this room, or the room number given
/walk unmark <name>          delete a shortcut
/walk rename <old> <new>     rename a shortcut
/walk list                   list your shortcuts
/walk here                   your room now, and its shortcuts
/walk gui [off]              open or close the window
/walk help                   all of this
```
If a room name starts with one of the words above (e.g. a room called "Here ..."), walk to it by number.

## The window (`/walk gui`)

- **Shortcuts:** *This room* (where you are, its shortcuts, **[Add current room]**), *Add a room* (Name, Room,
  **[Add]**), and *Shortcuts* (one row each: **[Walk] [Remove]**, name, room number, room name and zone;
  `◄ here` marks the room you're in; Remove asks first).
- **Walking:** DRY-RUN / LIVE (asks first), step timeout, the step limit (turning it off asks first), longest
  walk, pause after each step, text size, and the walk in progress with **[Stop walk]**.

Before Mudlet 4.10 there are no input boxes: [Add current room] and [Add] put `/walk mark ` on your command line.

## Safety

- **Dry-run every time the profile loads:** a walk only prints its route until `/walk live on`.
- **Step limit on every time it loads** (120 steps by default). Off only until the next load.
- A LIVE walk sends one step, then waits for the game to report the next room. It stops when:
  the room is not the one expected · no new room within the step timeout (10 s) · the game refuses the
  direction · you (or another package) send a move · "You cannot do that while in combat!" ·
  "* Type-ahead queue full." · `/walk stop`, [Stop walk] or LIVE off. `[N sec. delay]` waits it out.
- It won't start while DGMapper is walking. If your DGMapper also answers `/walk`, keep only one of them.
- The route is Mudlet's shortest path (fewest steps). It doesn't know about danger, locked doors or timed
  passages: check a long route in dry-run first.

## Saved data

`<profile>/Pathfinder-data/settings.json` (timeout, limit, pause, text size) and `shortcuts.json`.
Each profile has its own (Mac and PC are separate). A file that can't be read is never saved over.
