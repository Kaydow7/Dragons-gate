-- ================================================================
-- Title: Reroller / core/init
-- Purpose: Initialize the namespace and cancel pending actions on reload.
-- Author: Kaydow7
-- Notes: Mudlet, Lua 5.1. Load in manifest order.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
Reroller = Reroller or {}
if Reroller._p and Reroller._p.shutdown then Reroller._p.shutdown() end
Reroller.version = "1.2.2"
Reroller.config = Reroller.config or {}
Reroller.state = Reroller.state or {}
Reroller._p = {}
local P = Reroller._p
P.stats = {"STR","INT","WIS","DEX","AGI","CON","CHA","WIL","PRE","PER","LUK"}
P.ratings = {[0]="Awful","Poor","Low","Aver","Fair","Good","Great","Excel","Superb","Godly"}
P.rank = {}
for n = 0, 9 do P.rank[P.ratings[n]] = n end
P.deities = {"Odarous","Sa","Set","Unknown","Taath","Rinanni","Elindale"}
P.gui = {}
P.status = "Ready"
P.isDev, P.isContinue, P.isUpdating = false, false, false
P.values = Reroller.state.targets or {}
for i = 1, #P.stats do P.values[i] = P.values[i] or "1" end
Reroller.state.targets = P.values

---@param value any
function P.trim(value)
  return tostring(value or ""):match("^%s*(.-)%s*$")
end

---@param text string
function P.message(text)
  echo("[Reroller] " .. text .. "\n")
end
-- [PSEUDO] END PROGRAM
