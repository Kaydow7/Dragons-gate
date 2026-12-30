-- ================================================================
-- Title: Reroller / ui/theme
-- Purpose: Keep the approved terminal palette and text styles together.
-- Author: Kaydow7
-- Notes: Mudlet, Lua 5.1. Load in manifest order.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local P = Reroller._p
P.theme = {
  bg="#000000", fg="#ffffff", border="#ffffff", muted="#c0c0c0",
  primary="#3bd63b", danger="#ff3b3b", warn="#ffd75f",
  font="'DejaVu Sans Mono', Menlo, monospace", body=15, small=13, legend=11,
}

---@param color string
---@param size number
---@param background string
function P.style(color, size, background)
  local t = P.theme
  return string.format("background-color: %s; color: %s; border: none; font-family: %s; font-size: %dpx;",
    background or t.bg, color or t.fg, t.font, size or t.body)
end
-- [PSEUDO] END PROGRAM
