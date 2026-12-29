# DGateWizardPanel changelog

## 1.13.1 (2026-12-29)
First version published on GitHub.
- The default update file is now `DGateWizardPanel-update/DGateWizardPanel.mpackage` inside the Mudlet
  profile folder. A path you set with `dgInterface path` still takes priority.
- `dgInterface preview` uses Kaydow7 as the sample name.
- The guide, source and installer credit Kaydow7 and retain the original HUD and artwork credits.

## 1.13.0 (2026-12-27)
- RT now has its own countdown beside the bar, like Pause: the whole seconds left (the same way the game's
  `delay` command counts), blank when roundtime is over.
- To make room, the classic size is 30 px wider (1232 px). Sizes 1 to 5 grow by 22 to 30 px.
- `rtcheck` no longer checks for the `wq` command queue (`que.xml` was only for testing).
- The window-layout code now also finds Mudlet's folder on Windows paths.

## 1.12.0 (2026-12-24)
- The panel now has its own Mudlet window, docked at the top or bottom at full width, so windows docked at the
  sides no longer cover it. At the bottom it sits below Mudlet's command line.
- A window such as DGWiz Chat can be docked under the panel: drag it onto the panel's bottom edge.
- New floating mode, off by default: `dgInterface float on|off`, or "Float in its own window" on the Panel page.
- When the profile opens, the panel has Mudlet put its windows back where they were last time.
- If another window ends up docked beside the panel and squeezes it, the panel says how to fix it.

## 1.11.0 (2026-12-22)
- New Panel Options window: type `dgInterface options` or click the icon at the panel's left end.
  Five pages: Panel, Colors, Clicks, Game info and Tools. Changes show right away; Cancel puts them back.
- New color settings: the seven bars, plus the panel's background, text and boxes. "Wizard defaults" restores the
  original colors. Colors are saved with the other settings.
- The window's code is in `DGateWizardPanelOptions.lua`, a second script in the package.
- All earlier `dgInterface` commands work as before, and show in the window while it's open.
