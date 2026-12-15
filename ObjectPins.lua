local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- (08.12.2026, CurseForge Neidhardt: "Please add a \"Show on map\" option for Blood of Heroes", Daniel: "Fundorte zeigen
-- und Option die auszublenden vielleicht?") Places of world objects worth looting that no quest marks: Blood of Heroes
-- in the Plaguelands. Data: DonData Data/Objects.lua (tools/open/build_objects.py, CMaNGOS classic-db), only the display
-- is here. Option objectPins, on by default; world map, zone maps only; DonMap draws (source "objects") and folds
-- close points into one pin. Mouse over: the item, "Classic spawn points", click: the arrow. Like RarePins.lua, the
-- world map gets only the points of the map it shows (a frame on the world map looks every 0.25 s).
---------------------------------------------------------------------------
if type(ns.defaults) == "table" and ns.defaults.objectPins == nil then ns.defaults.objectPins = true end
-- (15.12.2026, Daniel: "blood of heroes hätte ich gerne eine option, dass es auch auf der minimap angezeigt wird",
-- gewählt ab Werk aus) objectPinsMinimap: the same places on the minimap, under objectPins (off with it). Its own
-- DonMap source "objectsMini" with every place of every map (about 150), DonMap's clock places them around the player.
if type(ns.defaults) == "table" and ns.defaults.objectPinsMinimap == nil then ns.defaults.objectPinsMinimap = false end

local SIZE, GROUP = 12, 10 -- GROUP: screen pixels, closer points become one pin
local MAP_TICK = 0.25
local CARD = { 0.86, 0.32, 0.32 }
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local B36 = {}
for i = 0, 35 do B36[("0123456789abcdefghijklmnopqrstuvwxyz"):sub(i + 1, i + 1)] = i end

local src, mapWatch, sig
local mini, miniSig
local stats = { builds = 0, points = 0 }

local function On() return ns.db and ns.db.objectPins ~= false or false end
local function MiniOn() return On() and ns.db.objectPinsMinimap == true or false end

local function ItemIcon(id)
  local t = id and C_Item and C_Item.GetItemIconByID and ns.Value(C_Item.GetItemIconByID, id)
  if not t and id and GetItemIcon then t = ns.Value(GetItemIcon, id) end
  return t or FALLBACK_ICON
end

local function ObjectName(o)
  local n = o.item and C_Item and ns.Value(C_Item.GetItemNameByID, o.item)
  if type(n) ~= "string" or n == "" then n = o.item and ns.Value(GetItemInfo, o.item) end
  if type(n) == "string" and n ~= "" and ns.Usable(n) then return n end
  return o.name or "?"
end

-- the points of a zone map, made once: { { mapID, x, y, object = id }, ... }
local pointsOf = {}
local function Points(mapID)
  local pts = pointsOf[mapID]
  if pts then return pts end
  pts = {}
  for id, o in pairs(type(ns.MAP_OBJECTS) == "table" and ns.MAP_OBJECTS or {}) do
    local s = type(o) == "table" and type(o.maps) == "table" and o.maps[mapID]
    if type(s) == "string" then
      for i = 1, #s - 3, 4 do
        local a, b, c, d = B36[s:sub(i, i)], B36[s:sub(i + 1, i + 1)], B36[s:sub(i + 2, i + 2)], B36[s:sub(i + 3, i + 3)]
        if a and b and c and d then
          pts[#pts + 1] = { mapID = mapID, x = (a * 36 + b) / 1000, y = (c * 36 + d) / 1000, only = true, object = id,
            key = ("o%07d%04d"):format(id % 10000000, i) }
        end
      end
    end
  end
  table.sort(pts, function(p, q) return p.key < q.key end)
  pointsOf[mapID] = pts
  return pts
end

function ns.ObjectPinsFor(mapID)
  if not (mapID and On() and ns.RareMapShows and ns.RareMapShows(mapID)) then return {} end
  return Points(mapID)
end

local function ShownMap()
  local wm = WorldMapFrame
  if not (wm and wm.GetMapID) then return nil end
  return ns.Num(ns.Value(wm.GetMapID, wm))
end

function ns.ObjectWorldTick(force)
  if not src then return end
  local mapID = ShownMap()
  -- (12.12.2026) on OpenMap's stitched map the places of the zones in view join (as RarePins.lua); a number as key
  local om = ns.OpenMapEntrances and ns.OpenMapEntrances() or false
  local s = On() and mapID and ns.RareMapShows and ns.RareMapShows(mapID) and mapID + (om and 0.5 or 0) or "off"
  if force or s ~= sig then
    sig = s
    local list = s ~= "off" and Points(mapID) or {}
    if s ~= "off" and om and ns.StitchedSourcePoints then list = ns.StitchedSourcePoints(mapID, list, ns.ObjectPinsFor) end
    src:SetPoints(list, s .. ":" .. #list)
    stats.builds, stats.points = stats.builds + 1, #list
    src:Refresh("world")
  end
end

-- every place of every map for the minimap, copies (the world map's points stay its own)
local function AllPoints()
  local maps, seen = {}, {}
  for _, o in pairs(type(ns.MAP_OBJECTS) == "table" and ns.MAP_OBJECTS or {}) do
    for m in pairs(type(o) == "table" and type(o.maps) == "table" and o.maps or {}) do
      if not seen[m] then seen[m] = true maps[#maps + 1] = m end
    end
  end
  table.sort(maps)
  local list = {}
  for _, m in ipairs(maps) do
    for _, p in ipairs(Points(m)) do
      list[#list + 1] = { mapID = p.mapID, x = p.x, y = p.y, only = true, object = p.object, key = p.key, world = false }
    end
  end
  return list
end

function ns.ObjectMiniTick(force)
  if not mini then return end
  local s = MiniOn() and "on" or "off"
  if force or s ~= miniSig then
    miniSig = s
    local list = s == "on" and AllPoints() or {}
    mini:SetPoints(list, s .. ":" .. #list)
    mini:Update("minimap")
  end
end

function ns.ObjectPinTooltip(points)
  points = type(points) == "table" and points or {}
  local o = points[1] and type(ns.MAP_OBJECTS) == "table" and ns.MAP_OBJECTS[points[1].object]
  if not o then return "?", {}, nil end
  local icon = ItemIcon(o.item)
  local lines = { L["Classic spawn points, may differ in Forever"] }
  if #points > 1 then lines[#lines + 1] = L["%d places here"]:format(#points) end
  return "|T" .. icon .. ":16:16|t " .. ObjectName(o), lines, L["Click: arrow. Shift-right-click: hide (back in the options)"], icon
end

local function NewPin(parent, size, where)
  local b = CreateFrame("Button", nil, parent)
  b.qdWhere = where
  b:SetSize(size, size)
  b.Ring = b:CreateTexture(nil, "BACKGROUND")
  b.Ring:SetAllPoints(b)
  b.Ring:SetTexture(WHITE)
  b.Ring:SetVertexColor(CARD[1], CARD[2], CARD[3], 1)
  b.Icon = b:CreateTexture(nil, "ARTWORK")
  b.Icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
  b.Icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
  b.Icon:SetTexture(FALLBACK_ICON)
  if b.Icon.SetTexCoord then b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
  b:SetScript("OnEnter", ns.Guard("object tooltip", function(self)
    if not self.qdPoints then return end
    local title, lines, hint, icon = ns.ObjectPinTooltip(self.qdPoints)
    ns.PinCard(self, title, lines, hint, "object", CARD, icon)
  end))
  b:SetScript("OnLeave", function(self) ns.PinCardHide(self) end)
  b:SetScript("OnClick", ns.Guard("object click", function(self, button)
    local p = self.qdPoints and self.qdPoints[1]
    if not p then return end
    -- (09.12.2026, Daniel: "mit Shift-Rechtsklick die auszublenden, mit dem Hinweis, dass es in den Optionen wieder
    -- einblendbar ist") switches the option objectPins off, one chat line names where it comes back
    if button == "RightButton" and IsShiftKeyDown and IsShiftKeyDown() then
      ns.PinCardHide(self)
      -- (15.12.2026) on the minimap only the minimap switch goes off, the world map keeps them
      if self.qdWhere == "minimap" then
        if ns.db then ns.db.objectPinsMinimap = false end
        if ns.OptionChanged then ns.OptionChanged("objectPinsMinimap") else ns.RefreshObjectPins() end
        print("|cff3fa9f5Questdon|r: " .. L["Blood of Heroes hidden on the minimap. Show it again: options, %s, \"%s\"."]:format(L["Map"],
          L["Blood of Heroes on the minimap too"]))
        return
      end
      if ns.db then ns.db.objectPins = false end
      if ns.OptionChanged then ns.OptionChanged("objectPins") else ns.RefreshObjectPins() end
      print("|cff3fa9f5Questdon|r: " .. L["Blood of Heroes hidden on the map. Show it again: options, %s, \"%s\"."]:format(L["Map"],
        L["Blood of Heroes on the map"]))
      return
    end
    if button == "LeftButton" and ns.PointArrowFromPin then
      local o = type(ns.MAP_OBJECTS) == "table" and ns.MAP_OBJECTS[p.object]
      ns.PointArrowFromPin(p.mapID, p.x, p.y, o and ObjectName(o) or "?", "object")
    elseif button == "RightButton" and self.qdWhere ~= "minimap" and WorldMapFrame and WorldMapFrame.NavigateToParentMap then
      WorldMapFrame:NavigateToParentMap()
    end
  end))
  return b
end

local function Paint(b, points, size, groupSize)
  b.qdPoints = points
  local s = #points > 1 and groupSize or size
  b:SetSize(s, s)
  local o = points[1] and type(ns.MAP_OBJECTS) == "table" and ns.MAP_OBJECTS[points[1].object]
  if b.Icon then b.Icon:SetTexture(ItemIcon(o and o.item)) end
end

local function Watch()
  if not mapWatch and WorldMapFrame and src then
    mapWatch = CreateFrame("Frame", nil, WorldMapFrame)
    local acc = 0
    mapWatch:SetScript("OnUpdate", function(_, dt)
      acc = acc + (tonumber(dt) or 0)
      if acc < MAP_TICK then return end
      acc = 0
      ns.SafeCall("object map", ns.ObjectWorldTick)
    end)
  end
end

local function Setup()
  if src or not (DonMapAPI and DonMapAPI.version and DonMapAPI.version >= 3) then return end
  if type(ns.MAP_OBJECTS) ~= "table" then return end -- Classic Era or an older DonData: no data
  src = DonMapAPI.Register("objects", {
    title = "Questdon: " .. L["Blood of Heroes on the map"], layer = 1, world = On, minimap = false,
    size = function() local s = SIZE * (ns.MapPinMult and ns.MapPinMult() or 1) return s, s + 2 end,
    group = { world = GROUP }, newPin = NewPin, paint = Paint,
  })
  Watch()
  ns.ObjectWorldTick(true)
  mini = DonMapAPI.Register("objectsMini", {
    title = "Questdon: " .. L["Blood of Heroes on the minimap too"], layer = 1, world = false, minimap = MiniOn,
    size = function() local s = SIZE * math.max(0.25, math.min(2, tonumber(ns.db and ns.db.minimapPinScale) or 1)) return s, s + 2 end,
    group = { minimap = GROUP }, newPin = NewPin, paint = Paint,
  })
  ns.ObjectMiniTick(true)
end
ns.SetupObjectPins = Setup -- (tests)
ns.ObjectSource = function() return src end -- (tests)
ns.ObjectMiniSource = function() return mini end -- (tests)
ns.ObjectPinStats = function() return stats end -- (tests)
ns.ObjectNewPin = NewPin -- (tests)

function ns.RefreshObjectPins()
  if not src then return Setup() end
  ns.ObjectWorldTick(true)
  ns.ObjectMiniTick(true)
end

ns.OnInit(Setup)
ns.On("PLAYER_ENTERING_WORLD", function() if not src then Setup() else Watch() end end)
ns.On("ADDON_LOADED", function(_, name) if name == "Blizzard_WorldMap" and src then Watch() end end)
