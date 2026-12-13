-- ================================================================
-- Title: dev/loader.lua (DGSell)
-- Purpose: Run DGSell straight from the project's src/ folder in Mudlet, with no package installed.
-- Author: Kaydow7, with Claude, Dragon's Gate Mudlet project
-- Notes: Setup, once per profile: uninstall the DGSell package, then make a Mudlet Script item holding one line:
--          Mac:     dofile([[/Users/example/Dragons-gate/dgsell/dev/loader.lua]])
--          Windows: dofile([[C:/Users/example/Dragons-gate/dgsell/dev/loader.lua]])
--        "dgdev reload" reads every source file again after a change. It stops at the first file that fails
--        and names it. While developing, don't use "dgsell update": that installs the released package.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

DGSellDev = DGSellDev or {}

--- The project folder: the one this loader was read from.
local function projectRoot()
    local source = debug.getinfo(1, "S").source
    local path = source:match("^@(.*)/dev/loader%.lua$")
    return path or DGSellDev.root
end
DGSellDev.root = projectRoot() or DGSellDev.root

--- Is the released DGSell package installed in this profile? (Two copies would fight over the window.)
local function isPackageInstalled()
    for _, packageName in ipairs(getPackages and getPackages() or {}) do
        if packageName == "DGSell" then return true end
    end
    return false
end

--- Load every file in src/manifest.lua, in order. Returns true when all loaded.
---@return boolean isLoaded
function DGSellDev.load()
    local root = DGSellDev.root
    if not root then
        cecho("<red>[DGSell dev]<reset> Can't tell where the project is. Set DGSellDev.root first.\n")
        return false
    end
    if isPackageInstalled() then
        cecho("<red>[DGSell dev]<reset> The DGSell package is installed in this profile. Uninstall it first "
            .. "(Package Manager), then type: dgdev reload\n")
        return false
    end
    local isOk, files = pcall(dofile, root .. "/src/manifest.lua")
    if not isOk or type(files) ~= "table" then
        cecho("<red>[DGSell dev]<reset> Can't read src/manifest.lua: " .. tostring(files) .. "\n")
        return false
    end
    -- [PSEUDO] Each file runs as its own chunk, as each script item does in the package
    for _, relativePath in ipairs(files) do
        local chunk, loadError = loadfile(root .. "/src/" .. relativePath)
        if not chunk then
            cecho("<red>[DGSell dev]<reset> " .. relativePath .. " won't load: " .. tostring(loadError) .. "\n")
            return false
        end
        local isRun, runError = pcall(chunk)
        if not isRun then
            cecho("<red>[DGSell dev]<reset> " .. relativePath .. " failed: " .. tostring(runError) .. "\n")
            return false
        end
    end
    -- [PSEUDO] The "dgsell" alias the package would provide, made once per load
    if DGSellDev.aliasId then killAlias(DGSellDev.aliasId) end
    DGSellDev.aliasId = tempAlias([[^dgsell(?:\s+(.*))?$]], function() DGSell.handleCommand(matches[2]) end)
    cecho(string.format("<green>[DGSell dev]<reset> DGSell %s loaded from src/ (%d files).\n",
        tostring(DGSell and DGSell.version), #files))
    return true
end

if DGSellDev.reloadAliasId then killAlias(DGSellDev.reloadAliasId) end
DGSellDev.reloadAliasId = tempAlias([[^dgdev reload$]], function() DGSellDev.load() end)
DGSellDev.load()
-- [PSEUDO] END PROGRAM
