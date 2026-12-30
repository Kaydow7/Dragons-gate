-- ================================================================
-- Title: Reroller / ui/window
-- Purpose: Build the compact form and the optional expanded form in a floating window.
-- Author: Kaydow7
-- Notes: Mudlet, Lua 5.1. Load in manifest order.
-- ================================================================
-- [PSEUDO] BEGIN PROGRAM
local P = Reroller._p
local t = P.theme
local width = 560

local function paint(widget, text, color, size, background)
  widget:setStyleSheet(P.style(color, size, background))
  widget:echo(text, color or t.fg, "l" .. math.floor((size or t.body)*0.75+0.5))
end

local function label(key, x, y, w, h, text, color, size)
  local gui = P.gui
  local widget = Geyser.Label:new({name="Reroller."..key, x=x, y=y, width=w, height=h}, gui.panel)
  paint(widget, text or "", color, size)
  return widget
end

local function group(key, title, y, height)
  local frame = label(key.."Frame", 14, y, width-28, height)
  frame:setStyleSheet(P.style() .. "border: 1px solid " .. t.border .. ";")
  label(key.."Title", 28, y-9, #title*8+18, 19, "<center><b>"..title.."</b></center>", t.fg, t.legend)
end

function P.readStats()
  local out = {}
  for i = 1, #P.stats do
    local field = P.gui.fields and P.gui.fields[i]
    out[i] = field and field:getText() or P.values[i]
  end
  return out
end

---@param index number
function P.readName(index)
  local fields = P.gui.fields
  local field = fields and fields[#P.stats+index]
  return field and P.trim(field:getText()) or ""
end

---@param values table
function P.setStats(values)
  for i = 1, #P.stats do
    P.values[i] = tostring(values[i])
    if P.gui.fields then P.gui.fields[i]:print(P.values[i]) end
  end
end

local function input(index, key, x, y, w, value)
  local gui = P.gui
  local css = "QPlainTextEdit { "..P.style().."border: 1px solid "..t.border.."; padding: 3px; }"
  local field = Geyser.CommandLine:new({name="Reroller.Input."..key, x=x, y=y, width=w,
    height=30, stylesheet=css}, gui.panel)
  gui.fields[index] = field
  field:print(value)
  -- [PSEUDO] Consume Enter locally, including in empty or invalid fields.
  field:setAction(function(text)
    if P.run or gui ~= P.gui then return end
    local current = P.trim(text or field:getText())
    if index <= #P.stats and not current:match("^[1-9]$") then
      field:clear()
      return P.message(key .. " requires one digit from 1 to 9.")
    end
    field:print(current)
    local nextField = gui.fields[index % #gui.fields + 1]
    if type(nextField.setFocus) == "function" then nextField:setFocus()
    elseif type(focusCmdLine) == "function" then focusCmdLine(nextField.name)
    else return end
    nextField:selectText()
  end)
  return field
end

local function extraControls(y)
  local gui = P.gui
  group("Creation", "Character creation", y, 113)
  gui.check = label("Continue", 30, y+12, 495, 25, "")
  gui.check:setClickCallback(function()
    if P.run or not P.isDev or gui ~= P.gui then return end
    P.isContinue = not P.isContinue
    P.refresh()
  end)
  for i, name in ipairs({"First name","Last name"}) do
    local x = 30 + (i-1)*260
    label("Name"..i, x, y+41, 220, 21, name, t.muted, t.small)
    input(#P.stats+i, "Name"..i, x, y+65, 236, "")
  end
  y = y+135
  group("Deities", "Select your deity", y, 139)
  gui.choices = {}
  for i = 1, #P.deities do
    local index = i
    local option = label("Choice"..i, 30+((i-1)%2)*260, y+12+math.floor((i-1)/2)*29, 232, 26, "")
    gui.choices[i] = option
    option:setClickCallback(function()
      if P.run or not P.isDev or gui ~= P.gui then return end
      P.deity = index
      P.refresh()
    end)
  end
end

function P.refresh()
  local gui = P.gui
  if not gui.action then return end
  local action = P.run and (P.run.isCreating and "Stop creation" or "Stop rerolling") or "Start rerolling"
  local textColor = P.run and P.run.isCreating and t.bg or t.fg
  paint(gui.action, "<center><b>["..action.."]</b></center>", textColor, t.body, P.run and t.danger or t.bg)
  if P.run then gui.lock:show() else gui.lock:hide() end
  if gui.check then
    paint(gui.check, (P.isContinue and "[✓]" or "[ ]").." Continue character creation (Surprise me)", t.fg, 14)
    for i, option in ipairs(gui.choices) do
      paint(option, (P.deity == i and "[✓] " or "[ ] ")..i..". "..P.deities[i], t.fg, 14)
    end
    paint(gui.selection, "Deity · "..(P.deities[P.deity] or "None selected"), t.fg, t.small)
  end
  local note = P.isContinue and "Continue after a match." or "Stop when all minimums are met."
  if P.run and P.run.isCreating then note = "Use /rr stop to cancel." end
  if #P.status > 14 then note = "" end
  paint(gui.status, '<b><font color="'..t.primary..'">'..P.status..'</font></b>' ..
    (note ~= "" and " · "..note or ""), t.fg, t.small)
end

function P.destroy()
  local gui = P.gui
  if gui.window then
    gui.window:hide()
    if gui.window.delete then gui.window:delete() end
  end
  P.gui = {}
end

local function build()
  if not (Geyser and Geyser.UserWindow and Geyser.Label and Geyser.CommandLine) then
    P.message("Use /rr start with 11 ratings or /rr help. GUI inputs need Mudlet 4.10+.")
    return false
  end
  local gui = P.gui
  gui.fields = {}
  local height = P.isDev and 827 or 474
  gui.window = Geyser.UserWindow:new({name="Reroller.Window", titleText="Reroller", x=120, y=100,
    width=width, height=height, docked=false, autoDock=false, dockPosition="floating", restoreLayout=false})
  gui.window:resize(width, height)
  gui.panel = Geyser.Label:new({name="Reroller.Panel",x=0,y=0,width="100%",height="100%"},gui.window)
  gui.panel:setStyleSheet(P.style())
  label("Title", 16, 4, 330, 30, "<b>Reroller</b>")
  label("Version", width-82, 4, 68, 30, Reroller.version, t.muted, t.small)
  label("Rule", 0, 36, width, 1):setStyleSheet("background-color:"..t.border..";")
  local y = 58
  if P.isDev then
    label("Warning", 16, y-12, 516, 24, "[Reroller] use at your own risk", t.warn, t.small)
    y = y+32
  end
  group("Stats", "Minimum stats (1–9)", y, 205)
  for i, stat in ipairs(P.stats) do
    local x = 30 + (i-1)%3 * 174
    local top = y+17+math.floor((i-1)/3)*39
    label("Stat"..i, x, top, 40, 30, stat)
    input(i, stat, x+43, top, 104, P.values[i])
  end
  local canFocus = type(gui.fields[1].setFocus) == "function" or type(focusCmdLine) == "function"
  label("Hint",30,y+171,498,24,canFocus and "Press Enter to move to the next stat."
    or "Click a field to set its minimum rating.",t.muted,t.small)
  y = y+227
  group("Guide", "Rating guide", y, 94)
  for i = 1, 9 do
    label("Rating"..i, 30+(i-1)%3*174, y+13+math.floor((i-1)/3)*24, 145, 23,
      '<b>'..i..'</b> &nbsp; <font color="'..t.muted..'">'..P.ratings[i]..'</font>', t.fg, 14)
  end
  y = y+114
  if P.isDev then extraControls(y); y = y+296 end
  gui.lock = label("Lock", 14, P.isDev and 82 or 50, width-28, y-(P.isDev and 89 or 57), "")
  gui.lock:setStyleSheet("background-color: rgba(0,0,0,40); border: none;")
  gui.lock:setClickCallback(function() end)
  gui.action = label("Action", 14, y, 196, 32)
  gui.action:setClickCallback(function()
    if gui ~= P.gui then return end
    if P.run then P.stop() else P.start() end
  end)
  local close = label("Close", width-102, y, 88, 32, "<center>[Close]</center>")
  close:setClickCallback(function() if gui == P.gui then P.hide() end end)
  label("Footer", 14, y+44, width-28, 1):setStyleSheet("background-color:"..t.border..";")
  gui.status = label("Status", 14, y+52, width-28, 23)
  if P.isDev then gui.selection = label("Selection", 14, y+75, width-28, 23) end
  return true
end

function P.show()
  if not P.gui.window and not build() then return end
  P.gui.window:show()
  P.gui.isVisible = true
  P.refresh()
end

function P.hide()
  if P.run then P.stop() end
  if P.gui.window then P.gui.window:hide() end
  P.gui.isVisible = false
end
-- [PSEUDO] END PROGRAM
