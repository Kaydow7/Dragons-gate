-- ================================================================
-- Title: Reroller / core/update
-- Purpose: Check local releases and retain the previous installer for recovery.
-- Author: Kaydow7
-- Notes: Mudlet, Lua 5.1. Load in manifest order.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local P = Reroller._p
local packageName = "Reroller"
local fileName = "/Reroller.mpackage"

local function readFile(path)
  local file = io.open(path, "rb")
  if not file then return nil end
  local data = file:read(8*1024*1024+1)
  file:close()
  if data and #data <= 8*1024*1024 then return data end
end

local function findRelease()
  local config = Reroller.config
  local isWindows = type(getOS) == "function" and tostring(getOS()):lower() == "windows"
  local roots = isWindows and {"//Mac/Home/Documents/ChatGPT/Mudlet/Reroller/dist"}
    or {"/Volumes/Black6T/Reroller/dist", (os.getenv("HOME") or "") .. "/Documents/ChatGPT/Mudlet/Reroller/dist"}
  if config.updateDir then roots = {config.updateDir} end
  for _, root in ipairs(roots) do
    local version = readFile(root .. "/Reroller-version.txt")
    if version then return root, P.trim(version) end
  end
end

local function parts(value)
  local a,b,c = value:match("^(%d+)%.(%d+)%.(%d+)$")
  if a then return {tonumber(a),tonumber(b),tonumber(c)} end
end

local function compare(a,b)
  local left, right = parts(a), parts(b)
  if not left or not right then return nil end
  for i = 1, 3 do
    if left[i] ~= right[i] then return left[i] > right[i] and 1 or -1 end
  end
  return 0
end

local function archive(root, version)
  local path = root.."/releases/"..version..fileName
  local bytes = readFile(path)
  -- [PSEUDO] Reject incomplete copies or metadata for another package/version.
  if not bytes or bytes:sub(1,4) ~= "PK\003\004" or bytes:sub(-22,-19) ~= "PK\005\006"
    or not bytes:find("config.luampackage = [[Reroller]]\n", 1, true)
    or not bytes:find("\nversion = [["..version.."]]\n", 1, true)
    or not bytes:find("Reroller.xml", 1, true) then return nil end
  return path, bytes
end

local function hasPackage(reader)
  if type(reader) ~= "function" then return nil end
  local ok, names = pcall(reader)
  if not ok or type(names) ~= "table" then return nil end
  for key, value in pairs(names) do
    if key == packageName or value == packageName then return true end
  end
  return false
end

local function confirm(version, saved, fallback, count, notice)
  if hasPackage(getPackages) == true and Reroller and Reroller.version == version
      and Reroller._p ~= P and Reroller._p and Reroller._p.shutdown then
    Reroller._p.setStats(saved)
    P.isUpdating = false
    P.message(notice .. version)
  elseif count > 0 then
    tempTimer(0.25, function() confirm(version, saved, fallback, count-1, notice) end)
  else
    P.isUpdating = false
    P.message("Could not confirm installation. Recovery package: " .. fallback)
  end
end

---@param isCheck boolean
function P.update(isCheck)
  if P.isUpdating then return P.message("An update is already running.") end
  local root, version = findRelease()
  if not root then return P.message("Local release unavailable. Check Reroller.config.updateDir.") end
  local comparison = compare(version, Reroller.version)
  if not comparison then return P.message("Invalid version. Update cancelled.") end
  if comparison < 0 then return P.message("Refusing a downgrade.") end
  local path, bytes = archive(root, version)
  if not path or bytes ~= readFile(root..fileName) then
    return P.message("Local release is missing or differs from its archive.")
  end
  if comparison == 0 then return P.message("Already current: "..version) end
  if isCheck then return P.message("Version "..version.." available. Use /rr update.") end
  if P.run then return P.message("Use /rr stop before updating.") end
  if hasPackage(getPackages) ~= true or hasPackage(getModules) ~= false
    or type(uninstallPackage) ~= "function" or type(installPackage) ~= "function" then
    return P.message("Install Reroller as a standalone package first.")
  end
  local previous = Reroller.version
  local backup = archive(root, previous)
  if not backup then return P.message("Missing recovery package for "..previous..". Update cancelled.") end
  local saved = P.readStats()
  P.isUpdating = true
  local ok, removed = pcall(uninstallPackage, packageName)
  if not ok or removed ~= true or hasPackage(getPackages) ~= false then
    P.isUpdating = false
    return P.message("Could not remove the installed release.")
  end
  P.shutdown()
  local called, installed = pcall(installPackage, path)
  if called and installed == true then return confirm(version, saved, backup, 20, "Installed ") end
  if hasPackage(getPackages) == false then
    local restored, result = pcall(installPackage, backup)
    if restored and result == true then return confirm(previous, saved, backup, 20, "Update failed. Restored ") end
  end
  P.isUpdating = false
  P.message("Update failed. Restore in Package Manager: " .. backup)
end
-- [PSEUDO] END PROGRAM
