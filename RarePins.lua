local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- (03.12.2026, Daniel chose the four new ForeverDB sources; offen/questdon.md "Sammelorte und Rares aus ForeverDB") Rare
-- mobs on the world map. The data is DonData's (Engine/Rares.lua, Data/Rares.lua from ForeverDB); only the display is
-- here. (05.12.2026, Daniel: "Ich möchte derzeit keine Vorkommen implementieren. Bisher sammeln wir ja nur daten" and
-- "ich will keine Erze anzeigen lassen derzeit") herb and ore nodes are not shown; the first build with them is in
-- _to_delete/gatherpins_2026-12-05.
-- Rares (option rarePins, world map only): one symbol per rare on its most central spawn point, mouse over: level, rank,
-- respawn, loot with chances (seen in Forever or Classic's) and the other spawn points faint, click: the arrow.
-- Performance (offen/sonstiges.md Ruckler): DonMap draws (source "rares"); the world map gets only the points of the map
-- it shows (a frame on the world map looks every 0.25 s whether that map changed); the point tables are made once per
-- zone and reused.
---------------------------------------------------------------------------
if type(ns.defaults) == "table" then
  -- (05.12.2026, Daniel: "schalte die rare geschichte standartweise aus") off by default; Core.lua turns it off once
  if ns.defaults.rarePins == nil then ns.defaults.rarePins = false end
end

local SIZE_RARE, GROUP_RARE = 14, 10 -- GROUP: screen pixels, closer points become one pin
local MAP_TICK = 0.25
local CARD_RARE = { 0.78, 0.78, 0.86 }
local RARE_ICON = "Interface\\Icons\\INV_Misc_Head_Dragon_01" -- as Finddon's rares
local WHITE = "Interface\\Buttons\\WHITE8x8"

local function ItemName(id, fallback)
  if id then
    local n = C_Item and ns.Value(C_Item.GetItemNameByID, id)
    if type(n) ~= "string" or n == "" then n = ns.Value(GetItemInfo, id) end
    if type(n) == "string" and n ~= "" and ns.Usable(n) then return n end
  end
  return fallback
end

---------------------------------------------------------------------------
-- Points of a map
---------------------------------------------------------------------------
local srcRare
local stats = { rareBuilds = 0, rarePoints = 0 }
function ns.RarePinStats() return stats end
local rareList, rareSig = {}, nil

local function RareOn() return ns.db and ns.db.rarePins == true or false end

local function ShownMap()
  local wm = WorldMapFrame
  if not (wm and wm.GetMapID) then return nil end
  return ns.Num(ns.Value(wm.GetMapID, wm))
end

-- (05.12.2026, Daniel: "Pin auf den spawnpunkt setzen und beim drüber hovern villeicht blass die anderen spawnpunkte
-- auftauchen lassen") one pin per rare and map, on its most central spawn point (the one with the smallest sum of
-- distances to the others; the data has no weights); point.spawns keeps all of them for the faint marks on hover
local function Central(list)
  local best, bestSum = list[1], math.huge
  for _, a in ipairs(list) do
    local s = 0
    for _, b in ipairs(list) do
      local dx, dy = a.x - b.x, a.y - b.y
      s = s + math.sqrt(dx * dx + dy * dy)
    end
    if s < bestSum then best, bestSum = a, s end
  end
  return best
end

local rarePointsOf = {} -- [mapID] = { point, ... }, made once
local function RarePoints(mapID)
  local pts = rarePointsOf[mapID]
  if pts then return pts end
  pts = {}
  local byRare, order = {}, {}
  for _, r in ipairs(ns.RaresOnMap and ns.RaresOnMap(mapID) or {}) do
    local list = byRare[r.id]
    if not list then list = {} byRare[r.id] = list order[#order + 1] = r.id end
    list[#list + 1] = r
  end
  for _, id in ipairs(order) do
    local c = Central(byRare[id])
    pts[#pts + 1] = { mapID = mapID, x = c.x, y = c.y, only = true, rare = id, spawns = byRare[id],
      key = ("%07d"):format(id % 10000000) }
  end
  rarePointsOf[mapID] = pts
  return pts
end
-- (05.12.2026, Daniel: "manche rares werden auf der weltkarte angezeigt manche nicht, ich möchte sie nicht auf der
-- großen weltkarte sehen") zone maps (and below) only: never on the world, a continent or the cosmic map; the data
-- has a few spawns on continent maps
local ZONE = 3 -- Enum.UIMapType.Zone
function ns.RareMapShows(mapID)
  if not mapID then return false end
  local info = C_Map and C_Map.GetMapInfo and ns.Value(C_Map.GetMapInfo, mapID)
  local t = type(info) == "table" and tonumber(info.mapType)
  return t == nil or t >= ZONE
end

function ns.RarePinsFor(mapID)
  if not (mapID and RareOn() and ns.RareMapShows(mapID)) then return {} end
  return RarePoints(mapID)
end

-- the world map's list for the map it shows; force: options changed
-- (12.12.2026, OpenMap: "the map underneath follows the view") on OpenMap's stitched map the rares of the zones in view
-- join (ns.StitchedSourcePoints, DonMap places them through OpenMap); the continent keeps none, as before. The key is a
-- number (no new string every 0.25 s): the map, and half a map more while OpenMap stitches.
function ns.RareWorldTick(force)
  if not srcRare then return end
  local mapID = ShownMap()
  local om = ns.OpenMapEntrances and ns.OpenMapEntrances() or false
  local sig = RareOn() and mapID and ns.RareMapShows(mapID) and mapID + (om and 0.5 or 0) or "off"
  if force or sig ~= rareSig then
    rareSig = sig
    rareList = sig ~= "off" and RarePoints(mapID) or {}
    if sig ~= "off" and om and ns.StitchedSourcePoints then rareList = ns.StitchedSourcePoints(mapID, rareList, ns.RarePinsFor) end
    srcRare:SetPoints(rareList, sig .. ":" .. #rareList)
    stats.rareBuilds, stats.rarePoints = stats.rareBuilds + 1, #rareList
    srcRare:Refresh("world")
  end
end

---------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------
local function Duration(s)
  s = tonumber(s)
  if not s then return nil end
  if s < 7200 then return L["%d min"]:format(math.floor(s / 60 + 0.5)) end
  return L["%d h"]:format(math.floor(s / 3600 + 0.5))
end

local function ItemIcon(id)
  if not id then return nil end
  local t = C_Item and C_Item.GetItemIconByID and ns.Value(C_Item.GetItemIconByID, id)
  if not t then t = GetItemIcon and ns.Value(GetItemIcon, id) end
  return t
end

local function QualityHex(q)
  local c = type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[q]
  if type(c) == "table" and c.hex then return c.hex end
  local fixed = { [0] = "|cff9d9d9d", [1] = "|cffffffff", [2] = "|cff1eff00", [3] = "|cff0070dd", [4] = "|cffa335ee", [5] = "|cffff8000" }
  return fixed[q] or "|cffffffff"
end

function ns.RarePinTooltip(points)
  points = type(points) == "table" and points or {}
  local r = points[1] and ns.Rare and ns.Rare(points[1].rare)
  if not r then return "?", {}, nil end
  local lvHigh = r.level and tonumber(r.level:match("(%d+)$"))
  local title = r.level and ((ns.LevelColor and ns.LevelColor(lvHigh) or "|cffffffff") .. "[" .. r.level .. "]|r " .. r.name) or r.name
  local lines = {}
  local rank = r.rank == 2 and L["Rare elite"] or L["Rare"]
  if r.rankSrc == "c" or r.levelSrc == "c" then rank = rank .. " " .. L["(Classic)"] end
  lines[#lines + 1] = rank
  if r.new then lines[#lines + 1] = L["New in WoW Forever"] end
  local lo, hi = Duration(r.respawnMin), Duration(r.respawnMax)
  if lo then lines[#lines + 1] = { L["Respawn"], (hi and hi ~= lo) and L["%s to %s"]:format(lo, hi) or lo } end
  lines[#lines + 1] = r.placesSrc == "s" and L["Places seen in WoW Forever"] or L["Classic spawn points, may differ in Forever"]
  if #r.loot > 0 then
    lines[#lines + 1] = { header = L["Loot"] }
    for _, it in ipairs(r.loot) do
      local chance = L["%d%%"]:format(math.max(1, math.floor(it.chance + 0.5)))
      if it.src == "c" then chance = chance .. " " .. L["(Classic)"] end
      -- (05.12.2026, Daniel: "sieht jetzt nicht ganz so gut aus") an item row: icon, name on one line, chance right
      lines[#lines + 1] = { item = true, name = QualityHex(it.quality) .. ItemName(it.item, it.name) .. "|r", right = chance,
        icon = ItemIcon(it.item) }
    end
  end
  if #points > 1 then
    local others = {}
    for i = 2, #points do
      local o = ns.Rare(points[i].rare)
      if o and o.id ~= r.id and not others[o.id] then others[o.id] = true others[#others + 1] = o.name end
    end
    if #others > 0 then lines[#lines + 1] = L["Also here: %s"]:format(table.concat(others, ", ")) end
  end
  return "|T" .. RARE_ICON .. ":16:16|t " .. title, lines, L["Click: arrow"] .. ", " .. L["Data: ForeverDB.net"], RARE_ICON
end

---------------------------------------------------------------------------
-- (05.12.2026) The other spawn points while the mouse is over a pin: small faint marks on the map's canvas, just under
-- the pin, placed as DonMap places a point of the shown map (map position times the canvas' size)
---------------------------------------------------------------------------
local GHOST_ALPHA, GHOST_PART = 0.45, 0.7
local ghosts, ghostN = {}, 0
local function Ghost(i, parent)
  local g = ghosts[i]
  if not g then
    g = CreateFrame("Frame", nil, parent)
    if g.EnableMouse then g:EnableMouse(false) end
    g.Ring = g:CreateTexture(nil, "BACKGROUND")
    g.Ring:SetAllPoints(g)
    g.Ring:SetTexture(WHITE)
    g.Ring:SetVertexColor(0.75, 0.75, 0.85, 1)
    g.Icon = g:CreateTexture(nil, "ARTWORK")
    g.Icon:SetPoint("TOPLEFT", g, "TOPLEFT", 1, -1)
    g.Icon:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", -1, 1)
    g.Icon:SetTexture(RARE_ICON)
    if g.Icon.SetTexCoord then g.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    ghosts[i] = g
  end
  if g.GetParent and g:GetParent() ~= parent and g.SetParent then g:SetParent(parent) end
  return g
end

local function HideGhosts()
  for i = 1, ghostN do ghosts[i]:Hide() end
  ghostN = 0
end

function ns.RareGhostsShow(pin)
  HideGhosts()
  local canvas = pin and pin.GetParent and pin:GetParent()
  local w, h = canvas and ns.Num(canvas:GetWidth()), canvas and ns.Num(canvas:GetHeight())
  if not (w and h and w > 0 and h > 0) or type(pin.qdPoints) ~= "table" then return 0 end
  local s = math.max(4, (ns.Num(pin:GetWidth()) or SIZE_RARE) * GHOST_PART)
  local lv = pin.GetFrameLevel and ns.Num(pin:GetFrameLevel())
  local shown = ShownMap()
  for _, p in ipairs(pin.qdPoints) do
    for _, sp in ipairs(p.spawns or {}) do
      if sp.x ~= p.x or sp.y ~= p.y then
        -- (12.12.2026) a rare of another zone in OpenMap's view: its spawn points through OpenMap's layout
        local x, y = sp.x, sp.y
        if p.stitched and shown and p.mapID ~= shown then
          x, y = nil, nil
          if ns.OpenMapAcross then x, y = ns.OpenMapAcross(p.mapID, sp.x, sp.y, shown) end
        end
        if x then
          ghostN = ghostN + 1
          local g = Ghost(ghostN, canvas)
          g:SetSize(s, s)
          if lv and g.SetFrameLevel then g:SetFrameLevel(math.max(0, lv - 1)) end
          g:SetAlpha(GHOST_ALPHA)
          g:ClearAllPoints()
          g:SetPoint("CENTER", canvas, "TOPLEFT", x * w, -y * h)
          g:Show()
        end
      end
    end
  end
  return ghostN
end
ns.RareGhostsHide = HideGhosts
ns.RareGhostCount = function() return ghostN end -- (tests)

---------------------------------------------------------------------------
-- Pins (DonMap places them): the rare icon in a silver frame
---------------------------------------------------------------------------
local function NewRarePin(parent, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.Ring = b:CreateTexture(nil, "BACKGROUND")
  b.Ring:SetAllPoints(b)
  b.Ring:SetTexture(WHITE)
  b.Ring:SetVertexColor(0.75, 0.75, 0.85, 1) -- silver, the game's colour of rares
  b.Icon = b:CreateTexture(nil, "ARTWORK")
  b.Icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
  b.Icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
  b.Icon:SetTexture(RARE_ICON)
  if b.Icon.SetTexCoord then b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
  b:SetScript("OnEnter", ns.Guard("rare tooltip", function(self)
    if not self.qdPoints then return end
    local title, lines, hint, icon = ns.RarePinTooltip(self.qdPoints)
    ns.PinCard(self, title, lines, hint, "rare", CARD_RARE, icon)
    ns.RareGhostsShow(self)
  end))
  b:SetScript("OnLeave", function(self) ns.PinCardHide(self) HideGhosts() end)
  b:SetScript("OnHide", HideGhosts) -- the map closed or redrew under the mouse
  b:SetScript("OnClick", ns.Guard("rare click", function(self, button)
    local p = self.qdPoints and self.qdPoints[1]
    if not p then return end
    if button == "LeftButton" and ns.PointArrowFromPin then
      local r = ns.Rare(p.rare)
      ns.PointArrowFromPin(p.mapID, p.x, p.y, r and r.name or "?", "rare")
    elseif button == "RightButton" and WorldMapFrame and WorldMapFrame.NavigateToParentMap then
      WorldMapFrame:NavigateToParentMap()
    end
  end))
  return b
end

local function PaintRare(b, points, size, groupSize)
  b.qdPoints = points
  local s = #points > 1 and groupSize or size
  b:SetSize(s, s)
end

---------------------------------------------------------------------------
-- Setup, options, events
---------------------------------------------------------------------------
local mapWatch
-- a frame on the world map looks whether the shown map changed (its OnUpdate runs only while the map is open); the
-- world map may load later than Questdon (ADDON_LOADED)
local function Watch()
  if not mapWatch and WorldMapFrame and srcRare then
    mapWatch = CreateFrame("Frame", nil, WorldMapFrame)
    local acc = 0
    mapWatch:SetScript("OnUpdate", function(_, dt)
      acc = acc + (tonumber(dt) or 0)
      if acc < MAP_TICK then return end
      acc = 0
      ns.SafeCall("rare map", ns.RareWorldTick)
    end)
  end
end
ns.RareWatchFrame = function() return mapWatch end -- (tests)

local function Setup()
  if srcRare or not (DonMapAPI and DonMapAPI.version and DonMapAPI.version >= 3) then return end
  if type(ns.RARES) ~= "table" then return end -- Classic Era: no data
  srcRare = DonMapAPI.Register("rares", {
    title = "Questdon: " .. L["Rares on the map"], layer = 1, world = RareOn, minimap = false,
    size = function() local s = SIZE_RARE * (ns.MapPinMult and ns.MapPinMult() or 1) return s, s + 2 end,
    group = { world = GROUP_RARE }, newPin = NewRarePin, paint = PaintRare,
  })
  Watch()
  ns.RareWorldTick(true)
end
ns.SetupRarePins = Setup -- (tests)
ns.RareSource = function() return srcRare end -- (tests, /qd diag)

-- options: anew
function ns.RefreshRarePins()
  if ns.OpenMapMenuRefresh then ns.OpenMapMenuRefresh() end -- (12.12.2026) Questdon's switch in OpenMap's menu
  if not srcRare then return Setup() end
  ns.RareWorldTick(true)
end

-- "rares 8, builds 3" for /qd diag
function ns.RarePinsState()
  if not srcRare then return type(ns.RARES) == "table" and "waiting" or "no data" end
  return ("rares %d, builds %d"):format(stats.rarePoints, stats.rareBuilds)
end

ns.OnInit(Setup)
ns.On("PLAYER_ENTERING_WORLD", function() if not srcRare then Setup() else Watch() end end)
ns.On("ADDON_LOADED", function(_, name) if name == "Blizzard_WorldMap" and srcRare then Watch() end end)
