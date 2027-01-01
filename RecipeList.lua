local _, ns = ...
---------------------------------------------------------------------------
-- (23.12.2026, Daniel: "wenn ich da auf Track Rezept klicke, ich weiß nicht, wo das hinkommt ... ich hätte dazu gerne eine
-- zweite Liste, die dann neben Questdons Liste aufgeht, wo ich dann das getrackte Rezept sehe, womit ich auch mit einem
-- Shift-Links-Klick, wenn das AH geöffnet ist, oder Profitdon, das Teil dann direkt suche. Und mit einem X kann man das
-- Tracken wieder abschließen.")
-- The recipes tracked in the profession window, in a window beside the quest list: name with an X, below it the
-- reagents with "have/need". The game keeps what is tracked (C_TradeSkillUI.GetRecipesTracked); nothing of it is saved
-- here, so the tick in the profession window, Profitdon's shopping list and this list are always the same.
-- It hangs beside the quest list on the side with more room and goes with it (folded, closed, off); dragged away it
-- stays where it is put (db.recipePos), a right-click on its title bar docks it again.
-- Blizzard's own recipe list is hidden while this one is on: with the whole tracker (Tracker.lua ApplyBlizzTracker), or
-- alone by its size (ns.BlizzShrink) when Blizzard's tracker is kept. Never SetCollapsed (taint), and never its alpha,
-- which is Profitdon's (Crafts.lua Cr.ApplyRecipeList): the two do not undo each other.
-- Forever only (not in the Vanilla toc): Era has no recipe tracking.
---------------------------------------------------------------------------
local L, Style = ns.L, ns.Style
if type(ns.defaults) == "table" and ns.defaults.recipeList == nil then ns.defaults.recipeList = true end

local ICON_UNKNOWN = 134400
local RECIPE_PARTS = { "ProfessionsRecipeTracker", "ProfessionsRecipeObjectiveTracker", "ProfessionsRecipeTrackerModule" }
local GAP = 6          -- pixels between the two windows
local panel
local missing = false  -- a name or a recipe's reagents the game has not loaded yet
local tries = 0        -- how often they were asked for again
local schematics = {}  -- [spell] = { name, icon, item, reag = { { ids, need }, ... } }, kept once complete
local tracked = {}     -- the list of the last build: { id, recraft }
local side             -- "LEFT" or "RIGHT" of the quest list, nil: put somewhere by hand
local lastSig

local function DB() return ns.db or {} end
local function T()
  local t = rawget(_G, "C_TradeSkillUI")
  if type(t) == "table" and type(t.GetRecipesTracked) == "function" and type(t.SetRecipeTracked) == "function"
    and type(t.GetRecipeSchematic) == "function" then return t end
end
local function InFight() return ns.True(ns.Value(InCombatLockdown)) end

-- our list takes the place of Blizzard's: switched on, a client that can track recipes, and the quest list is there
function ns.RecipeListOn()
  local db = DB()
  return db.recipeList ~= false and db.tracker ~= false and db.trackerShown ~= false and T() ~= nil
end

---------------------------------------------------------------------------
-- What the game knows
---------------------------------------------------------------------------
local function Tracked()
  local out, t = {}, T()
  if not t then return out end
  for _, recraft in ipairs({ false, true }) do
    local ok, ids = pcall(t.GetRecipesTracked, recraft)
    if ok and type(ids) == "table" then
      for _, id in ipairs(ids) do
        id = ns.Num(id)
        if id then out[#out + 1] = { id = id, recraft = recraft } end
      end
    end
  end
  return out
end
local function Schematic(id, recraft)
  local key = recraft and -id or id
  if schematics[key] then return schematics[key] end
  local t = T()
  local s = t and ns.Value(t.GetRecipeSchematic, id, recraft)
  local info = t and type(t.GetRecipeInfo) == "function" and ns.Value(t.GetRecipeInfo, id) or nil
  local out = { reag = {} }
  if type(info) == "table" then out.name, out.icon = info.name, info.icon end
  if type(s) == "table" then
    out.name, out.icon = s.name or out.name, s.icon or out.icon
    out.item = ns.Num(s.outputItemID)
    if out.item == 0 then out.item = nil end
    for _, slot in ipairs(type(s.reagentSlotSchematics) == "table" and s.reagentSlotSchematics or {}) do
      local need = ns.Num(slot.quantityRequired) or 0
      -- only what the recipe always needs: no optional or finishing reagents
      if need > 0 and slot.required ~= false and (slot.reagentType == nil or slot.reagentType == 1) then
        local ids = {}
        for _, r in ipairs(type(slot.reagents) == "table" and slot.reagents or {}) do
          local item = ns.Num(r.itemID)
          if item then ids[#ids + 1] = item end
        end
        if ids[1] then out.reag[#out.reag + 1] = { ids = ids, need = need } end
      end
    end
  end
  if type(out.name) ~= "string" or not ns.Usable(out.name) or out.name == "" then out.name = nil end
  if out.name and #out.reag > 0 then schematics[key] = out else missing = true end
  return out
end
local function ItemName(id)
  local name = C_Item and ns.Value(C_Item.GetItemNameByID, id)
  if type(name) ~= "string" or name == "" then name = ns.Value(GetItemInfo or (C_Item and C_Item.GetItemInfo), id) end
  if type(name) == "string" and name ~= "" then return name end
  missing = true
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end
local function ItemIcon(id)
  return C_Item and ns.Value(C_Item.GetItemIconByID, id) or ns.Value(rawget(_G, "GetItemIcon"), id) or ICON_UNKNOWN
end
-- in the bags, and in the bank as far as the client says it (it knows the bank once it was open)
local function Have(ids)
  local fn = (C_Item and C_Item.GetItemCount) or rawget(_G, "GetItemCount")
  local bags, all = 0, 0
  for _, id in ipairs(ids) do
    local b = ns.Num(ns.Value(fn, id)) or 0
    bags, all = bags + b, all + math.max(b, ns.Num(ns.Value(fn, id, true, false, true, true)) or 0)
  end
  return bags, all - bags
end
local function Profit() local p = rawget(_G, "ProfitdonAPI") return type(p) == "table" and p or nil end
local function Runs(id)
  local p = Profit()
  return p and type(p.TrackRuns) == "function" and math.max(1, ns.Num(ns.Value(p.TrackRuns, id)) or 1) or 1
end

---------------------------------------------------------------------------
-- Clicks
---------------------------------------------------------------------------
local function ActiveChat()
  local CFU = rawget(_G, "ChatFrameUtil")
  local get = (CFU and CFU.GetActiveWindow) or rawget(_G, "ChatEdit_GetActiveWindow")
  if type(get) ~= "function" then return nil end
  local ok, box = pcall(get)
  if ok and box then return (CFU and CFU.InsertLink) or rawget(_G, "ChatEdit_InsertLink") end
end
local function ItemLink(id)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(fn) ~= "function" then return nil end
  local ok, _, link = pcall(fn, id)
  return ok and type(link) == "string" and ns.Usable(link) and link or nil
end
local function BlizzAH()
  local f = rawget(_G, "AuctionHouseFrame")
  return type(f) == "table" and ns.True(ns.Value(f.IsShown, f)) and f or nil
end
-- Blizzard's auction window: the name into its search box, and searched
local function SearchBlizz(f, name)
  local bar = f.SearchBar
  local box = type(bar) == "table" and bar.SearchBox
  if not (type(box) == "table" and box.SetText) then return false end
  local modes = rawget(_G, "AuctionHouseFrameDisplayMode")
  if f.SetDisplayMode and type(modes) == "table" and modes.Buy then pcall(f.SetDisplayMode, f, modes.Buy) end
  pcall(box.SetText, box, name)
  if type(bar.StartSearch) == "function" then return (pcall(bar.StartSearch, bar)) end
  if type(bar.SearchButton) == "table" and bar.SearchButton.Click then return (pcall(bar.SearchButton.Click, bar.SearchButton)) end
  return true
end
-- Shift-click on a recipe or a reagent. item: nil for a recipe that makes no item (an enchant): its name is searched.
-- Returns what was done (tests): "chat", "profitdon", "blizzard", "wait", "none".
local function Search(item, name, link)
  local insert = ActiveChat()
  if insert then
    link = link or item and ItemLink(item)
    if link then pcall(insert, link) end
    return "chat"
  end
  local p, f = Profit(), BlizzAH()
  local viaP = p and type(p.SearchItem) == "function" and (f or ns.True(ns.Value(p.IsOpen)))
  if not (viaP or f) then
    ns.Print(L["Open the auction house to search."])
    return "none"
  end
  name = item and ItemName(item) or not item and name or nil
  if not name then
    ns.Print(L["The game is still loading this item. Try again in a moment."])
    return "wait"
  end
  if viaP and ns.True(ns.Value(p.SearchItem, item or name)) then return "profitdon" end
  if f and SearchBlizz(f, name) then return "blizzard" end
  ns.Print(L["Open the auction house to search."])
  return "none"
end
ns.RecipeSearch = Search -- (tests)

function ns.UntrackRecipe(id, recraft)
  local t = T()
  if not t then return end
  pcall(t.SetRecipeTracked, id, false, recraft and true or false)
  ns.UpdateRecipeList()
end
local function OpenRecipe(id)
  local t = T()
  if InFight() or not (t and type(t.OpenRecipe) == "function") then return end
  pcall(t.OpenRecipe, id)
end
local function Shift()
  return (type(IsModifiedClick) == "function" and ns.True(ns.Value(IsModifiedClick, "CHATLINK"))) or (IsShiftKeyDown and IsShiftKeyDown()) and true or false
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function Get(key)
  local db = DB()
  if key == "pos" then return db.recipePos end
  if key == "locked" then return db.trackerLocked end
  if key == "alpha" then return db.trackerAlpha end
  if key == "scale" then return db.trackerScale end
  if key == "collapsed" then return db.recipeFolded end
end
local function Set(key, value)
  if not ns.db then return end
  if key == "pos" then ns.db.recipePos = value side = nil
  elseif key == "collapsed" then ns.db.recipeFolded = value or nil end
end

-- the look of the quest list (Tracker.lua ns.ApplyTrackerChrome): Questdon's or the game's, with or without background
local chrome
local function Chrome()
  local look, alpha = ns.TrackerLook(), tonumber(DB().trackerAlpha) or Style.DEFAULT_ALPHA
  local key = look .. ":" .. alpha
  if chrome == key then return end
  chrome = key
  local game, plain = look >= 3, look >= 2
  if panel.SetGameLook then panel:SetGameLook(game, plain) end
  panel:SetTitle(game and L["Recipes"] or ((LibStub("DonCore-1.0"):Get("Kit", 3) or {}).Upper or string.upper)(L["Recipes"]))
  local Bz = look == 4 and LibStub("DonCore-1.0"):Get("Blizz", 5)
  if Bz and Bz.PanelLook and pcall(Bz.PanelLook, panel, true) then
    if panel.SetGameLook then panel:SetGameLook(true, plain) end
  elseif panel.bzBox then
    panel.bzBox:Hide()
    panel.blizzLook = nil
  end
  panel:SetBackgroundAlpha(alpha, true)
end

-- beside the quest list, on the side with more room; the quest item buttons outside its edge keep their place
local dockKey
local function Dock()
  local list = ns.TrackerFrame()
  local scale, width = ns.Num(list._scale) or 1, list._width or 300
  if panel._scale ~= scale then panel:SetPanelScale(scale, true) end
  if panel._width ~= width then panel:SetPanelWidth(width) end
  if DB().recipePos then side = nil dockKey = nil return end
  local left, right = ns.Num(ns.Value(list.GetLeft, list)), ns.Num(ns.Value(list.GetRight, list))
  local ls = ns.Num(ns.Value(list.GetEffectiveScale, list)) or 1
  local us = ns.Num(ns.Value(UIParent.GetEffectiveScale, UIParent)) or 1
  local screen = (ns.Num(ns.Value(UIParent.GetWidth, UIParent)) or 1024) * us / ls
  if not (left and right) then left, right = screen, screen end
  local want = left >= screen - right and "LEFT" or "RIGHT"
  local gap = GAP
  if ns.Active("trackerItemButtons") then
    local size = ns.LIST_ITEM_SIZE or 26
    local items = left - 4 - size < 0 and "RIGHT" or "LEFT" -- as Tracker.lua TrackerItemSpots
    if items == want then gap = gap + size + 4 end
  end
  local key = want .. gap
  if key == dockKey and side == want then return end
  dockKey, side = key, want
  panel:ClearAllPoints()
  if want == "LEFT" then panel:SetPoint("TOPRIGHT", list, "TOPLEFT", -gap, 0)
  else panel:SetPoint("TOPLEFT", list, "TOPRIGHT", gap, 0) end
end
function ns.ResetRecipeListPosition()
  if ns.db then ns.db.recipePos = nil end
  dockKey, side = nil, nil
  if panel then Dock() end
end
function ns.RecipeListSide() return side end -- (tests)

local function Hints(head)
  local out = {}
  if head then out[#out + 1] = L["Click: open the recipe."] end
  out[#out + 1] = L["Shift-click: search it in the auction house."]
  return table.concat(out, "\n")
end
local function ShowItem(row, item, lines, head)
  local tt = rawget(_G, "GameTooltip")
  if not (tt and tt.SetOwner and (tt.SetItemByID or tt.SetHyperlink)) then return false end
  tt:SetOwner(row, side == "LEFT" and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
  if not (tt.SetItemByID and pcall(tt.SetItemByID, tt, item) or tt.SetHyperlink and pcall(tt.SetHyperlink, tt, "item:" .. item)) then return false end
  for _, l in ipairs(lines) do tt:AddDoubleLine(l[1], l[2], 0.8, 0.8, 0.8, 1, 1, 1) end
  tt:AddLine(Hints(head), 0.5, 0.8, 0.5, true)
  tt:Show()
  return true
end

local function CrossOf(row)
  local b = row.qdCross
  if not b then
    b = Style.IconButton(row, "close")
    b:SetPoint("RIGHT", row, "RIGHT", -2, 0)
    b:SetTooltip(L["Stop tracking this recipe"])
    row.qdCross = b
  end
  return b
end
local GOLD, PLAIN = { 0.96, 0.78, 0.26 }, { 0.78, 0.78, 0.78 }
local function Draw(list)
  panel:ClearRows()
  for i, e in ipairs(list) do
    local s = e.s
    local name = s.name or "..."
    local head = Style.Row(panel):SetIcon(s.icon or s.item and ItemIcon(s.item) or ICON_UNKNOWN, false, true)
      :SetText(e.runs > 1 and ("%d× %s"):format(e.runs, name) or name, GOLD):SetValue(" "):SetValueWidth(18, true)
    if i > 1 then head:SetGapBefore(6) end
    head.recipeID, head.itemID = e.id, s.item
    head:SetOnClick(function(_, button)
      if button == "RightButton" then return end
      if Shift() then
        local t = T()
        Search(s.item, s.name, t and type(t.GetRecipeLink) == "function" and ns.Value(t.GetRecipeLink, e.id) or nil)
      else OpenRecipe(e.id) end
    end)
    head:SetTooltip(function(row)
      if s.item and ShowItem(row, s.item, {}, true) then return end
      return name, nil, Hints(true)
    end)
    local x = CrossOf(head)
    x:SetOnClick(function() ns.UntrackRecipe(e.id, e.recraft) end)
    x:Show()
    for _, r in ipairs(e.reag) do
      local row = Style.Row(panel):SetIndent(14):SetIcon(ItemIcon(r.item), false, true):SetText(r.name or "...", PLAIN)
        :SetValue(("%s/%s"):format(Style.Number(r.have), Style.Number(r.need)), r.have >= r.need and "good" or PLAIN)
      if row.qdCross then row.qdCross:Hide() end
      row.recipeID, row.itemID = nil, r.item
      row:SetOnClick(function(_, button) if button ~= "RightButton" and Shift() then Search(r.item) end end)
      row:SetTooltip(function(self)
        local lines = { { L["In the bags"], tostring(r.bags) } }
        if r.bank > 0 then lines[2] = { L["In the bank"], tostring(r.bank) } end
        if ShowItem(self, r.item, lines) then return end
        return r.name or "...", lines, Hints()
      end)
    end
  end
  panel:Relayout()
end

local function Create()
  panel = Style.Panel("QuestdonRecipes", UIParent, {
    look = "don", logo = "Interface\\Icons\\INV_Scroll_03",
    title = L["Recipes"], width = ns.TrackerFrame()._width or 300, collapse = true,
    get = Get, set = Set, defaultPoint = { "TOPRIGHT", "TOPRIGHT", -380, -240 },
  })
  panel:Hide()
  local h = panel._header
  h:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then ns.ResetRecipeListPosition() end end)
  h:SetScript("OnEnter", function(self)
    Style.Tooltip(self, L["Recipe list"], { L["Drag to move."], L["Right-click: back beside the quest list."] })
  end)
  h:SetScript("OnLeave", function(self) Style.HideTooltip(self) end)
end
function ns.RecipeListFrame() return panel end -- (tests)

-- Blizzard's own recipe list alone, while Blizzard's tracker as a whole is kept
local partsSmall = false
local function BlizzParts(on)
  if on == partsSmall and not on or InFight() then return end
  for _, n in ipairs(RECIPE_PARTS) do
    local m = rawget(_G, n)
    if type(m) == "table" then ns.BlizzShrink(m, on) end
  end
  partsSmall = on
end

local function Visible()
  local list = ns.TrackerFrame()
  return ns.RecipeListOn() and list ~= nil and list:IsShown() and not (list.IsCollapsed and list:IsCollapsed())
end
local function Hide() if panel and panel:IsShown() then panel:Hide() Style.HideTooltip(panel) end lastSig = nil end

function ns.UpdateRecipeList()
  local on = ns.RecipeListOn()
  tracked = on and Tracked() or {}
  BlizzParts(on and #tracked > 0 and DB().trackerHideBlizz == false)
  if #tracked == 0 or not Visible() then Hide() return end
  if not panel then Create() end
  missing = false
  local list, sig = {}, {}
  for i, t in ipairs(tracked) do
    local s = Schematic(t.id, t.recraft)
    local e = { id = t.id, recraft = t.recraft, s = s, runs = Runs(t.id), reag = {} }
    sig[#sig + 1] = t.id .. (t.recraft and "r" or "") .. ":" .. e.runs .. ":" .. (s.name or "?")
    for _, r in ipairs(s.reag) do
      local bags, bank = Have(r.ids)
      local name = ItemName(r.ids[1])
      e.reag[#e.reag + 1] = { item = r.ids[1], name = name, bags = bags, bank = bank, have = bags + bank, need = r.need * e.runs }
      sig[#sig + 1] = r.ids[1] .. "=" .. bags .. "+" .. bank .. "/" .. r.need .. (name or "?")
    end
    list[i] = e
  end
  Chrome()
  Dock()
  panel:SetLocked(DB().trackerLocked, true)
  local key = table.concat(sig, ";")
  if key ~= lastSig then lastSig = key Draw(list) end
  if not panel:IsShown() then panel:FadeIn() end
  -- a name or a schematic is still on its way: asked again a few times, also without an event
  if missing and tries < 10 then
    tries = tries + 1
    ns.After(1, function() if missing then ns.UpdateRecipeList() end end)
  elseif not missing then tries = 0 end
end

---------------------------------------------------------------------------
-- When
---------------------------------------------------------------------------
ns.RegisterRefresh("recipelist", function() ns.UpdateRecipeList() end)
local function Queue() if #tracked > 0 then ns.QueueRefresh("recipelist") end end
ns.On("TRACKED_RECIPE_UPDATE", function()
  tries = 0
  ns.UpdateRecipeList()
  ns.After(0.3, ns.UpdateRecipeList) -- (as Tracker.lua: the game's list may follow a moment later)
end)
ns.On("PLAYER_ENTERING_WORLD", function() ns.After(2, function() tries = 0 ns.UpdateRecipeList() end) end)
ns.On("PLAYER_REGEN_ENABLED", function() if partsSmall or #tracked > 0 then ns.UpdateRecipeList() end end)
ns.On("BAG_UPDATE_DELAYED", Queue)
ns.On("BANKFRAME_OPENED", Queue)
for _, e in ipairs({ "GET_ITEM_INFO_RECEIVED", "ITEM_DATA_LOAD_RESULT" }) do
  ns.On(e, function() if missing then Queue() end end)
end
ns.OnInit(function()
  -- the quest list moved, scaled, folded, closed or in another look: once a second, only while a recipe is tracked
  ns.NewTicker(1, function()
    if #tracked == 0 and not (panel and panel:IsShown()) then return end
    if not Visible() then Hide() return end
    if not (panel and panel:IsShown()) then ns.UpdateRecipeList() return end
    if panel._moving then return end
    Chrome()
    Dock()
  end)
  -- Profitdon loads after or before us: asked once everything is there
  ns.After(3, function()
    local p = Profit()
    if p and type(p.OnTrackRuns) == "function" then pcall(p.OnTrackRuns, Queue) end
  end)
end)
