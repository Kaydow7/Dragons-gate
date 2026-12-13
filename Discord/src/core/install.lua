-- ================================================================
-- Title: install.lua
-- Purpose: Recover older XML installations even when .discord is missing.
-- Author: Kc and project contributors
-- Notes: Run with dofile using an absolute path to the generated installer.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local modules = ...
local installer = modules.update.new(function() end)
installer.bootstrap(debug.getinfo(1, "S").source:gsub("^@", ""))
-- [PSEUDO] END PROGRAM
