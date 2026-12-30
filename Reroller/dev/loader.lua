-- ================================================================
-- Title: dev/loader.lua (Reroller)
-- Purpose: Run Reroller straight from the project's src/ folder in Mudlet, with no package installed.
-- Author: Kaydow7, Dragon's Gate Mudlet project
-- Notes: Setup, once per profile: uninstall the Reroller package, then make a Mudlet Script item holding one line:
--          Mac:     dofile([[/path/to/Dragons-gate/Reroller/dev/loader.lua]])
--          Windows: dofile([[C:/path/to/Dragons-gate/Reroller/dev/loader.lua]])
--        "rrdev reload" reads every source file again after a change. It stops at the first file that fails
--        and names it. While developing, don't install dist/Reroller.mpackage in the same profile.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

RerollerDev = RerollerDev or {}

--- The project folder: the one this loader was read from.
local function projectRoot()
    local source = debug.getinfo(1, "S").source
    local path = source:gsub("\\", "/"):match("^@(.*)/dev/loader%.lua$")
    return path or RerollerDev.root
end
RerollerDev.root = projectRoot() or RerollerDev.root

--- Is the released Reroller package installed in this profile? (Two copies would fight over the window.)
local function isPackageInstalled()
    for _, packageName in ipairs(getPackages and getPackages() or {}) do
        if packageName == "Reroller" then return true end
    end
    return false
end

--- Load every file in src/manifest.lua, in order. Returns true when all loaded.
---@return boolean isLoaded
function RerollerDev.load()
    local root = RerollerDev.root
    if not root then
        cecho("<red>[Reroller dev]<reset> Can't tell where the project is. Set RerollerDev.root first.\n")
        return false
    end
    if isPackageInstalled() then
        cecho("<red>[Reroller dev]<reset> The Reroller package is installed in this profile. Uninstall it first "
            .. "(Package Manager), then type: rrdev reload\n")
        return false
    end
    local isOk, files = pcall(dofile, root .. "/src/manifest.lua")
    if not isOk or type(files) ~= "table" then
        cecho("<red>[Reroller dev]<reset> Can't read src/manifest.lua: " .. tostring(files) .. "\n")
        return false
    end
    -- [PSEUDO] Each file runs as its own chunk, as each script item does in the package
    for _, relativePath in ipairs(files) do
        local chunk, loadError = loadfile(root .. "/src/" .. relativePath)
        if not chunk then
            cecho("<red>[Reroller dev]<reset> " .. relativePath .. " won't load: " .. tostring(loadError) .. "\n")
            return false
        end
        local isRun, runError = pcall(chunk)
        if not isRun then
            cecho("<red>[Reroller dev]<reset> " .. relativePath .. " failed: " .. tostring(runError) .. "\n")
            return false
        end
    end
    -- [PSEUDO] The "/rr" alias the package would provide, made once per load
    if RerollerDev.aliasId then killAlias(RerollerDev.aliasId) end
    RerollerDev.aliasId = tempAlias([[^/rr(?:\s+(.*))?$]], function() Reroller.handleCommand(matches[2]) end)
    cecho(string.format("<green>[Reroller dev]<reset> Reroller %s loaded from src/ (%d files).\n",
        tostring(Reroller and Reroller.version), #files))
    return true
end

if RerollerDev.reloadAliasId then killAlias(RerollerDev.reloadAliasId) end
RerollerDev.reloadAliasId = tempAlias([[^rrdev reload$]], function() RerollerDev.load() end)
RerollerDev.load()
-- [PSEUDO] END PROGRAM
