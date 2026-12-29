-- ================================================================
-- Title: src/core/settings.lua (Pathfinder)
-- Purpose: Load and save Pathfinder's settings (Pathfinder-data/settings.json).
-- Author: Kaydow7
-- Notes: Only the numbers in P.settingRules are saved. LIVE walking and "no step limit" are never saved:
--        they are off again at every load.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM

local P = Pathfinder._p

--- Read settings.json; unknown keys, wrong types and out-of-range numbers are ignored or clamped.
function P.loadSettings()
    local saved = P.readJson("settings.json")
    if type(saved) ~= "table" then return end
    for key, rule in pairs(P.settingRules) do
        if type(saved[key]) == "number" then Pathfinder.config[key] = P.clamp(rule, saved[key]) end
    end
end

--- Write settings.json.
function P.saveSettings()
    local values = { format = "pathfinder-settings", version = 1 }
    for key in pairs(P.settingRules) do values[key] = Pathfinder.config[key] end
    P.writeJson("settings.json", values)
end

--- Change one saved number by its step (stepper buttons) and save.
---@param key string
---@param direction number -1 or 1
function Pathfinder.stepSetting(key, direction)
    local rule = P.settingRules[key]
    if not rule then return end
    Pathfinder.config[key] = P.clamp(rule, Pathfinder.config[key] + direction * rule.step)
    P.saveSettings()
    if key == "fontSize" then P.applyTheme("classic") end
end
-- [PSEUDO] END PROGRAM
