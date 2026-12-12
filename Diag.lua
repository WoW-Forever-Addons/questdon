local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- /qd diag: a compact report for the first tests on the Forever client.
-- Which APIs exist, what a few safe live probes return, and the errors the
-- guard in Core.lua caught. No character, realm, guild, NPC or quest names:
-- only versions, IDs, counts and true/false.
---------------------------------------------------------------------------

-- Look up "C_QuestLog.IsFailed" style paths without erroring.
local function Lookup(path)
  local v = _G
  for part in path:gmatch("[^%.]+") do
    if type(v) ~= "table" then return nil end
    local ok, nextV = pcall(function() return v[part] end)
    if not ok then return nil end
    v = nextV
  end
  return v
end

-- APIs this addon depends on, with a fallback where they are missing.
local APIS = {
  "C_QuestLog.IsFailed", "C_QuestLog.IsQuestTrivial", "C_QuestLog.GetMaxNumQuestsCanAccept",
  "C_QuestLog.IsComplete", "C_QuestLog.GetNextWaypoint", "C_QuestLog.GetQuestWatchType",
  "C_QuestLine.GetAvailableQuestLines", "C_SuperTrack.GetSuperTrackedQuestID",
  "UnitIsPlayer", "UnitGUID", "UnitXP", "GetXPExhaustion", "GetPlayerFacing",
  "canaccessvalue", "issecretvalue",
  "C_Map.GetBestMapForUnit", "C_Map.GetPlayerMapPosition", "C_Map.GetWorldPosFromMapPos", "C_Map.GetMapPosFromWorldPos", "CreateVector2D",
  "WorldMapFrame", "MapCanvasDataProviderMixin", "MapCanvasPinMixin", "BaseMapPoiPinMixin.CreateSubPin",
  "TooltipDataProcessor.AddTooltipPostCall", "Enum.TooltipDataType.Unit",
  "GetQuestLogRewardXP", "GetQuestLogRewardMoney", "GetNumQuestLogRewards", "GetQuestLogRewardInfo",
  "GetNumQuestLogChoices", "GetQuestLogChoiceInfo", "GetNumQuestChoices", "GetQuestMoneyToGet",
  "GetQuestLogSpecialItemInfo", "C_Container.GetContainerItemQuestInfo",
  "C_AddOns.GetAddOnMetadata", "C_AddOns.IsAddOnLoaded", "date", "debugstack",
  "Settings.RegisterAddOnSetting", "CreateSettingsButtonInitializer",
  "BackdropTemplateMixin", "UISpecialFrames",
  "C_ChatInfo.SendAddonMessage", "C_ChatInfo.RegisterAddonMessagePrefix", "C_ChatInfo.InChatMessagingLockdown",
  "GetNumGroupMembers", "Ambiguate",
}

local function YesNo(v) return v and "true" or "false" end

-- One probe: name, function returning a short text. Errors become "error".
local function Probe(out, name, fn)
  local ok, result = pcall(fn)
  if not ok then
    result = "error"
  elseif result == nil then
    result = "nil"
  end
  out[#out + 1] = ("%s: %s"):format(name, tostring(result))
end

-- What kind of value an API returned: "number", "secret", "nil", ...
local function Kind(v)
  if v == nil then return "nil" end
  if not ns.Usable(v) then return "secret" end
  return type(v)
end

local function Count(t)
  local n = 0
  for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end
  return n
end

function ns.BuildDiag()
  local out = { "Questdon diagnostics" }
  out[#out + 1] = "version: " .. ns.Version()
  Probe(out, "quest book art", function() return ns.QuestBookArt and ns.QuestBookArt() or "-" end)
  Probe(out, "blizzard xp bar", function()
    local mgr = rawget(_G, "StatusTrackingBarManager")
    if type(mgr) ~= "table" or type(mgr.barContainers) ~= "table" then return "manager not found" end
    local shown = {}
    for i, c in ipairs(mgr.barContainers) do shown[#shown + 1] = i .. "=" .. tostring(type(c) == "table" and c.shownBarIndex) end
    local repShown = ns.RepBarState and ns.RepBarState()
    return ("%s, option %s, containers %s, own reputation bar %s (option %s), ornament %s (option %s)"):format(ns.BlizzardXPHidden and ns.BlizzardXPHidden() and "hidden by Questdon" or "visible",
      ns.db.hideBlizzardXP ~= false and "on" or "off", table.concat(shown, " "), tostring(repShown or "off"),
      ns.db.ownRepBar ~= false and "on" or "off", ns.XPPlaceArtShown and ns.XPPlaceArtShown() and "shown" or "off",
      ns.db.artInXPPlace ~= false and "on" or "off")
  end)
  Probe(out, "texts cut", function()
    local S = ns.Style
    return S and S.TextCutCount and tostring(S.TextCutCount()) or "-"
  end)
  Probe(out, "client", function()
    local version, build, _, toc = GetBuildInfo()
    return ("%s build %s interface %s"):format(tostring(version), tostring(build), tostring(toc))
  end)
  out[#out + 1] = "locale: " .. (ns.Locale and ns.Locale() or "?")
  Probe(out, "project", function()
    local id = WOW_PROJECT_ID
    local main = WOW_PROJECT_MAINLINE
    return ("%s (mainline %s)"):format(tostring(id), tostring(main))
  end)
  out[#out + 1] = "date: " .. (ns.Today and ns.Today() or "?")

  out[#out + 1] = "# APIs"
  local missing = {}
  for _, path in ipairs(APIS) do
    if Lookup(path) == nil then missing[#missing + 1] = path end
  end
  out[#out + 1] = ("present %d of %d"):format(#APIS - #missing, #APIS)
  out[#out + 1] = "missing: " .. (#missing > 0 and table.concat(missing, ", ") or "none")

  out[#out + 1] = "# Probes"
  Probe(out, "UnitXP", function() return Kind(UnitXP("player")) end)
  Probe(out, "UnitXPMax", function() return Kind(UnitXPMax("player")) end)
  Probe(out, "UnitLevel", function() return Kind(UnitLevel("player")) end)
  Probe(out, "UnitGUID player", function() return Kind(UnitGUID("player")) end)
  Probe(out, "npc unit", function()
    -- only meaningful with a quest dialog open
    if not UnitExists("npc") then return "none" end
    local guid = UnitGUID("npc")
    local id = ns.CreatureIDFromGUID and ns.CreatureIDFromGUID(guid)
    return ("guid %s, creature id %s, UnitIsPlayer %s"):format(Kind(guid), id and "yes" or "no",
      UnitIsPlayer and Kind(UnitIsPlayer("npc")) or "missing")
  end)
  Probe(out, "map", function() return ns.Num(ns.Value(C_Map.GetBestMapForUnit, "player")) or "none" end)
  Probe(out, "position", function()
    local map, x, y = ns.PlayerPosition()
    if not map then return "none" end
    local continent = ns.WorldPos and ns.WorldPos(map, x, y)
    return ("yes, world position %s"):format(continent and ("yes (continent " .. tostring(continent) .. ")") or "no")
  end)
  Probe(out, "facing", function() return Kind(GetPlayerFacing and GetPlayerFacing()) end)
  Probe(out, "needle", function() return ns.NeedleDiag and ns.NeedleDiag() or "-" end) -- (18.10.)
  Probe(out, "quests in log", function()
    local entries = ns.QuestLogEntries()
    local max = ns.Num(ns.Value(C_QuestLog.GetMaxNumQuestsCanAccept))
    return ("%d, max %s, full %s"):format(#entries, max and tostring(max) or "unknown", YesNo(ns.QuestLogFull()))
  end)
  Probe(out, "quest states", function()
    local entries = ns.QuestLogEntries()
    local complete, failed, trivial, trivialKind = 0, 0, 0, "n/a"
    for _, info in ipairs(entries) do
      if ns.IsQuestComplete(info.questID) then complete = complete + 1 end
      if ns.IsQuestFailed(info.questID) then failed = failed + 1 end
      if C_QuestLog.IsQuestTrivial then
        local ok, v = pcall(C_QuestLog.IsQuestTrivial, info.questID)
        trivialKind = ok and Kind(v) or "error"
        if ok and ns.True(v) then trivial = trivial + 1 end
      end
    end
    return ("complete %d, failed %d, trivial %d (IsQuestTrivial returns %s)"):format(complete, failed, trivial, trivialKind)
  end)
  Probe(out, "quest rewards", function()
    local entries = ns.QuestLogEntries()
    local first = entries[1]
    if not first then return "no quest in log" end
    return ("xp %s, money %s"):format(Kind(GetQuestLogRewardXP and GetQuestLogRewardXP(first.questID)),
      Kind(GetQuestLogRewardMoney and GetQuestLogRewardMoney(first.questID)))
  end)
  Probe(out, "super tracked", function()
    local id = ns.Num(ns.Value(C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID))
    return id and (id > 0 and "yes" or "no") or "unknown"
  end)
  Probe(out, "map pins", function() return ns.MapPinsState and ns.MapPinsState() or "?" end)
  -- (12.12.2026) OpenMap: its API, whether it stitches, its art's top frame level against our pins' (MapPins.lua)
  Probe(out, "OpenMap", function() return ns.OpenMapState and ns.OpenMapState() or "?" end)
  -- (17.10.) routes of walking NPCs: the map's state, what was seen, which routes players confirmed or doubt
  Probe(out, "walks", function()
    local st = ns.WalkSeenStats and ns.WalkSeenStats() or {}
    local n, conf, doubt = 0, 0, 0
    for npc, maps in pairs(type(ns.db.walkSeen) == "table" and ns.db.walkSeen or {}) do
      for m in pairs(type(maps) == "table" and maps or {}) do
        n = n + 1
        local state = ns.WalkState and ns.WalkState(npc, m)
        if state == "confirmed" then conf = conf + 1 elseif state == "doubtful" then doubt = doubt + 1 end
      end
    end
    return ("option %s, map %s, seen %s (new points %s), NPCs seen %d: confirmed %d, doubtful %d"):format(
      tostring(ns.db.walkLines ~= false), ns.WalkMapState and ns.WalkMapState() or "?", tostring(st.seen), tostring(st.added), n, conf, doubt)
  end)
  -- (17.10.) symbols, areas and the game's markers (Daniel: "no areas in different colours, Blizzard's lies on top")
  Probe(out, "map symbols", function()
    local st = ns.SymbolStats and ns.SymbolStats() or {}
    local a = ns.lastAreaPin
    local area = "no area pin"
    if a then
      local function N(f) local ok, v = pcall(f, a) return ok and ns.Num(v) or "?" end
      local okV, vis = pcall(a.IsVisible, a)
      area = ("last area (" .. tostring(a.qdLevel) .. "): strips %s, size %sx%s, level %s, scale %s, alpha %s, visible %s"):format(tostring(a.strips),
        tostring(N(a.GetWidth)), tostring(N(a.GetHeight)), tostring(N(a.GetFrameLevel)), tostring(N(a.GetEffectiveScale)),
        tostring(N(a.GetEffectiveAlpha)), tostring(okV and vis))
    end
    local g = ns.GamePOIStats and ns.GamePOIStats() or {}
    return ("spots %s, symbols %s, areas %s; %s; game markers: hide %s, providers %s, templates %s, runs %s"):format(
      tostring(st.spots), tostring(st.symbols), tostring(st.areas), area, tostring(ns.db.hideGamePOIs), tostring(g.providers),
      tostring(g.templates), tostring(g.runs))
  end)
  Probe(out, "minimap pins", function() return ns.MinimapPinsState and ns.MinimapPinsState() or "?" end)
  Probe(out, "nameplate icons", function() return ns.NameplateState and ns.NameplateState() or "?" end)
  -- (1.2) where quest mobs were seen close by, and the bundled spawn points
  Probe(out, "sightings", function()
    local st = ns.SightingStats and ns.SightingStats() or {}
    local n = 0
    for _ in pairs(ns.SPAWNS or {}) do n = n + 1 end
    return ("quest mobs seen %d, spots added %d, too far %d; spawn data for %d creatures"):format(st.seen or 0, st.added or 0, st.far or 0, n)
  end)
  -- (1.25) one ! per quest giver: merged by giver, left to the game
  Probe(out, "duplicate givers", function()
    local d = ns.DuplicatePinStats and ns.DuplicatePinStats() or {}
    return ("skip where the game shows ! %s; last build: left to the game %d, merged same giver %d; total left %d, merged %d"):format(
      ns.db.skipGameGivers and "on" or "off", d.lastSuppressed or 0, d.lastMerged or 0, d.suppressed or 0, d.merged or 0)
  end)
  -- (1.27) target button (macro of learned mob names) and waypoint export
  Probe(out, "target button", function()
    local t = ns.TargetButtonState and ns.TargetButtonState() or {}
    local known = 0
    for _ in pairs(ns.db.mobNames or {}) do known = known + 1 end
    return ("%s; names learned %d; tracked quest %s, names in macro %d, %d of %d bytes"):format(
      ns.db.targetButton and "on" or "off", known, tostring(t.questID or "none"), t.names and #t.names or 0,
      t.bytes or 0, ns.TARGET_MACRO_LIMIT or 255)
  end)
  Probe(out, "waypoint export", function()
    local w = ns.WaypointState and ns.WaypointState() or {}
    return ("TomTom %s (%s, waypoint set %s)"):format(
      ns.db.exportTomTom and "on" or "off", type(TomTom) == "table" and "installed" or "not installed", w.tomtom and "yes" or "no")
  end)
  -- (1.25) arrow: nearest spot and objective area of the tracked quest
  Probe(out, "arrow area", function()
    local a = ns.ArrowAreaState and ns.ArrowAreaState() or {}
    local st = ns.ArrowAreaStats and ns.ArrowAreaStats() or {}
    local t = ns.ArrowTarget and ns.ArrowTarget()
    return ("target %s, spots %d, in area %s (%s), nearest %s yards; checks %d, mob seen %d, entered %d, secret guid %d"):format(
      t and (t.points and "objective" or "other") or "none", t and t.points and #t.points or 0,
      a.inside and "yes" or "no", tostring(a.reason or "-"), a.dist and tostring(math.floor(a.dist + 0.5)) or "?",
      st.checks or 0, st.mobs or 0, st.entered or 0, st.secret or 0)
  end)
  Probe(out, "quest levels", function() return ns.LevelOptionsState and ns.LevelOptionsState() or "?" end)
  -- (1.24) where "available" comes from: client quest lines, quest givers, data
  Probe(out, "quest availability", function()
    local mapID = ns.Num(ns.Value(C_Map and C_Map.GetBestMapForUnit, "player"))
    return ns.AvailabilityState and ns.AvailabilityState(mapID) or "?"
  end)
  -- (1.23) one batched refresh for all quest displays, read scopes
  Probe(out, "refresh", function()
    local r, sc = ns.RefreshStats and ns.RefreshStats() or {}, ns.ScopeStats and ns.ScopeStats() or {}
    return ("batches %d, parts %d, scopes %d"):format(r.flushes or 0, r.parts or 0, sc.scopes or 0)
  end)
  Probe(out, "unit tooltips", function() return YesNo(ns.tooltipHooked) end)
  Probe(out, "settings page", function() return YesNo(ns.settingsCategory) end)
  -- (1.24) The text window needs no Blizzard template any more (own scroll
  -- frame, the kit's close button). Before, this line was read before the
  -- window was built for the first time and said "false, false".
  Probe(out, "window templates", function()
    local p = ns.windowParts or {}
    local function Template(name)
      local get = C_XMLUtil and C_XMLUtil.GetTemplateInfo
      if type(get) ~= "function" then return "unknown" end
      local ok, info = pcall(get, name)
      return ok and info ~= nil and "yes" or "no"
    end
    -- (04.11.2026, Era-Test) the text window is DonCore's copy window (Kit.ShowCopy)
    return ("none needed; text window %s (DonCore copy window); client has UIPanelScrollFrameTemplate %s, UIPanelCloseButton %s"):format(
      p.built and "built" or p.built == false and "chat" or "not built yet",
      Template("UIPanelScrollFrameTemplate"), Template("UIPanelCloseButton"))
  end)
  -- (16.11.2026, Blizzard look as in Luredon 1.7.0) option blizzLook, which kit built the quest book (and why the Kit when
  -- the option is on), the dialogs, the look of Questdon's options window (24.11.2026: always that window, DonCore Options 8)
  Probe(out, "book look", function()
    local _, blizz = ns.LookKit and ns.LookKit()
    local Opt = LibStub("DonCore-1.0"):Get("Options", 8)
    local function OptionsWindowLook() return Opt and Opt.Look() or "window not opened yet" end
    return ("option %s, game's kit %s, quest book %s, dialogs %s, options %s"):format(tostring(ns.db.blizzLook),
      blizz and "ready" or "no", tostring(ns.QuestBookLook and ns.QuestBookLook() or "?"),
      tostring(ns.DialogLook and ns.DialogLook() or "?"), tostring(OptionsWindowLook()))
  end)
  Probe(out, "style kit", function()
    local st = ns.Style or {}
    -- (29.10.2026) the old panel is gone: the quest list's look instead
    return ("v%s, quest list scale %.2f, alpha %.2f"):format(tostring(st.VERSION or "?"),
      tonumber(ns.db.trackerScale) or 1, tonumber(ns.db.trackerAlpha) or 0)
  end)
  -- (06.11.2026, CurseForge brandonoboikovitz: the quest list gone, Blizzard's tracker back, /qd list did not help)
  -- everything that decides whether the list shows and where it stands
  Probe(out, "quest list", function()
    local db = ns.db or {}
    local p = ns.TrackerFrame and ns.TrackerFrame()
    local where = "no frame"
    if p then
      local l, t = ns.Value(p.GetLeft, p), ns.Value(p.GetTop, p)
      local w, h = ns.Value(p.GetWidth, p), ns.Value(p.GetHeight, p)
      local sw, sh = ns.Value(UIParent.GetWidth, UIParent), ns.Value(UIParent.GetHeight, UIParent)
      local s, us = ns.Num(ns.Value(p.GetEffectiveScale, p)) or 1, ns.Num(ns.Value(UIParent.GetEffectiveScale, UIParent)) or 1
      local f = s / us
      local on = l and t and sw and sh and (l * f) < sw and (l + (w or 0)) * f > 0 and (t * f) > 0 and (t - (h or 0)) * f < sh
      where = ("shown %s, alpha %.2f, scale %.2f, left %s, top %s, size %sx%s, on screen %s, collapsed %s"):format(
        tostring(ns.True(ns.Value(p.IsShown, p))), ns.Num(ns.Value(p.GetAlpha, p)) or -1, s,
        l and ("%.0f"):format(l) or "?", t and ("%.0f"):format(t) or "?", w and ("%.0f"):format(w) or "?",
        h and ("%.0f"):format(h) or "?", tostring(on), tostring(p.IsCollapsed and p:IsCollapsed() or false))
    end
    return ("tracker %s, shown %s, compass %s, hide Blizzard's %s, lines %s, docked %s, guide %s, Blizzard's hidden %s (only its quests %s); %s"):format(
      tostring(db.tracker), tostring(db.trackerShown), tostring(db.trackerCompass), tostring(db.trackerHideBlizz),
      tostring(db.trackerLines) .. (ns.TrackerScreenCap and ns.TrackerScreenCap() and (" (screen " .. ns.TrackerScreenCap() .. ")") or ""),
      tostring(ns.TrackerDocked and ns.TrackerDocked()), tostring(ns.GuideActive and ns.GuideActive()),
      tostring(ns.BlizzTrackerHidden and ns.BlizzTrackerHidden()),
      tostring(ns.BlizzQuestPartsHidden and ns.BlizzQuestPartsHidden()), where)
  end)
  Probe(out, "Questie", function()
    if not ns.AddOnLoaded("Questie") then return "not loaded" end
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local v = ns.Value(get, "Questie", "Version")
    return ("loaded %s, QuestieDB %s"):format(type(v) == "string" and v or "?", YesNo(type(LibQuestieDB) == "table"))
  end)
  Probe(out, "ATT data", function()
    local meta = ns.ATT_META or {}
    return ("%d quests (%s from zzOLD), %d with objectives, %d creatures%s"):format(Count(ns.ATT_QUESTS),
      tostring(ns.Num(meta.fromOld) or "?"), Count(ns.ATT_OBJECTIVES),
      Count(ns.ATT_CREATURES), type(meta.commit) == "string" and (", ATT " .. meta.commit:sub(1, 8)) or "")
  end)
  Probe(out, "quest existence", function()
    -- server answers to RequestLoadQuestByID (Exists.lua); zzOLD = from ATT's older data
    local c = ns.QuestExistsCounts()
    local old = 0
    for _, id in ipairs(ns.MissingQuestIDs()) do
      local q = ns.ATT_QUESTS and ns.ATT_QUESTS[id]
      if q and type(q[14]) == "string" and q[14]:find("o", 1, true) then old = old + 1 end
    end
    return ("confirmed %d, nonexistent %d (zzOLD %d), pending %d, no answer %d, recheck %d, build %s"):format(
      c.confirmed, c.missing, old, c.pending, c.noAnswer, c.recheck, tostring(ns.db.questExistsBuild or "?"))
  end)
  Probe(out, "quest levels", function()
    -- (07.11.2026) the server's quest levels, asked bit by bit (DonData Engine/Levels.lua)
    if not ns.LevelScanStatus then return "DonData without the level walk" end
    local c = ns.LevelScanStatus()
    return ("%s at quest %d, this session asked %d, new %d, same %d, none %d; kept %d"):format(
      c.done and "through" or c.running and "walking" or "waiting", c.at, c.asked, c.found, c.same, c.none, c.kept)
  end)
  Probe(out, "learned", function()
    local spots = 0
    for _, objs in pairs(ns.db.learnedObj or {}) do
      for _, s in pairs(type(objs) == "table" and objs or {}) do
        if type(s) == "table" then spots = spots + math.floor(#s / 3) end
      end
    end
    local follow = 0
    for _, e in pairs(ns.db.learned or {}) do
      if type(e) == "table" and type(e.after) == "table" and next(e.after) then follow = follow + 1 end
    end
    -- (1.0.1) follow-ups, credit sources, drops, item starts
    return ("%d quests, %d objective spots, %d follow-ups, credit in %d quests, drops of %d items, %d item starts"):format(
      Count(ns.db.learned), spots, follow, Count(ns.db.learnedCredit), Count(ns.db.learnedDrops), Count(ns.db.learnedItemStarts))
  end)

  Probe(out, "dungeon quests", function()
    local inLog, toTake = ns.DungeonCounts()
    local meta = ns.ATT_META or {}
    return ("%d in data, %d dungeons, in log %d, to pick up %d, current dungeon %s"):format(ns.Num(meta.dungeonQuests) or 0,
      Count(ns.ATT_DUNGEONS), inLog, toTake, tostring(ns.CurrentDungeon() or "none"))
  end)
  Probe(out, "group progress", function() return ns.PartyDiag() end)
  Probe(out, "sharing", function() return ns.ShareDiag and ns.ShareDiag() or "nil" end)
  Probe(out, "play times", function() return ns.TimingDiag and ns.TimingDiag() or "nil" end)
  Probe(out, "fast loot", function() -- (1.1)
    local s = ns.FastLootStats and ns.FastLootStats()
    if not s then return "nil" end
    return ("%s, windows %d, looted fast %d, left to the game %d (bind on pickup, quest items, unknown)"):format(
      ns.db.fastLoot and "on" or "off", s.windows, s.fast, s.leftToGame)
  end)
  Probe(out, "blizzard dialogs", function() return ns.DialogDiag and ns.DialogDiag() or "nil" end) -- (05.11.2026)
  Probe(out, "not offered here", function() return ns.NotHereDiag and ns.NotHereDiag() or "nil" end) -- (1.1)
  out[#out + 1] = "# Blizzard quest POIs"
  Probe(out, "POI APIs", function() return (ns.POIDiag()) end)
  Probe(out, "POI points", function() return select(2, ns.POIDiag()) end)

  out[#out + 1] = "# Quest items in bags (1.0)"
  local okQ, qlines = pcall(ns.QuestItemDiag)
  if okQ and type(qlines) == "table" then
    for _, line in ipairs(qlines) do out[#out + 1] = line end
  else
    out[#out + 1] = "error: " .. tostring(qlines)
  end

  out[#out + 1] = "# Errors"
  local errors = ns.Errors and ns.Errors() or {}
  if #errors == 0 then out[#out + 1] = "none" end
  for i, e in ipairs(errors) do
    out[#out + 1] = ("%d. [%s, %s] x%d %s"):format(i, e.module, e.context, e.count, e.msg)
    if e.stack then out[#out + 1] = "   " .. e.stack end
  end
  return table.concat(out, "\n")
end

function ns.OpenDiag()
  local text = ns.BuildDiag()
  return ns.ShowText(L["Diagnostics"], L["Ctrl+A selects all, Ctrl+C copies. Please add this to bug reports."]
    .. " " .. L["Only numbers: no character, realm or guild names."], text)
end

---------------------------------------------------------------------------
-- (1.3.4) /qd mapsizes: one-time dump for the level guide's route builder.
-- Every map the client knows with its world rectangle (yards) and the
-- flight points of the two continents, stored in QuestdonDB.mapSizes and
-- QuestdonDB.taxiNodes (saved at logout or /reload). Numbers and map names only.
---------------------------------------------------------------------------
local function WorldPos(mapID, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
  if not ok or type(pos) ~= "table" or not pos.GetXY then return nil end
  local ok2, wx, wy = pcall(pos.GetXY, pos)
  if not ok2 then return nil end
  return ns.Num(cont), ns.Num(wx), ns.Num(wy)
end

function ns.DumpMapSizes()
  if not (C_Map and C_Map.GetMapInfo) then return 0, 0 end
  local maps, n = {}, 0
  for id = 1, 3200 do
    local ok, info = pcall(C_Map.GetMapInfo, id)
    if ok and type(info) == "table" and info.name then
      local cont, x0, y0 = WorldPos(id, 0, 0)
      local _, x1, y1 = WorldPos(id, 1, 1)
      maps[id] = { info.name, ns.Num(info.mapType), ns.Num(info.parentMapID), cont, x0, y0, x1, y1 }
      n = n + 1
    end
  end
  ns.db.mapSizes = maps
  local nodes, k = {}, 0
  if C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap then
    for _, cont in ipairs({ 1414, 1415 }) do
      local ok, list = pcall(C_TaxiMap.GetTaxiNodesForMap, cont)
      if ok and type(list) == "table" then
        for _, node in ipairs(list) do
          local p = node.position
          local px, py
          if type(p) == "table" and p.GetXY then px, py = p:GetXY() end
          local wc, wx, wy = WorldPos(cont, px or 0, py or 0)
          nodes[#nodes + 1] = { ns.Num(node.nodeID), node.name, cont, px, py, wc, wx, wy, ns.Num(node.faction), node.atlasName }
          k = k + 1
        end
      end
    end
  end
  ns.db.taxiNodes = nodes
  return n, k
end

---------------------------------------------------------------------------
-- (16.10., stutter report; Daniel: "how much does Questie use?") /qd mem: the memory of Questdon and the other
-- quest addons, sampled once a second for 30 seconds: what each holds now and how much new memory it made per
-- second (the growth between two samples; a drop is the game's garbage collection). Out of combat only: the
-- game's memory count walks all memory.
---------------------------------------------------------------------------
local MEM_ADDONS = { "Questdon", "DonData", "Questie", "Leveldon", "Geardon", "Leatrix_Plus", "ElvUI" }
local memRun
function ns.MemoryCheck(seconds)
  seconds = math.max(5, math.min(120, tonumber(seconds) or 30))
  if memRun then return end
  if type(UpdateAddOnMemoryUsage) ~= "function" or type(GetAddOnMemoryUsage) ~= "function" then
    ns.Print(L["The game does not tell the memory of addons here."]) return
  end
  local list = {}
  for _, name in ipairs(MEM_ADDONS) do if ns.AddOnLoaded(name) then list[#list + 1] = { name = name, grown = 0 } end end
  memRun = { left = seconds, seconds = seconds }
  ns.Print(L["Measuring the memory of the quest addons for %d seconds (stay out of fights)..."]:format(seconds))
  local function Sample()
    if InCombatLockdown() then return end
    pcall(UpdateAddOnMemoryUsage)
    for _, e in ipairs(list) do
      local ok, kb = pcall(GetAddOnMemoryUsage, e.name)
      kb = ok and ns.Num(kb) or nil
      if kb then
        if e.last and kb > e.last then e.grown = e.grown + (kb - e.last) end
        e.last, e.first = kb, e.first or kb
      end
    end
  end
  -- (16.10. evening) the garbage collector pauses while it measures (at most 2 minutes): with it running, a part's
  -- "before and after" also counts what the collector freed meanwhile, and the numbers say little
  memRun.gcStopped = pcall(collectgarbage, "stop")
  Sample()
  if ns.MemProfile then ns.MemProfile(true) end
  ns.NewTicker(1, function(t)
    Sample()
    memRun.left = memRun.left - 1
    if memRun.left > 0 then return end
    t:Cancel()
    local prof = ns.MemProfile and ns.MemProfile(false)
    if memRun.gcStopped then pcall(collectgarbage, "restart") end
    for _, e in ipairs(list) do
      if e.last then
        ns.Print(L["%s: %.1f MB, about %d KB new memory a second"]:format(e.name, e.last / 1024, math.floor(e.grown / memRun.seconds + 0.5)))
      end
    end
    -- (16.10. evening) where Questdon's new memory comes from: the biggest parts (events with the file of the
    -- listener, timers, refreshes, frames), so a measurement in the game tells what to make lighter
    if prof then
      local top = {}
      for k, v in pairs(prof.top) do top[#top + 1] = { k, v } end
      for k, v in pairs(prof.inner) do top[#top + 1] = { k .. " (inner)", v } end
      table.sort(top, function(a, b) return a[2] > b[2] end)
      local shown = 0
      for _, e in ipairs(top) do
        local kbs = e[2] / memRun.seconds
        if shown >= 16 or kbs < 1 then break end
        if shown == 0 then ns.Print(L["Questdon's new memory by part:"]) end
        shown = shown + 1
        -- (18.10.) with the number of calls a second: one big call now and then, or many small ones
        local n = prof.calls and prof.calls[e[1]]
        local per = n and string.format(" (%.1f/s)", n / memRun.seconds) or ""
        ns.Print(L["  %s: %d KB a second"]:format(e[1], math.floor(kbs + 0.5)) .. per)
      end
    end
    -- (18.10.) how often the quest list made its rows anew
    -- (23.10.) also how often the walking NPCs and the bag check for quest items were worked out again
    for _, k in ipairs({ "tracker rebuild", "tracker log read", "near points new", "creature index build", "walks npcs new", "orphan scan" }) do
      local rb = prof and prof.calls and prof.calls[k .. " (inner)"]
      if rb then ns.Print(string.format("  %s: %.1f/s", k, rb / memRun.seconds)) end
    end
    -- (23.10.) who makes the world map draw ("map from <file:line>") and why quest places were worked out again
    -- ("API points new: <why>", "near points new: <why>"), the most frequent first
    local why = {}
    for k, n in pairs(prof and prof.calls or {}) do
      local label = type(k) == "string" and k:match("^(.-) %(inner%)$")
      if label and (label:find("^map from ") or label:find("^API points new: ") or label:find("^near points new: ")) then
        why[#why + 1] = { label, n }
      end
    end
    table.sort(why, function(a, b) return a[2] > b[2] end)
    for i = 1, math.min(10, #why) do ns.Print(string.format("  %s: %.1f/s", why[i][1], why[i][2] / memRun.seconds)) end
    memRun = nil
  end, seconds)
end
