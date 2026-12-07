-- RealTracker: tracks which dungeon bosses awarded Tarnished Undermine Real today.

local ADDON = ...
local REAL_NAME = "tarnished undermine real" -- matched case-insensitively (English client)

local SOURCE_WINDOW_LOOT = 120 -- seconds a looted corpse stays the source for a Real received later
local SOURCE_WINDOW_BOSS = 180 -- seconds an ENCOUNTER_END boss stays the fallback source
local SOURCE_WINDOW_DEATH = 30 -- seconds a plain UNIT_DIED stays the last-resort source

local db
local frame, textLine
local recentDeaths = {} -- [guid] = name, for creatures that died in this instance
local lastBoss, lastDeath, pendingLoot

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function now() return GetTime() end

local function IsReal(text)
  return text and text:lower():find(REAL_NAME, 1, true) ~= nil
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

-- Turn a GlobalString like "You receive loot: %sx%d." into a Lua pattern.
local function ToPattern(fmt)
  if not fmt then return nil end
  local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
  p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. p .. "$"
end

-- Multi-quantity patterns first so the plain ones don't swallow "x3".
local SELF_PATTERNS = {}
for _, key in ipairs({
  "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "CURRENCY_GAINED_MULTIPLE",
  "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF", "CURRENCY_GAINED",
}) do
  local pat = ToPattern(_G[key])
  if pat then table.insert(SELF_PATTERNS, pat) end
end

-- Returns the quantity if msg says *you* received Tarnished Undermine Real.
local function ParseSelfReal(msg)
  for _, pat in ipairs(SELF_PATTERNS) do
    local item, qty = msg:match(pat)
    if item then
      if IsReal(item) then return tonumber(qty) or 1 end
      return nil
    end
  end
end

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------

local function CheckReset()
  if not db then return end
  if db.resetAt and time() >= db.resetAt then
    db.dungeons, db.dungeonOrder, db.total = {}, {}, 0
    print("|cffffd100RealTracker:|r daily reset - kills cleared.")
  end
  local secs = SecondsUntilReset()
  if secs then db.resetAt = time() + secs end
end

local function Record(dungeon, boss, qty)
  CheckReset()
  local d = db.dungeons[dungeon]
  if not d then
    d = { bosses = {}, order = {}, total = 0 }
    db.dungeons[dungeon] = d
    table.insert(db.dungeonOrder, dungeon)
  end
  local b = d.bosses[boss]
  if not b then
    b = { reals = 0 }
    d.bosses[boss] = b
    table.insert(d.order, boss)
  end
  b.reals = b.reals + qty
  b.time = time()
  d.total = d.total + qty
  db.total = db.total + qty
end

local function CurrentSource()
  local t = now()
  if pendingLoot and t - pendingLoot.t <= SOURCE_WINDOW_LOOT then return pendingLoot.name end
  if lastBoss and t - lastBoss.t <= SOURCE_WINDOW_BOSS then return lastBoss.name end
  if lastDeath and t - lastDeath.t <= SOURCE_WINDOW_DEATH then return lastDeath.name end
  return "Unknown boss"
end

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------

local function BuildText()
  local lines = {}
  local secs = db.resetAt and (db.resetAt - time())
  table.insert(lines, string.format("|cffffd100Today:|r %d Real%s   |cff888888resets in %s|r",
    db.total, db.total == 1 and "" or "s", secs and FormatDuration(secs) or "?"))
  table.insert(lines, " ")
  if #db.dungeonOrder == 0 then
    table.insert(lines, "|cff888888No Reals from bosses yet today.|r")
  end
  for _, dungeon in ipairs(db.dungeonOrder) do
    local d = db.dungeons[dungeon]
    table.insert(lines, string.format("|cff66ccff%s|r  |cffffd100(%d)|r", dungeon, d.total))
    for _, boss in ipairs(d.order) do
      local b = d.bosses[boss]
      table.insert(lines, string.format("   |cff00ff00\226\156\147|r %s  |cffffd100x%d|r  |cff888888%s|r",
        boss, b.reals, date("%H:%M", b.time)))
    end
    table.insert(lines, " ")
  end
  return table.concat(lines, "\n")
end

local function Refresh()
  if frame and frame:IsShown() then
    CheckReset()
    textLine:SetText(BuildText())
    frame.content:SetHeight(textLine:GetStringHeight() + 10)
  end
end

local function CreateUI()
  frame = CreateFrame("Frame", "RealTrackerFrame", UIParent, "BasicFrameTemplateWithInset")
  frame:SetSize(300, 340)
  frame:SetPoint("CENTER")
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:Hide()
  tinsert(UISpecialFrames, "RealTrackerFrame") -- close with Escape

  frame.TitleText = frame.TitleText or frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  frame.TitleText:SetPoint("TOP", 0, -5)
  frame.TitleText:SetText("Tarnished Undermine Real")

  local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 10, -30)
  scroll:SetPoint("BOTTOMRIGHT", -30, 10)

  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(255, 10)
  scroll:SetScrollChild(content)
  frame.content = content

  textLine = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  textLine:SetPoint("TOPLEFT", 4, -4)
  textLine:SetWidth(250)
  textLine:SetJustifyH("LEFT")
  textLine:SetSpacing(2)

  frame:SetScript("OnShow", Refresh)
  local elapsed = 0
  frame:SetScript("OnUpdate", function(_, dt) -- keep the reset countdown live
    elapsed = elapsed + dt
    if elapsed >= 30 then elapsed = 0; Refresh() end
  end)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local events = CreateFrame("Frame")

local function InInstance()
  local name, instanceType = GetInstanceInfo()
  if instanceType == "party" or instanceType == "raid" then return name end
end

local handlers = {}

function handlers.ADDON_LOADED(name)
  if name ~= ADDON then return end
  RealTrackerDB = RealTrackerDB or {}
  db = RealTrackerDB
  db.dungeons = db.dungeons or {}
  db.dungeonOrder = db.dungeonOrder or {}
  db.total = db.total or 0
  CreateUI()
end

function handlers.PLAYER_LOGIN()
  CheckReset()
  C_Timer.NewTicker(60, CheckReset) -- catch the reset while logged in
end

function handlers.PLAYER_ENTERING_WORLD()
  wipe(recentDeaths)
  lastBoss, lastDeath, pendingLoot = nil, nil, nil
end

function handlers.ENCOUNTER_END(_, encounterName, _, _, success)
  if success == 1 then lastBoss = { name = encounterName, t = now() } end
end

function handlers.COMBAT_LOG_EVENT_UNFILTERED()
  local _, sub, _, _, _, _, _, destGUID, destName = CombatLogGetCurrentEventInfo()
  if sub ~= "UNIT_DIED" or not destGUID or not destName then return end
  local unitType = strsplit("-", destGUID)
  if unitType ~= "Creature" or not InInstance() then return end
  recentDeaths[destGUID] = destName
  lastDeath = { name = destName, t = now() }
end

function handlers.LOOT_OPENED()
  if not InInstance() then return end
  for slot = 1, GetNumLootItems() do
    local link = GetLootSlotLink(slot)
    local _, itemName = GetLootSlotInfo(slot)
    if IsReal(link) or IsReal(itemName) then
      local name
      if GetLootSourceInfo then
        local guid = GetLootSourceInfo(slot)
        name = guid and recentDeaths[guid]
      end
      name = name or (UnitIsDead("target") and UnitName("target")) or CurrentSource()
      pendingLoot = { name = name, t = now() }
      return
    end
  end
end

local function OnSelfMessage(msg)
  local qty = ParseSelfReal(msg)
  if not qty then return end
  local dungeon = InInstance() or GetRealZoneText() or "Unknown"
  local boss = CurrentSource()
  pendingLoot = nil
  Record(dungeon, boss, qty)
  print(string.format("|cffffd100RealTracker:|r +%d from %s (%s)", qty, boss, dungeon))
  Refresh()
end
handlers.CHAT_MSG_LOOT = OnSelfMessage
handlers.CHAT_MSG_CURRENCY = OnSelfMessage

for event in pairs(handlers) do
  pcall(events.RegisterEvent, events, event) -- some events may not exist on every client
end
events:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

SLASH_REALTRACKER1 = "/reals"
SLASH_REALTRACKER2 = "/realtracker"
SlashCmdList.REALTRACKER = function(arg)
  arg = (arg or ""):lower():match("^%s*(.-)%s*$")
  if arg == "reset" then
    db.dungeons, db.dungeonOrder, db.total = {}, {}, 0
    print("|cffffd100RealTracker:|r cleared.")
    Refresh()
  elseif arg == "print" then
    CheckReset()
    for line in BuildText():gmatch("[^\n]+") do
      if line ~= " " then print(line) end
    end
  else
    frame:SetShown(not frame:IsShown())
  end
end
