local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- (30.10.2026, Daniel 27.10.: "auf der Karte angezeigt bekommen, wo ein Gasthaus ist, wo ein Auktionshaus und wo ein
-- Flugmeister mit dem entsprechenden Symbol, optional ausschaltbar", then "Bank wäre noch gut") Inns, auction houses,
-- flight masters and banks on the world map, with the game's own minimap tracking symbols.
-- Data: ns.SERVICES (Data/Services.lua, DataEra/Services.lua; tools/open/build_services.py):
--   [uiMapID] = { { kind, x, y, side }, ... }   kind i, a, f, b; x, y in percent; side A, H or N.
-- Shown: your faction's and neutral ones. One option for all four, servicePins (Daniel 30.10.: one switch, not one per
-- kind, so the options stay few). Mouse over: what it is; click: the arrow leads you there.
-- (30.10.2026, DonMap M3) Drawn by DonMap as the source "services" (own buttons on the map, each symbol only on its
-- own map, not on the continent): no map data provider and no pin template any more, so the symbols are drawn in
-- combat too. /donmap services switches them off as well.
---------------------------------------------------------------------------
-- (12.12.2026, CurseForge bigpaul2222: "If you addon could add the vendors/professions/townspeople like questie does I
-- would honestly have no reason to keep questie anymore"; Daniel chose "In Questdon erweitern") Townsfolk as well:
-- repair, food and drink, reagents, ammunition, stable masters, your class's trainers and the profession trainers, each
-- with the game's minimap tracking symbol. Their entries carry the NPCs: { kind, x, y, side, "name^title[^profession
-- letter];...", class token (class trainers) }; several NPCs of one kind on one spot are one symbol, the card names
-- them all. One more switch for all of them, townsPins, under servicePins (it needs that one, so the map styles and
-- "Only collect and share data" turn it off with it). Off by default: a capital gets 30 to 45 more symbols, and on a
-- zone map a town's ten or so lie on top of each other and of the quest givers' "!".
---------------------------------------------------------------------------
local SIZE = 16
local CARD_COLOR = { 0.85, 0.74, 0.52 } -- the stripe of the hover card: warm grey, not a quest colour
local SPREAD = 0.012 -- two symbols on one spot (Undercity's bank inside the auction house) side by side
local MAX_NAMES = 10 -- NPCs named on one card, then "and n more"
local TRACK = "Interface\\Minimap\\Tracking\\"
local KINDS = {
  i = { icon = TRACK .. "Innkeeper", name = "Inn", global = "MINIMAP_TRACKING_INNKEEPER" },
  a = { icon = TRACK .. "Auctioneer", name = "Auction House", global = "MINIMAP_TRACKING_AUCTIONEER" },
  f = { icon = TRACK .. "FlightMaster", name = "Flight Master", global = "MINIMAP_TRACKING_FLIGHTMASTER" },
  b = { icon = TRACK .. "Banker", name = "Bank", global = "MINIMAP_TRACKING_BANKER" },
  -- (12.12.2026) townsfolk (option townsPins); the symbols as Finddon's, all in Interface\Minimap\Tracking of the client
  r = { icon = TRACK .. "Repair", name = "Repair", global = "MINIMAP_TRACKING_REPAIR", folk = true },
  d = { icon = TRACK .. "Food", name = "Food and drink", global = "MINIMAP_TRACKING_VENDOR_FOOD", folk = true },
  g = { icon = TRACK .. "Reagents", name = "Reagents", global = "MINIMAP_TRACKING_VENDOR_REAGENT", folk = true },
  m = { icon = TRACK .. "Ammunition", name = "Ammunition", global = "MINIMAP_TRACKING_VENDOR_AMMO", folk = true },
  s = { icon = TRACK .. "StableMaster", name = "Stable master", global = "MINIMAP_TRACKING_STABLEMASTER", folk = true },
  c = { icon = TRACK .. "Class", name = "Class trainer", global = "MINIMAP_TRACKING_TRAINER_CLASS", folk = true },
  p = { icon = TRACK .. "Profession", name = "Profession trainer", global = "MINIMAP_TRACKING_TRAINER_PROFESSION", folk = true },
  -- (12.12.2026, Daniel: "Und transmog?") Forever's transmog NPCs (Finddon's hand list): the client's map symbol
  -- poi-transmogrifier (UiTextureAtlasMember of build 1.60.1.71346 on wago.tools); where it fails the shirt as in Finddon,
  -- its border cut off (crop)
  t = { atlas = "poi-transmogrifier", icon = "Interface\\Icons\\INV_Shirt_White_01", name = "Transmog", folk = true, crop = true },
}
ns.SERVICE_KINDS = KINDS -- (tests)
-- (14.12.2026, Daniel: each kind on its own, all on by default) the two checklists of the options: the four of
-- servicePins and the townsfolk of townsPins; switched off kinds in ns.db.serviceOff[kind] = true
ns.SERVICE_ORDER = { main = { "i", "a", "f", "b" }, folk = { "r", "d", "g", "m", "s", "c", "p", "t" } }
function ns.ServiceKindList(group)
  local out = {}
  for _, k in ipairs(ns.SERVICE_ORDER[group] or {}) do out[#out + 1] = { k, ns.ServiceName(k) } end
  return out
end
function ns.ServiceKindOn(kind)
  local off = ns.db and type(ns.db.serviceOff) == "table" and ns.db.serviceOff
  return not (off and off[kind])
end
function ns.SetServiceKind(kind, on)
  if not ns.db then return end
  if type(ns.db.serviceOff) ~= "table" then ns.db.serviceOff = {} end
  ns.db.serviceOff[kind] = (not on) or nil
  if ns.RefreshServicePins then ns.RefreshServicePins() end
end
-- the profession letters of the data (as Finddon's), the name is a text key
local PROFS = { a = "Alchemy", b = "Blacksmithing", c = "Cooking", e = "Enchanting", g = "Engineering", f = "First Aid",
  i = "Fishing", h = "Herbalism", l = "Leatherworking", m = "Mining", s = "Skinning", t = "Tailoring" }
ns.SERVICE_PROFS = PROFS -- (tests)
if type(ns.defaults) == "table" and ns.defaults.townsPins == nil then ns.defaults.townsPins = false end

-- the texts the code names through a table, for the translation check: L["Repair"] L["Food and drink"] L["Reagents"]
-- L["Ammunition"] L["Stable master"] L["Class trainer"] L["Profession trainer"] L["Alchemy"] L["Blacksmithing"]
-- L["Cooking"] L["Enchanting"] L["Engineering"] L["First Aid"] L["Fishing"] L["Herbalism"] L["Leatherworking"]
-- L["Mining"] L["Skinning"] L["Tailoring"]

-- The name of a kind: ours (translated), the game's tracking name where we have none.
function ns.ServiceName(kind)
  local k = KINDS[kind]
  if not k then return "?" end
  if L[k.name] ~= k.name or GetLocale() == "enUS" then return L[k.name] end
  local g = k.global and rawget(_G, k.global)
  return type(g) == "string" and g ~= "" and g or k.name
end

local function MySide()
  local f = ns.Value(UnitFactionGroup, "player")
  if f == "Alliance" then return "A" elseif f == "Horde" then return "H" end
end

-- (12.12.2026) the player's class token (WARRIOR ...), nil while the game does not tell it
local function MyClass()
  if type(UnitClass) ~= "function" then return nil end
  local ok, _, token = pcall(UnitClass, "player")
  return ok and type(token) == "string" and token ~= "" and token or nil
end

-- The symbols of a map: { { kind = "service", service = "i", x = 0-1, y = 0-1 }, ... }
-- (12.12.2026) townsfolk only with townsPins; class trainers only of the player's own class (none while it is unknown)
function ns.ServicePins(mapID)
  local out = {}
  local db = ns.db
  if not (mapID and db and db.servicePins ~= false and type(ns.SERVICES) == "table") then return out end
  local side, folk = MySide(), db.townsPins == true
  local class = folk and MyClass()
  -- (14.12.2026, Daniel: "kann man die einzeln anwählbar machen?") the kinds switched off in the two checklists
  local off = type(db.serviceOff) == "table" and db.serviceOff or {}
  for _, p in ipairs(ns.SERVICES[mapID] or {}) do
    local k = KINDS[p[1]]
    if k and not off[p[1]] and (p[4] == "N" or not side or p[4] == side) and (not k.folk or (folk and (p[1] ~= "c" or (class and p[6] == class)))) then
      out[#out + 1] = { kind = "service", service = p[1], x = p[2] / 100, y = p[3] / 100, side = p[4], npcs = p[5], class = p[6] }
    end
  end
  for i = 1, #out do
    for j = i + 1, #out do
      local a, b = out[i], out[j]
      if math.abs(a.x - b.x) < SPREAD and math.abs(a.y - b.y) < SPREAD then
        local mid = (a.x + b.x) / 2
        a.x, b.x = mid - SPREAD / 2, mid + SPREAD / 2
      end
    end
  end
  return out
end

-- (12.12.2026) a class trainer's heading: "Warrior trainer" in the game's language (as Finddon's)
local function ClassTrainer(token)
  local t = rawget(_G, "LOCALIZED_CLASS_NAMES_MALE")
  local n = type(t) == "table" and type(t[token]) == "string" and t[token] ~= "" and t[token]
    or (token:sub(1, 1) .. token:sub(2):lower())
  return L["%s trainer"]:format(n)
end

-- (12.12.2026) the NPCs of a townsfolk symbol: { { name, title, profession name or nil }, ... } in the data's order
function ns.ServiceNPCs(pin)
  local out = {}
  if not (pin and type(pin.npcs) == "string") then return out end
  for entry in pin.npcs:gmatch("[^;]+") do
    local name, title, prof = entry:match("^([^%^]*)%^?([^%^]*)%^?(%a?)$")
    if name and name ~= "" then
      out[#out + 1] = { name, title ~= "" and title or nil, prof ~= "" and PROFS[prof] and L[PROFS[prof]] or nil }
    end
  end
  return out
end

-- title (the kind's symbol and name), lines, hint
-- (12.12.2026) townsfolk: one line per NPC, name and title (a profession trainer's title with the profession in the
-- game's language: the titles are English)
function ns.ServicePinTooltip(pin)
  local lines = {}
  if pin and pin.side == "N" then lines[1] = L["Open to both factions"] end
  local k = pin and KINDS[pin.service]
  local name = (pin and pin.service == "c" and type(pin.class) == "string") and ClassTrainer(pin.class) or ns.ServiceName(pin and pin.service)
  local npcs = ns.ServiceNPCs(pin)
  for i, n in ipairs(npcs) do
    if i > MAX_NAMES then
      lines[#lines + 1] = L["and %d more"]:format(#npcs - MAX_NAMES)
      break
    end
    local what = n[2]
    if n[3] then what = what and (what .. " (" .. n[3] .. ")") or n[3] end
    lines[#lines + 1] = what and { n[1], what } or n[1]
  end
  local mark = k and (k.atlas and ("|A:" .. k.atlas .. ":16:16|a ") or ("|T" .. k.icon .. ":16:16|t ")) or ""
  return mark .. name, lines, L["Click: arrow"]
end

local src
local stats = { builds = 0, pins = 0 }
function ns.ServicePinStats() return stats end

-- every symbol of every map for DonMap, each shown only on its own map (point.only); in map order, so the same data
-- gives the same list
function ns.ServicePoints()
  local out = {}
  if not (ns.db and ns.db.servicePins ~= false and type(ns.SERVICES) == "table") then return out end
  local maps = {}
  for mapID in pairs(ns.SERVICES) do if type(mapID) == "number" then maps[#maps + 1] = mapID end end
  table.sort(maps)
  for _, mapID in ipairs(maps) do
    for i, p in ipairs(ns.ServicePins(mapID)) do
      p.mapID, p.only, p.key, p.icon = mapID, true, ("%d:%02d"):format(mapID, i), KINDS[p.service].icon
      out[#out + 1] = p
    end
  end
  return out
end

-- the symbol's button (DonMap places it): click points the arrow there, right-click zooms the map out as before
local function NewPin(parent, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.Icon = b:CreateTexture(nil, "ARTWORK")
  b.Icon:SetAllPoints(b)
  if b.RegisterForClicks then b:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
  b:SetScript("OnEnter", ns.Guard("map tooltip", function(self)
    if not self.qdPin then return end
    local title, lines, hint = ns.ServicePinTooltip(self.qdPin)
    ns.PinCard(self, title, lines, hint, "service", CARD_COLOR)
  end))
  b:SetScript("OnLeave", function(self) ns.PinCardHide(self) end)
  b:SetScript("OnClick", ns.Guard("map click", function(self, button)
    local pin = self.qdPin
    if not pin then return end
    if button == "LeftButton" and ns.PointArrowFromPin then
      -- (12.12.2026) a townsfolk symbol of one NPC: the arrow says the NPC's name
      local npcs = ns.ServiceNPCs(pin)
      ns.PointArrowFromPin(pin.mapID, pin.x, pin.y, #npcs == 1 and npcs[1][1] or ns.ServiceName(pin.service), "service")
    elseif button == "RightButton" and WorldMapFrame and WorldMapFrame.NavigateToParentMap then
      WorldMapFrame:NavigateToParentMap()
    end
  end))
  return b
end

local function Paint(b, points, size)
  local pin = points[1]
  b.qdPin = pin
  b:SetSize(size, size)
  local k = KINDS[pin.service]
  if k then
    -- (12.12.2026) an atlas symbol first (transmog), the texture where the atlas is missing
    local ok, res = false, nil
    if k.atlas and b.Icon.SetAtlas then ok, res = pcall(b.Icon.SetAtlas, b.Icon, k.atlas, false) end
    if not ok or res == false then
      b.Icon:SetTexture(k.icon)
      if k.crop then b.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else b.Icon:SetTexCoord(0, 1, 0, 1) end
    end
  end
end

local function Setup()
  if src or not (DonMapAPI and DonMapAPI.version and DonMapAPI.version >= 3) then return end
  src = DonMapAPI.Register("services", {
    title = "Questdon: " .. L["Inns, auction houses, flight masters and banks on the map"], layer = 0, minimap = false,
    world = function() return ns.db and ns.db.servicePins ~= false end,
    size = function() return SIZE * (ns.MapPinMult and ns.MapPinMult() or 1) end,
    newPin = NewPin, paint = Paint,
  })
  ns.RefreshServicePins()
end
ns.SetupServicePins = Setup -- (tests)
ns.ServiceSource = function() return src end -- (tests, /qd diag)

-- Options: the symbols anew (DonMap draws them when the map is open)
function ns.RefreshServicePins()
  if not src then return Setup() end
  local list = ns.ServicePoints()
  src:SetPoints(list)
  stats.builds, stats.pins = stats.builds + 1, #list
  src:Refresh("world")
end

ns.OnInit(Setup)
-- the faction (and the class, 12.12.2026) may not be readable yet when Questdon loads: the list again once the world is there
ns.On("PLAYER_ENTERING_WORLD", function() if src then ns.RefreshServicePins() end end)
