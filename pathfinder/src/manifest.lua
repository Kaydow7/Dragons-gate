-- ================================================================
-- Title: src/manifest.lua (Pathfinder)
-- Purpose: The load order of Pathfinder's source files: the only list of them.
-- Author: Kaydow7
-- Notes: dev/loader.lua, tests and tools/build.py all read this list. One Mudlet script item per file.
-- ================================================================
return {
    "core/init.lua",
    "ui/theme.lua",
    "core/json.lua",
    "core/settings.lua",
    "game/rooms.lua",
    "game/shortcuts.lua",
    "actions/walk.lua",
    "ui/screen.lua",
    "ui/window.lua",
    "commands.lua",
    "start.lua",
}
