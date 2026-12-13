-- ================================================================
-- Title: src/manifest.lua (DGSell)
-- Purpose: The source files, in load order. Used by dev/loader.lua, the tests and tools/build.py.
-- Author: Kaydow7, with Claude, Dragon's Gate Mudlet project
-- Notes: Order matters: core/init.lua creates DGSell and P; start.lua runs last.
-- ================================================================
return {
    "core/init.lua",
    "core/json.lua",
    "game/names.lua",
    "game/keywords.lua",
    "game/lists.lua",
    "core/settings.lua",
    "core/update.lua",
    "actions/send.lua",
    "game/inventory.lua",
    "actions/looks.lua",
    "actions/unlock.lua",
    "ui/list.lua",
    "actions/replies.lua",
    "actions/runs.lua",
    "game/nosell.lua",
    "ui/settings.lua",
    "commands.lua",
    "start.lua",
}
