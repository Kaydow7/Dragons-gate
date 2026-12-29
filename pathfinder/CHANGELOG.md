# Pathfinder changelog

## 0.1.1 (2026-12-29)

- First GitHub release. The source, tests, tools and installer credit Kaydow7.
- Replaced personal setup paths with examples and removed a private design link.
- Added download instructions and a sample round trip using a saved shortcut. Walking behavior is unchanged.

## 0.1.0 — 2026-12-27
- First version: `/walk <room number | shortcut | room name>` with Mudlet's map and pathfinder; dry-run every load,
  `/walk live on|off`, step limit on every load (`/walk limit on|off`), `/walk stop`.
- Shortcuts: `/walk mark|unmark|rename|list|here`, saved in Pathfinder-data/shortcuts.json.
- Window (`/walk gui`): Shortcuts page as the approved mock (2026-12-24) and a Walking page.
- Walk engine and stops taken from DGMapper 0.6.1; it now finishes as soon as the last room arrives.
- Tests: 62 passed (`bash tests/run.sh | grep "^=="`). Lua 5.1 check clean for every source file.
