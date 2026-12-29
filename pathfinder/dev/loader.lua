-- ================================================================
-- Title: dev/loader.lua (Pathfinder)
-- Purpose: Run Pathfinder straight from the project's src/ folder in Mudlet, with no package installed.
-- Author: Kaydow7
-- Notes: Setup, once per profile: uninstall the Pathfinder package, then make a Mudlet Script item holding one line:
--          Mac:     dofile([[/Users/example/Dragons-gate/pathfinder/dev/loader.lua]])
--          Windows: dofile([[C:/Users/example/Dragons-gate/pathfinder/dev/loader.lua]])
--        "pfdev reload" reads every source file again after a change. It stops at the first file that fails
--        and names it. While developing, don't install dist/Pathfinder.mpackage in the same profile.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

PathfinderDev = PathfinderDev or {}

--- The project folder: the one this loader was read from.
local function projectRoot()
    local source = debug.getinfo(1, "S").source
    local path = source:match("^@(.*)/dev/loader%.lua$")
    return path or PathfinderDev.root
end
PathfinderDev.root = projectRoot() or PathfinderDev.root

--- Is the released Pathfinder package installed in this profile? (Two copies would fight over the window.)
local function isPackageInstalled()
    for _, packageName in ipairs(getPackages and getPackages() or {}) do
        if packageName == "Pathfinder" then return true end
    end
    return false
end

--- Load every file in src/manifest.lua, in order. Returns true when all loaded.
---@return boolean isLoaded
function PathfinderDev.load()
    local root = PathfinderDev.root
    if not root then
        cecho("<red>[Pathfinder dev]<reset> Can't tell where the project is. Set PathfinderDev.root first.\n")
        return false
    end
    if isPackageInstalled() then
        cecho("<red>[Pathfinder dev]<reset> The Pathfinder package is installed in this profile. Uninstall it first "
            .. "(Package Manager), then type: pfdev reload\n")
        return false
    end
    local isOk, files = pcall(dofile, root .. "/src/manifest.lua")
    if not isOk or type(files) ~= "table" then
        cecho("<red>[Pathfinder dev]<reset> Can't read src/manifest.lua: " .. tostring(files) .. "\n")
        return false
    end
    -- [PSEUDO] Each file runs as its own chunk, as each script item does in the package
    for _, relativePath in ipairs(files) do
        local chunk, loadError = loadfile(root .. "/src/" .. relativePath)
        if not chunk then
            cecho("<red>[Pathfinder dev]<reset> " .. relativePath .. " won't load: " .. tostring(loadError) .. "\n")
            return false
        end
        local isRun, runError = pcall(chunk)
        if not isRun then
            cecho("<red>[Pathfinder dev]<reset> " .. relativePath .. " failed: " .. tostring(runError) .. "\n")
            return false
        end
    end
    -- [PSEUDO] The "/walk" alias the package would provide, made once per load
    if PathfinderDev.aliasId then killAlias(PathfinderDev.aliasId) end
    PathfinderDev.aliasId = tempAlias([[^/walk(?:\s+(.*))?$]], function() Pathfinder.handleCommand(matches[2]) end)
    cecho(string.format("<green>[Pathfinder dev]<reset> Pathfinder %s loaded from src/ (%d files).\n",
        tostring(Pathfinder and Pathfinder.version), #files))
    return true
end

if PathfinderDev.reloadAliasId then killAlias(PathfinderDev.reloadAliasId) end
PathfinderDev.reloadAliasId = tempAlias([[^pfdev reload$]], function() PathfinderDev.load() end)
PathfinderDev.load()
-- [PSEUDO] END PROGRAM
