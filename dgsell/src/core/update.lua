-- ================================================================
-- Title: core/update.lua (DGSell)
-- Purpose: Updates: compare DGSell-version.txt in the update folder and reinstall from it.
-- Author: Kaydow7, with Claude, Dragon's Gate Mudlet project
-- Notes: Lua 5.1 (Mudlet). Loaded in the order of src/manifest.lua; shared helpers live in P (DGSell._p).
--        Moved here unchanged from DGSell.lua 0.18.2, lines 1321-1402.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = DGSell._p

-- ----------------------------------------------------------------
-- [PSEUDO] Updates: compare DGSell-version.txt in the update folder with this version
-- ----------------------------------------------------------------

--- The folder updates come from: your saved choice ("dgsell update from <folder>"), else DGSell-update in this profile.
---@return string|nil folderPath
function P.updateFolder()
    if DGSell.state.updateSource then return DGSell.state.updateSource end
    -- [PSEUDO] Default: DGSell-update in this Mudlet profile, next to DGSell-data (made when first needed)
    local folderPath = getMudletHomeDir() .. "/DGSell-update"
    if lfs and lfs.attributes and not lfs.attributes(folderPath) and lfs.mkdir then lfs.mkdir(folderPath) end
    return folderPath
end
DGSell.updateFolder = P.updateFolder

--- True when version a ("0.10.0") is newer than version b ("0.9.2").
local function isNewerVersion(a, b)
    local partsA, partsB = {}, {}
    for number in string.gmatch(tostring(a), "%d+") do partsA[#partsA + 1] = tonumber(number) end
    for number in string.gmatch(tostring(b), "%d+") do partsB[#partsB + 1] = tonumber(number) end
    for index = 1, math.max(#partsA, #partsB) do
        local first, second = partsA[index] or 0, partsB[index] or 0
        if first ~= second then return first > second end
    end
    return false
end

--- Read the version waiting in the update folder; remembers it when it is newer than this one.
---@return string|nil availableVersion
---@return string|nil problem
function P.checkForUpdate()
    local folder = P.updateFolder()
    if not folder then return nil, "no update folder for this computer (set one with: dgsell update from <folder>)" end
    local handle = io.open(folder .. "/DGSell-version.txt", "r")
    if not handle then return nil, "can't read " .. folder .. "/DGSell-version.txt" end
    local versionText = P.trim(handle:read("*l") or "")
    handle:close()
    if not string.match(versionText, "^%d+%.%d+") then return nil, "DGSell-version.txt doesn't hold a version number" end
    DGSell.state.availableVersion = isNewerVersion(versionText, DGSell.version) and versionText or false
    return versionText, nil
end

--- Tell you once per session (per version) that a newer DGSell is waiting.
---@param isAlways boolean Show it even if it was shown before.
function P.noticeUpdate(isAlways)
    P.checkForUpdate()
    local newer = DGSell.state.availableVersion
    if not newer or (DGSell.state.notifiedVersion == newer and not isAlways) then return end
    DGSell.state.notifiedVersion = newer
    cecho(string.format("<orange>[DGSell]<reset> <yellow>Version %s is available (you have %s). Type<reset> ", newer, DGSell.version))
    cechoLink("<cyan>dgsell update<reset>", function() DGSell.update() end, "Install DGSell " .. newer, true)
    echo("\n")
end

--- Reinstall DGSell from the update folder (uninstall, then install, as getDB does). Your DGSell-data stays.
---@param isForced boolean Reinstall even when the waiting version isn't newer.
function DGSell.update(isForced)
    if DGSell.state.run then return P.say("Wait for the run to finish (or 'dgsell stop') before updating.") end
    local available, problem = P.checkForUpdate()
    if not available then return P.say("Can't update: " .. problem .. ".") end
    if not DGSell.state.availableVersion and not isForced then
        return P.say(string.format("You have the latest version (%s). 'dgsell update force' reinstalls it anyway.", DGSell.version))
    end
    local packagePath = P.updateFolder() .. "/DGSell.mpackage"
    local probe = io.open(packagePath, "r")
    if not probe then return P.say("Can't update: " .. packagePath .. " isn't there.") end
    probe:close()
    P.say(string.format("Updating %s -> %s from %s ...", DGSell.version, available, packagePath))
    -- [PSEUDO] Let this click/alias finish first, then swap the package
    tempTimer(0.1, function()
        local isRemoved, removeError = pcall(uninstallPackage, DGSell.packageName)
        if not isRemoved then return P.say("Update failed while removing the old package: " .. tostring(removeError)) end
        local isInstalled, installResult = pcall(installPackage, packagePath)
        if not isInstalled or installResult == false then
            return P.say("Update failed while installing: " .. tostring(installResult) .. ". Install " .. packagePath .. " by hand.")
        end
        P.say("Updated to " .. tostring(DGSell.version) .. ".")
        DGSell.state.availableVersion, DGSell.state.notifiedVersion = false, false
        DGSell.render()
    end)
end
-- [PSEUDO] END PROGRAM
