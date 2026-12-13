-- ================================================================
-- Title: manifest.lua
-- Purpose: Declare the embedded modules in dependency order.
-- Author: Kc and project contributors
-- Notes: The release builder reads this list.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
return {
    "core/init", "core/github", "core/update", "model", "discordService", "ui/theme",
    "ui/widgets", "ui/mainWindow", "ui/helpWindow", "controller", "main",
}
-- [PSEUDO] END PROGRAM
