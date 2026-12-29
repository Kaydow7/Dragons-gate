-- ================================================================
-- Title: DGChat Loader.lua
-- Purpose: Private module loader for the DGChat package.
-- Author: Kaydow7 (extracted from legacy DragonsGateHUD 0.3.111)
-- Source: github.com/wizzydizzy-ctrl/dragons-gate-player-hud v0.3.111 (MIT)
-- License notice for the Dragons Gate HUD code in this package:
--   Copyright (c) 2026 Dragons Gate HUD contributors
--   Permission is hereby granted, free of charge, to any person obtaining
--   a copy of this software and associated documentation files, to deal in
--   the Software without restriction, including without limitation the
--   rights to use, copy, modify, merge, publish, distribute, sublicense,
--   and/or sell copies, subject to including this notice. THE SOFTWARE IS
--   PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
-- Notes: Replaces the legacy global package.preload table with a
--        package-owned table, so this package cannot collide with the
--        legacy HUD or with the other extracted package. Unknown module
--        names (for example "lfs") fall through to Mudlet's require.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

-- [PSEUDO] Create or reuse the package namespace without wiping live state
DGChat = DGChat or {}
DGChat.version = "1.5.3"
DGChat._preload = DGChat._preload or {}
DGChat._loaded = DGChat._loaded or {}

--- Loads a bundled module once and caches its result.
---@param moduleName string Name of the bundled module.
---@return any output The module table returned by its factory.
function DGChat.require(moduleName)
  -- [PSEUDO] BEGIN FUNCTION
  local namespace = DGChat
  local output = namespace._loaded[moduleName]
  local factory = namespace._preload[moduleName]

  -- [PSEUDO] Return a cached module when it was already built
  if output ~= nil then
    return output
  end

  -- [PSEUDO] Defer to Mudlet for libraries this package does not bundle
  if factory == nil then
    return require(moduleName)
  end

  -- [PSEUDO] Build the module and cache it (true when it returns nothing)
  output = factory(moduleName)
  if output == nil then
    output = true
  end
  namespace._loaded[moduleName] = output
  return output
  -- [PSEUDO] END FUNCTION
end

-- [PSEUDO] END PROGRAM
