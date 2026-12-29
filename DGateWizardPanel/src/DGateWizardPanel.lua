-- ================================================================
-- Title: DGateWizardPanel.lua
-- Purpose: Recreate the Dragon's Gate Wizard (2001) graphics panel in Mudlet
-- Author: Kaydow7
-- Notes: Layout, sizes, and colors come from Dragons Gate.exe v1.05 BETA 7.
--        Data comes from GMCP Char.Vitals, Char.Status, and Room.Info, an
--        "Obvious ...:" exits trigger, and a hidden "inf rel" lookup for
--        religion. Commands live in the "dgInterface" alias group.
--        Type "dgInterface help" in Mudlet for the command list.
-- Credits: The roundtime tracker and roundtime check are adapted from
--          Dragons Gate Player HUD (Dragons Gate HUD contributors),
--          https://github.com/wizzydizzy-ctrl/dragons-gate-player-hud,
--          MIT License. See the "Roundtime tracker" section for details.
--          The panel's look and art come from Dragon's Gate Wizard 1.05
--          BETA 7, (c) 2001 Ledbetter Associates; the art is not MIT.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

DGateWizardPanel = DGateWizardPanel or {}
local panel = DGateWizardPanel

-- ----------------------------------------------------------------
-- Package information (shown by "dgInterface help")
-- ----------------------------------------------------------------
panel.title = "Dragon's Gate Wizard Graphics Panel"
panel.author = "Kaydow7"
panel.version = "1.13.1"
panel.tagline = "Recreation of the 2001 Dragon's Gate Wizard status panel"
panel.description = "Rebuilds the Wizard's graphics panel with its original look and colors: "
  .. "status bars, compass, posture figure, weapon and shield icons, money, room number, "
  .. "and the character's name, race, religion, and class. Click the sword or shield icon to ready or "
  .. "sheathe it. Six sizes: classic, or 1 to 5 for bigger text, bars, and art. Roundtime adds up "
  .. "stacked delays (double attacks, fumbles); that logic is adapted from Dragons Gate Player HUD "
  .. "(github.com/wizzydizzy-ctrl/dragons-gate-player-hud, MIT License)."

--- Command list: shared by the help output and the package description.
panel.commandList = {
  { "dgInterface help", "Show this help: title, version, and commands" },
  { "dgInterface options", "Open the options window (or click the icon at the panel's left end)" },
  { "dgInterface size classic|1|2|3|4|5", "Change the panel size: classic, or 1 to 5 for bigger text" },
  { "dgInterface size", "List the sizes and show which one is in use" },
  { "dgInterface top", "Dock the panel at the top of the window" },
  { "dgInterface bottom", "Dock the panel at the bottom of the window" },
  { "dgInterface float on|off", "Float the panel so you can drag it anywhere, or dock it again (off by default)" },
  { "dgInterface show", "Show the panel" },
  { "dgInterface hide", "Hide the panel and give the space back" },
  { "dgInterface compass on|off", "Turn walking by clicking compass arrows on or off" },
  { "dgInterface dryrun on|off", "Print compass, weapon, and shield commands instead of sending them" },
  { "dgInterface rtcheck on|off", "Quietly send 'delay' after roundtime starts and correct the RT bar to the game's count" },
  { "dgInterface numbers on|off", "Show current/max numbers beside the bars (on by default)" },
  { "dgInterface religion", "Look up religion now (runs inf rel, output hidden)" },
  { "dgInterface autoreligion on|off", "Look up religion automatically when a character loads" },
  { "dgInterface posture stand|sit|kneel|lie|dead|clear", "Set the posture figure (GMCP and the kneel message update it automatically)" },
  { "dgInterface set weapon [name]", "Set the weapon the sword icon readies and sheathes when clicked" },
  { "dgInterface set shield [name]", "Set the shield the shield icon readies and sheathes when clicked" },
  { "dgInterface set weapon|shield", "Show the name that is set (add clear to remove it)" },
  { "dgInterface weapon on|off", "Test: light or grey out the sword icon (GMCP updates it automatically)" },
  { "dgInterface shield on|off", "Test: light or grey out the shield icon (GMCP updates it automatically)" },
  { "dgInterface version", "Show your version and check the update file for a newer one" },
  { "dgInterface update", "Install the package found at the update path" },
  { "dgInterface path [file or folder]", "Set where to look for the update (.mpackage file or its folder)" },
  { "dgInterface path", "Show the current update path" },
  { "dgInterface pause debug on|off", "Print the timing of commands, prompts, delay lines, and GMCP updates" },
  { "dgInterface test", "Fill the panel with sample values" },
  { "dgInterface preview", "Show everything on and at its largest values to check the layout" },
  { "dgInterface refresh", "Re-read the current GMCP data (also clears preview values)" },
  { "dgInterface remove", "Stop the panel until the profile reloads" },
}

-- ----------------------------------------------------------------
-- Constants (colors and parts; positions come from the size layouts below)
-- ----------------------------------------------------------------
panel.packageName = "DGateWizardPanel"
panel.backgroundColor = "#5f5f5f"
panel.wellColor = "#4a4a4a"
panel.wellBorder = "#2e2e2e"
panel.separatorColor = "#505050"

--- Horizontal status bars: label and fill color.
panel.barSpecs = {
  { key = "hp",      label = "Hp:",     color = "#5adc5a" },
  { key = "fatigue", label = "Ftg:",    color = "#e66e6e" },
  { key = "weight",  label = "Weight:", color = "#dcf082" },
  { key = "psi",     label = "Psi:",    color = "#c8a0f0" },
  { key = "web",     label = "Web:",    color = "#e68c55" },
}

--- Bars that show current/max numbers beside them (not RT or Pause, which are too narrow).
--- Value = the purpose word used in the number label's control name.
panel.barTextKeys = { hp = "Health", fatigue = "Fatigue", weight = "Weight", psi = "Psi", web = "Web" }

--- Bars hidden, with their label, when the character's max for them is 0.
panel.hideWhenZeroMax = { psi = "psi_max", web = "web_max" }

--- Pause: counts up from your last command until the game's next ">" prompt.
--- The prompt only comes once the game has worked through everything you sent.
panel.pauseScaleSeconds = 10    -- the Pause bar is full at this many seconds
panel.pauseLimitSeconds = 30    -- stop counting here if no prompt ever comes
panel.patterns = {
  delay = [=[\[(\d+) sec\. delay\]]=],
  remaining = [=[You have (\d+) second(?:\(s\)|s)? remaining!]=],   -- "[3 sec. delay]": an action started, RT is N seconds
  prompt = [=[^\s*>]=],                     -- the game's prompt line
}

--- GMCP Char.Vitals "position" codes for the posture figure.
panel.positionPostures = { [0] = "stand", [1] = "lie", [2] = "sit" }

--- Vertical bars on the right: label and fill color.
panel.vBarSpecs = {
  { key = "rt",    label = "RT:",    color = "#fa5a5a" },
  { key = "pause", label = "Pause:", color = "#c878be" },
}

--- Gold / Silver / Room readouts.
panel.readoutSpecs = {
  { key = "gold",   label = "Gold:" },
  { key = "silver", label = "Silver:" },
  { key = "room",   label = "Room:" },
}

--- Layout version. Bump when the set of panel parts changes so a reinstall rebuilds it.
--- It is also part of every control's name: Mudlet labels are global by name, so a
--- new version must never reuse a name still held by an older version's hidden label.
panel.uiVersion = 11

--- Character block cells: two rows, two columns.
panel.characterCells = {
  { key = "name",     purpose = "Name",     caption = "Name:" },
  { key = "religion", purpose = "Religion", caption = "Religion:" },
  { key = "race",     purpose = "Race",     caption = "Race:" },
  { key = "class",    purpose = "Class",    caption = "Class:" },
}

--- Compass arrows (each is a clickable tile over the compass image).
panel.compassDirections = { "up", "out", "down", "nw", "n", "ne", "w", "e", "sw", "s", "se" }

--- Words that can appear in an exits list, mapped to compass keys.
panel.directionWords = {
  north = "n", n = "n", northeast = "ne", ne = "ne", east = "e", e = "e",
  southeast = "se", se = "se", south = "s", s = "s", southwest = "sw", sw = "sw",
  west = "w", w = "w", northwest = "nw", nw = "nw",
  up = "up", u = "up", down = "down", d = "down", out = "out",
}

panel.postureImages = {
  stand = "posture_stand.png", sit = "posture_sit.png", kneel = "posture_kneel.png",
  lie = "posture_lie.png", dead = "posture_dead.png",
}

-- ----------------------------------------------------------------
-- Panel sizes: classic, then 1 to 5 (bigger text). Every position and size
-- is worked out in advance from Arial text widths so nothing overlaps.
-- ----------------------------------------------------------------
panel.sizeOrder = { "classic", "1", "2", "3", "4", "5" }

-- [GENERATED LAYOUTS BEGIN: made by layouts.py, do not edit by hand]
panel.sizeLayouts = {
  ["classic"] = {
    summary = "12 px text, one row (original layout)", fontSize = 12, height = 62, width = 1232, artDir = "", boxPadding = 3,
    separatorY = nil,
    appIcon = { x = 4, y = 15, w = 32, h = 32 },
    compass = { x = 420, y = 10, w = 62, h = 43 },
    posture = { x = 500, y = 17, w = 46, h = 38 },
    sword = { x = 506, y = 3, w = 14, h = 14 },
    shield = { x = 526, y = 3, w = 14, h = 14 },
    rtNumber = { x = 710, y = 26, w = 24, h = 14 },
    pauseNumber = { x = 774, y = 26, w = 25, h = 14 },
    bars = {
      hp = { caption = { x = 42, y = 4, w = 58, h = 16 }, bar = { x = 104, y = 4, w = 60, h = 16 }, numbers = { x = 170, y = 4, w = 70, h = 16 } },
      fatigue = { caption = { x = 42, y = 24, w = 58, h = 16 }, bar = { x = 104, y = 24, w = 60, h = 16 }, numbers = { x = 170, y = 24, w = 70, h = 16 } },
      weight = { caption = { x = 42, y = 42, w = 58, h = 16 }, bar = { x = 104, y = 42, w = 60, h = 16 }, numbers = { x = 170, y = 42, w = 70, h = 16 } },
      psi = { caption = { x = 208, y = 4, w = 58, h = 16 }, bar = { x = 270, y = 4, w = 60, h = 16 }, numbers = { x = 336, y = 4, w = 70, h = 16 } },
      web = { caption = { x = 208, y = 24, w = 58, h = 16 }, bar = { x = 270, y = 24, w = 60, h = 16 }, numbers = { x = 336, y = 24, w = 70, h = 16 } },
    },
    vbars = {
      rt = { caption = { x = 686, y = 1, w = 24, h = 14 }, bar = { x = 690, y = 15, w = 16, h = 36 } },
      pause = { caption = { x = 744, y = 1, w = 40, h = 14 }, bar = { x = 754, y = 15, w = 16, h = 36 } },
    },
    readouts = {
      gold = { caption = { x = 570, y = 4, w = 46, h = 15 }, box = { x = 620, y = 4, w = 60, h = 15 } },
      silver = { caption = { x = 570, y = 21, w = 46, h = 15 }, box = { x = 620, y = 21, w = 60, h = 15 } },
      room = { caption = { x = 570, y = 38, w = 46, h = 15 }, box = { x = 620, y = 38, w = 60, h = 15 } },
    },
    character = {
      name = { caption = { x = 800, y = 13, w = 44, h = 16 }, value = { x = 844, y = 13, w = 160, h = 16 } },
      religion = { caption = { x = 1014, y = 13, w = 62, h = 16 }, value = { x = 1076, y = 13, w = 150, h = 16 } },
      race = { caption = { x = 800, y = 32, w = 44, h = 16 }, value = { x = 844, y = 32, w = 160, h = 16 } },
      class = { caption = { x = 1014, y = 32, w = 62, h = 16 }, value = { x = 1076, y = 32, w = 150, h = 16 } },
    },
    tiles = {
      up = { x = 424, y = 13, w = 13, h = 13 },
      out = { x = 426, y = 27, w = 9, h = 9 },
      down = { x = 424, y = 37, w = 13, h = 13 },
      nw = { x = 443, y = 15, w = 9, h = 9 },
      n = { x = 453, y = 13, w = 13, h = 13 },
      ne = { x = 467, y = 15, w = 9, h = 9 },
      w = { x = 441, y = 25, w = 13, h = 13 },
      e = { x = 465, y = 25, w = 13, h = 13 },
      sw = { x = 443, y = 39, w = 9, h = 9 },
      s = { x = 453, y = 37, w = 13, h = 13 },
      se = { x = 467, y = 39, w = 9, h = 9 },
    },
  },
  ["1"] = {
    summary = "14 px text, one row", fontSize = 14, height = 80, width = 1413, artDir = "s117/", boxPadding = 5,
    separatorY = nil,
    appIcon = { x = 7, y = 21, w = 37, h = 37 },
    compass = { x = 452, y = 15, w = 73, h = 50 },
    posture = { x = 544, y = 18, w = 54, h = 44 },
    sword = { x = 603, y = 21, w = 16, h = 16 },
    shield = { x = 603, y = 42, w = 16, h = 16 },
    rtNumber = { x = 804, y = 37, w = 18, h = 22 },
    pauseNumber = { x = 877, y = 37, w = 30, h = 22 },
    bars = {
      hp = { caption = { x = 63, y = 7, w = 48, h = 22 }, bar = { x = 116, y = 9, w = 70, h = 18 }, numbers = { x = 193, y = 7, w = 53, h = 22 } },
      fatigue = { caption = { x = 63, y = 29, w = 48, h = 22 }, bar = { x = 116, y = 31, w = 70, h = 18 }, numbers = { x = 193, y = 29, w = 53, h = 22 } },
      weight = { caption = { x = 63, y = 51, w = 48, h = 22 }, bar = { x = 116, y = 53, w = 70, h = 18 }, numbers = { x = 193, y = 51, w = 53, h = 22 } },
      psi = { caption = { x = 265, y = 7, w = 33, h = 22 }, bar = { x = 303, y = 9, w = 70, h = 18 }, numbers = { x = 380, y = 7, w = 53, h = 22 } },
      web = { caption = { x = 265, y = 29, w = 33, h = 22 }, bar = { x = 303, y = 31, w = 70, h = 18 }, numbers = { x = 380, y = 29, w = 53, h = 22 } },
    },
    vbars = {
      rt = { caption = { x = 779, y = 7, w = 21, h = 22 }, bar = { x = 780, y = 29, w = 19, h = 39 } },
      pause = { caption = { x = 831, y = 7, w = 44, h = 22 }, bar = { x = 843, y = 29, w = 19, h = 39 } },
    },
    readouts = {
      gold = { caption = { x = 638, y = 7, w = 42, h = 22 }, box = { x = 685, y = 8, w = 75, h = 20 } },
      silver = { caption = { x = 638, y = 29, w = 42, h = 22 }, box = { x = 685, y = 30, w = 75, h = 20 } },
      room = { caption = { x = 638, y = 51, w = 42, h = 22 }, box = { x = 685, y = 52, w = 75, h = 20 } },
    },
    character = {
      name = { caption = { x = 926, y = 18, w = 55, h = 22 }, value = { x = 988, y = 18, w = 169, h = 22 } },
      religion = { caption = { x = 1176, y = 18, w = 55, h = 22 }, value = { x = 1238, y = 18, w = 169, h = 22 } },
      race = { caption = { x = 926, y = 40, w = 55, h = 22 }, value = { x = 988, y = 40, w = 169, h = 22 } },
      class = { caption = { x = 1176, y = 40, w = 55, h = 22 }, value = { x = 1238, y = 40, w = 169, h = 22 } },
    },
    tiles = {
      up = { x = 457, y = 19, w = 15, h = 15 },
      out = { x = 459, y = 35, w = 11, h = 11 },
      down = { x = 457, y = 47, w = 15, h = 15 },
      nw = { x = 479, y = 21, w = 11, h = 11 },
      n = { x = 491, y = 19, w = 15, h = 15 },
      ne = { x = 507, y = 21, w = 11, h = 11 },
      w = { x = 477, y = 33, w = 15, h = 15 },
      e = { x = 505, y = 33, w = 15, h = 15 },
      sw = { x = 479, y = 49, w = 11, h = 11 },
      s = { x = 491, y = 47, w = 15, h = 15 },
      se = { x = 507, y = 49, w = 11, h = 11 },
    },
  },
  ["2"] = {
    summary = "16 px text, one row", fontSize = 16, height = 91, width = 1589, artDir = "s125/", boxPadding = 5,
    separatorY = nil,
    appIcon = { x = 8, y = 25, w = 40, h = 40 },
    compass = { x = 510, y = 18, w = 78, h = 54 },
    posture = { x = 609, y = 21, w = 58, h = 48 },
    sword = { x = 672, y = 25, w = 18, h = 18 },
    shield = { x = 672, y = 48, w = 18, h = 18 },
    rtNumber = { x = 896, y = 43, w = 20, h = 25 },
    pauseNumber = { x = 979, y = 43, w = 34, h = 25 },
    bars = {
      hp = { caption = { x = 69, y = 8, w = 55, h = 25 }, bar = { x = 129, y = 10, w = 80, h = 20 }, numbers = { x = 217, y = 8, w = 60, h = 25 } },
      fatigue = { caption = { x = 69, y = 33, w = 55, h = 25 }, bar = { x = 129, y = 35, w = 80, h = 20 }, numbers = { x = 217, y = 33, w = 60, h = 25 } },
      weight = { caption = { x = 69, y = 58, w = 55, h = 25 }, bar = { x = 129, y = 60, w = 80, h = 20 }, numbers = { x = 217, y = 58, w = 60, h = 25 } },
      psi = { caption = { x = 298, y = 8, w = 38, h = 25 }, bar = { x = 341, y = 10, w = 80, h = 20 }, numbers = { x = 429, y = 8, w = 60, h = 25 } },
      web = { caption = { x = 298, y = 33, w = 38, h = 25 }, bar = { x = 341, y = 35, w = 80, h = 20 }, numbers = { x = 429, y = 33, w = 60, h = 25 } },
    },
    vbars = {
      rt = { caption = { x = 869, y = 8, w = 24, h = 25 }, bar = { x = 870, y = 33, w = 21, h = 45 } },
      pause = { caption = { x = 927, y = 8, w = 50, h = 25 }, bar = { x = 941, y = 33, w = 21, h = 45 } },
    },
    readouts = {
      gold = { caption = { x = 711, y = 8, w = 48, h = 25 }, box = { x = 764, y = 9, w = 84, h = 22 } },
      silver = { caption = { x = 711, y = 33, w = 48, h = 25 }, box = { x = 764, y = 34, w = 84, h = 22 } },
      room = { caption = { x = 711, y = 58, w = 48, h = 25 }, box = { x = 764, y = 59, w = 84, h = 22 } },
    },
    character = {
      name = { caption = { x = 1034, y = 20, w = 63, h = 25 }, value = { x = 1105, y = 20, w = 193, h = 25 } },
      religion = { caption = { x = 1319, y = 20, w = 63, h = 25 }, value = { x = 1390, y = 20, w = 193, h = 25 } },
      race = { caption = { x = 1034, y = 45, w = 63, h = 25 }, value = { x = 1105, y = 45, w = 193, h = 25 } },
      class = { caption = { x = 1319, y = 45, w = 63, h = 25 }, value = { x = 1390, y = 45, w = 193, h = 25 } },
    },
    tiles = {
      up = { x = 515, y = 22, w = 16, h = 16 },
      out = { x = 518, y = 39, w = 11, h = 11 },
      down = { x = 515, y = 52, w = 16, h = 16 },
      nw = { x = 539, y = 24, w = 11, h = 11 },
      n = { x = 551, y = 22, w = 16, h = 16 },
      ne = { x = 569, y = 24, w = 11, h = 11 },
      w = { x = 536, y = 37, w = 16, h = 16 },
      e = { x = 566, y = 37, w = 16, h = 16 },
      sw = { x = 539, y = 54, w = 11, h = 11 },
      s = { x = 551, y = 52, w = 16, h = 16 },
      se = { x = 569, y = 54, w = 11, h = 11 },
    },
  },
  ["3"] = {
    summary = "16 px text, two rows", fontSize = 16, height = 157, width = 1019, artDir = "s125/", boxPadding = 5,
    separatorY = 91,
    appIcon = { x = 8, y = 25, w = 40, h = 40 },
    compass = { x = 510, y = 18, w = 78, h = 54 },
    posture = { x = 609, y = 21, w = 58, h = 48 },
    sword = { x = 672, y = 25, w = 18, h = 18 },
    shield = { x = 672, y = 48, w = 18, h = 18 },
    rtNumber = { x = 896, y = 43, w = 20, h = 25 },
    pauseNumber = { x = 979, y = 43, w = 34, h = 25 },
    bars = {
      hp = { caption = { x = 69, y = 8, w = 55, h = 25 }, bar = { x = 129, y = 10, w = 80, h = 20 }, numbers = { x = 217, y = 8, w = 60, h = 25 } },
      fatigue = { caption = { x = 69, y = 33, w = 55, h = 25 }, bar = { x = 129, y = 35, w = 80, h = 20 }, numbers = { x = 217, y = 33, w = 60, h = 25 } },
      weight = { caption = { x = 69, y = 58, w = 55, h = 25 }, bar = { x = 129, y = 60, w = 80, h = 20 }, numbers = { x = 217, y = 58, w = 60, h = 25 } },
      psi = { caption = { x = 298, y = 8, w = 38, h = 25 }, bar = { x = 341, y = 10, w = 80, h = 20 }, numbers = { x = 429, y = 8, w = 60, h = 25 } },
      web = { caption = { x = 298, y = 33, w = 38, h = 25 }, bar = { x = 341, y = 35, w = 80, h = 20 }, numbers = { x = 429, y = 33, w = 60, h = 25 } },
    },
    vbars = {
      rt = { caption = { x = 869, y = 8, w = 24, h = 25 }, bar = { x = 870, y = 33, w = 21, h = 45 } },
      pause = { caption = { x = 927, y = 8, w = 50, h = 25 }, bar = { x = 941, y = 33, w = 21, h = 45 } },
    },
    readouts = {
      gold = { caption = { x = 711, y = 8, w = 48, h = 25 }, box = { x = 764, y = 9, w = 84, h = 22 } },
      silver = { caption = { x = 711, y = 33, w = 48, h = 25 }, box = { x = 764, y = 34, w = 84, h = 22 } },
      room = { caption = { x = 711, y = 58, w = 48, h = 25 }, box = { x = 764, y = 59, w = 84, h = 22 } },
    },
    character = {
      name = { caption = { x = 69, y = 99, w = 63, h = 25 }, value = { x = 140, y = 99, w = 193, h = 25 } },
      religion = { caption = { x = 354, y = 99, w = 63, h = 25 }, value = { x = 425, y = 99, w = 193, h = 25 } },
      race = { caption = { x = 69, y = 124, w = 63, h = 25 }, value = { x = 140, y = 124, w = 193, h = 25 } },
      class = { caption = { x = 354, y = 124, w = 63, h = 25 }, value = { x = 425, y = 124, w = 193, h = 25 } },
    },
    tiles = {
      up = { x = 515, y = 22, w = 16, h = 16 },
      out = { x = 518, y = 39, w = 11, h = 11 },
      down = { x = 515, y = 52, w = 16, h = 16 },
      nw = { x = 539, y = 24, w = 11, h = 11 },
      n = { x = 551, y = 22, w = 16, h = 16 },
      ne = { x = 569, y = 24, w = 11, h = 11 },
      w = { x = 536, y = 37, w = 16, h = 16 },
      e = { x = 566, y = 37, w = 16, h = 16 },
      sw = { x = 539, y = 54, w = 11, h = 11 },
      s = { x = 551, y = 52, w = 16, h = 16 },
      se = { x = 569, y = 54, w = 11, h = 11 },
    },
  },
  ["4"] = {
    summary = "18 px text, two rows", fontSize = 18, height = 176, width = 1163, artDir = "s150/", boxPadding = 6,
    separatorY = 102,
    appIcon = { x = 9, y = 27, w = 48, h = 48 },
    compass = { x = 578, y = 18, w = 93, h = 65 },
    posture = { x = 695, y = 22, w = 69, h = 57 },
    sword = { x = 770, y = 27, w = 21, h = 21 },
    shield = { x = 770, y = 54, w = 21, h = 21 },
    rtNumber = { x = 1025, y = 48, w = 23, h = 28 },
    pauseNumber = { x = 1119, y = 48, w = 38, h = 28 },
    bars = {
      hp = { caption = { x = 81, y = 9, w = 61, h = 28 }, bar = { x = 148, y = 12, w = 90, h = 22 }, numbers = { x = 247, y = 9, w = 68, h = 28 } },
      fatigue = { caption = { x = 81, y = 37, w = 61, h = 28 }, bar = { x = 148, y = 40, w = 90, h = 22 }, numbers = { x = 247, y = 37, w = 68, h = 28 } },
      weight = { caption = { x = 81, y = 65, w = 61, h = 28 }, bar = { x = 148, y = 68, w = 90, h = 22 }, numbers = { x = 247, y = 65, w = 68, h = 28 } },
      psi = { caption = { x = 339, y = 9, w = 42, h = 28 }, bar = { x = 387, y = 12, w = 90, h = 22 }, numbers = { x = 486, y = 9, w = 68, h = 28 } },
      web = { caption = { x = 339, y = 37, w = 42, h = 28 }, bar = { x = 387, y = 40, w = 90, h = 22 }, numbers = { x = 486, y = 37, w = 68, h = 28 } },
    },
    vbars = {
      rt = { caption = { x = 994, y = 9, w = 27, h = 28 }, bar = { x = 995, y = 37, w = 24, h = 50 } },
      pause = { caption = { x = 1060, y = 9, w = 57, h = 28 }, bar = { x = 1076, y = 37, w = 24, h = 50 } },
    },
    readouts = {
      gold = { caption = { x = 815, y = 9, w = 54, h = 28 }, box = { x = 875, y = 11, w = 95, h = 25 } },
      silver = { caption = { x = 815, y = 37, w = 54, h = 28 }, box = { x = 875, y = 39, w = 95, h = 25 } },
      room = { caption = { x = 815, y = 65, w = 54, h = 28 }, box = { x = 875, y = 67, w = 95, h = 25 } },
    },
    character = {
      name = { caption = { x = 81, y = 111, w = 71, h = 28 }, value = { x = 161, y = 111, w = 217, h = 28 } },
      religion = { caption = { x = 402, y = 111, w = 71, h = 28 }, value = { x = 482, y = 111, w = 217, h = 28 } },
      race = { caption = { x = 81, y = 139, w = 71, h = 28 }, value = { x = 161, y = 139, w = 217, h = 28 } },
      class = { caption = { x = 402, y = 139, w = 71, h = 28 }, value = { x = 482, y = 139, w = 217, h = 28 } },
    },
    tiles = {
      up = { x = 584, y = 23, w = 20, h = 20 },
      out = { x = 587, y = 44, w = 14, h = 14 },
      down = { x = 584, y = 59, w = 20, h = 20 },
      nw = { x = 613, y = 26, w = 14, h = 14 },
      n = { x = 628, y = 23, w = 20, h = 20 },
      ne = { x = 649, y = 26, w = 14, h = 14 },
      w = { x = 610, y = 41, w = 20, h = 20 },
      e = { x = 646, y = 41, w = 20, h = 20 },
      sw = { x = 613, y = 62, w = 14, h = 14 },
      s = { x = 628, y = 59, w = 20, h = 20 },
      se = { x = 649, y = 62, w = 14, h = 14 },
    },
  },
  ["5"] = {
    summary = "20 px text, two rows, crisp 2x art", fontSize = 20, height = 195, width = 1342, artDir = "s200/", boxPadding = 7,
    separatorY = 113,
    appIcon = { x = 10, y = 24, w = 64, h = 64 },
    compass = { x = 654, y = 13, w = 124, h = 86 },
    posture = { x = 805, y = 18, w = 92, h = 76 },
    sword = { x = 904, y = 25, w = 28, h = 28 },
    shield = { x = 904, y = 60, w = 28, h = 28 },
    rtNumber = { x = 1192, y = 53, w = 25, h = 31 },
    pauseNumber = { x = 1295, y = 53, w = 41, h = 31 },
    bars = {
      hp = { caption = { x = 101, y = 10, w = 68, h = 31 }, bar = { x = 176, y = 13, w = 100, h = 24 }, numbers = { x = 286, y = 10, w = 75, h = 31 } },
      fatigue = { caption = { x = 101, y = 41, w = 68, h = 31 }, bar = { x = 176, y = 44, w = 100, h = 24 }, numbers = { x = 286, y = 41, w = 75, h = 31 } },
      weight = { caption = { x = 101, y = 72, w = 68, h = 31 }, bar = { x = 176, y = 75, w = 100, h = 24 }, numbers = { x = 286, y = 72, w = 75, h = 31 } },
      psi = { caption = { x = 388, y = 10, w = 47, h = 31 }, bar = { x = 442, y = 13, w = 100, h = 24 }, numbers = { x = 552, y = 10, w = 75, h = 31 } },
      web = { caption = { x = 388, y = 41, w = 47, h = 31 }, bar = { x = 442, y = 44, w = 100, h = 24 }, numbers = { x = 552, y = 41, w = 75, h = 31 } },
    },
    vbars = {
      rt = { caption = { x = 1157, y = 10, w = 30, h = 31 }, bar = { x = 1158, y = 41, w = 27, h = 55 } },
      pause = { caption = { x = 1230, y = 10, w = 63, h = 31 }, bar = { x = 1248, y = 41, w = 27, h = 55 } },
    },
    readouts = {
      gold = { caption = { x = 959, y = 10, w = 59, h = 31 }, box = { x = 1025, y = 12, w = 105, h = 28 } },
      silver = { caption = { x = 959, y = 41, w = 59, h = 31 }, box = { x = 1025, y = 43, w = 105, h = 28 } },
      room = { caption = { x = 959, y = 72, w = 59, h = 31 }, box = { x = 1025, y = 74, w = 105, h = 28 } },
    },
    character = {
      name = { caption = { x = 101, y = 123, w = 78, h = 31 }, value = { x = 189, y = 123, w = 240, h = 31 } },
      religion = { caption = { x = 456, y = 123, w = 78, h = 31 }, value = { x = 544, y = 123, w = 240, h = 31 } },
      race = { caption = { x = 101, y = 154, w = 78, h = 31 }, value = { x = 189, y = 154, w = 240, h = 31 } },
      class = { caption = { x = 456, y = 154, w = 78, h = 31 }, value = { x = 544, y = 154, w = 240, h = 31 } },
    },
    tiles = {
      up = { x = 662, y = 19, w = 26, h = 26 },
      out = { x = 666, y = 47, w = 18, h = 18 },
      down = { x = 662, y = 67, w = 26, h = 26 },
      nw = { x = 700, y = 23, w = 18, h = 18 },
      n = { x = 720, y = 19, w = 26, h = 26 },
      ne = { x = 748, y = 23, w = 18, h = 18 },
      w = { x = 696, y = 43, w = 26, h = 26 },
      e = { x = 744, y = 43, w = 26, h = 26 },
      sw = { x = 700, y = 71, w = 18, h = 18 },
      s = { x = 720, y = 67, w = 26, h = 26 },
      se = { x = 748, y = 71, w = 18, h = 18 },
    },
  },
}
-- [GENERATED LAYOUTS END]

-- ----------------------------------------------------------------
-- Settings (persisted) and live state (kept across script reloads)
-- ----------------------------------------------------------------
panel.defaults = {
  -- Colors changed on the Colors page of the options window (the Wizard's own by default)
  colors = { background = panel.backgroundColor, text = "#ffffff", boxes = panel.wellColor },
  position = "top",          -- "top" or "bottom"
  isFloating = false,        -- true = the panel's window floats instead of docking at "position"
  size = "classic",          -- "classic" or "1" to "5" (see panel.sizeOrder)
  isVisible = true,
  isCompassClickable = true, -- clicking a lit arrow walks that way
  isDryRun = false,          -- true = print compass, weapon, and shield commands instead of sending
  isShowingBarNumbers = true, -- current/max text inside the five main bars
  -- TODO verify in game: commands sent by compass clicks
  compassCommands = {
    n = "n", ne = "ne", e = "e", se = "se", s = "s", sw = "sw", w = "w", nw = "nw",
    up = "up", down = "down", out = "out",
  },
  -- GMCP Char.Vitals field names: {current, max}
  -- hp/fatigue/psi/web/gold/silver/roundtime are confirmed; weight is NOT.
  vitalFields = {
    hp = { "hp", "hp_max" },
    fatigue = { "fatigue", "fatigue_max" },
    psi = { "psi", "psi_max" },
    web = { "web", "web_max" },
    weight = { "carry", "carry_max" },
  },
  -- GMCP Char.Vitals fields for the weapon and shield icons (true = readied).
  -- Matched without regard to capitals; "sheild" is accepted as reported.
  weaponReadyFields = { "weapon_readied", "weapon_ready" },
  shieldReadyFields = { "shield_ready", "sheild_ready", "shield_readied" },
  -- Names used when the sword or shield icon is clicked (nil = not set yet).
  weaponName = nil,
  shieldName = nil,
  -- Clicking a lit icon puts the item away; clicking a grey icon readies it. %s = the name.
  readyCommand = "ready %s",
  sheathCommand = "sheath %s",
  -- GMCP Char.Status field names for the character block (all confirmed).
  characterFields = {
    name = "name", surname = "surname", race = "race", class = "class",
  },
  -- Roundtime check: after delay lines, quietly send this and correct RT to the reply (off by default).
  isRtCheck = false,
  rtCheckCommand = "delay",
  -- Religion is not in GMCP; it comes from this command, run with its output hidden.
  isAutoReligion = true,
  religionCommand = "inf rel",
  -- Where to look for a newer DGateWizardPanel.mpackage (nil = default folder).
  updatePath = nil,
}

-- [PSEUDO] The bars' default colors come from the bar lists above
for _, specs in ipairs({ panel.barSpecs, panel.vBarSpecs }) do
  for _, spec in ipairs(specs) do panel.defaults.colors[spec.key] = spec.color end
end

panel.settings = panel.settings or {}
panel.state = panel.state or {
  exits = {},
  rtMax = 0,
  isRtTicking = false,
}
-- [PSEUDO] Religion lookup state (added in 1.2.0; filled in for older saved state too)
panel.state.religionTriggerIds = panel.state.religionTriggerIds or {}
-- [PSEUDO] Roundtime tracker and check state (added in 1.10.0)
panel.state.rt = panel.state.rt or { deadline = 0, nowSeen = 0 }
panel.state.rtCheck = panel.state.rtCheck or { pending = {} }
-- [PSEUDO] Pause state (added in 1.8.0)
panel.state.pause = panel.state.pause or { isCounting = false, isTicking = false, isDebug = false }
panel.ui = panel.ui or {}
panel.handlerIds = panel.handlerIds or {}

-- ----------------------------------------------------------------
-- Helpers
-- ----------------------------------------------------------------

--- Settings the user changes with dgInterface commands; only these are restored from disk.
panel.userSettingKeys = {
  position = true, size = true, isVisible = true, isCompassClickable = true,
  isDryRun = true, isShowingBarNumbers = true, isAutoReligion = true, updatePath = true,
  weaponName = true, shieldName = true, isRtCheck = true, colors = true,
  isFloating = true,
}

--- Path of the settings file inside the Mudlet profile folder.
---@return string
function panel.settingsPath()
  return getMudletHomeDir() .. "/" .. panel.packageName .. "_settings.lua"
end

--- Full path of a packaged image.
---@param fileName string
---@return string
function panel.imagePath(fileName)
  -- [PSEUDO] Each size has its own pre-scaled art (classic uses images/ itself)
  return getMudletHomeDir() .. "/" .. panel.packageName .. "/images/" .. panel.currentLayout().artDir .. fileName
end

--- The layout table for the current size (classic if the setting is unknown).
---@return table
function panel.currentLayout()
  local size = panel.settings and panel.settings.size
  return panel.sizeLayouts[size] or panel.sizeLayouts["classic"]
end

--- Prints a panel message in the main window (never sent to the game).
---@param message string
function panel.say(message)
  cecho("<dim_grey>[dgInterface]<reset> " .. message .. "\n")
end

--- Turns "#5adc5a", "5adc5a" or a Mudlet color name into "#rrggbb".
---@param input any
---@return string|nil
function panel.parseColor(input)
  if type(input) ~= "string" then return nil end
  local text = input:lower():match("^%s*(.-)%s*$")
  local hex = text:match("^#?(%x%x%x%x%x%x)$")
  if hex then return "#" .. hex end
  local named = type(color_table) == "table" and color_table[(text:gsub("%s+", "_"))]
  if type(named) == "table" and named[1] and named[2] and named[3] then
    return string.format("#%02x%02x%02x", named[1], named[2], named[3])
  end
  return nil
end

--- Loads saved settings and fills any missing keys from the defaults.
function panel.loadSettings()
  local tempSaved = {}
  -- [PSEUDO] Read the saved table if one exists
  if io.exists(panel.settingsPath()) then
    pcall(table.load, panel.settingsPath(), tempSaved)
  end
  -- [PSEUDO] Start from defaults, then overlay only the switches the user sets.
  -- Field names and commands always come from the current version, so an
  -- update (e.g. weight -> carry) is never overridden by an older saved file.
  local output = table.deepcopy(panel.defaults)
  for key, _ in pairs(panel.userSettingKeys) do
    if tempSaved[key] ~= nil then
      output[key] = tempSaved[key]
    end
  end
  -- [PSEUDO] A missing or damaged color falls back to the Wizard's own
  local savedColors = type(tempSaved.colors) == "table" and tempSaved.colors or {}
  output.colors = {}
  for name, color in pairs(panel.defaults.colors) do
    output.colors[name] = panel.parseColor(savedColors[name]) or color
  end
  panel.settings = output
end

--- Writes the current settings to disk.
function panel.saveSettings()
  pcall(table.save, panel.settingsPath(), panel.settings)
  -- [PSEUDO] A typed command shows in the options window too, if it is open
  if panel.refreshOptions then panel.refreshOptions() end
end

--- Converts a value to a number, or nil if it is not numeric.
---@param input any
---@return number|nil
local function toNumber(input)
  return tonumber(input)
end

--- Adds thousands separators to a whole number.
---@param input number
---@return string
local function formatNumber(input)
  local temp = tostring(math.floor(input))
  local output = temp:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (output:gsub("^,", ""))
end

local function wellStyle()
  return string.format("background-color: %s; border: 1px solid %s;", panel.settings.colors.boxes, panel.wellBorder)
end

--- Style for plain text labels at the current size.
local function textStyle()
  return string.format([[background-color: rgba(0,0,0,0); color: %s; font-family: Arial; font-size: %dpx;]],
    panel.settings.colors.text, panel.currentLayout().fontSize)
end

--- Style for the Gold / Silver / Room boxes at the current size.
local function boxStyle()
  local layout = panel.currentLayout()
  return wellStyle() .. string.format(" color: %s; font-family: Arial; font-size: %dpx; padding-right: %dpx;",
    panel.settings.colors.text, layout.fontSize, layout.boxPadding)
end

--- Escapes text for Qt rich text so names with < > & show as typed.
---@param input any
---@return string
local function escapeHtml(input)
  return (tostring(input):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

panel.escapeHtml = escapeHtml

local alignWords = { l = "left", r = "right", c = "center" }

--- Writes text into a label at the current size's font size.
--- A Geyser label's own echo wraps text in a fixed font size that overrides the
--- style sheet, so every size used to draw the same small text. Writing the HTML
--- directly puts this size's pixel font size on the text itself.
---@param label table Geyser label
---@param inputText string|nil
---@param align string|nil "l", "r", or "c" (kept from the last call when nil)
function panel.setText(label, inputText, align)
  if not label then return end
  -- [PSEUDO] Remember the text so a size change can redraw it
  label.dgText = inputText or ""
  label.dgAlign = align or label.dgAlign or "l"
  local html = string.format([[<div align="%s" style="font-family: Arial; font-size: %dpx; color: %s;">%s</div>]],
    alignWords[label.dgAlign] or "left", panel.currentLayout().fontSize, panel.settings.colors.text, escapeHtml(label.dgText))
  echo(label.name, html)
end

--- Adds a label to the list redrawn on every size change.
---@param label table
---@return table label
local function trackText(label)
  panel.ui.textLabels = panel.ui.textLabels or {}
  panel.ui.textLabels[#panel.ui.textLabels + 1] = label
  return label
end

-- ----------------------------------------------------------------
-- Building the panel: every part is made once; applyLayout() places and sizes it
-- ----------------------------------------------------------------

--- Control name for this layout version, e.g. "lblWizardHealthNumbers" -> "lblWizardHealthNumbersV6".
---@param baseName string
---@return string
function panel.uiName(baseName)
  return baseName .. "V" .. panel.uiVersion
end

--- Creates a transparent text label (placed later by applyLayout).
local function makeText(name, parent, text, align)
  local label = Geyser.Label:new({ name = panel.uiName(name), x = "0px", y = "0px", width = "10px", height = "10px" }, parent)
  label:setStyleSheet(textStyle())
  trackText(label)
  panel.setText(label, text, align)
  return label
end

--- Colors one gauge: the fill, and the box behind it.
local function styleGauge(gauge, color)
  gauge:setStyleSheet(
    string.format("background-color: %s; border: 1px solid %s;", color, panel.wellBorder),
    wellStyle(),
    [[color: white; font-family: Arial; font-size: 10px; qproperty-alignment: 'AlignCenter';]]
  )
end

--- Creates one Geyser gauge styled like the Wizard's bars (placed later by applyLayout).
local function makeGauge(name, parent, color, orientation)
  local gauge = Geyser.Gauge:new({
    name = panel.uiName(name), x = "0px", y = "0px", width = "10px", height = "10px", orientation = orientation,
  }, parent)
  styleGauge(gauge, color)
  gauge:setValue(0, 1, "")
  return gauge
end

--- Creates a plain label (images, boxes, tiles), placed later by applyLayout.
local function makeLabel(name, parent)
  return Geyser.Label:new({ name = panel.uiName(name), x = "0px", y = "0px", width = "10px", height = "10px" }, parent)
end

--- Makes the panel's own window once. Mudlet gives a window docked at the top or
--- bottom the full width, so windows docked at the sides can't cover it.
function panel.buildWindow()
  if panel.window then return end
  local settings, layout = panel.settings, panel.currentLayout()
  panel.window = Geyser.UserWindow:new({
    name = panel.windowName, titleText = " ", color = "black",
    docked = not settings.isFloating, dockPosition = panel.dockPlace(),
    x = 120, y = 120, width = layout.width, height = layout.height,
  })
  pcall(setUserWindowTitle, panel.windowName, " ")
  panel.state.placedAt = panel.dockPlace()
end

--- Builds every panel part once. Safe to call again.
function panel.build()
  -- [PSEUDO] Parts left over from an older version are hidden and unregistered from
  -- Geyser so a window resize can never redraw them over the new parts
  if panel.ui.root and panel.ui.version ~= panel.uiVersion then
    local oldRoot = panel.ui.root
    oldRoot:hide()
    if panel.ui.content then panel.ui.content:hide() end
    pcall(function() Geyser:remove(oldRoot) end)
    panel.ui = {}
  end
  local ui = panel.ui
  if ui.root then
    return
  end
  ui.version = panel.uiVersion
  ui.textLabels = {}

  -- [PSEUDO] Root strip fills the panel's own window; the window's height follows the chosen size
  panel.buildWindow()
  ui.root = Geyser.Container:new({ name = panel.uiName("pnlWizardPanel"), x = "0px", y = "0px", width = "100%", height = "100%" },
    panel.window)
  ui.strip = Geyser.Label:new({ name = panel.uiName("pnlWizardBackground"), x = 0, y = 0, width = "100%", height = "100%" }, ui.root)
  ui.separator = Geyser.Label:new({ name = panel.uiName("sepWizardRows"), x = "0px", y = "0px", width = "100%", height = "1px" }, ui.root)
  ui.separator:setStyleSheet("background-color: " .. panel.separatorColor .. ";")

  ui.icoApplication = makeLabel("icoWizardApplication", ui.root)

  -- [PSEUDO] Bars: caption, gauge, and the current/max numbers beside it
  ui.bars, ui.barCaptions, ui.barNumbers = {}, {}, {}
  for _, spec in ipairs(panel.barSpecs) do
    local purpose = panel.barTextKeys[spec.key]
    ui.barCaptions[spec.key] = makeText("lblWizard" .. purpose .. "Caption", ui.root, spec.label, "r")
    ui.bars[spec.key] = makeGauge("gauWizard" .. purpose, ui.root, spec.color, "horizontal")
    ui.barNumbers[spec.key] = makeText("lblWizard" .. purpose .. "Numbers", ui.root, "", "l")
  end

  -- [PSEUDO] Vertical RT and Pause bars with labels above them
  ui.vBarCaptions = {}
  for _, spec in ipairs(panel.vBarSpecs) do
    local purpose = spec.key == "rt" and "Roundtime" or "Pause"
    ui.vBarCaptions[spec.key] = makeText("lblWizard" .. purpose .. "Caption", ui.root, spec.label, "c")
    ui.bars[spec.key] = makeGauge("gauWizard" .. purpose, ui.root, spec.color, "vertical")
  end

  -- [PSEUDO] Seconds shown beside the Pause bar
  ui.rtNumber = makeText("lblWizardRtNumbers", ui.root, "", "l")
  ui.pauseNumber = makeText("lblWizardPauseNumbers", ui.root, "", "l")

  -- [PSEUDO] Gold, Silver, and Room readouts in sunken boxes
  ui.readoutCaptions, ui.readouts = {}, {}
  for _, spec in ipairs(panel.readoutSpecs) do
    local purpose = spec.key:sub(1, 1):upper() .. spec.key:sub(2)
    ui.readoutCaptions[spec.key] = makeText("lblWizard" .. purpose .. "Caption", ui.root, spec.label, "r")
    ui.readouts[spec.key] = trackText(makeLabel("outWizard" .. purpose, ui.root))
    panel.setText(ui.readouts[spec.key], "", "r")
  end

  -- [PSEUDO] Compass: base image plus one clickable tile per direction
  ui.compassBase = makeLabel("imgWizardCompass", ui.root)
  ui.compassTiles = {}
  for _, direction in ipairs(panel.compassDirections) do
    local tileLabel = makeLabel("btnWizardCompass" .. direction:upper(), ui.root)
    tileLabel:setClickCallback(function() panel.onCompassClick(direction) end)
    ui.compassTiles[direction] = tileLabel
  end

  -- [PSEUDO] Posture figure and the readied-weapon / readied-shield icons
  ui.posture = makeLabel("imgWizardPosture", ui.root)
  ui.sword = makeLabel("btnWizardWeapon", ui.root)
  ui.shield = makeLabel("btnWizardShield", ui.root)
  -- [PSEUDO] Clicking the sword or shield readies or sheathes it (see panel.onEquipmentClick)
  ui.sword:setClickCallback(function() panel.onEquipmentClick("weapon") end)
  ui.shield:setClickCallback(function() panel.onEquipmentClick("shield") end)
  ui.posture:hide()

  -- [PSEUDO] Character block: captions and values
  ui.characterCaptions, ui.characterValues = {}, {}
  for _, cell in ipairs(panel.characterCells) do
    ui.characterCaptions[cell.key] = makeText("lblWizard" .. cell.purpose .. "Caption", ui.root, cell.caption, "l")
    ui.characterValues[cell.key] = makeText("lblWizard" .. cell.purpose .. "Value", ui.root, "", "l")
    ui.characterCaptions[cell.key]:hide()
    ui.characterValues[cell.key]:hide()
  end
end

--- Colors the background and every bar from the settings, then redraws the text and boxes.
function panel.applyColors()
  local ui, colors = panel.ui, panel.settings.colors
  ui.strip:setStyleSheet(string.format(
    "background-color: %s; border-top: 1px solid #8c8c8c; border-bottom: 1px solid #3a3a3a;", colors.background))
  for key, gauge in pairs(ui.bars) do styleGauge(gauge, colors[key]) end
  panel.applyLayout()
end

--- Moves and resizes one part to a layout rectangle {x, y, w, h}.
local function place(part, rect)
  part:move(rect.x .. "px", rect.y .. "px")
  part:resize(rect.w .. "px", rect.h .. "px")
end

--- Places, sizes, and styles every part for the current size, then redraws the current state.
function panel.applyLayout()
  local ui, layout, state = panel.ui, panel.currentLayout(), panel.state

  -- [PSEUDO] Two-row sizes draw a line between the status row and the character row
  if layout.separatorY then
    ui.separator:move("0px", layout.separatorY .. "px")
    ui.separator:show()
  else
    ui.separator:hide()
  end

  place(ui.icoApplication, layout.appIcon)
  ui.icoApplication:setStyleSheet(string.format([[border-image: url("%s");]], panel.imagePath("APPICON.png")))

  for _, spec in ipairs(panel.barSpecs) do
    local rects = layout.bars[spec.key]
    place(ui.barCaptions[spec.key], rects.caption)
    place(ui.bars[spec.key], rects.bar)
    place(ui.barNumbers[spec.key], rects.numbers)
    ui.barCaptions[spec.key]:setStyleSheet(textStyle())
    ui.barNumbers[spec.key]:setStyleSheet(textStyle())
  end
  for _, spec in ipairs(panel.vBarSpecs) do
    local rects = layout.vbars[spec.key]
    place(ui.vBarCaptions[spec.key], rects.caption)
    place(ui.bars[spec.key], rects.bar)
    ui.vBarCaptions[spec.key]:setStyleSheet(textStyle())
  end
  place(ui.rtNumber, layout.rtNumber)
  ui.rtNumber:setStyleSheet(textStyle())
  place(ui.pauseNumber, layout.pauseNumber)
  ui.pauseNumber:setStyleSheet(textStyle())

  for _, spec in ipairs(panel.readoutSpecs) do
    local rects = layout.readouts[spec.key]
    place(ui.readoutCaptions[spec.key], rects.caption)
    place(ui.readouts[spec.key], rects.box)
    ui.readoutCaptions[spec.key]:setStyleSheet(textStyle())
    ui.readouts[spec.key]:setStyleSheet(boxStyle())
  end

  place(ui.compassBase, layout.compass)
  ui.compassBase:setStyleSheet(string.format([[border-image: url("%s");]], panel.imagePath("compass_base.png")))
  for direction, tileLabel in pairs(ui.compassTiles) do
    place(tileLabel, layout.tiles[direction])
  end
  place(ui.posture, layout.posture)
  place(ui.sword, layout.sword)
  place(ui.shield, layout.shield)

  for _, cell in ipairs(panel.characterCells) do
    local rects = layout.character[cell.key]
    place(ui.characterCaptions[cell.key], rects.caption)
    place(ui.characterValues[cell.key], rects.value)
    ui.characterCaptions[cell.key]:setStyleSheet(textStyle())
    ui.characterValues[cell.key]:setStyleSheet(textStyle())
  end

  -- [PSEUDO] Rewrite every caption and value at this size's font size
  for _, label in ipairs(ui.textLabels or {}) do
    panel.setText(label, label.dgText, label.dgAlign)
  end

  -- [PSEUDO] Redraw what was showing, now with this size's art and positions
  panel.setExits(state.exits)
  panel.setWeaponReady(state.isWeaponReady)
  panel.setShieldReady(state.isShieldReady)
  panel.setPosture(state.currentPosture)
  for key, values in pairs(state.barValues or {}) do
    panel.setBar(key, values[1], values[2])
  end
  for key, isHidden in pairs(state.barHidden or {}) do
    panel.setBarVisible(key, not isHidden)
  end
end

--- Changes the panel size, or lists the sizes when none is given.
---@param inputSize string|nil "classic" or "1" to "5"
function panel.setSize(inputSize)
  local size = string.lower((inputSize or ""):match("^%s*(.-)%s*$"))
  if size == "" then
    panel.say("Panel sizes (<white>dgInterface size NAME<reset>):")
    for _, name in ipairs(panel.sizeOrder) do
      local layout = panel.sizeLayouts[name]
      local marker = (name == panel.settings.size) and "<yellow>> " or "  "
      cecho(string.format("  %s%-8s<reset> %s  (%d x %d px)\n", marker, name, layout.summary, layout.width, layout.height))
    end
    return
  end
  if not panel.sizeLayouts[size] then
    panel.say("Unknown size. Use classic, 1, 2, 3, 4, or 5.")
    return
  end
  panel.settings.size = size
  panel.saveSettings()
  panel.applyLayout()
  panel.applyPlacement()
  panel.say("Size " .. size .. ": " .. panel.sizeLayouts[size].summary .. ".")
end

-- ----------------------------------------------------------------
-- Placement: docked at the top or bottom or floating, shown or hidden
-- ----------------------------------------------------------------
panel.windowName = panel.packageName .. ".winPanel"

--- Where the panel's window belongs now.
---@return string "top", "bottom" or "floating"
function panel.dockPlace()
  if panel.settings.isFloating then return "floating" end
  return panel.settings.position == "bottom" and "bottom" or "top"
end

--- Gives back the border space that versions before 1.12.0 reserved in the main window, if any.
function panel.releaseBorder()
  if panel.state.borderUsed == "top" then
    setBorderTop(0)
  elseif panel.state.borderUsed == "bottom" then
    setBorderBottom(0)
  end
  panel.state.borderUsed = nil
end

--- Applies the saved place, size and visibility to the panel's window.
---@param isForced boolean|nil dock it again even if it hasn't changed (it may have been dragged away)
function panel.applyPlacement(isForced)
  local window, layout, place = panel.window, panel.currentLayout(), panel.dockPlace()
  panel.releaseBorder()

  if not panel.settings.isVisible then
    window:hide()
    hideWindow(panel.windowName)
    return
  end

  -- [PSEUDO] Lock the height to the size's own; Mudlet's title strip is added on top of it
  window:setStyleSheet(string.format("TConsole { min-height: %dpx; max-height: %dpx; }", layout.height, layout.height))

  -- [PSEUDO] Dock only on a real change: docking again would undo a chat window stacked under the panel
  local isMoved = isForced or place ~= panel.state.placedAt
  if isMoved then
    panel.rememberDock()
    window:setDockPosition(place)
    panel.state.placedAt = place
  end
  -- [PSEUDO] Closed with Mudlet's own x, Geyser still thinks it is shown, so ask Mudlet directly too
  window:show()
  showWindow(panel.windowName)
  -- [PSEUDO] Resizing would undock a docked window, so only a floating one is sized here
  if place == "floating" then window:resize(layout.width + 4, layout.height) end
  if isMoved then tempTimer(0.2, panel.checkDock) end
end

--- True when another window docked at the same edge leaves the panel less than the full width.
local function isSqueezed()
  local width = panel.state.windowWidth
  return width ~= nil and width < getMainWindowSize() - 10
end

--- Mudlet's two window layout files, shared by all profiles.
---@return table paths (empty if the folder isn't where Mudlet keeps it)
local function layoutPaths()
  local folder = getMudletHomeDir():match("^(.*)[/\\]profiles[/\\]")
  return folder and { folder .. "/windowLayout.dat", folder .. "/windowLayoutGeometry.dat" } or {}
end

--- Keeps a copy of the window layout before the panel leaves the top or bottom, so a chat
--- window stacked with it can go back to the same place when the panel returns.
function panel.rememberDock()
  local place = panel.state.placedAt
  if type(saveWindowLayout) ~= "function" or (place ~= "top" and place ~= "bottom") or isSqueezed() then return end
  local isSaved, isWritten = pcall(saveWindowLayout)
  if not (isSaved and isWritten) then return end
  local output = {}
  for index, path in ipairs(layoutPaths()) do
    local file = io.open(path, "rb")
    if not file then return end
    output[index] = file:read("*a")
    file:close()
  end
  panel.state.dockLayouts = panel.state.dockLayouts or {}
  panel.state.dockLayouts[place] = #output == 2 and output or nil
end

--- After docking: if another window is beside the panel, put back the layout they shared
--- before, or say how to fix it. Lua has no call that stacks one window under another.
function panel.checkDock()
  if panel.state.isRemoved or not panel.settings.isVisible then return end
  if panel.settings.isFloating or not isSqueezed() then panel.saveLayoutSoon(); return end
  local saved = (panel.state.dockLayouts or {})[panel.dockPlace()]
  if saved then
    for index, path in ipairs(layoutPaths()) do
      local file = io.open(path, "wb")
      if file then file:write(saved[index]); file:close() end
    end
    panel.restoreLayout()
  end
  tempTimer(0.2, function()
    if isSqueezed() and not panel.settings.isFloating then
      panel.say("Another window is docked beside the panel, so the panel doesn't fit. "
        .. "Drag that window onto the panel's bottom edge to put it underneath, or to a side.")
    end
    panel.saveLayoutSoon()
  end)
end

--- Has Mudlet remember where its windows are, once this change has been drawn.
function panel.saveLayoutSoon()
  if type(saveWindowLayout) == "function" then tempTimer(0.5, function() pcall(saveWindowLayout) end) end
end

--- Puts Mudlet's windows back where they were last time (chat under the panel, for example).
---@param isStarting boolean|nil true when the profile opens: windows stay open or closed as their packages made them
function panel.restoreLayout(isStarting)
  if type(loadWindowLayout) ~= "function" or panel.state.isRemoved then return end
  if not (pcall(loadWindowLayout)) then return end
  for name, window in pairs(isStarting and Geyser.parentWindows or {}) do
    if window.hidden or window.auto_hidden then hideWindow(name) else showWindow(name) end
  end
  panel.applyPlacement()
  -- [PSEUDO] Mudlet doesn't always report the restored sizes, so have each window's contents fit again
  tempTimer(0.3, function()
    for name in pairs(Geyser.parentWindows or {}) do
      local isKnown, width, height = pcall(getUserWindowSize, name)
      if isKnown and width and name ~= panel.windowName then raiseEvent("sysUserWindowResizeEvent", width, height, name) end
    end
  end)
end

-- ----------------------------------------------------------------
-- Updating the display
-- ----------------------------------------------------------------

--- Sets one bar and the numbers beside it (when numbers are on).
---@param key string
---@param inputCurrent number|nil
---@param inputMax number|nil
function panel.setBar(key, inputCurrent, inputMax)
  local gauge = panel.ui.bars and panel.ui.bars[key]
  if not gauge then return end
  local numbersLabel = panel.ui.barNumbers and panel.ui.barNumbers[key]
  -- [PSEUDO] Remember the values so a size change can redraw them
  panel.state.barValues = panel.state.barValues or {}
  panel.state.barValues[key] = { inputCurrent, inputMax }
  local current = toNumber(inputCurrent)
  local maximum = toNumber(inputMax)
  -- [PSEUDO] Unknown or zero maximum shows an empty bar and no numbers instead of an error
  if not current or not maximum or maximum <= 0 then
    gauge:setValue(0, 1, "")
    if numbersLabel then panel.setText(numbersLabel, "", "l") end
    return
  end
  -- [PSEUDO] Fill never goes below empty, but the numbers keep negative values (e.g. -11 hp)
  local temp = math.max(0, math.min(current, maximum))
  gauge:setValue(temp, maximum, "")
  if numbersLabel then
    local text = panel.settings.isShowingBarNumbers and panel.formatBarText(current, maximum) or ""
    panel.setText(numbersLabel, text, "l")
  end
end

--- Rounds to a whole number (51.1 -> 51, -11 -> -11).
---@param inputValue number
---@return number
local function roundWhole(inputValue)
  return math.floor(inputValue + 0.5)
end

--- Text for inside a bar. Values have at most 3 digits: "cur/max" when the
--- max fits in 3 digits, otherwise just "cur"; anything above 999 shows ">999".
---@param inputCurrent number
---@param inputMax number
---@return string
function panel.formatBarText(inputCurrent, inputMax)
  local current = roundWhole(inputCurrent)
  local maximum = roundWhole(inputMax)
  local currentText = current > 999 and ">999" or tostring(current)
  if maximum > 999 then
    return currentText
  end
  return currentText .. "/" .. tostring(maximum)
end

--- Sets a Gold / Silver / Room readout.
---@param key string
---@param inputValue any
function panel.setReadout(key, inputValue)
  local box = panel.ui.readouts and panel.ui.readouts[key]
  if not box then return end
  local number = toNumber(inputValue)
  local output = inputValue ~= nil and tostring(inputValue) or ""
  -- [PSEUDO] Money gets thousands separators; the room number stays as-is
  if number and key ~= "room" then
    output = formatNumber(number)
  end
  panel.setText(box, output, "r")
end

--- Lights the compass for a set of exits.
---@param inputExits table set of compass keys, e.g. {n=true, out=true}
function panel.setExits(inputExits)
  panel.state.exits = inputExits or {}
  for direction, tileLabel in pairs(panel.ui.compassTiles or {}) do
    if panel.state.exits[direction] then
      -- [PSEUDO] Green when there is an exit, yellow while the mouse is over it
      tileLabel:setStyleSheet(string.format(
        [[QLabel { border-image: url("%s"); } QLabel::hover { border-image: url("%s"); }]],
        panel.imagePath("compass_" .. direction .. "_green.png"),
        panel.imagePath("compass_" .. direction .. "_yellow.png")))
    else
      -- [PSEUDO] Transparent tile lets the grey base arrow show through
      tileLabel:setStyleSheet([[background-color: rgba(0,0,0,0);]])
    end
  end
end

--- Shows a posture figure: stand, sit, kneel, lie, dead, or nil to hide.
---@param inputPosture string|nil
function panel.setPosture(inputPosture)
  local fileName = inputPosture and panel.postureImages[inputPosture]
  panel.state.currentPosture = fileName and inputPosture or nil
  if not fileName then
    panel.ui.posture:hide()
    return
  end
  panel.ui.posture:setStyleSheet(string.format([[border-image: url("%s");]], panel.imagePath(fileName)))
  panel.ui.posture:show()
end

--- True when a character value should not be listed: missing, blank, or "none".
---@param inputValue any
---@return boolean
function panel.isNoneValue(inputValue)
  if inputValue == nil then return true end
  local temp = string.lower(tostring(inputValue)):match("^%s*(.-)%s*$")
  return temp == "" or temp == "none"
end

--- Fills the character block. Any field that is none is left out.
---@param inputCharacter table {name, surname, race, religion, class}
function panel.setCharacter(inputCharacter)
  local ui = panel.ui
  local character = inputCharacter or {}
  local output = {}

  -- [PSEUDO] Name is first name plus surname, dropping either part if none
  local tempNameParts = {}
  if not panel.isNoneValue(character.name) then tempNameParts[#tempNameParts + 1] = tostring(character.name) end
  if not panel.isNoneValue(character.surname) then tempNameParts[#tempNameParts + 1] = tostring(character.surname) end
  output.name = table.concat(tempNameParts, " ")
  output.race = character.race
  output.religion = character.religion
  output.class = character.class

  -- [PSEUDO] Show caption and value together, or hide both
  for _, cell in ipairs(panel.characterCells) do
    local value = output[cell.key]
    local isListed = not panel.isNoneValue(value)
    local caption = ui.characterCaptions and ui.characterCaptions[cell.key]
    local valueLabel = ui.characterValues and ui.characterValues[cell.key]
    if caption and valueLabel then
      if isListed then
        panel.setText(valueLabel, tostring(value), "l")
        caption:show()
        valueLabel:show()
      else
        caption:hide()
        valueLabel:hide()
      end
    end
  end
end

--- Redraws the character block from the last GMCP status plus the looked-up religion.
function panel.refreshCharacter()
  local character = panel.state.lastCharacter or {}
  panel.setCharacter({
    name = character.name,
    surname = character.surname,
    race = character.race,
    religion = panel.state.religion,
    class = character.class,
  })
end

--- Reads gmcp.Char.Status, updates the block, and looks up religion for a new character.
function panel.onCharacterStatus()
  local status = gmcp and gmcp.Char and gmcp.Char.Status
  if type(status) ~= "table" then return end
  local fields = panel.settings.characterFields
  local state = panel.state
  state.lastCharacter = {
    name = status[fields.name],
    surname = status[fields.surname],
    race = status[fields.race],
    class = status[fields.class],
  }

  -- [PSEUDO] A different character means the old religion no longer applies
  local tempFullName = string.format("%s %s", tostring(status[fields.name] or ""), tostring(status[fields.surname] or ""))
  if not panel.isNoneValue(status[fields.name]) and tempFullName ~= state.religionCharacter then
    state.religionCharacter = tempFullName
    state.religion = nil
    -- [PSEUDO] The last character's roundtime doesn't carry over
    panel.rtReset()
    if panel.settings.isAutoReligion then
      panel.requestReligion()
    end
  end
  panel.refreshCharacter()
end

-- ----------------------------------------------------------------
-- Religion lookup: send "inf rel" and hide its two output lines
-- ----------------------------------------------------------------

--- Removes the temporary gag triggers and the timeout.
function panel.finishReligionRequest()
  local state = panel.state
  for _, id in ipairs(state.religionTriggerIds) do
    pcall(killTrigger, id)
  end
  state.religionTriggerIds = {}
  if state.religionTimerId then
    pcall(killTimer, state.religionTimerId)
    state.religionTimerId = nil
  end
  state.isReligionPending = false
end

--- Handles "You are a Novitiate follower of Unknown." and hides it.
---@param inputRank string
---@param inputDeity string
function panel.onReligionLine(inputRank, inputDeity)
  deleteLine()
  panel.state.religion = string.format("%s %s", inputRank, inputDeity)
  panel.refreshCharacter()
end

--- Handles "You have not yet dedicated to a deity." and hides it.
--- The lookup stays open so a following alignment line is hidden too.
function panel.onNoReligionLine()
  deleteLine()
  panel.state.religion = "None"
  panel.refreshCharacter()
end

--- Handles "You are Balanced within your Entropic alignment." and hides it.
---@param inputLine string
function panel.onAlignmentLine(inputLine)
  deleteLine()
  panel.state.alignment = inputLine
  -- [PSEUDO] Alignment is the last line of the reply, so the lookup is done
  panel.finishReligionRequest()
end

--- Sends the religion command without echoing it and hides the reply.
function panel.requestReligion()
  local state = panel.state
  if state.isReligionPending then return end

  -- [PSEUDO] Skip when Mudlet reports the profile is not connected
  if type(getConnectionInfo) == "function" then
    local isOk, _, _, isConnected = pcall(getConnectionInfo)
    if isOk and isConnected == false then return end
  end

  state.isReligionPending = true
  -- [PSEUDO] Gag triggers exist only while waiting for this reply
  state.religionTriggerIds = {
    tempRegexTrigger([[^You are an? (.+?) follower of (.+?)\.\s*$]], function()
      panel.onReligionLine(matches[2], matches[3])
    end),
    tempRegexTrigger([[^You are .+? within your .+? alignment\.\s*$]], function()
      panel.onAlignmentLine(line)
    end),
    -- [PSEUDO] Not dedicated yet: religion becomes "None", which the panel leaves out
    tempRegexTrigger([[^You have not yet dedicated to a deity\.?\s*$]], function()
      panel.onNoReligionLine()
    end),
  }
  -- [PSEUDO] Give up after 8 seconds so a different reply is never hidden later
  state.religionTimerId = tempTimer(8, panel.finishReligionRequest)
  state.isSendingInternal = true
  send(panel.settings.religionCommand, false)
  state.isSendingInternal = false
end

--- Lights the small sword icon when a weapon is readied, grey outline when not.
---@param isReady boolean
function panel.setWeaponReady(isReady)
  panel.state.isWeaponReady = isReady and true or false
  local fileName = panel.state.isWeaponReady and "sword_ready.png" or "sword_unready.png"
  panel.ui.sword:setStyleSheet(string.format([[border-image: url("%s");]], panel.imagePath(fileName)))
end

--- Lights the small shield icon when a shield is readied, grey outline when not.
---@param isReady boolean
function panel.setShieldReady(isReady)
  panel.state.isShieldReady = isReady and true or false
  local fileName = panel.state.isShieldReady and "shield_ready.png" or "shield_unready.png"
  panel.ui.shield:setStyleSheet(string.format([[border-image: url("%s");]], panel.imagePath(fileName)))
end

--- Readable word for an equipment kind.
---@param kind string "weapon" or "shield"
---@return string
local function equipmentWord(kind)
  return kind == "shield" and "Shield" or "Weapon"
end

--- Command a click on the sword or shield icon sends: sheath when it is readied, ready when not.
---@param kind string "weapon" or "shield"
---@return string|nil command, nil when no name is set
function panel.equipmentCommand(kind)
  local name = panel.settings[kind .. "Name"]
  if not name or name == "" then
    return nil
  end
  local isReady
  if kind == "shield" then isReady = panel.state.isShieldReady else isReady = panel.state.isWeaponReady end
  local template = isReady and panel.settings.sheathCommand or panel.settings.readyCommand
  return string.format(template, name)
end

--- Click on the sword or shield icon: ready it or put it away.
--- The icon itself changes only when GMCP reports the new state.
---@param kind string "weapon" or "shield"
function panel.onEquipmentClick(kind)
  local command = panel.equipmentCommand(kind)
  if not command then
    panel.say(string.format("No %s name set. Type <white>dgInterface set %s [name]<reset> first.", kind, kind))
    return
  end
  if panel.settings.isDryRun then
    panel.say("dry run, would send: <yellow>" .. command)
  else
    send(command)
  end
end

--- Sets, shows, or clears the weapon or shield name used by the icon clicks.
---@param inputKind string "weapon" or "shield"
---@param inputName string|nil nil or "" shows the current name; "clear" removes it
function panel.setEquipmentName(inputKind, inputName)
  local kind = string.lower(inputKind or "")
  if kind ~= "weapon" and kind ~= "shield" then
    panel.say("Use <white>dgInterface set weapon [name]<reset> or <white>dgInterface set shield [name]<reset>.")
    return
  end
  local key = kind .. "Name"
  local name = (inputName or ""):match("^%s*(.-)%s*$")
  if name == "" then
    local current = panel.settings[key]
    panel.say(equipmentWord(kind) .. ": " .. (current and ("<white>" .. current .. "<reset>") or "not set")
      .. "  (a click sends: " .. (panel.equipmentCommand(kind) or "nothing") .. ")")
    return
  end
  if string.lower(name) == "clear" then
    panel.settings[key] = nil
    panel.saveSettings()
    panel.say(equipmentWord(kind) .. " name cleared. Clicking the icon does nothing until you set one.")
    return
  end
  panel.settings[key] = name
  panel.saveSettings()
  panel.say(string.format("%s set to <white>%s<reset>. Clicking the icon sends ready %s or sheath %s.",
    equipmentWord(kind), name, name, name))
end

-- ================================================================
-- Roundtime tracker and roundtime check
-- Adapted from: src/roundtime.lua and src/roundtime_check.lua in
--   Dragons Gate Player HUD (DGHUD)
--   https://github.com/wizzydizzy-ctrl/dragons-gate-player-hud
-- Authors: Dragons Gate HUD contributors (the original files name no
--   individual author; credited to the repository above)
-- License: MIT License
--   Copyright (c) 2026 Dragons Gate HUD contributors
--   Permission is hereby granted, free of charge, to any person obtaining
--   a copy of this software and associated documentation files, to deal in
--   the Software without restriction, including without limitation the
--   rights to use, copy, modify, merge, publish, distribute, sublicense,
--   and/or sell copies, subject to including this notice. THE SOFTWARE IS
--   PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
-- Changes for this panel (Kaydow7):
--   - moved into the DGateWizardPanel namespace and renamed to camelCase
--   - uses Mudlet's getEpoch() clock and the panel's RT bar
--   - the update handoff/restore and coarse-clock handling were left out
--   - the roundtime check is simplified: one owned request at a time,
--     typed "delay" commands also correct the bar, and the check pauses
--     after a reply timeout until it is turned on again
-- How it works:
--   [N sec. delay] lines ADD: a double claw (5 + 5) is 10 seconds, and a
--   fumble penalty adds on top. GMCP roundtime is a snapshot of time left,
--   not another delay: an unchanged cached value never restarts the count,
--   and a snapshot within half a second of printed delays is matched to
--   them instead of being charged twice. The game's "delay" command reply
--   ("You have N second(s) remaining!") REPLACES the count with N.
-- ================================================================

local rtCorrelationWindow = 0.5   -- seconds: text and GMCP this close are the same delay
local rtCheckDebounce = 0.25      -- wait for a burst of delay lines to settle
local rtCheckMinInterval = 3      -- never check more often than this
local rtCheckReplyTimeout = 4     -- give up on a reply after this long

--- A usable duration in seconds, or nil.
---@param inputValue any
---@return number|nil
local function rtDuration(inputValue)
  local value = tonumber(inputValue)
  if not value or value ~= value or value == math.huge or value == -math.huge or value < 0 or value > 86400 then
    return nil
  end
  return value
end

--- Current time that never goes backwards.
---@return number
local function rtNow()
  local rt = panel.state.rt
  rt.nowSeen = math.max(rt.nowSeen or 0, getEpoch())
  return rt.nowSeen
end

--- Seconds of roundtime left.
---@param inputNow number|nil
---@return number
function panel.rtRemaining(inputNow)
  return math.max(0, (panel.state.rt.deadline or 0) - (inputNow or rtNow()))
end

--- Starts the countdown display (or lets it pick up a longer deadline).
local function rtStartTicking()
  local state = panel.state
  -- [PSEUDO] The bar is full at the longest time left since this countdown began
  state.rtMax = math.max(state.rtMax or 0, panel.rtRemaining())
  if not state.isRtTicking and panel.rtRemaining() > 0 then
    state.isRtTicking = true
    panel.rtTick()
  elseif panel.rtRemaining() <= 0 then
    panel.showRoundtime(0)
  end
end

--- Forgets all roundtime (a new character, or a fresh start).
function panel.rtReset()
  panel.state.rt = { deadline = 0, nowSeen = panel.state.rt and panel.state.rt.nowSeen or 0 }
  panel.state.rtMax = 0
  panel.showRoundtime(0)
end

--- Draws the RT bar and the whole seconds left beside it (blank at zero), like the game's own count.
---@param inputRemaining number seconds left
function panel.showRoundtime(inputRemaining)
  local remaining = math.max(0, inputRemaining or 0)
  local scale = (panel.state.rtMax or 0) > 0 and panel.state.rtMax or 1
  panel.setBar("rt", remaining, scale)
  if panel.ui.rtNumber then
    panel.setText(panel.ui.rtNumber, remaining > 0 and tostring(math.ceil(remaining - 0.001)) or "", "l")
  end
end

--- A printed "[N sec. delay]": adds N (minus any matching GMCP snapshot just seen).
---@param inputSeconds number|string
function panel.rtFromText(inputSeconds)
  local rt, value = panel.state.rt, rtDuration(inputSeconds)
  if not value or value == 0 then return end
  local now = rtNow()
  local credit = 0
  -- [PSEUDO] A GMCP snapshot just before this line already counted (some of) it
  if rt.creditAt and now - rt.creditAt <= rtCorrelationWindow then
    credit = math.min(value, rt.credit or 0)
  end
  rt.credit = math.max(0, (rt.credit or 0) - credit)
  rt.deadline = math.max(now, rt.deadline) + value - credit
  rt.textAt = now
  rtStartTicking()
end

--- A GMCP roundtime value: a snapshot of time left, reconciled with recent printed delays.
---@param inputSeconds number|string
function panel.rtFromGmcp(inputSeconds)
  local rt, value = panel.state.rt, rtDuration(inputSeconds)
  if not value then return end
  local now = rtNow()
  -- [PSEUDO] Vitals repeat an unchanged cached roundtime on unrelated updates: not a new delay
  if value == rt.lastGmcp then return end
  rt.lastGmcp = value
  local previous = math.max(now, rt.deadline)
  local isRecentText = rt.textAt and now - rt.textAt <= rtCorrelationWindow
  if isRecentText then
    -- [PSEUDO] Matching snapshot near printed delays: don't charge twice or erase a fumble
    rt.deadline = math.max(previous, now + value)
  else
    rt.deadline = now + value
  end
  local unused = (rt.creditAt and now - rt.creditAt <= rtCorrelationWindow) and (rt.credit or 0) or 0
  rt.credit = isRecentText and (unused + math.max(0, rt.deadline - previous)) or value
  rt.creditAt = now
  rtStartTicking()
end

--- The game's own count ("You have N second(s) remaining!"): replaces the countdown.
---@param inputSeconds number|string
function panel.rtSync(inputSeconds)
  local rt, value = panel.state.rt, rtDuration(inputSeconds)
  if not value then return end
  local now = rtNow()
  -- [PSEUDO] A current total, not a new penalty; keep the GMCP marker so a cached packet can't undo it
  rt.deadline = now + value
  rt.credit, rt.creditAt, rt.textAt = nil, nil, nil
  panel.state.rtMax = value
  rtStartTicking()
end

--- One countdown step; re-schedules itself until roundtime reaches zero.
function panel.rtTick()
  local state = panel.state
  local remaining = panel.rtRemaining()
  panel.showRoundtime(remaining)
  if remaining > 0 then
    tempTimer(0.25, panel.rtTick)
  else
    state.isRtTicking = false
    state.rtMax = 0
  end
end

--- A line holding one or more "[N sec. delay]" markers (a double claw can print two).
---@param inputLine string
function panel.onDelayText(inputLine)
  for marker in string.gmatch(inputLine or "", "%[(%d+) sec%. delay%]") do
    panel.onDelayLine(marker)
  end
end

--- One "[N sec. delay]": add it to roundtime and, if on, schedule a quiet check.
---@param inputSeconds string|number
function panel.onDelayLine(inputSeconds)
  local seconds = toNumber(inputSeconds) or 0
  panel.pauseDebug(string.format("delay line: +%ds RT", seconds))
  panel.rtFromText(seconds)
  panel.rtCheckSchedule()
end

--- GMCP roundtime (kept as the old name for the preview and tests).
---@param inputSeconds number|string
function panel.setRoundtime(inputSeconds)
  panel.rtFromGmcp(inputSeconds)
end

-- ----------------------------------------------------------------
-- Roundtime check: quietly ask the game how much is left
-- ----------------------------------------------------------------

--- After a burst of delay lines settles, send one "delay" (at most every 3 seconds).
function panel.rtCheckSchedule()
  local check = panel.state.rtCheck
  if not panel.settings.isRtCheck or check.isSuspended then return end
  if check.timerId then killTimer(check.timerId); check.timerId = nil end
  local now = rtNow()
  local due = math.max(now + rtCheckDebounce, (check.lastSentAt or -math.huge) + rtCheckMinInterval)
  check.timerId = tempTimer(due - now, function()
    check.timerId = nil
    panel.rtCheckSend()
  end)
end

--- Sends the quiet check, unless another request is still waiting.
function panel.rtCheckSend()
  local check = panel.state.rtCheck
  if not panel.settings.isRtCheck or check.isSuspended or #check.pending > 0 then return end
  if panel.state.isReligionPending then return end
  check.lastSentAt = rtNow()
  check.isSending = true
  panel.state.isSendingInternal = true
  send(panel.settings.rtCheckCommand, false)
  panel.state.isSendingInternal = false
  check.isSending = false
end

--- Every "delay" sent (ours or typed) waits for its reply; called from onCommandSent.
---@param inputCommand string
function panel.rtCheckNoteSent(inputCommand)
  local command = string.lower((tostring(inputCommand or "")):match("^%s*(.-)%s*$"))
  if command ~= string.lower(panel.settings.rtCheckCommand) then return end
  local check = panel.state.rtCheck
  local request = { isOwned = check.isSending == true, deadline = rtNow() + rtCheckReplyTimeout }
  check.pending[#check.pending + 1] = request
  -- [PSEUDO] No reply in time: forget it; if it was ours, pause the check until turned on again
  tempTimer(rtCheckReplyTimeout, function()
    for index, waiting in ipairs(check.pending) do
      if waiting == request then
        table.remove(check.pending, index)
        if request.isOwned and panel.settings.isRtCheck and not check.isSuspended then
          check.isSuspended = true
          panel.say("rtcheck paused: no reply to 'delay'. Type <white>dgInterface rtcheck on<reset> to try again.")
        end
        break
      end
    end
  end)
end

--- "You have N second(s) remaining!": correct the countdown; hide it only if it answers our check.
---@param inputSeconds string
---@param inputLine string the whole line
function panel.onRemainingLine(inputSeconds, inputLine)
  local check = panel.state.rtCheck
  local request = table.remove(check.pending, 1)
  -- [PSEUDO] Only replies to a "delay" seen going out count (old replies have no owner)
  if not request then return end
  panel.rtSync(inputSeconds)
  -- [PSEUDO] Hide our own reply, but never a line that also holds a prompt, or when typed ones overlap
  local isOnlyReply = not (inputLine or ""):match("^%s*>")
  local isOverlap = false
  for _, waiting in ipairs(check.pending) do
    if not waiting.isOwned then isOverlap = true end
  end
  if request.isOwned and isOnlyReply and not isOverlap then
    deleteLine()
  end
end

--- dgInterface rtcheck on|off
---@param isOn boolean
function panel.setRtCheck(isOn)
  panel.settings.isRtCheck = isOn and true or false
  panel.state.rtCheck.isSuspended = false
  panel.saveSettings()
  if isOn then
    panel.say("rtcheck on: after roundtime starts, 'delay' is sent quietly (at most every 3 s) and the RT bar is corrected to the game's count.")
  else
    panel.say("rtcheck off. Typed 'delay' commands still correct the RT bar.")
  end
end

-- ----------------------------------------------------------------
-- Pause: time from your last command until the game's next prompt
-- ----------------------------------------------------------------

--- Prints a timing line when "dgInterface pause debug on" is set.
---@param message string
function panel.pauseDebug(message)
  local pause = panel.state.pause
  if not (pause and pause.isDebug) then return end
  local since = pause.startedAt and string.format("+%.2fs after last command", getEpoch() - pause.startedAt) or "no command yet"
  cecho(string.format("<dim_grey>[pause %s] %s (%s)<reset>\n", os.date("%H:%M:%S"), message, since))
end

--- Shows a Pause time on the bar (full at pauseScaleSeconds) and as a number.
---@param inputSeconds number|nil nil clears it
function panel.showPause(inputSeconds)
  local scale = panel.pauseScaleSeconds
  if not inputSeconds then
    panel.setBar("pause", 0, scale)
    if panel.ui.pauseNumber then panel.setText(panel.ui.pauseNumber, "", "l") end
    return
  end
  panel.setBar("pause", math.min(inputSeconds, scale), scale)
  local text = inputSeconds >= panel.pauseLimitSeconds and (panel.pauseLimitSeconds .. "+")
    or string.format("%.1f", inputSeconds)
  if panel.ui.pauseNumber then panel.setText(panel.ui.pauseNumber, text, "l") end
end

--- One step of the live count; re-schedules itself while counting.
function panel.pauseTick()
  local pause = panel.state.pause
  if not pause.isCounting then
    pause.isTicking = false
    return
  end
  local elapsed = getEpoch() - pause.startedAt
  if elapsed >= panel.pauseLimitSeconds then
    -- [PSEUDO] No prompt came: stop so the count can't run forever
    pause.isCounting, pause.isTicking = false, false
    panel.showPause(panel.pauseLimitSeconds)
    panel.pauseDebug("no prompt within " .. panel.pauseLimitSeconds .. "s; stopped")
    return
  end
  panel.showPause(elapsed)
  tempTimer(0.1, panel.pauseTick)
end

--- Every command sent to the game (re)starts the Pause count from 0.
---@param _ string event name
---@param inputCommand string
function panel.onCommandSent(_, inputCommand)
  local pause = panel.state.pause
  -- [PSEUDO] Any "delay" (the check's or typed) waits for its reply to correct RT
  panel.rtCheckNoteSent(inputCommand)
  -- [PSEUDO] The panel's own hidden lookups (religion, rtcheck) are not your commands
  if panel.state.isSendingInternal then return end
  pause.startedAt = getEpoch()
  pause.isCounting = true
  pause.lastCommand = tostring(inputCommand or "")
  panel.pauseDebug("command sent: '" .. pause.lastCommand .. "'")
  panel.showPause(0)
  if not pause.isTicking then
    pause.isTicking = true
    panel.pauseTick()
  end
end

--- The game's ">" prompt: it has finished everything you sent, so Pause stops.
function panel.onPromptLine(inputLine)
  local pause = panel.state.pause
  -- [PSEUDO] The prompt in front of a "delay" reply is not the end of your commands
  if inputLine and inputLine:find("second", 1, true) and inputLine:find("remaining!", 1, true) then return end
  panel.pauseDebug("prompt" .. (pause.isCounting and "" or " (Pause wasn't counting)"))
  if not pause.isCounting then return end
  pause.isCounting = false
  pause.lastSeconds = getEpoch() - pause.startedAt
  panel.showPause(pause.lastSeconds)
end

-- ----------------------------------------------------------------
-- Data sources
-- ----------------------------------------------------------------

--- Reads gmcp.Char.Vitals and updates bars, money, and roundtime.
function panel.onVitals()
  local vitals = gmcp and gmcp.Char and gmcp.Char.Vitals
  if type(vitals) ~= "table" then return end
  for key, fieldPair in pairs(panel.settings.vitalFields) do
    panel.setBar(key, vitals[fieldPair[1]], vitals[fieldPair[2]])
  end
  panel.setReadout("gold", vitals.gold)
  panel.setReadout("silver", vitals.silver)
  panel.pauseDebug("GMCP Char.Vitals" .. (vitals.roundtime ~= nil and (" (roundtime " .. tostring(vitals.roundtime) .. ")") or ""))
  -- [PSEUDO] GMCP roundtime is a snapshot, matched against printed delays (see the roundtime section)
  if vitals.roundtime ~= nil then
    panel.rtFromGmcp(vitals.roundtime)
  end

  -- [PSEUDO] Psi and Web disappear for characters whose max is 0
  for key, maxField in pairs(panel.hideWhenZeroMax) do
    local maximum = toNumber(vitals[maxField])
    if maximum ~= nil then
      panel.setBarVisible(key, maximum > 0)
    end
  end

  -- [PSEUDO] Posture figure: negative hp means dead; otherwise follow "position"
  local hp = toNumber(vitals.hp)
  if hp ~= nil then
    panel.state.isDead = hp < 0
  end
  local position = toNumber(vitals.position)
  if position ~= nil then
    -- [PSEUDO] Kneeling holds until the game reports a different position
    if panel.state.isKneeling and position ~= panel.state.kneelPosition then
      panel.state.isKneeling = false
    end
    panel.state.lastPosition = position
  end
  panel.updatePosture()

  -- [PSEUDO] Weapon and shield icons: lit when readied, grey when not
  local isWeaponReady = panel.toBoolean(panel.findField(vitals, panel.settings.weaponReadyFields))
  if isWeaponReady ~= nil then panel.setWeaponReady(isWeaponReady) end
  local isShieldReady = panel.toBoolean(panel.findField(vitals, panel.settings.shieldReadyFields))
  if isShieldReady ~= nil then panel.setShieldReady(isShieldReady) end
end

--- Shows or hides a bar together with its label.
---@param key string
---@param isVisible boolean
function panel.setBarVisible(key, isVisible)
  local gauge = panel.ui.bars and panel.ui.bars[key]
  local caption = panel.ui.barCaptions and panel.ui.barCaptions[key]
  local numbersLabel = panel.ui.barNumbers and panel.ui.barNumbers[key]
  if not gauge or not caption then return end
  panel.state.barHidden = panel.state.barHidden or {}
  panel.state.barHidden[key] = not isVisible
  if isVisible then
    gauge:show(); caption:show()
    if numbersLabel then numbersLabel:show() end
  else
    gauge:hide(); caption:hide()
    if numbersLabel then numbersLabel:hide() end
  end
end

--- Picks the posture figure: dead first, then kneeling, then the GMCP position.
--- An unknown position code leaves the figure as it is.
function panel.updatePosture()
  local state = panel.state
  if state.isDead then
    panel.setPosture("dead")
  elseif state.isKneeling then
    panel.setPosture("kneel")
  elseif state.lastPosition ~= nil and panel.positionPostures[state.lastPosition] then
    panel.setPosture(panel.positionPostures[state.lastPosition])
  end
end

--- Handles the game line "You kneel."
function panel.onKneelLine()
  panel.state.isKneeling = true
  panel.state.kneelPosition = panel.state.lastPosition
  panel.updatePosture()
end

--- Returns the first field present in a table, matching names without regard to capitals.
---@param inputTable table
---@param inputNames table list of candidate field names
---@return any
function panel.findField(inputTable, inputNames)
  local tempWanted = {}
  for _, name in ipairs(inputNames or {}) do
    tempWanted[string.lower(name)] = true
  end
  for key, value in pairs(inputTable) do
    if type(key) == "string" and tempWanted[string.lower(key)] then
      return value
    end
  end
  return nil
end

--- Reads true/false from GMCP, which may send a boolean, a number, or text.
---@param inputValue any
---@return boolean|nil nil when the value can't be read as true or false
function panel.toBoolean(inputValue)
  if type(inputValue) == "boolean" then return inputValue end
  if type(inputValue) == "number" then return inputValue ~= 0 end
  if type(inputValue) == "string" then
    local temp = string.lower(inputValue)
    if temp == "true" or temp == "yes" or temp == "1" then return true end
    if temp == "false" or temp == "no" or temp == "0" then return false end
  end
  return nil
end

--- Turns a list of direction words into a set of compass keys.
---@param inputWords table
---@return table
function panel.wordsToExits(inputWords)
  local output = {}
  for _, word in ipairs(inputWords) do
    local key = panel.directionWords[string.lower(tostring(word))]
    if key then output[key] = true end
  end
  return output
end

--- Reads gmcp.Room.Info for the room number and (if sent) its exits.
function panel.onRoomInfo()
  local room = gmcp and gmcp.Room and gmcp.Room.Info
  if type(room) ~= "table" then return end
  panel.setReadout("room", room.num)
  -- [PSEUDO] Exits table has been seen empty; only use it when it has entries
  if type(room.exits) == "table" and next(room.exits) then
    local tempWords = {}
    for key, value in pairs(room.exits) do
      tempWords[#tempWords + 1] = type(key) == "string" and key or value
    end
    panel.setExits(panel.wordsToExits(tempWords))
  end
end

--- Handles an "Obvious ...: north, east, out" line from the game.
---@param inputList string text after the colon
function panel.onExitsLine(inputList)
  local tempWords = {}
  for word in string.gmatch(inputList or "", "%a+") do
    tempWords[#tempWords + 1] = word
  end
  panel.setExits(panel.wordsToExits(tempWords))
end

--- Compass click: walk that way if the arrow is lit and clicking is on.
---@param direction string
function panel.onCompassClick(direction)
  local command = panel.settings.compassCommands[direction]
  if not panel.settings.isCompassClickable or not panel.state.exits[direction] or not command then
    return
  end
  if panel.settings.isDryRun then
    panel.say("dry run, would send: <yellow>" .. command)
  else
    send(command)
  end
end

-- ----------------------------------------------------------------
-- Commands: dgInterface ...
-- ----------------------------------------------------------------

local function onOff(word)
  if word == "on" then return true end
  if word == "off" then return false end
  return nil
end

--- Fills the panel with sample values so it can be checked offline.
function panel.showSample()
  panel.setBar("hp", 85, 100)
  panel.setBar("fatigue", 60, 100)
  panel.setBar("weight", 30, 100)
  panel.setBar("psi", 70, 100)
  panel.setBar("web", 50, 100)
  panel.setReadout("gold", 1250)
  panel.setReadout("silver", 347)
  panel.setReadout("room", 2104)
  panel.setExits({ n = true, e = true, s = true, out = true })
  panel.setPosture("stand")
  panel.setWeaponReady(true)
  panel.setShieldReady(true)
  -- [PSEUDO] Surname "none" demonstrates a field being left out
  panel.setCharacter({ name = "Kaydow7", surname = "none", race = "Human", religion = "Novitiate Unknown", class = "Fighter" })
  panel.rtSync(5)
end

--- Preview: every element on and at its largest value, to check the layout.
--- The next GMCP update replaces these values with real ones.
function panel.showPreview()
  for key, _ in pairs(panel.barTextKeys) do
    panel.setBarVisible(key, true)
    panel.setBar(key, 999, 999)
  end
  panel.setBar("rt", 1, 1)
  if panel.ui.rtNumber then panel.setText(panel.ui.rtNumber, "99", "l") end
  panel.showPause(29.9)
  panel.setReadout("gold", 9999999)
  panel.setReadout("silver", 9999999)
  panel.setReadout("room", 99999)
  local tempExits = {}
  for _, direction in ipairs(panel.compassDirections) do tempExits[direction] = true end
  panel.setExits(tempExits)
  panel.setPosture("stand")
  panel.setWeaponReady(true)
  panel.setShieldReady(true)
  panel.setCharacter({ name = "Kaydow7", surname = "Example-Surnames", race = "Monitanian",
    religion = "Novitiate Unknown", class = "Barbarian" })
end

function panel.help()
  local s = panel.settings
  local tempWidth = 0
  -- [PSEUDO] Pad every command to the longest one so descriptions line up
  for _, entry in ipairs(panel.commandList) do
    tempWidth = math.max(tempWidth, #entry[1])
  end
  cecho("\n<white>" .. panel.tagline .. "<reset>\n")
  cecho("Title: " .. panel.title .. "\n")
  cecho("Author: " .. panel.author .. "\n")
  cecho("Version Number: " .. panel.version .. "\n")
  cecho(panel.description .. "\n\n")
  cecho("<white>Commands<reset>\n")
  for _, entry in ipairs(panel.commandList) do
    cecho(string.format("  <yellow>%-" .. tempWidth .. "s<reset>  %s\n", entry[1], entry[2]))
  end
  cecho(string.format("\nNow: position=%s  floating=%s  visible=%s  compass clicks=%s  dry run=%s  numbers=%s  auto religion=%s\n",
    s.position, tostring(s.isFloating), tostring(s.isVisible), tostring(s.isCompassClickable), tostring(s.isDryRun),
    tostring(s.isShowingBarNumbers), tostring(s.isAutoReligion)))
  cecho(string.format("Weapon: %s  |  Shield: %s  |  rtcheck: %s\n", s.weaponName or "not set", s.shieldName or "not set",
    s.isRtCheck and (panel.state.rtCheck.isSuspended and "on (paused)" or "on") or "off"))
  cecho("Size: " .. s.size .. " (" .. panel.currentLayout().summary .. ")  |  Update file: " .. panel.resolveUpdatePath() .. "\n")
end

--- Runs a dgInterface command. Called by the aliases in the "dgInterface" group.
---@param inputArgs string|nil
function panel.command(inputArgs)
  local verb, rest = string.match(string.lower(inputArgs or ""), "^(%S*)%s*(.-)%s*$")
  local s = panel.settings
  if verb == "" or verb == "help" then
    panel.help(); return
  elseif verb == "options" then
    panel.openOptions(); return
  elseif verb == "top" or verb == "bottom" then
    s.position = verb; s.isVisible = true; s.isFloating = false; panel.applyPlacement(true)
  elseif verb == "float" and onOff(rest) ~= nil then
    s.isFloating = onOff(rest); s.isVisible = true; panel.applyPlacement(true)
    panel.saveSettings()
    panel.say(s.isFloating and "Panel is floating. Drag it by the strip along its top edge."
      or "Panel is docked at the " .. panel.dockPlace() .. ".")
    return
  elseif verb == "show" or verb == "hide" then
    s.isVisible = (verb == "show"); panel.applyPlacement()
  elseif verb == "compass" and onOff(rest) ~= nil then
    s.isCompassClickable = onOff(rest)
  elseif verb == "rtcheck" and onOff(rest) ~= nil then
    panel.setRtCheck(onOff(rest)); return
  elseif verb == "dryrun" and onOff(rest) ~= nil then
    s.isDryRun = onOff(rest)
  elseif verb == "numbers" and onOff(rest) ~= nil then
    s.isShowingBarNumbers = onOff(rest); panel.onVitals()
  elseif verb == "posture" then
    panel.setPosture(rest ~= "clear" and rest or nil)
  elseif verb == "set" then
    local kind, name = string.match(inputArgs or "", "^%s*%S+%s+(%S*)%s*(.-)%s*$")
    panel.setEquipmentName(kind, name); return
  elseif verb == "weapon" and onOff(rest) ~= nil then
    panel.setWeaponReady(onOff(rest))
  elseif verb == "shield" and onOff(rest) ~= nil then
    panel.setShieldReady(onOff(rest))
  elseif verb == "religion" then
    panel.finishReligionRequest(); panel.requestReligion()
  elseif verb == "autoreligion" and onOff(rest) ~= nil then
    s.isAutoReligion = onOff(rest)
  elseif verb == "version" then
    panel.checkForUpdate(true); return
  elseif verb == "update" then
    panel.update(); return
  elseif verb == "path" then
    panel.setUpdatePath(rest); return
  elseif verb == "pausedebug" and onOff(rest) ~= nil then
    panel.state.pause.isDebug = onOff(rest)
    panel.say("Pause debug " .. rest .. (onOff(rest) and ": timing lines will print until you turn it off" or ""))
    return
  elseif verb == "test" then
    panel.showSample()
  elseif verb == "preview" then
    panel.showPreview()
  elseif verb == "size" then
    panel.setSize(rest); return
  elseif verb == "refresh" then
    -- [PSEUDO] Clear anything a preview left in Pause
    panel.state.pause.isCounting = false
    panel.showPause(nil)
    panel.onVitals(); panel.onRoomInfo(); panel.onCharacterStatus()
  elseif verb == "remove" then
    panel.remove(); return
  else
    panel.say("Unknown command. Type <white>dgInterface help<reset> for the list.")
    return
  end
  panel.saveSettings()
  panel.say("ok")
end

-- ----------------------------------------------------------------
-- Start-up and teardown (safe to run again on save or reload)
-- ----------------------------------------------------------------

-- ----------------------------------------------------------------
-- Updates: compare with the .mpackage at the update path
-- ----------------------------------------------------------------

--- Default update file: the "DGateWizardPanel-update" folder in the Mudlet profile.
---@return string
function panel.defaultUpdatePath()
  return getMudletHomeDir() .. "/" .. panel.packageName .. "-update/" .. panel.packageName .. ".mpackage"
end

--- Full path of the update file: expands ~ and adds the file name to a folder.
---@return string
function panel.resolveUpdatePath()
  local output = panel.settings.updatePath or panel.defaultUpdatePath()
  output = output:gsub('^%s*["\']?', ""):gsub('["\']?%s*$', "")
  if output:sub(1, 1) == "~" then
    output = (os.getenv("HOME") or "~") .. output:sub(2)
  end
  -- [PSEUDO] A folder (trailing slash or an existing directory) gets the package file name
  local isFolder = output:sub(-1) == "/"
  if not isFolder and lfs and lfs.attributes then
    isFolder = lfs.attributes(output, "mode") == "directory"
  end
  if isFolder then
    output = output:gsub("/*$", "") .. "/" .. panel.packageName .. ".mpackage"
  end
  return output
end

--- Folder where the update file is unpacked to read its version.
---@return string
function panel.updateCheckFolder()
  return getMudletHomeDir() .. "/" .. panel.packageName .. "_update_check"
end

--- Removes the unzip event handlers from an earlier check.
function panel.killUnzipHandlers()
  for _, id in ipairs(panel.state.unzipHandlerIds or {}) do
    pcall(killAnonymousEventHandler, id)
  end
  panel.state.unzipHandlerIds = {}
end

--- Reads the version line from the unpacked package's config.lua.
---@return string|nil
function panel.readUnpackedVersion()
  local file = io.open(panel.updateCheckFolder() .. "/config.lua", "r")
  if not file then return nil end
  local text = file:read("*a")
  file:close()
  return text:match('version%s*=%s*["\']([^"\']+)["\']')
end

--- Result of the last update check, shown on the options window's Tools page.
---@param inputText string
function panel.setUpdateStatus(inputText)
  panel.state.updateStatus = inputText
  if panel.refreshOptions then panel.refreshOptions() end
end

--- Tells the user whether the update file holds a different version.
---@param inputVersion string|nil version found in the update file
---@param isVerbose boolean also report when nothing needs doing
function panel.reportVersion(inputVersion, isVerbose)
  if not inputVersion then
    panel.setUpdateStatus("Couldn't read a version from the update file.")
  elseif inputVersion ~= panel.version then
    panel.setUpdateStatus("Version " .. inputVersion .. " found.")
  else
    panel.setUpdateStatus("You're up to date.")
  end
  if not inputVersion then
    if isVerbose then panel.say("Couldn't read a version from " .. panel.resolveUpdatePath()) end
  elseif inputVersion ~= panel.version then
    cecho(string.format("\n<yellow>[dgInterface] Your version (%s) is not up to date (%s found). Type <white>dgInterface update<yellow> to install it.<reset>\n",
      panel.version, inputVersion))
  elseif isVerbose then
    panel.say("You're up to date (version " .. panel.version .. ").")
  end
end

--- Unpacks the update file in the background and compares its version.
---@param isVerbose boolean report "up to date" and missing-file messages too
function panel.checkForUpdate(isVerbose)
  local path = panel.resolveUpdatePath()
  if isVerbose then
    panel.say("Installed version: " .. panel.version .. "  |  update file: " .. path)
  end
  if not io.exists(path) then
    panel.setUpdateStatus("No update file there.")
    if isVerbose then panel.say("No package file there. Set one with <white>dgInterface path [file or folder]<reset>.") end
    return
  end
  if type(unzipAsync) ~= "function" then
    panel.setUpdateStatus("Needs Mudlet 4.6 or newer.")
    if isVerbose then panel.say("This Mudlet can't check versions (needs Mudlet 4.6 or newer).") end
    return
  end

  -- [PSEUDO] Listen for this unpack finishing, then read config.lua from it
  local folder = panel.updateCheckFolder()
  panel.killUnzipHandlers()
  panel.state.unzipHandlerIds = {
    registerAnonymousEventHandler("sysUnzipDone", function(_, _, unzipLocation)
      -- [PSEUDO] Ignore other unpacks, and results for a path the user has since changed
      if unzipLocation ~= folder or path ~= panel.resolveUpdatePath() then return end
      panel.killUnzipHandlers()
      panel.state.availableVersion = panel.readUnpackedVersion()
      panel.reportVersion(panel.state.availableVersion, isVerbose)
    end),
    registerAnonymousEventHandler("sysUnzipError", function(_, _, unzipLocation)
      if unzipLocation ~= folder then return end
      panel.killUnzipHandlers()
      panel.setUpdateStatus("Couldn't open the update file.")
      if isVerbose then panel.say("Couldn't open " .. path) end
    end),
  }
  local isStarted, errorText = unzipAsync(path, folder)
  if not isStarted then
    panel.killUnzipHandlers()
    panel.setUpdateStatus("Couldn't open the update file.")
    if isVerbose then panel.say("Couldn't open " .. path .. ": " .. tostring(errorText)) end
  end
end

--- Sets the update path, or shows it when no path is given. Keeps capitals as typed.
---@param inputPath string|nil
function panel.setUpdatePath(inputPath)
  local temp = (inputPath or ""):match("^%s*(.-)%s*$")
  if temp ~= "" then
    panel.settings.updatePath = temp
    panel.saveSettings()
  end
  local path = panel.resolveUpdatePath()
  panel.say("Update path: " .. path .. (io.exists(path) and "  <green>(found)<reset>" or "  <red>(not found)<reset>"))
  if temp ~= "" then
    panel.checkForUpdate(false)
  end
end

--- Replaces this package with the one at the update path.
function panel.update()
  local path = panel.resolveUpdatePath()
  if not io.exists(path) then
    panel.say("No package file at " .. path .. ". Set one with <white>dgInterface path [file or folder]<reset>.")
    return
  end
  if panel.closeOptions then panel.closeOptions() end
  panel.say("Updating from version " .. panel.version .. " using " .. path .. " ...")
  panel.state.updatingFromVersion = panel.version
  -- [PSEUDO] Run after this alias finishes, since uninstalling removes the alias itself
  tempTimer(0.1, function()
    uninstallPackage(panel.packageName)
    local isInstalled, errorText = installPackage(path)
    if isInstalled == false or (isInstalled == nil and errorText) then
      panel.state.updatingFromVersion = nil
      cecho(string.format("\n<red>[dgInterface] Update failed: %s. Reinstall it with lua installPackage(\"%s\")<reset>\n",
        tostring(errorText or "install error"), path))
    end
  end)
end

--- Removes handlers and the temp trigger (and the old 1.0/1.1 "dgp" temp alias, if present).
function panel.killHandlers()
  for _, id in ipairs(panel.handlerIds.events or {}) do
    pcall(killAnonymousEventHandler, id)
  end
  if panel.handlerIds.alias then pcall(killAlias, panel.handlerIds.alias) end
  if panel.handlerIds.trigger then pcall(killTrigger, panel.handlerIds.trigger) end
  if panel.handlerIds.kneelTrigger then pcall(killTrigger, panel.handlerIds.kneelTrigger) end
  if panel.handlerIds.delayTrigger then pcall(killTrigger, panel.handlerIds.delayTrigger) end
  if panel.handlerIds.remainingTrigger then pcall(killTrigger, panel.handlerIds.remainingTrigger) end
  if panel.handlerIds.promptTrigger then pcall(killTrigger, panel.handlerIds.promptTrigger) end
  panel.handlerIds = {}
  -- [PSEUDO] Drop any religion lookup or version check still waiting
  panel.finishReligionRequest()
  panel.killUnzipHandlers()
end

--- Hides the panel and stops all updates until the profile reloads.
function panel.remove()
  panel.killHandlers()
  panel.state.isRemoved = true
  if panel.window then panel.window:hide(); hideWindow(panel.windowName) end
  panel.releaseBorder()
  panel.say("Panel removed. Reload the profile or reinstall to bring it back.")
end

function panel.init()
  panel.loadSettings()
  panel.state.isRemoved = false
  panel.build()
  panel.applyColors()
  panel.applyPlacement()
  -- [PSEUDO] Clicking the icon opens the options (set here so an icon made by an older version gets it too)
  panel.ui.icoApplication:setClickCallback(function() panel.openOptions() end)
  panel.setExits(panel.state.exits)
  panel.killHandlers()

  -- [PSEUDO] GMCP updates drive the bars, money, roundtime, and room number
  panel.handlerIds.events = {
    registerAnonymousEventHandler("gmcp.Char.Vitals", panel.onVitals),
    registerAnonymousEventHandler("gmcp.Room.Info", panel.onRoomInfo),
    registerAnonymousEventHandler("gmcp.Char.Status", panel.onCharacterStatus),
    registerAnonymousEventHandler("sysDataSendRequest", panel.onCommandSent),
    -- [PSEUDO] Wait until every package has made its windows, then restore the layout
    registerAnonymousEventHandler("sysLoadEvent", function() tempTimer(0.5, function() panel.restoreLayout(true) end) end),
    -- [PSEUDO] Only this event has the real width: getUserWindowSize repeats the old one after a big shrink
    registerAnonymousEventHandler("sysUserWindowResizeEvent", function(_, width, _, name)
      if name == panel.windowName then panel.state.windowWidth = tonumber(width) end
    end),
    -- [PSEUDO] Mudlet skips its own save on exit if a script has saved the layout before
    registerAnonymousEventHandler("sysExitEvent", function()
      if type(saveWindowLayout) == "function" then pcall(saveWindowLayout) end
    end),
  }
  -- [PSEUDO] RT starts at each delay line; Pause stops at each prompt
  panel.handlerIds.delayTrigger = tempRegexTrigger(panel.patterns.delay, function()
    panel.onDelayText(line)
  end)
  panel.handlerIds.remainingTrigger = tempRegexTrigger(panel.patterns.remaining, function()
    panel.onRemainingLine(matches[2], line)
  end)
  panel.handlerIds.promptTrigger = tempRegexTrigger(panel.patterns.prompt, function()
    panel.onPromptLine(line)
  end)
  -- [PSEUDO] Exits line, as the Wizard read it. TODO verify the exact game wording.
  panel.handlerIds.trigger = tempRegexTrigger([[^\s*Obvious [^:]*:\s*(.*)$]], function()
    panel.onExitsLine(matches[2])
  end)
  -- [PSEUDO] Kneeling has no GMCP code, so it comes from the game's own message
  panel.handlerIds.kneelTrigger = tempRegexTrigger([[^You kneel\.\s*$]], function()
    panel.onKneelLine()
  end)

  -- [PSEUDO] Commands are real aliases in the "dgInterface" group (see the alias editor)

  -- [PSEUDO] If GMCP data is already here (script reload), show it now
  panel.onVitals()
  panel.onRoomInfo()
  panel.onCharacterStatus()

  -- [PSEUDO] Confirm a finished update, then quietly look for a newer version
  if panel.state.updatingFromVersion then
    panel.say(string.format("Updated from version %s to %s.", panel.state.updatingFromVersion, panel.version))
    panel.state.updatingFromVersion = nil
  end
  tempTimer(2, function() panel.checkForUpdate(false) end)
end

panel.init()

-- [PSEUDO] END PROGRAM
