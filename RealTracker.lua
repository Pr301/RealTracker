-- RealTracker (WoW Forever): a daily checklist of dungeon bosses that award Tarnished Undermine Real.
--
-- Bosses are ticked automatically when a boss encounter ends or when Reals arrive after looting a
-- boss, and can be ticked or unticked by hand. Everything clears at the daily reset.
-- Forever runs on the modern (Mainline) API: the combat log is off-limits to addons and some
-- strings can come back as "secret" values, so neither is relied on.

local ADDON, ns = ...
local DUNGEONS, REAL_ID = ns.DUNGEONS, ns.REAL_CURRENCY_ID
local REAL_NAME = "tarnished undermine real"

local SOURCE_WINDOW_LOOT = 120 -- seconds a looted corpse stays the source of a gain
local SOURCE_WINDOW_BOSS = 300 -- seconds a finished encounter stays the fallback source

local db
local frame, rows, otherText, summaryText
local lastBoss, pendingLoot
local Refresh

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function now() return GetTime() end

-- Returns v unless it's a secret value we may not touch.
local function Safe(v)
  if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
  return v
end

local function IsRealText(text)
  text = Safe(text)
  return type(text) == "string" and text:lower():find(REAL_NAME, 1, true) ~= nil
end

local function Normalize(s)
  s = s:lower():gsub("&", " and "):gsub("[^%w ]", ""):gsub("%s+", " ")
  return (s:match("^%s*(.-)%s*$"))
end

-- Lookup from normalized boss name (and each half of a "X & Y" pair) to its catalog entry.
local BOSS_BY_KEY, TOTAL_BOSSES, TOTAL_REALS = {}, 0, 0
for _, d in ipairs(DUNGEONS) do
  for _, b in ipairs(d.bosses) do
    local name = b[1]
    b.name, b.reals, b.dungeon = name, b[2], d
    BOSS_BY_KEY[Normalize(name)] = b
    for part in (Normalize(name) .. " and "):gmatch("(.-) and ") do
      if part ~= "" then BOSS_BY_KEY[part] = BOSS_BY_KEY[part] or b end
    end
    TOTAL_BOSSES, TOTAL_REALS = TOTAL_BOSSES + 1, TOTAL_REALS + b.reals
  end
end

local function FindBoss(name)
  name = Safe(name)
  return name and BOSS_BY_KEY[Normalize(name)]
end

local function SecondsUntilReset()
  local secs
  if C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset then
    secs = C_DateAndTime.GetSecondsUntilDailyReset()
  elseif GetQuestResetTime then
    secs = GetQuestResetTime()
  end
  if secs and secs > 0 and secs <= 86400 then return secs end
end

local function FormatDuration(secs)
  secs = math.max(0, math.floor(secs))
  return string.format("%dh %02dm", math.floor(secs / 3600), math.floor(secs % 3600 / 60))
end

local function InInstance()
  local name, instanceType = GetInstanceInfo()
  if instanceType == "party" or instanceType == "raid" then return Safe(name) end
end

-- True when you're inside this dungeon. The game reports Dire Maul and Stratholme as one
-- instance, so "Dire Maul" lights up all of its wings.
local function IsCurrentDungeon(d)
  local instance = InInstance()
  if not instance then return false end
  return d.name == instance or d.name:sub(1, #instance + 2) == instance .. " ("
end

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------

local function ClearDay()
  db.killed, db.other = {}, {}
end

local function CheckReset()
  if not db then return end
  local expired = db.resetAt and time() >= db.resetAt
  local secs = SecondsUntilReset()
  db.resetAt = secs and (time() + secs) or (not expired and db.resetAt or nil)
  if expired then
    ClearDay()
    print("|cffffd100RealTracker:|r daily reset - checklist cleared.")
    if secs then Refresh() end -- only once the next reset time is known, so this can't loop
  end
end

local function MarkKilled(boss, reals)
  CheckReset()
  local k = db.killed[boss.name]
  if not k then
    k = { time = time() }
    db.killed[boss.name] = k
  end
  if reals then k.got = (k.got or 0) + reals end
end

local function Progress(d)
  local done, got, total = 0, 0, 0
  for _, b in ipairs(d.bosses) do
    total = total + b.reals
    if db.killed[b.name] then done, got = done + 1, got + b.reals end
  end
  return done, #d.bosses, got, total
end

local function CurrentSourceName()
  local t = now()
  if pendingLoot and t - pendingLoot.t <= SOURCE_WINDOW_LOOT then return pendingLoot.name end
  if lastBoss and t - lastBoss.t <= SOURCE_WINDOW_BOSS then return lastBoss.name end
end

local function OnRealsGained(qty)
  local instance = InInstance()
  if not instance or qty <= 0 then return end -- only count Reals earned inside an instance
  local source = CurrentSourceName()
  pendingLoot = nil
  local boss = FindBoss(source)
  if boss then
    MarkKilled(boss, qty)
    print(string.format("|cffffd100RealTracker:|r +%d from %s", qty, boss.name))
  else
    -- Not in the catalog: keep it in an "Other" list so nothing is lost.
    CheckReset()
    local label = string.format("%s - %s", instance, source or "Unknown boss")
    db.other[label] = (db.other[label] or 0) + qty
    print(string.format("|cffffd100RealTracker:|r +%d from %s (not in the boss list - tick it by hand)",
      qty, source or "an unknown boss"))
  end
  Refresh()
end

---------------------------------------------------------------------------
-- Main window
---------------------------------------------------------------------------

local ROW_H, HEADER_H, WIDTH = 20, 22, 290

local function Layout()
  local y = -4
  for _, r in ipairs(rows) do
    if r.isHeader then
      r:SetPoint("TOPLEFT", 0, y)
      y = y - HEADER_H
    elseif db.collapsed[r.dungeon.name] then
      r:Hide()
    else
      r:Show()
      r:SetPoint("TOPLEFT", 8, y)
      y = y - ROW_H
    end
  end
  otherText:SetPoint("TOPLEFT", 4, y - 8)
  y = y - 8 - (otherText:GetText() and otherText:GetStringHeight() or 0)
  frame.content:SetHeight(-y + 10)
end

function Refresh()
  if not (frame and frame:IsShown()) then return end
  CheckReset()

  local doneAll, gotAll = 0, 0
  for _, r in ipairs(rows) do
    if r.isHeader then
      local done, total, got, totalReals = Progress(r.dungeon)
      doneAll, gotAll = doneAll + done, gotAll + got
      local here = IsCurrentDungeon(r.dungeon)
      local color = here and "|cffffff00" or done == total and "|cff00ff00" or "|cff66ccff"
      r.text:SetText(string.format("%s %s%s|r  %s%d/%d bosses, %d/%d Reals|r",
        db.collapsed[r.dungeon.name] and "+" or "-", color, r.dungeon.name,
        here and "|cffffff00" or "|cffbbbbbb", done, total, got, totalReals))
    else
      local k = db.killed[r.boss.name]
      r:SetChecked(k ~= nil)
      r.label:SetText(k and ("|cff888888" .. r.boss.name .. "|r") or r.boss.name)
      r.amount:SetText(string.format("|cffffd100%d|r", r.boss.reals))
    end
  end

  local secs = db.resetAt and (db.resetAt - time())
  summaryText:SetText(string.format("|cffffd100Today:|r %d/%d bosses, %d/%d Reals   |cff888888resets in %s|r",
    doneAll, TOTAL_BOSSES, gotAll, TOTAL_REALS, secs and FormatDuration(secs) or "?"))

  local lines = {}
  for label, qty in pairs(db.other) do
    table.insert(lines, string.format("   %s  |cffffd100x%d|r", label, qty))
  end
  if #lines > 0 then
    table.sort(lines)
    otherText:SetText("|cff66ccffOther Reals today|r\n" .. table.concat(lines, "\n"))
  else
    otherText:SetText(nil)
  end
  Layout()
end

local function CreateUI()
  frame = CreateFrame("Frame", "RealTrackerFrame", UIParent, "BasicFrameTemplateWithInset")
  frame:SetSize(WIDTH + 40, 480)
  frame:SetPoint("CENTER")
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:Hide()
  tinsert(UISpecialFrames, "RealTrackerFrame") -- close with Escape

  local title = frame.TitleText or frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOP", 0, -5)
  title:SetText("Tarnished Undermine Real")

  summaryText = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  summaryText:SetPoint("TOPLEFT", 14, -32)

  local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 10, -50)
  scroll:SetPoint("BOTTOMRIGHT", -30, 10)

  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(WIDTH, 10)
  scroll:SetScrollChild(content)
  frame.content = content

  rows = {}
  for _, d in ipairs(DUNGEONS) do
    local header = CreateFrame("Button", nil, content)
    header:SetSize(WIDTH, HEADER_H)
    header.isHeader, header.dungeon = true, d
    header.text = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    header.text:SetPoint("LEFT", 4, 0)
    header:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    header:SetScript("OnClick", function()
      db.collapsed[d.name] = not db.collapsed[d.name] or nil
      Refresh()
    end)
    table.insert(rows, header)

    for _, b in ipairs(d.bosses) do
      local row = CreateFrame("CheckButton", nil, content, "UICheckButtonTemplate")
      row:SetSize(ROW_H, ROW_H)
      row:SetHitRectInsets(0, -(WIDTH - 40), 0, 0) -- make the whole line clickable
      row.dungeon, row.boss = d, b
      row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      row.label:SetPoint("LEFT", row, "RIGHT", 2, 0)
      row.amount = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      row.amount:SetPoint("LEFT", row, "LEFT", WIDTH - 30, 0)
      row:SetScript("OnClick", function(self)
        if self:GetChecked() then MarkKilled(b) else db.killed[b.name] = nil end
        Refresh()
      end)
      table.insert(rows, row)
    end
  end

  otherText = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  otherText:SetWidth(WIDTH - 8)
  otherText:SetJustifyH("LEFT")
  otherText:SetSpacing(2)

  frame:SetScript("OnShow", Refresh)
  local elapsed = 0
  frame:SetScript("OnUpdate", function(_, dt) -- keep the reset countdown live
    elapsed = elapsed + dt
    if elapsed >= 30 then elapsed = 0; Refresh() end
  end)
end

local function Toggle()
  frame:SetShown(not frame:IsShown())
end
RealTracker_Toggle = Toggle -- for the addon compartment (## AddonCompartmentFunc)

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------

local minimapButton

local function PlaceMinimapButton()
  local angle = math.rad(db.minimap.angle)
  local r = (Minimap:GetWidth() / 2) + 10
  minimapButton:ClearAllPoints()
  minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function ShowTooltip(owner)
  CheckReset()
  GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
  GameTooltip:AddLine("Tarnished Undermine Real")
  local doneAll, gotAll = 0, 0
  for _, d in ipairs(DUNGEONS) do
    local done, total, got, totalReals = Progress(d)
    doneAll, gotAll = doneAll + done, gotAll + got
    local r, g, b = 1, 1, 1                                -- not started / in progress: white
    if done == total then r, g, b = 0, 1, 0 end            -- all done: green
    local lr, lg, lb = 1, 1, 1
    if IsCurrentDungeon(d) then                            -- the dungeon you're in: all yellow
      lr, lg, lb, r, g, b = 1, 1, 0, 1, 1, 0
    end
    GameTooltip:AddDoubleLine(d.name, string.format("%d/%d  (%d/%d)", done, total, got, totalReals),
      lr, lg, lb, r, g, b)
  end
  GameTooltip:AddLine(" ")
  GameTooltip:AddDoubleLine("Today", string.format("%d/%d bosses, %d/%d Reals",
    doneAll, TOTAL_BOSSES, gotAll, TOTAL_REALS), 1, 0.82, 0, 1, 0.82, 0)
  local secs = db.resetAt and (db.resetAt - time())
  if secs then GameTooltip:AddDoubleLine("Resets in", FormatDuration(secs), 0.6, 0.6, 0.6, 0.6, 0.6, 0.6) end
  GameTooltip:AddLine("|cff888888Click to open, drag to move.|r")
  GameTooltip:Show()
end

local function CreateMinimapButton()
  local b = CreateFrame("Button", "RealTrackerMinimapButton", Minimap)
  minimapButton = b
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("AnyUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetPoint("TOPLEFT", 7, -5)

  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetSize(18, 18)
  icon:SetPoint("TOPLEFT", 7, -6)
  icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
  local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(REAL_ID)
  icon:SetTexture(info and info.iconFileID or "Interface\\Icons\\INV_Misc_Coin_17")

  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetPoint("TOPLEFT")

  b:SetScript("OnClick", Toggle)
  b:SetScript("OnEnter", ShowTooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      db.minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
      PlaceMinimapButton()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

  PlaceMinimapButton()
  b:SetShown(not db.minimap.hide)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
local handlers = {}

function handlers.ADDON_LOADED(name)
  if name ~= ADDON then return end
  RealTrackerDB = RealTrackerDB or {}
  db = RealTrackerDB
  db.dungeons, db.dungeonOrder, db.total, db.realItemID = nil, nil, nil, nil -- v1/v2 leftovers
  db.killed = db.killed or {}
  db.other = db.other or {}
  db.collapsed = db.collapsed or {}
  db.minimap = db.minimap or { angle = 200 }
  CreateUI()
  CreateMinimapButton()
  events:UnregisterEvent("ADDON_LOADED")
end

function handlers.PLAYER_LOGIN()
  CheckReset()
  C_Timer.NewTicker(60, CheckReset) -- catch the reset while logged in
end

function handlers.PLAYER_ENTERING_WORLD()
  lastBoss, pendingLoot = nil, nil
  Refresh() -- recolor the current dungeon
end
handlers.ZONE_CHANGED_NEW_AREA = handlers.PLAYER_ENTERING_WORLD

function handlers.ENCOUNTER_END(_, encounterName, _, _, success)
  encounterName = Safe(encounterName)
  if success ~= 1 or not encounterName then return end
  lastBoss = { name = encounterName, t = now() }
  local boss = FindBoss(encounterName)
  if boss then
    MarkKilled(boss)
    Refresh()
  end
end

function handlers.LOOT_OPENED()
  if not InInstance() then return end
  for slot = 1, GetNumLootItems() do
    local _, itemName = GetLootSlotInfo(slot)
    if IsRealText(GetLootSlotLink(slot)) or IsRealText(itemName) then
      local guid = Safe(GetLootSourceInfo(slot))
      local name
      if guid and guid == Safe(UnitGUID("target")) then name = Safe(UnitName("target")) end
      pendingLoot = { name = name or CurrentSourceName(), t = now() }
      return
    end
  end
end

function handlers.CURRENCY_DISPLAY_UPDATE(currencyID, _, quantityChange)
  if currencyID ~= REAL_ID or not quantityChange or quantityChange <= 0 then return end
  OnRealsGained(quantityChange)
end

for event in pairs(handlers) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

SLASH_REALTRACKER1 = "/reals"
SLASH_REALTRACKER2 = "/realtracker"
SlashCmdList.REALTRACKER = function(arg)
  arg = (arg or ""):lower():match("^%s*(.-)%s*$")
  if arg == "reset" then
    ClearDay()
    print("|cffffd100RealTracker:|r checklist cleared.")
    Refresh()
  elseif arg == "print" then
    CheckReset()
    for _, d in ipairs(DUNGEONS) do
      local done, total, got, totalReals = Progress(d)
      print(string.format("|cff66ccff%s|r %d/%d bosses, %d/%d Reals", d.name, done, total, got, totalReals))
    end
  elseif arg == "minimap" then
    db.minimap.hide = not db.minimap.hide or nil
    minimapButton:SetShown(not db.minimap.hide)
  else
    Toggle()
  end
end
