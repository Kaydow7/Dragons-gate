-- Title: Reroller update and loader tests
-- Purpose: Verify version, rollback and lifecycle checks against a simulated package manager.
-- Author: Kaydow7
-- Notes: No real profile, package install, or network access.
-- [PSEUDO] BEGIN PROGRAM
dofile(arg[1])
local files, installs, failNext, removalCount
local current, newer
local realOpen = io.open
local function packageBytes(version)
  return "PK\003\004config.luampackage = [[Reroller]]\nversion = [["..version.."]]\nReroller.xmlPK\005\006"..string.rep("X",18)
end
local root = "/test-releases"
local function archive(version)
  return root.."/releases/"..version.."/Reroller.mpackage"
end
local function setup()
  Mock.loadScript(arg[2])
  current = Reroller.version
  newer = "99.0.0"
  installs, failNext, removalCount = {}, false, 0
  Mock.packages = {"Reroller","rrhelper2"}
  files = {
    [root.."/Reroller-version.txt"] = newer.."\n",
    [root.."/Reroller.mpackage"] = packageBytes(newer),
    [archive(current)] = packageBytes(current),
    [archive(newer)] = packageBytes(newer),
  }
  Reroller.config.updateDir = root
  Mock.echoed, Mock.sent = {}, {}
  return Reroller._p
end
function io.open(path, mode)
  if path:sub(1,#root) ~= root then return realOpen(path, mode) end
  if files[path] then return {read=function() return files[path] end,close=function() end} end
end
function uninstallPackage(name)
  assert(name=="Reroller")
  removalCount = removalCount+1
  raiseEvent("sysUninstallPackage", name)
  Mock.packages = {"rrhelper2"}
  return true
end
function installPackage(path)
  assert(path==archive(current) or path==archive(newer))
  installs[#installs+1]=path
  if failNext then failNext=false; return false end
  Mock.loadScript(arg[2])
  Reroller.version = path==archive(current) and current or newer
  Mock.packages = {"Reroller","rrhelper2"}
  return true
end

Mock.test("check only",function()
  local P=setup()
  Reroller.handleCommand("update check")
  assert(removalCount==0 and table.concat(Mock.echoed):find("available"))
end)
Mock.test("invalid, older or missing release",function()
  local P=setup()
  for _,v in ipairs({"invalid","0.0.1",""}) do
    files[root.."/Reroller-version.txt"]=v
    P.update(false)
    assert(removalCount==0)
  end
  files[root.."/Reroller-version.txt"]=nil
  P.update(false)
  assert(removalCount==0)
end)
Mock.test("different bytes refused",function()
  local P=setup()
  files[root.."/Reroller.mpackage"]="broken"
  P.update(false)
  assert(removalCount==0)
end)
Mock.test("missing recovery package refused",function()
  local P=setup()
  files[archive(current)]=nil
  P.update(false)
  assert(removalCount==0)
end)
Mock.test("active run refused",function()
  local P=setup()
  P.start()
  P.update(false)
  assert(removalCount==0 and P.run)
end)
Mock.test("install and restore stat values",function()
  local P=setup()
  P.show()
  P.gui.fields[2]:print("7")
  P.update(false)
  assert(#installs==1 and Reroller.version==newer and Reroller._p.values[2]=="7")
  assert(Mock.count(Mock.aliases)==1)
end)
Mock.test("immediate rejection rolls back",function()
  local P=setup()
  failNext=true
  P.update(false)
  assert(#installs==2 and installs[2]==archive(current) and Reroller.version==current)
  assert(table.concat(Mock.echoed):find("Restored"))
end)
Mock.test("loader and reload without duplicate aliases",function()
  local P=setup()
  P.shutdown()
  Mock.packages={}
  dofile("./dev/loader.lua")
  assert(Mock.command("/rr") and Reroller._p.gui.window)
  assert(Mock.command("rrdev reload"))
  assert(Mock.count(Mock.aliases)==3)
  assert(Mock.command("/rr start") and Mock.command("/rr stop"))
  assert(#Mock.sent==1 and not next(Mock.triggers))
end)
Mock.finish()
-- [PSEUDO] END PROGRAM
