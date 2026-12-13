local modules = {}
modules.init = (function(...)
-- ================================================================
-- Title: init.lua
-- Purpose: Provide the release identity to the editor, installer and build.
-- Author: Kc and project contributors
-- Notes: The package ID must match the original XML installation.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local modules = ...
modules.version = "2.0.0"
modules.packageName = "discord-presence"
modules.githubUrl = "https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/Discord/dist"
-- [PSEUDO] END PROGRAM

end)(modules)
modules.update = (function(...)
-- ================================================================
-- Title: update.lua
-- Purpose: Check GitHub or a local release pair and replace this package on request.
-- Author: Kc and project contributors
-- Notes: The recovery installer uses local files only.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local modules = ...
local name = modules.packageName
local packageFile, versionFile = name .. ".mpackage", name .. "-version.txt"
local update = {}

local function say(message)
    echo("[Discord Presence] " .. message .. "\n")
end

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function normalize(path)
    if type(path) ~= "string" then return nil end
    path = trim(path):gsub("^[\"']", ""):gsub("[\"']$", ""):gsub("\\", "/"):gsub("/+$", "")
    local file = (path:match("([^/]+)$") or ""):lower()
    if file == packageFile or file == versionFile or file == "install.lua" then
        path = path:sub(1, -#file - 1):gsub("/+$", "")
    end
    if path:find("%c") or not (path:match("^/") or path:match("^%a:/")) then return nil end
    return path
end

local function valid(v)
    return type(v) == "string" and #v <= 40 and v:match("^%d+%.%d+[%d%.]*$") and
        not v:find("..", 1, true) and not v:match("%.$")
end

local function compare(a, b)
    local left, right = a:gmatch("%d+"), b:gmatch("%d+")
    while true do
        local x, y = left(), right()
        if not x and not y then return 0 end
        x, y = tonumber(x) or 0, tonumber(y) or 0
        if x ~= y then return x > y and 1 or -1 end
    end
end

local function read(path, limit)
    local file = io.open(path, "rb")
    if not file then return nil end
    local value = file:read(limit)
    file:close()
    return value
end

local function ensureFolder(path)
    if not lfs or not lfs.attributes or not lfs.mkdir then return false end
    return lfs.attributes(path, "mode") == "directory" or lfs.mkdir(path)
end

local function loadSettings(path)
    local raw = read(path, 65536)
    if not raw then return {} end
    if not yajl then return nil end
    local ok, config = pcall(yajl.to_value, raw)
    if ok and type(config) == "table" then return config end
end

local function saveSettings(dir, path, config)
    if not ensureFolder(dir) or not yajl or not config then return false end
    local ok, json = pcall(yajl.to_string, config)
    if not ok or type(json) ~= "string" then return false end
    local tmp = path .. ".tmp"
    local file = io.open(tmp, "wb")
    if not file then return false end
    local written = file:write(json)
    local closed = file:close()
    if written and closed then
        if os.rename(tmp, path) then return true end
        -- [PSEUDO] Some Windows builds cannot rename over an existing file.
        local backup = path .. ".previous"
        if not lfs.attributes(backup) and os.rename(path, backup) then
            if os.rename(tmp, path) then os.remove(backup); return true end
            os.rename(backup, path)
        end
    end
    os.remove(tmp)
    return false
end

local function check(folder)
    if not folder then return nil, "Use .discord update from <folder> first." end
    local path = folder .. "/" .. versionFile
    local raw = read(path, 128)
    if not raw then return nil, "Cannot read " .. path end
    local version = trim(raw)
    if not valid(version) then return nil, "Invalid version in " .. path end
    local archive = folder .. "/" .. packageFile
    local file = io.open(archive, "rb")
    if not file then return nil, "Cannot read " .. archive end
    -- [PSEUDO] Our builder stores config.lua uncompressed as the first ZIP entry.
    -- Refuse a mismatched or truncated pair before removing the installed copy.
    local header = file:read(512) or ""
    local trailer = file:seek("end", -22) and file:read(22) or ""
    file:close()
    local marker = "config.luampackage = [[" .. name .. "]]\nversion = [[" .. version .. "]]\n"
    if header:sub(1, 4) ~= "PK\003\004" or header:sub(31, 30 + #marker) ~= marker
        or trailer:sub(1, 4) ~= "PK\005\006" then
        return nil, "Package and version do not match. Replace both files in " .. folder
    end
    return version
end

local function listed(reader)
    local ok, list = pcall(reader)
    if not ok or type(list) ~= "table" then return nil end
    for _, installed in pairs(list) do
        if installed == name then return true end
    end
    return false
end

local function live()
    return MudletProject and MudletProject.discordPresence
end

local function busy()
    local app = live()
    return app and app.isBusy and app.isBusy()
end

-- [PSEUDO] Mudlet can queue installation during a profile save. Verify the new
-- script and package registration before reporting a successful replacement.
local function verify(version, previous, path, bootstrapFolder, attempts)
    local app = live()
    if app and app ~= previous and app.version == version and listed(getPackages) then
        if bootstrapFolder and app.setUpdateSource then app.setUpdateSource(bootstrapFolder) end
        say("Installed v" .. version .. ". Use .discord to open or .discord status to check.")
    elseif attempts > 0 then
        tempTimer(0.25, function() verify(version, previous, path, bootstrapFolder, attempts - 1) end)
    else
        say("Could not confirm v" .. version .. ". Check Package Manager and .discord status. Installer: " .. path)
    end
end

local function swap(folder, version, bootstrap)
    local path = folder .. "/" .. packageFile
    local home = type(getMudletHomeDir) == "function" and normalize(getMudletHomeDir())
    if home and (folder .. "/"):lower():find((home .. "/" .. name .. "/"):lower(), 1, true) == 1 then
        return say("Move the update files outside the installed package folder before updating.")
    end
    local previous = live()
    local isPackage, isModule = listed(getPackages), listed(getModules)
    if isPackage == nil or isModule == nil then return say("Cannot read Mudlet's package and module lists.") end
    if isModule then return say("Remove " .. name .. " in Module Manager first.") end
    if not isPackage and (previous or not bootstrap) then
        return say("A script is running outside the registered package. Check Scripts and Aliases before installing.")
    end
    if busy() then return say("Finish or cancel your edits and stop custom updates with .discord off first.") end
    if previous and valid(previous.version) and compare(previous.version, version) > 0 then
        return say("Refusing to replace a newer running version.")
    end
    if isPackage then
        local ok, removed, err = pcall(uninstallPackage, name)
        if not ok or removed ~= true or listed(getPackages) ~= false then
            return say("Could not remove " .. name .. ". Wait for Mudlet to finish saving and retry. "
                .. tostring(ok and (err or "") or removed))
        end
    end
    local ok, installed, err = pcall(installPackage, path)
    if not ok or installed ~= true then
        return say("Installation failed. " .. tostring(ok and (err or "") or installed)
            .. " Install this file in Package Manager: " .. path)
    end
    verify(version, previous, path, bootstrap and folder or nil, 20)
end

--- One updater per loaded script. The bootstrap can also run without a working alias.
---@param redraw function Refresh the existing title when a release appears.
function update.new(redraw)
    local self = {}
    local home = type(getMudletHomeDir) == "function" and normalize(getMudletHomeDir())
    local dir = home and home .. "/" .. name .. "-data"
    local path = dir and dir .. "/settings.json"
    local settings = path and loadSettings(path)
    local source = settings and normalize(settings.updateSource)
    local cache = dir and dir .. "/github"
    local remote = cache and modules.github and modules.github.new(cache)
    local waiting, downloading, lastCheck, cachedRelease
    local available, pending, noticeTimer, isStopped
    local notified = {}

    local function showVersion(version)
        local nextVersion = version and compare(version, modules.version) > 0 and version or nil
        if available ~= nextVersion then
            available = nextVersion
            redraw(available)
        end
    end

    -- [PSEUDO] Share one in-flight check between startup, Help and an explicit
    -- update. Reopening the UI must not keep polling GitHub.
    local function query(forceCheck, callback)
        if source then
            local version, issue = check(source)
            showVersion(version)
            return callback(version, issue)
        end
        if not remote or not ensureFolder(dir) or not ensureFolder(cache) then
            return callback(nil, "Cannot prepare the profile's update cache.")
        end
        if downloading then return callback(nil, "A download is already in progress.") end
        if waiting then
            if #waiting < 12 then waiting[#waiting + 1] = callback end
            return
        end
        if not forceCheck and lastCheck and os.time() - lastCheck < 600 then
            return callback(cachedRelease and cachedRelease.version)
        end
        waiting = {callback}
        remote.check(function(release, issue)
            local callbacks = waiting
            waiting, lastCheck, cachedRelease = nil, os.time(), release
            local version = release and release.version
            showVersion(version)
            for _, fn in ipairs(callbacks) do fn(version, issue, release) end
        end)
    end

    function self.setSource(input)
        local useGitHub = trim(input):lower() == "github"
        local newSource = normalize(input)
        if not useGitHub and not newSource then return say("Use .discord update from github or enter an absolute folder path.") end
        if not settings or not path then return say("Cannot read the profile's update settings.") end
        local prior = settings.updateSource
        settings.updateSource = newSource or "github"
        if not saveSettings(dir, path, settings) then
            settings.updateSource = prior
            return say("Could not save the update folder in " .. path)
        end
        if remote then remote.cancel() end
        if pending then killTimer(pending); pending = nil end
        waiting, downloading, lastCheck, cachedRelease = nil, nil, nil, nil
        source = newSource
        showVersion(nil)
        say("Update source: " .. (source or modules.githubUrl))
        self.notice(false, true)
    end

    local function queueInstall(from, version, bootstrap)
        say("Installing v" .. version .. " from " .. from .. " ...")
        pending = tempTimer(0.1, function()
            pending = nil
            if isStopped then return end
            if (source or cache) ~= from or check(from) ~= version then return say("Update files changed. Try again.") end
            swap(from, version, bootstrap)
        end)
    end

    function self.install(force, bootstrap)
        if isStopped or pending or downloading then return end
        if busy() then return say("Finish or cancel your edits and stop custom updates with .discord off first.") end
        query(true, function(version, problem, release)
            if isStopped or pending or downloading then return end
            if not version then return say("Cannot update. " .. problem) end
            local order = compare(version, modules.version)
            if order < 0 then return say("The available version is older. Downgrade skipped.") end
            if order == 0 and not force then
                return say("Already running v" .. modules.version .. ". Use .discord update force to reinstall.")
            end
            if source then return queueInstall(source, version, bootstrap) end
            downloading = true
            say("Downloading v" .. version .. " from GitHub ...")
            remote.fetch(release, function(from, err)
                downloading = false
                if not from then return say("Cannot update. " .. err) end
                queueInstall(from, version, false)
            end)
        end)
    end

    local function announce(always)
        if not available or (notified[available] and not always) then return end
        notified[available] = true
        local text = "[Discord Presence] Version " .. available .. " available (running " .. modules.version .. "). "
        if type(cechoLink) == "function" then
            echo(text)
            cechoLink("<yellow>.discord update<reset>", function() self.install(false) end,
                "Install Discord Presence " .. available, true)
            echo("\n")
        else
            echo(text .. "Type .discord update\n")
        end
    end

    function self.notice(always, explicit)
        if isStopped or pending or downloading then return end
        query(explicit, function(_, issue)
            if issue and explicit then say(issue) end
            announce(always)
        end)
    end

    function self.schedule(seconds)
        if isStopped then return end
        if noticeTimer then killTimer(noticeTimer) end
        noticeTimer = tempTimer(seconds, function() noticeTimer = nil; self.notice(false) end)
    end

    function self.command(raw)
        local input = trim(raw or "")
        local action = input:lower()
        if action == "status" then
            say("v" .. modules.version .. " | " .. (source or modules.githubUrl))
            query(true, function(version, issue)
                say("v" .. modules.version .. " | " .. (version and ("Source version " .. version) or issue))
            end)
        elseif action == "update" or action == "update force" then
            self.install(action == "update force")
        elseif action:match("^update%s+from%s+") then
            local _, last = action:find("^update%s+from%s+")
            self.setSource(input:sub(last + 1))
        elseif action:match("^update%s") then
            say("Use .discord update, .discord update force, .discord update from github or .discord update from <folder>.")
        else
            return false
        end
        return true
    end

    function self.shutdown()
        isStopped = true
        if remote then remote.cancel() end
        waiting = nil
        if pending then killTimer(pending) end
        if noticeTimer then killTimer(noticeTimer) end
    end

    function self.bootstrap(input)
        source = normalize(input)
        if not source then return say("Run install.lua with dofile and the full path to the file.") end
        self.install(true, true)
    end
    return self
end
return update
-- [PSEUDO] END PROGRAM

end)(modules)
modules.install = (function(...)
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

end)(modules)