-- ================================================================
-- Title: update.lua
-- Purpose: Exercise install.lua, the embedded script and the alias using a fake profile.
-- Author: Kc and project contributors
-- Notes: No network, game commands or access to a real Mudlet profile.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local stage, home = arg[1], arg[2]
local name = "discord-presence"
local packageFile, versionFile = name .. ".mpackage", name .. "-version.txt"
local function read(file)
    local handle = assert(io.open(file, "rb"))
    local bytes = handle:read("*a")
    handle:close()
    return bytes
end
local function write(file, bytes)
    local handle = assert(io.open(file, "wb"))
    assert(handle:write(bytes))
    handle:close()
end
local xml = read(name .. ".xml")
local version = assert(xml:match("<version>([%d.]+)</version>"))
local chunk = assert(xml:match("<script><!%[CDATA%[(.-)%]%]></script>"))
local alias = assert(loadstring(assert(xml:match("<Alias .-<script>(.-)</script>"))))
local function command(action) matches = {".discord", action}; alias(); matches = nil end
local function activate(v)
    local script = chunk:gsub('modules.version = "[%d.]+"', 'modules.version = "' .. v .. '"', 1)
    assert(loadstring(script))()
end

local events, timers, messages, links = {}, {}, {}, {}
local id, removed, installed = 0, 0, 0
local registered, isModule, refuseRemoval, deferInstall, rejectInstall = true, false, false, false, false
local function schedule(list, key, callback)
    id = id + 1
    list[id] = {key, callback}
    return id
end
function registerAnonymousEventHandler(key, callback) return schedule(events, key, callback) end
function killAnonymousEventHandler(key) events[key] = nil end
function tempTimer(delay, callback) return schedule(timers, delay, callback) end
function killTimer(key) timers[key] = nil end
local function fire(event, ...)
    for _, record in pairs(events) do if record[1] == event then record[2](event, ...); return end end
end
local function run(delay)
    for key, timer in pairs(timers) do
        if timer[1] == delay then timers[key] = nil; timer[2](); return end
    end
    error("Missing timer " .. delay)
end
function echo(text) messages[#messages + 1] = text end
function cechoLink(_, callback) links[#links + 1] = callback end
function send() error("Unexpected game command") end
function getMudletHomeDir() return home end
function getModules() return isModule and {name} or {} end
function getPackages() return registered and {"other", name} or {"other"} end
lfs = {attributes = function() return "directory" end, mkdir = function() return true end}
yajl = {
    to_string = function(t) return '{"updateSource":"' .. t.updateSource .. '"}' end,
    to_value = function(s) return {updateSource = assert(s:match('"updateSource":"([^"]+)"'))} end,
}
function uninstallPackage(target)
    assert(target == name and registered)
    if refuseRemoval then return false, "profile save in progress" end
    registered, removed = false, removed + 1
    fire("sysUninstallPackage", target)
    return true
end
function installPackage(target)
    assert(not registered and (target == stage .. "/" .. packageFile or
        target == home .. "/discord-presence-data/github/" .. packageFile))
    if rejectInstall then return nil, "denied" end
    installed = installed + 1
    if not deferInstall then registered = true; activate(version) end
    return true
end

-- [PSEUDO] Reproduce an XML package with its script still registered and its alias missing.
MudletProject = {discordPresence = {version = "1.0.0", shutdown = function() end}}
local function bootstrap() dofile(stage .. "/install.lua") end
bootstrap()
assert(removed == 0 and installed == 0)
run(0.1)
assert(removed == 1 and installed == 1 and MudletProject.discordPresence.version == version)
local settings = home .. "/" .. name .. "-data/settings.json"
assert(read(settings):find(stage, 1, true))
run(3)
command("status")
assert(messages[#messages]:find("v" .. version, 1, true))
command("update")
assert(not next(timers))
command("update force")
command("update force")
run(0.1)
assert(removed == 2 and installed == 2)
run(3)
assert(not next(timers))

-- [PSEUDO] A profile save, a module of the same name or unsaved work must block replacement.
refuseRemoval = true
command("update force")
run(0.1)
refuseRemoval, isModule = false, true
command("update force")
run(0.1)
isModule = false
local app = MudletProject.discordPresence
local originalBusy = app.isBusy
command("update force")
app.isBusy = function() return true end
run(0.1)
command("update force")
assert(not next(timers) and removed == 2 and installed == 2)
app.isBusy = originalBusy

-- [PSEUDO] Test Windows and Mac paths, malformed metadata and files changing before the swap.
command([[update from "X:\Mixed Case\discord-presence.mpackage"]])
assert(read(settings):find("X:/Mixed Case", 1, true))
local dir = home .. "/Mixed Case"
local txt, archive = dir .. "/" .. versionFile, dir .. "/" .. packageFile
command("UPDATE FROM '" .. txt .. "'")
assert(read(settings):find(dir, 1, true))
command("update")
write(txt, "9.9.9\n")
command("update")
write(archive, read(stage .. "/" .. packageFile))
command("update")
write(txt, "1.2.3oops\n")
command("update force")
assert(not next(timers) and installed == 2)
write(txt, version .. "\n")
command("update force")
write(archive, "truncated")
run(0.1)
assert(removed == 2)
command("update from " .. stage .. "/")
assert(read(settings):find(stage, 1, true))

-- [PSEUDO] Reuse the actual release for an upgrade from an older fixture.
activate("0.10.0")
run(3)
assert(#links == 1)
fire("sysConnectionEvent")
run(5)
command()
assert(#links == 1)
command("help")
assert(#links == 2)
deferInstall = true
links[2]()
run(0.1)
assert(not registered and removed == 3 and installed == 3)
run(0.25)
registered, deferInstall = true, false
activate(version)
run(0.25)
assert(messages[#messages]:find("Installed v" .. version, 1, true))
run(3)
assert(not next(timers))
links[1]()
assert(not next(timers), "An old link remained active")
activate("9.9.9")
run(3)
command("update force")
bootstrap()
run(0.1)
assert(removed == 3 and installed == 3 and not next(timers))
local major, minor = version:match("^(%d+)%.(%d+)")
activate(major .. "." .. tostring(tonumber(minor) * 10 + 1) .. ".0")
run(3)
command("update force")
assert(not next(timers) and #links == 2, "Version parts must compare numerically")
activate(version)
run(3)
rejectInstall = true
command("update force")
run(0.1)
assert(not registered and messages[#messages]:find("Installation failed", 1, true))
rejectInstall = false
bootstrap()
run(0.1)
assert(registered and installed == 4 and removed == 4)
fire("sysUninstallPackage", name)
assert(not next(events) and not next(timers))

-- [PSEUDO] New users check the public release. Explicit local preferences win.
os.remove(settings)
local jobs = {}
local base = "https://raw.githubusercontent.com/Kaydow7/Dragons-gate/main/Discord/dist/"
function downloadFile(path, url)
    assert(url:sub(1, #base) == base)
    jobs[#jobs + 1] = {url = url, path = path}
    return true
end
local manifest = name .. "-release.txt"
local function complete(file, bytes)
    local job = table.remove(jobs, 1)
    assert(job and job.url == base .. file)
    write(job.path, bytes or read(stage .. "/" .. file))
    fire("sysDownloadDone", job.path)
end
registered = true
activate("0.9.0")
run(3)
command()
assert(#jobs == 1)
fire("sysDownloadDone", "unrelated-download")
complete(manifest)
assert(#links == 3 and #jobs == 0 and not next(timers))
command("update")
complete(manifest)
complete(packageFile, "bad")
assert(removed == 4 and installed == 4 and not next(timers))
command("update")
complete(manifest)
local bytes = read(stage .. "/" .. packageFile)
complete(packageFile, bytes:sub(1, 1000) .. string.char((bytes:byte(1001)+1)%256) .. bytes:sub(1002))
assert(removed == 4 and installed == 4 and not next(timers))
command("update")
complete(manifest, "<html>error</html>")
assert(#jobs == 0 and not next(timers))
command("update")
fire("sysDownloadError", "offline", table.remove(jobs, 1).path)
assert(messages[#messages]:find("Cannot download", 1, true))
command("update")
run(30)
complete(manifest)
assert(removed == 4 and #jobs == 0)
command("update")
complete(manifest)
complete(packageFile)
assert(removed == 4)
run(0.1)
assert(registered and installed == 5 and removed == 5 and MudletProject.discordPresence.version == version)
run(3)
complete(manifest)
command("update")
complete(manifest)
assert(not next(timers) and #jobs == 0)
command("update from " .. stage)
assert(read(settings):find(stage, 1, true) and #jobs == 0)
command("update from github")
assert(read(settings):find("github", 1, true))
complete(manifest)
command("update force")
complete(manifest)
command("update from " .. stage)
complete(packageFile)
assert(installed == 5 and removed == 5 and not next(timers))
command("update from github")
fire("sysUninstallPackage", name)
assert(not next(events) and not next(timers))
print("PASS: GitHub source, manual download, checksum, timeouts, source changes and cleanup")
print("PASS: missing alias migration, settings, folder paths, notices, guarded swaps, delayed install and recovery")
-- [PSEUDO] END PROGRAM
