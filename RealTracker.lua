-- RealTracker (WoW Forever): tracks which dungeon bosses awarded Tarnished Undermine Real today.
--
-- Forever runs on the modern (Mainline) API: the combat log is off-limits to addons and some
-- strings can come back as "secret" values. So instead of parsing chat or the combat log, this
-- watches the Real's count go up (as a currency or as a bag item, whichever it is) and credits
-- the gain to the boss whose corpse was looted, or else the last boss encounter that ended.

local ADDON = ...
local REAL_NAME = "tarnished undermine real" -- matched case-insensitively (English client)

local SOURCE_WINDOW_LOOT = 120 -- seconds a looted corpse stays the source of a gain
local SOURCE_WINDOW_BOSS = 300 -- seconds a finished encounter stays the fallback source

local db
local frame, textLine
local lastBoss, pendingLoot
local realItemID          -- learned from the loot window or bags if the Real is an item
local itemCount           -- last known bag count of the item (nil = no baseline yet)

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function now() return GetTime() end

-- Returns s unless it's nil or a secret value we may not touch.
local function Safe(s)
  if s == nil or (issecretvalue and issecretvalue(s)) then return nil end
  return s
end

local function IsReal(text)
  text = Safe(text)
  return type(text) == "string" and text:lower():find(REAL_NAME, 1, true) ~= nil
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

---------------------------------------------------------------------------
-- Data
---------------------------------------------------------------------------

local function ClearDay()
  db.dungeons, db.dungeonOrder, db.total = {}, {}, 0
end

local function CheckReset()
  if not db then return end
  if db.resetAt and time() >= db.resetAt then
    ClearDay()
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
  return "Unknown boss"
end

local Refresh -- forward declaration

local function OnRealsGained(qty)
  local dungeon = InInstance()
  if not dungeon or qty <= 0 then return end -- only count Reals earned inside an instance
  local boss = CurrentSource()
  pendingLoot = nil
  Record(dungeon, boss, qty)
  print(string.format("|cffffd100RealTracker:|r +%d from %s (%s)", qty, boss, dungeon))
  Refresh()
end

---------------------------------------------------------------------------
-- Detecting gains
---------------------------------------------------------------------------

-- Item flavour: count the Real in bags, learning its item ID by name the first time.
local function FindRealItemID()
  local lastBag = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
  for bag = 0, lastBag do
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      if info and IsReal(info.hyperlink) then return info.itemID end
    end
  end
end

local function CheckItemCount()
  realItemID = realItemID or FindRealItemID()
  local count = realItemID and C_Item.GetItemCount(realItemID) or 0
  if itemCount and count > itemCount then OnRealsGained(count - itemCount) end
  itemCount = count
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

function Refresh()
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

  local title = frame.TitleText or frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOP", 0, -5)
  title:SetText("Tarnished Undermine Real")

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
local handlers = {}

function handlers.ADDON_LOADED(name)
  if name ~= ADDON then return end
  RealTrackerDB = RealTrackerDB or {}
  db = RealTrackerDB
  db.dungeons = db.dungeons or {}
  db.dungeonOrder = db.dungeonOrder or {}
  db.total = db.total or 0
  realItemID = db.realItemID
  CreateUI()
  events:UnregisterEvent("ADDON_LOADED")
end

function handlers.PLAYER_LOGIN()
  CheckReset()
  C_Timer.NewTicker(60, CheckReset) -- catch the reset while logged in
end

function handlers.PLAYER_ENTERING_WORLD()
  lastBoss, pendingLoot = nil, nil
  C_Timer.After(2, CheckItemCount) -- (re)take the bag baseline once bags have loaded
end

function handlers.ENCOUNTER_END(_, encounterName, _, _, success)
  encounterName = Safe(encounterName)
  if success == 1 and encounterName then lastBoss = { name = encounterName, t = now() } end
end

function handlers.LOOT_OPENED()
  if not InInstance() then return end
  for slot = 1, GetNumLootItems() do
    local link = GetLootSlotLink(slot)
    local _, itemName = GetLootSlotInfo(slot)
    if IsReal(link) or IsReal(itemName) then
      if not realItemID and Safe(link) then
        realItemID = tonumber(link:match("item:(%d+)"))
        db.realItemID = realItemID
      end
      local name
      local guid = Safe(GetLootSourceInfo(slot))
      if guid and guid == Safe(UnitGUID("target")) then name = Safe(UnitName("target")) end
      pendingLoot = { name = name or CurrentSource(), t = now() }
      return
    end
  end
end

function handlers.BAG_UPDATE_DELAYED()
  CheckItemCount()
  if realItemID then db.realItemID = realItemID end
end

-- Currency flavour: the client reports the change directly.
function handlers.CURRENCY_DISPLAY_UPDATE(currencyID, _, quantityChange)
  if not currencyID or not quantityChange or quantityChange <= 0 then return end
  local info = C_CurrencyInfo.GetCurrencyInfo(currencyID)
  if info and IsReal(info.name) then OnRealsGained(quantityChange) end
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
