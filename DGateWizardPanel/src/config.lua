mpackage = "DGateWizardPanel"
author = "Kaydow7"
title = "Dragon's Gate Wizard Graphics Panel"
version = "@@version@@"
created = "2026-11-29"
description = [[
Recreation of the 2001 Dragon's Gate Wizard status panel

**Title:** Dragon's Gate Wizard Graphics Panel

**Author:** Kaydow7

**Version Number:** @@version@@

Rebuilds the Wizard's graphics panel with its original look and colors: status bars, compass, posture figure, weapon and shield icons, money, room number, and the character's name, race, religion, and class. Click the sword or shield icon to ready or sheathe it. Six sizes: classic, or 1 to 5 for bigger text, bars, and art. Roundtime adds up stacked delays (double attacks, fumbles); that logic is adapted from Dragons Gate Player HUD (github.com/wizzydizzy-ctrl/dragons-gate-player-hud, MIT License).

**Commands**

- `dgInterface help`: Show this help: title, version, and commands
- `dgInterface options`: Open the options window (or click the icon at the panel's left end)
- `dgInterface size classic|1|2|3|4|5`: Change the panel size: classic, or 1 to 5 for bigger text
- `dgInterface size`: List the sizes and show which one is in use
- `dgInterface top`: Dock the panel at the top of the window
- `dgInterface bottom`: Dock the panel at the bottom of the window
- `dgInterface float on|off`: Float the panel so you can drag it anywhere, or dock it again (off by default)
- `dgInterface show`: Show the panel
- `dgInterface hide`: Hide the panel and give the space back
- `dgInterface compass on|off`: Turn walking by clicking compass arrows on or off
- `dgInterface dryrun on|off`: Print compass, weapon, and shield commands instead of sending them
- `dgInterface rtcheck on|off`: Quietly send 'delay' after roundtime starts and correct the RT bar to the game's count
- `dgInterface numbers on|off`: Show current/max numbers beside the bars (on by default)
- `dgInterface religion`: Look up religion now (runs inf rel, output hidden)
- `dgInterface autoreligion on|off`: Look up religion automatically when a character loads
- `dgInterface posture stand|sit|kneel|lie|dead|clear`: Set the posture figure (GMCP and the kneel message update it automatically)
- `dgInterface set weapon [name]`: Set the weapon the sword icon readies and sheathes when clicked
- `dgInterface set shield [name]`: Set the shield the shield icon readies and sheathes when clicked
- `dgInterface set weapon|shield`: Show the name that is set (add clear to remove it)
- `dgInterface weapon on|off`: Test: light or grey out the sword icon (GMCP updates it automatically)
- `dgInterface shield on|off`: Test: light or grey out the shield icon (GMCP updates it automatically)
- `dgInterface version`: Show your version and check the update file for a newer one
- `dgInterface update`: Install the package found at the update path
- `dgInterface path [file or folder]`: Set where to look for the update (.mpackage file or its folder)
- `dgInterface path`: Show the current update path
- `dgInterface pause debug on|off`: Print the timing of commands, prompts, delay lines, and GMCP updates
- `dgInterface test`: Fill the panel with sample values
- `dgInterface preview`: Show everything on and at its largest values to check the layout
- `dgInterface refresh`: Re-read the current GMCP data (also clears preview values)
- `dgInterface remove`: Stop the panel until the profile reloads

Note: the commands are also listed in the alias editor under the **dgInterface** group.
]]
