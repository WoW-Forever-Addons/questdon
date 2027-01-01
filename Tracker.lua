local _, ns = ...
local C_QuestLog = ns.QL or C_QuestLog -- (25.10.2026) Era shims, Core.lua ApiProxy
local C_SuperTrack = ns.ST or C_SuperTrack -- (25.10.2026) Era shims, Core.lua ApiProxy
local L = ns.L
local Style = ns.Style

---------------------------------------------------------------------------
-- (1.3.6, Daniel 12.10.: "hide Blizzard's quest list as Leveldon does, and a slim version of the
-- Leveldon window for Questdon, with the arrow built in") Our own quest list:
--   * on top the quest you picked, as a card: its objectives (blocks for counts), where to turn
--     it in, and a compass that is the arrow (the separate arrow then draws nothing, Arrow.lua
--     "ghost": it keeps working for the area, the way around and the dots on the map)
--   * below, two ways to list the quest log (title bar button):
--       "near"  finished quests first (to turn in), then the others by distance, each with a
--               small needle and the distance; new quests close by
--       "zones" like Blizzard's list: the log's zone headings, every objective with its count;
--               a second button sorts them by level instead
--   * at the bottom your level, and the XP the finished quests bring as a green part of the bar
-- Click a quest: it becomes the picked one (the game's super track, the compass follows it).
-- The read button: the whole quest to read (QuestText window below). (30.10.2026, Daniel) Shift-click a quest: the
-- quest book on its zone with the quest's card and chain.
-- Blizzard's quest tracker is made invisible and click-through while our list is on (alpha 0,
-- mouse off, no hooks, never in combat), as Leveldon does it.
-- Opacity: the window's background up to fully gone with its frame (options, Shift + mouse wheel
-- over the title bar).
-- (02.11.2026, StyleKit 2 step 4) in the Don style: Style.Panel look "don" (28 px head with the mark, gold frame), quest
-- rows as Don rows (level badge in Blizzard's quest colours, the quest's map colour as the mark on the left, a second
-- line, the yards in gold, one line each, cut), the card and the tabs in the colours of DonCore's Kit. Without
-- background and frame (the default) the fine lines and marks stay (Daniel 02.11.: variant A). Finished quests go below
-- the others while others are open (Daniel 02.11.: "das was fertig ist, sollte nach unten wandern").
---------------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\Questdon\\Media\\"
local NEEDLE = MEDIA .. "ArrowNeedle"
local NEAR_NEW = 250   -- yards: "new quests close by"
local MAX_OBJ = 4      -- objective lines on the card
local COMPASS = 58
local panel, card
local rows = {}        -- needle rows of the last build: { row = , target = }
local lastSig
local screenCap -- (07.11.2026) how many quests fit above the screen's bottom edge, see Limit()
local grip
local MIN_W, MAX_W, ROW, MAX_LINES = 240, 600, 30, 30
local function TrackerWidth() return math.max(MIN_W, math.min(MAX_W, tonumber((ns.db or {}).trackerWidth) or 300)) end
local B = Style.BOOK or {}
local Kit = LibStub("DonCore-1.0"):Get("Kit", 3) -- (02.11.2026) colours, fonts and capitals of the Don style
local K = Kit and Kit.C or {}
local LOGO = "Interface\\Icons\\INV_Misc_Map_01" -- the toc's icon

local function DB() return ns.db or {} end

-- (1.3.6) a guide (Leveldon) shows the compass in its window, while that window is shown
function ns.GuideActive()
  if not ns.guideCompass then return false end
  local g = ns.guideFrame
  if type(g) == "table" and g.IsShown and not g:IsShown() then return false end
  return true
end

function ns.TrackerOn() return DB().tracker ~= false end
-- the compass in our window (the arrow keeps working for it, Arrow.lua Runs); (23.12.2026) folded the list is only its
-- title bar and has no compass, unless the picked quest stays (ListFold.lua)
function ns.TrackerCompassActive()
  local db = DB()
  return not ns.GuideActive() and db.tracker ~= false and db.trackerCompass ~= false and panel ~= nil and panel:IsShown() and not ns.TrackerSmall() or false
end

---------------------------------------------------------------------------
-- Blizzard's quest tracker (as in Leveldon 0.1.6)
---------------------------------------------------------------------------
local TRACKERS = { "ObjectiveTrackerFrame", "QuestWatchFrame", "WatchFrame" }
local blizzHidden, blizzMouse
local function BlizzTracker()
  for _, n in ipairs(TRACKERS) do
    local f = rawget(_G, n)
    if type(f) == "table" and type(f.SetAlpha) == "function" then return f end
  end
end
-- (15.11.2026, Daniel: "wenn ich ein rezept tracken möchte erscheint keine liste") tracked recipes live in the same
-- frame as Blizzard's quest list. While a recipe is tracked the frame stays visible and only its quest parts are
-- hidden (invisible); without a tracked recipe the whole frame is hidden as before.
-- (22.11.2026, Profitdon 0.2.12 taint "GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted") no
-- SetCollapsed/IsCollapsed on Blizzard's tracker modules any more: SetCollapsed writes self.isCollapsed and calls
-- MarkDirty, so Blizzard's next tracker update reads our values and runs tainted. Only SetAlpha (a C method, no Lua
-- field) is used; the invisible part keeps its height.
local QUEST_PARTS = { "QuestObjectiveTracker", "CampaignQuestObjectiveTracker" }
-- (24.11.2026, Fenstercheck b7 12-23 s, Daniel: a click next to our list opened a quest of Blizzard's list, "Das muss
-- weg") alpha 0 hides only the look: the blocks, lines and item buttons inside Blizzard's tracker keep their own mouse
-- (EnableMouse(false) on the tracker reaches only the tracker itself, not its children, and new blocks come later).
-- The hidden part is now also made tiny (SetScale, a C method like SetAlpha: no Lua field of Blizzard's is written,
-- so its updates do not read our values and stay untainted; never in a fight, ApplyBlizzTracker waits for its end).
-- At 0.001 of its size it has no place left where a click could land; shown again it gets its own scale back.
-- (In a do block: the file is at Lua's limit of 200 locals.)
do
  local SMALL, kept = 0.001, {}
  function ns.BlizzShrink(f, on)
    if type(f) ~= "table" or type(f.SetScale) ~= "function" then return end
    local s = ns.Num(ns.Value(f.GetScale, f))
    if on then
      if kept[f] ~= nil and s and s <= SMALL * 2 then return end
      if kept[f] == nil then kept[f] = (s and s > SMALL * 2) and s or 1 end
      pcall(f.SetScale, f, SMALL)
    elseif kept[f] ~= nil then
      pcall(f.SetScale, f, kept[f])
      kept[f] = nil
    end
  end
  function ns.BlizzShrunk(f) return kept[f] ~= nil end -- (tests)
end
local recipeFlag -- nil: ask the game again (TRACKED_RECIPE_UPDATE, entering the world)
local partsHidden = false
local function TrackedList(get, recraft)
  local ok, t = pcall(get, recraft)
  return ok and type(t) == "table" and next(t) ~= nil
end
local function RecipesTracked()
  if recipeFlag == nil then
    local c = rawget(_G, "C_TradeSkillUI")
    local get = type(c) == "table" and c.GetRecipesTracked
    recipeFlag = type(get) == "function" and (TrackedList(get, false) or TrackedList(get, true)) or false
  end
  return recipeFlag
end
local function ApplyQuestParts(hide)
  if not hide and not partsHidden then return end
  for _, n in ipairs(QUEST_PARTS) do
    local m = rawget(_G, n)
    if type(m) == "table" and type(m.SetAlpha) == "function" then
      if hide then
        local a = ns.Num(ns.Value(m.GetAlpha, m))
        if not a or a > 0 then pcall(m.SetAlpha, m, 0) end
        ns.BlizzShrink(m, true)
      else
        pcall(m.SetAlpha, m, 1)
        ns.BlizzShrink(m, false)
      end
    end
  end
  partsHidden = hide
end
local function ApplyBlizzTracker()
  local f = BlizzTracker()
  if not f then return end
  if ns.True(ns.Value(InCombatLockdown)) then return end
  local db = DB()
  local hide = db.tracker ~= false and db.trackerHideBlizz ~= false and panel ~= nil and panel:IsShown()
  -- (23.12.2026) with Questdon's own recipe list (RecipeList.lua) the recipes of Blizzard's go too: the whole frame
  local parts = hide and not (ns.RecipeListOn and ns.RecipeListOn()) and RecipesTracked() or false
  ApplyQuestParts(parts)
  if parts then hide = false end
  if hide then
    local a = ns.Num(ns.Value(f.GetAlpha, f))
    if blizzHidden ~= f or (a and a > 0) then
      if blizzHidden ~= f then blizzMouse = ns.Value(f.IsMouseEnabled, f) end
      pcall(f.SetAlpha, f, 0)
      if type(f.EnableMouse) == "function" then pcall(f.EnableMouse, f, false) end
      blizzHidden = f
    end
    ns.BlizzShrink(f, true)
  elseif blizzHidden then
    local h = blizzHidden
    blizzHidden = nil
    pcall(h.SetAlpha, h, 1)
    ns.BlizzShrink(h, false)
    if type(h.EnableMouse) == "function" then pcall(h.EnableMouse, h, blizzMouse ~= false) end
  end
end
ns.ApplyBlizzTracker = ApplyBlizzTracker
function ns.BlizzTrackerHidden() return blizzHidden ~= nil end -- (tests)
function ns.BlizzQuestPartsHidden() return partsHidden end -- (diag, tests)

---------------------------------------------------------------------------
-- The quest log with its zone headings, and what we need per quest
---------------------------------------------------------------------------
-- (23.10., Daniel's /qd mem 20.10.: "tracker log" 22 KB a second) the list read the game's log a second time for
-- each quest's zone heading and row: a new table of about twenty fields per row at every quest log event. The kept
-- log (ns.QuestLogEntries) knows both (ns.QuestLogZone, ns.QuestLogIndex).

-- (16.10. late, /qd mem: the quest list's ticker 87 KB a second standing) read once per quest log event (Entries);
-- (23.10.) into the entry's own tables: the same tables from one event to the next, only their values change
local function FillObjectives(out, id)
  local n = 0
  local list = ns.ClientObjectives(id) or {}
  for _, o in ipairs(list.game or list) do -- (23.10.) in the game's order
    if type(o) == "table" and type(o.text) == "string" and ns.Usable(o.text) and o.text ~= "" then
      n = n + 1
      local t = out[n]
      if not t then t = {} out[n] = t end
      t.text, t.done, t.have, t.need = o.text, ns.True(o.finished), ns.Num(o.numFulfilled), ns.Num(o.numRequired)
    end
  end
  for i = #out, n + 1, -1 do out[i] = nil end
  return out
end

local function TurnInName(id)
  local learned = DB().learned and DB().learned[id]
  if learned and learned.finish and learned.finish.npc then return learned.finish.npc end
  local fin = ns.QUEST_ENDS and ns.QUEST_ENDS[id]
  local name = fin and fin[4] and ns.LocalNpcName and ns.LocalNpcName(fin[4])
  if name then return name end
  -- (31.10.2026, C11) the English names DonData keeps outside the texts' string (Data/Quest_Texts.lua), so a login
  -- with finished quests in the list does not read the texts (about 1 MB); the texts only once something else read them
  name = ns.QuestEnderName and ns.QuestEnderName(id)
  if name then return name end
  local T = ns.QUEST_TEXTS
  if type(T) ~= "table" or rawget(T, "enUS") == nil then return nil end
  local qt = ns.QuestText and ns.QuestText(id)
  return qt and qt.e or nil
end
ns.TrackerTurnInName = TurnInName -- (tests)

local function Short(o)
  if not o then return "" end
  return o.text
end

-- one entry per quest: title, level, state, the first open objective, distance and direction target
-- (17.10., Daniel's /qd mem: the list's ticker 57 KB a second standing) the entries and what they show are kept from
-- one quest log event to the next (the log's state, the player's level, 10 s at most); each second only the
-- distances are measured again. Outside a protected call (tests, other addons) they are read anew as before.
local ENTRY_SECS = 10
local entryList, entryByID, entryGen, entryLevel, entryAt, entryRead = {}, {}, nil, nil, nil, 0
local entryDistAt -- (21.11.2026, Ruckler) when the list measured its distances (ns.TrackerQuestDistance)
local greyAsk = {}
-- (22.11.2026, Ruckler, DonMonitor report: ticker Tracker.lua:2616 avg 11.8 ms every second, also standing in a fight)
-- the pass of the 1 s ticker (ns.TrackerTick below) measures the nearest points again only when the player moved
-- MOVE_YARDS from where they were last measured, the log was read anew or STILL_SECS passed; standing still it skips
-- the whole build (TK.Still). Every other caller (the refresh part "tracker", tests) measures as before.
-- One table for all of it: the file is at Lua's limit of 200 locals.
--   pass: set by ns.TrackerTick for its one call of Entries; c, n, w, at: the player's world position and the time of
--   the last measuring; stats: (tests); world: the available quests as kept targets (NewNearby)
local TK = { MOVE_YARDS = 2, STILL_SECS = 5, pass = false, stats = { full = 0, still = 0, measured = 0, nearest = 0, kept = 0 },
  world = { n = -1 } }
ns.TrackerPass = TK -- (Build is at Lua's limit of 60 upvalues: it reaches this table through ns)
-- (22.11.2026, Ruckler, second DonMonitor report: the pass while moving still 12.5 ms, once a second for minutes on a
-- taxi and riding) Moving, the pass still looked through all spawn points of every quest each second. Now a quest's
-- nearest point is looked for again only when the player moved KEEP_FRAC of the distance to it (at least MOVE_YARDS)
-- from where it was found, or after KEEP_SECS plus up to 4 s (spread by the quest's place in the log), and at most
-- BUDGET quests a pass, taking turns (riding among many quests nearly all were due every second); in between only the
-- distance to the kept point is measured (one call). So the yards of a quest can for a few seconds be those to a
-- spawn that is no longer its nearest. A log that changed (not just read again after ENTRY_SECS) and every caller but
-- the ticker look for all of them as before. (24.11.2026: after a log change and in the refresh part only the quests
-- whose state changed, Entries "sure"; between the passes one quest a beat, TK.Slice)
TK.KEEP_FRAC, TK.KEEP_SECS, TK.BUDGET, TK.turn = 0.1, 15, 4, 0
TK.PHASE, TK.beat = 0.05, 0 -- (24.11.2026) the list's ticker: its start after the others, its beat (ns.OnInit below)
-- (24.11.2026) is the player still near where the entry's point was found (KEEP_FRAC of its distance, at least
-- MOVE_YARDS)? A quest without a point here: yes (asked again by its age only)
function TK.Near(e, pn, pw)
  if not e.mDist then return true end
  local dn, dw = pn - e.mn, pw - e.mw
  local step = e.mDist * TK.KEEP_FRAC
  if step < TK.MOVE_YARDS then step = TK.MOVE_YARDS end
  return dn * dn + dw * dw < step * step
end
-- one quest's nearest point looked for: the point, its distance, where and when it was found; (24.11.2026) also the
-- quest's state stamp (for the keep after a log change, Entries) and whether the point depends on the bags (Arrow.lua
-- works such quests out again after a bag change)
TK.bagGen = 0
function TK.Search(e, pc, pn, pw, now)
  -- (24.11.2026, Ruckler Runde 4) how long it took (TK.SearchFree): the game's precise seconds, not debugprofilestop
  -- (DonMonitor's step marks count its calls)
  local f = TK.clock and rawget(_G, "GetTimePreciseSec")
  if type(f) ~= "function" then f = nil end
  local t0 = f and f()
  e.target, e.dist, e.due = nil, nil, nil
  local p = pc and ns.QuestNearestPoint and ns.MemPart("tracker nearest", ns.QuestNearestPoint, e.questID)
  if p then
    e.target = p -- (16.10.) the arrow's kept point (read only; it carries its world position)
    e.dist = ns.MemPart("tracker distance", ns.DistanceFrom, pc, pn, pw, p)
  end
  e.mc, e.mn, e.mw, e.mAt, e.mDist = pc, pn, pw, now, e.dist
  if ns.QuestStampFill then e.mSt = ns.QuestStampFill(e.questID, type(e.mSt) == "table" and e.mSt or {}) end
  e.mBag, e.mBagDep = TK.bagGen, (not p or p.useSpot or p.needsItem) and true or false
  TK.searchAt, TK.searchSlow = now, f and (f() - t0) * 1000 >= TK.SEARCH_SLOW or false
end
-- (24.11.2026, Ruckler Runde 4, DonMonitor report from the laptop: "[nearest]" up to 97 ms) where the game has the
-- clock for it (ns.SliceCan) Questdon's list looks for at most one nearest point a frame (GetTime is the frame's time),
-- and after a search of SEARCH_SLOW ms or more the next one waits SEARCH_REST seconds. A quest whose turn it is but
-- whose frame is taken keeps its old point (the distance to it measured again) and is marked due: TK.CatchUp looks for
-- the due ones one a frame, then the next pass of the ticker draws them (TK.redo). Without the clock (tests) every
-- search runs at once as before.
TK.SEARCH_SLOW, TK.SEARCH_REST = 8, 0.05
TK.stats.deferred, TK.stats.caught = 0, 0
function TK.SearchFree(now)
  TK.clock = ns.SliceCan()
  if not TK.clock then return true end
  local at = TK.searchAt
  if at == nil or now < at then return true end
  if now == at then return false end
  return not TK.searchSlow or now - at >= TK.SEARCH_REST
end
function TK.CatchSoon()
  if TK.catchQueued then return end
  TK.catchQueued = true
  ns.After(0, TK.CatchUp)
end
function TK.SearchOrDefer(e, pc, pn, pw, now)
  if TK.SearchFree(now) then return TK.Search(e, pc, pn, pw, now) end
  TK.stats.deferred = TK.stats.deferred + 1
  e.due = true
  e.dist = e.target and pc and ns.DistanceFrom(pc, pn, pw, e.target) or nil
  TK.CatchSoon()
end
-- the yards of a row are written again when they leave their step: 10 yards near, 25 from 300, 50 from 1000 (riding,
-- every row's text changed every second)
function TK.YardStep(d)
  if not d then return nil end
  if d < 300 then return math.floor(d / 10) end
  if d < 1000 then return 1000 + math.floor(d / 25) end
  return 2000 + math.floor(d / 50)
end
-- (22.11.2026, second report) which step of a slow pass took longest, for the engine's slow log (it appends
-- ns.slowDetail to the entry's context and clears it): only with DonMonitor loaded (DonMonitorDB), a handful of
-- debugprofilestop calls, no tables, no strings built. Without DonMonitor: one rawget per pass.
TK.SLOW_MS = 8
function TK.Begin()
  if type(rawget(_G, "DonMonitorDB")) ~= "table" then TK.dps = nil return false end
  local f = rawget(_G, "debugprofilestop")
  if type(f) ~= "function" then TK.dps = nil return false end
  local t = f()
  TK.dps, TK.t0, TK.tStart, TK.max, TK.maxName = f, t, t, 0, nil
  return true
end
function TK.Mark(name)
  local t = TK.dps()
  local d = t - TK.t0
  TK.t0 = t
  if d > TK.max then TK.max, TK.maxName = d, name end
end
function TK.End()
  local f = TK.dps
  TK.dps = nil
  if f and f() - TK.tStart >= TK.SLOW_MS and TK.maxName then ns.slowDetail = TK.maxName end
end
local function FillEntry(e, id)
  e.title = ns.QuestTitle(id)
  e.level = ns.GameQuestLevel(id) or ns.QuestLevel(id)
  e.complete = ns.IsQuestComplete(id) and true or false
  -- (1.3.7, a player on Discord: "how do I remove low level quests from the quest panel?") grey quests go to the
  -- bottom, folded into one line
  greyAsk.questID, greyAsk.level = id, e.level
  e.grey = not e.complete and ns.IsGreyQuestInfo and ns.IsGreyQuestInfo(greyAsk) and true or false
  e.failed = ns.IsQuestFailed and ns.IsQuestFailed(id) or false
  e.objs = FillObjectives(e.objs or {}, id)
  local open
  for _, o in ipairs(e.objs) do if not o.done then open = open or o end end
  e.open = open
end
-- (21.11.2026, Daniel: "Die Dungeon Quests ... nach Zone ... bitte auch alle unter den Dungeon verorten") a quest
-- in a dungeon stands under the dungeon's name (DonData ns.QuestDungeon, the client's map name), not under the zone
-- the game's log puts it in (often the zone of its giver); the others under the log's heading as before
local function TrackerZone(id)
  local inst = ns.QuestDungeon and ns.QuestDungeon(id)
  if inst and ns.DungeonName then
    local name = ns.DungeonName(inst)
    if type(name) == "string" and name ~= "" and name ~= "?" then return name end
  end
  return ns.QuestLogZone(id)
end
ns.TrackerZone = TrackerZone -- (tests)
local function Entries()
  local now = ns.Num(ns.Value(GetTime)) or 0
  local gen, level = ns.LogGen and ns.LogGen(), ns.PlayerLevel and ns.PlayerLevel()
  local tick, reread = TK.pass, false
  local refresh = TK.refresh
  TK.pass, TK.refresh = false, false
  local same = gen == entryGen and level == entryLevel and not QD_TEST_FRESH_LOG -- (22.11.2026) read again, nothing new
  local levelSame = level == entryLevel
  if not (ns.InScope and ns.InScope()) or QD_TEST_FRESH_LOG or gen ~= entryGen or level ~= entryLevel
      or not entryAt or now - entryAt > ENTRY_SECS or now < entryAt then
    reread = true
    entryGen, entryLevel, entryAt = gen, level, now
    ns.MemCount("tracker log read")
    -- (23.10.) the list, the index and every entry are kept and filled again (they were new at each quest log event)
    entryRead = entryRead + 1
    local list, n = entryList, 0
    for _, info in ipairs(ns.QuestLogEntries()) do
      local id = info.questID
      local e = entryByID[id]
      if not e then e = {} entryByID[id] = e end
      e.questID, e.zone, e.index, e.read = id, TrackerZone(id), ns.QuestLogIndex(id), entryRead
      FillEntry(e, id)
      n = n + 1
      list[n] = e
    end
    for i = #list, n + 1, -1 do list[i] = nil end
    for id, e in pairs(entryByID) do if e.read ~= entryRead then entryByID[id] = nil end end
    if TK.dps then TK.Mark("log") end -- (24.11.2026) DonMonitor's slow log: reading the log apart from the searches
  end
  local pc, pn, pw
  if ns.PlayerWorld then pc, pn, pw = ns.PlayerWorld() end
  -- (22.11.2026, Ruckler) the ticker's pass with the player where they were measured: the kept points and distances
  local still = tick and not reread and TK.at and now >= TK.at and now - TK.at < TK.STILL_SECS and pc == TK.c
  if still and pc then
    local dn, dw = pn - TK.n, pw - TK.w
    still = dn * dn + dw * dw < TK.MOVE_YARDS * TK.MOVE_YARDS
  end
  if not still then
    TK.stats.measured = TK.stats.measured + 1
    -- (22.11.2026, second report) riding (faster than FAST_YPS yards a second since the last measuring): the list's
    -- order alone is put right every ORDER_FAST seconds only (Build)
    TK.fast = false
    if pc and pc == TK.c and TK.at and now > TK.at then
      local dn, dw, dt = pn - TK.n, pw - TK.w, now - TK.at
      TK.fast = dn * dn + dw * dw > TK.FAST_YPS * TK.FAST_YPS * dt * dt
    end
    TK.c, TK.n, TK.w, TK.at = pc, pn, pw, now
    local st = TK.stats
    local count = #entryList
    local some = tick and (same or not reread) and pc -- the ticker's pass with the log as it was
    -- (24.11.2026, Ruckler, DonMonitor report from the laptop: "refresh tracker [entries]" 22 to 33 ms after a log
    -- change, "ticker [entries]" 23.6 ms in a group) after a log change every quest's nearest point was looked for
    -- again (thousands of spawn points), though mostly one quest changed. Now the ticker's pass after a log change and
    -- the refresh part (events: log, XP, bags, group) keep a quest's point when its state stamp (DonData's
    -- QuestStampSame: complete, failed, objectives done, the game's point, learned places) is what it was when the
    -- point was found, the player is near where it was found (KEEP_FRAC) and it is younger than KEEP_SECS; after a
    -- bag change not for a quest whose point depends on the bags (no point, an item to use or still to get). Quests
    -- that changed are looked for at once, without BUDGET. A forced update, a new level and every other caller look
    -- for all of them as before.
    local sure = not some and pc and (refresh or tick) and levelSame and not QD_TEST_FRESH_LOG
      and ns.QuestStampSame and true or false
    -- (24.11.2026) the nearest points the 0.2 s ticker looked for since the last pass count against BUDGET (TK.Slice)
    local left, first = math.max(0, TK.BUDGET - TK.sliceN), some and TK.turn % (count > 0 and count or 1) or 0
    TK.sliceN = 0
    for k = 1, count do
      -- (22.11.2026, second report) the ticker's pass keeps a quest's point while the player is close to where it was
      -- found (TK.KEEP_FRAC above); the quests due take turns, starting after the last one looked for
      local i = (first + k - 1) % count + 1
      local e = entryList[i]
      local keep = (some or sure) and e.mc == pc and e.mAt and now >= e.mAt
      if keep and (sure or left > 0) and now - e.mAt < TK.KEEP_SECS + i % 5 then
        keep = TK.Near(e, pn, pw)
      elseif keep and (sure or left > 0) then
        keep = false -- too old
      end
      if keep and sure then
        keep = (e.mBag == TK.bagGen or not e.mBagDep) and ns.QuestStampSame(e.questID, e.mSt) or false
      end
      if not keep and some then left = left - 1 TK.turn = i end
      if keep then
        st.kept = st.kept + 1
        if e.target then e.dist = ns.DistanceFrom(pc, pn, pw, e.target) end
      else
        st.nearest = st.nearest + 1
        TK.SearchOrDefer(e, pc, pn, pw, now)
      end
    end
    if TK.dps then TK.Mark("nearest") end
  end
  if ns.TimingSeen then ns.SafeCall("timing", ns.TimingSeen, entryList, now) end -- (18.10.) play times: seconds in each objective area
  entryDistAt = (ns.InScope and ns.InScope() and not QD_TEST_FRESH_LOG) and now or nil -- (21.11.2026) when measured
  return entryList
end
ns.TrackerEntries = Entries -- (tests)
function TK.Kept() return entryList end -- (tests) the kept entries as they are, nothing measured
-- (22.11.2026, Ruckler) the ticker's question: is everything Entries would read as it was at the last measuring (the
-- log, the level, the player's place within MOVE_YARDS, not older than STILL_SECS)? Then the kept distances stay
-- good: the play times get their second and the item buttons their distances (ns.TrackerQuestDistance) as from a pass.
function TK.Still()
  local now = ns.Num(ns.Value(GetTime)) or 0
  if TK.redo then TK.redo = nil return false end -- (24.11.2026) due points found or the quests around worked out anew
  if QD_TEST_FRESH_LOG or not (ns.InScope and ns.InScope()) then return false end
  if not TK.at or now < TK.at or now - TK.at >= TK.STILL_SECS then return false end
  if not entryAt or now < entryAt or now - entryAt > ENTRY_SECS then return false end
  if (ns.LogGen and ns.LogGen()) ~= entryGen or (ns.PlayerLevel and ns.PlayerLevel()) ~= entryLevel then return false end
  local pc, pn, pw
  if ns.PlayerWorld then pc, pn, pw = ns.PlayerWorld() end
  if pc ~= TK.c then return false end
  if pc then
    local dn, dw = pn - TK.n, pw - TK.w
    if dn * dn + dw * dw >= TK.MOVE_YARDS * TK.MOVE_YARDS then
      -- (22.11.2026, Ruckler, second DonMonitor report: the whole pass once a second for the minutes of a flight) on a
      -- taxi nothing of the list can be used: the whole pass only every STILL_SECS, the yards up to that old
      if not ns.True(ns.Value(rawget(_G, "UnitOnTaxi"), "player")) then return false end
      TK.stats.taxi = (TK.stats.taxi or 0) + 1
    end
  end
  if ns.TimingSeen then ns.SafeCall("timing", ns.TimingSeen, entryList, now) end
  entryDistAt = now
  return true
end
-- (24.11.2026, Ruckler, DonMonitor report from the laptop: Questdon 8 to 12 ms in a frame nearly every second, most
-- of it without one call of 8 ms) moving, the 1 s pass looked for up to BUDGET nearest points in one frame (each
-- through all spawn points of its quest). Now the 0.2 s ticker looks for one due quest in each of its other four
-- beats (TK.Slice, the same rules as the pass: moved KEEP_FRAC of the distance, older than KEEP_SECS, another map),
-- so the pass mostly finds nothing due. Only while moving (standing, the pass works as before), not on a taxi, only
-- with the log, the level and the place of the last pass (else the pass does it), at most one quest a beat.
TK.stats.sliced, TK.sliceN = 0, 0
function TK.Slice()
  if TK.sliceN >= TK.BUDGET then return end -- (the pass's BUDGET a second at most, as before)
  local count = #entryList
  if count == 0 or not TK.at or not TK.c or not ns.QuestNearestPoint or not ns.PlayerWorld then return end
  if QD_TEST_FRESH_LOG or not (ns.InScope and ns.InScope()) or DB().tracker == false then return end
  if not panel or not panel:IsShown() then return end
  local now = ns.Num(ns.Value(GetTime)) or 0
  if not entryAt or now < entryAt or now - entryAt > ENTRY_SECS or now < TK.at then return end
  if (ns.LogGen and ns.LogGen()) ~= entryGen or (ns.PlayerLevel and ns.PlayerLevel()) ~= entryLevel then return end
  local pc, pn, pw = ns.PlayerWorld()
  if not pc or pc ~= TK.c then return end
  local dn, dw = pn - TK.n, pw - TK.w
  if dn * dn + dw * dw < TK.MOVE_YARDS * TK.MOVE_YARDS then return end
  if ns.True(ns.Value(rawget(_G, "UnitOnTaxi"), "player")) then return end
  if not TK.SearchFree(now) or TK.catchQueued then return end -- (24.11.2026) one search a frame; the due ones first
  local first = TK.turn % count
  for k = 1, count do
    local i = (first + k - 1) % count + 1
    local e = entryList[i]
    if e.mc ~= pc or not e.mAt or now < e.mAt or now - e.mAt >= TK.KEEP_SECS + i % 5 or not TK.Near(e, pn, pw) then
      TK.turn = i
      TK.stats.sliced, TK.sliceN = TK.stats.sliced + 1, TK.sliceN + 1
      TK.Search(e, pc, pn, pw, now)
      return e
    end
  end
end
-- (24.11.2026, Ruckler Runde 4) the quests marked due (TK.SearchOrDefer), one a frame; the last one asks the next pass
-- of the ticker to run (TK.redo) instead of a refresh of its own (riding, a refresh would mark others due again)
function TK.CatchUp()
  TK.catchQueued = false
  local now = ns.Num(ns.Value(GetTime)) or 0
  local due
  for _, e in ipairs(entryList) do if e.due then due = e break end end
  if not due then return end
  if not TK.SearchFree(now) then TK.CatchSoon() return end
  local pc, pn, pw
  if ns.PlayerWorld then pc, pn, pw = ns.PlayerWorld() end
  if pc then
    TK.stats.caught = TK.stats.caught + 1
    TK.Search(due, pc, pn, pw, now)
  else
    due.due = nil
  end
  for _, e in ipairs(entryList) do if e.due then TK.CatchSoon() return end end
  TK.redo = true
end
-- (24.11.2026, Ruckler Runde 4) the same for the arrow's next quest (Arrow.lua NextAuto): true, the point, its distance
-- (nil, nil: no point); false when the list did not measure it or it is due (TK.SearchOrDefer)
function ns.TrackerQuestPoint(questID)
  local ok, d = ns.TrackerQuestDistance(questID)
  if not ok then return false end
  local e = entryByID[questID]
  if e.due or (ns.LogGen and ns.LogGen()) ~= entryGen then return false end -- the log changed since: look again
  if e.mBagDep and e.mBag ~= TK.bagGen then return false end -- a point that depends on the bags, after a bag change
  if ns.QuestStampSame and not ns.QuestStampSame(questID, e.mSt) then return false end
  return true, e.target, d
end
-- (21.11.2026, Ruckler) the distance the list measured within the last second and a half: true, dist (dist nil: no
-- point); false when it did not (the item buttons measure it themselves then)
function ns.TrackerQuestDistance(questID)
  local at = entryDistAt
  if not (at and ns.InScope and ns.InScope()) then return false end
  local now = ns.Num(ns.Value(GetTime)) or 0
  if now - at < 0 or now - at > 1.5 then return false end
  local e = entryByID[questID]
  if type(e) ~= "table" or e.read ~= entryRead then return false end
  return true, e.dist
end

-- the picked quest: the arrow's quest, else the game's super-tracked quest, else the nearest
local Hidden -- (review 3) defined below, used by FocusID
local function FocusID(list)
  local t = ns.ArrowTarget and ns.ArrowTarget()
  -- (Questdon review 4) not a quest you hid from the list, unless you picked it yourself on the arrow
  if type(t) == "table" and t.questID and ns.InQuestLog(t.questID) and not (Hidden()[t.questID] and t.next) then return t.questID end
  local id = C_SuperTrack and ns.Num(ns.Value(C_SuperTrack.GetSuperTrackedQuestID))
  if id and id > 0 and ns.InQuestLog(id) then return id end
  local best
  -- (Questdon review 3) not a quest you hid from the list, grey ones only when nothing else is near
  for _, e in ipairs(list) do
    if e.dist and not Hidden()[e.questID] and not e.grey and (not best or e.dist < best.dist) then best = e end
  end
  if not best then
    for _, e in ipairs(list) do
      if e.dist and not Hidden()[e.questID] and (not best or e.dist < best.dist) then best = e end
    end
  end
  -- (22.11.2026, Ruckler, second DonMonitor report) two quests about as far away took turns as the nearest while
  -- moving, and every turn drew the whole list anew (the card's quest is part of what it shows): the nearest of the
  -- last pass stays until another one is FOCUS_YARDS (or FOCUS_FRAC of the distance) nearer
  -- riding (TK.Riding) it stays ORDER_FAST seconds at least: in a zone full of quests another one was the nearest every
  -- few seconds
  local was = TK.nearFocus
  if best and was and was ~= best and was.dist and was.grey == best.grey and not Hidden()[was.questID] then
    local tol = best.dist * TK.FOCUS_FRAC
    if tol < TK.FOCUS_YARDS then tol = TK.FOCUS_YARDS end
    if was.dist <= best.dist + tol or TK.Riding(TK.nearAt) then
      for _, e in ipairs(list) do if e == was then best = was break end end
    end
  end
  if best ~= was then TK.nearAt = ns.Num(ns.Value(GetTime)) or 0 end
  TK.nearFocus = best
  if best then return best.questID end
  for _, e in ipairs(list) do if not Hidden()[e.questID] then return e.questID end end
  return list[1] and list[1].questID
end
TK.FOCUS_YARDS, TK.FOCUS_FRAC = 20, 0.15
-- riding (the list's last pass measured more than FAST_YPS yards a second, not longer than 3 s ago) and since less
-- than ORDER_FAST seconds after "since"? (Arrow.lua asks too, for its "next" quest)
function TK.Riding(since)
  if not (TK.fast and TK.at) then return false end
  local now = ns.Num(ns.Value(GetTime)) or 0
  if now < TK.at or now - TK.at > 3 then return false end
  return since ~= nil and now >= since and now - since < TK.ORDER_FAST
end
TK.Focus = FocusID -- (tests)
ns.TrackerFocusID = function() return FocusID(Entries()) end -- (tests)

local function Pick(id)
  if not id then return end
  if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, id) end
  if ns.ClearArrow then ns.ClearArrow() end
  if ns.ArrowPickedByHand then ns.ArrowPickedByHand() end -- (07.11.2026) your pick beats a guide's step
  if ns.UpdateArrowTarget then ns.UpdateArrowTarget() end
  lastSig = nil
  if ns.QueueRefresh then ns.QueueRefresh("tracker") end
end
ns.TrackerPick = Pick

local function Yards(d)
  if not d then return "" end
  return L["%d yards"]:format(math.floor(d + 0.5))
end

---------------------------------------------------------------------------
-- The card on top: title, objectives with blocks, turn-in, compass
---------------------------------------------------------------------------
local function Font(parent, size, color, justify)
  local fs = ns.Look and ns.Look.Font and ns.Look.Font(parent, "GameFontHighlightSmall", color) or parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  if size and fs.SetFont then pcall(function() local p = fs:GetFont() if p then fs:SetFont(p, size, "") end end) end
  if justify then fs:SetJustifyH(justify) end
  if fs.SetWordWrap then fs:SetWordWrap(false) end
  return fs
end
local function Color(fs, c, a)
  if type(c) == "table" and fs and fs.SetTextColor then fs:SetTextColor(c[1], c[2], c[3], a or 1) end
end

local function Tex(parent, layer, color, alpha)
  local t = parent:CreateTexture(nil, layer)
  t:SetTexture("Interface\\Buttons\\WHITE8x8")
  if type(color) == "table" then t:SetVertexColor(color[1], color[2], color[3], alpha or color[4] or 1) end
  return t
end

-- (02.11.2026) the Don colours (Kit.C), the book's as a fallback
local GOLD, GOLD_L, CREAM, HINT = K.txGold or B.gold or { 0.86, 0.71, 0.42 }, K.goldBright or B.goldLight or { 0.97, 0.87, 0.60 },
  K.hero or B.textPrimary or { 0.96, 0.92, 0.84 }, K.muted or B.textHint or { 0.58, 0.57, 0.66 }
local SECOND = K.body or B.textSecondary or { 0.80, 0.76, 0.68 }
local GREEN = K.green or { 0.40, 0.85, 0.45 }
local YELLOW = K.yellow or { 1, 0.84, 0.31 }
local CARD = K.card or { 0.09, 0.12, 0.17 }

-- the colour of a quest's level: Blizzard's quest difficulty colours (Kit.QuestDifficulty), as in the quest book
-- (23.11.2026) questID given: the colour the game gives that quest, like Blizzard's quest list (ns.QuestContentKey)
local function LevelRGB(level, questID)
  if not (Kit and tonumber(level)) then return HINT end
  local st = Kit.STATUS[questID and ns.QuestContentKey and ns.QuestContentKey(questID) or Kit.QuestDifficulty(level)]
  return st and st.fg or HINT
end
ns.TrackerLevelRGB = LevelRGB

-- (12.11.2026, Daniel after a player's "looks a bit too modern ... made to be used with ElvUI": "als option, dass sie sich
-- mehr wie blizzards eigene anfuehlt, also direkt in das spiel ui passt") the game look (db.trackerGame, options "Look of
-- the quest list"): no window, the head "Quests" in the game's gold, a quest as "[level] title" in gold with its
-- objectives as "- text" lines below (done ones grey), the game's shadow instead of an outline. What the list can do
-- stays: nearest first with the yards, the turn-in's name, timers, the compass, the tabs, the XP line.
local GAME_GOLD, GAME_OPEN, GAME_DONE, GAME_PICK = { 1, 0.82, 0 }, { 0.8, 0.8, 0.8 }, { 0.5, 0.5, 0.5 }, { 1, 0.95, 0.72 }
local function Game() local db = DB() return db.trackerGame == true and db.trackerPlain == true end
ns.TrackerGameLook = Game
local GameTitle -- "[level] title" with the quest's map colour as a dot in front (set below ColorDot)
local function ObjText(o) return Game() and ("- " .. (o.text or "")) or o.text end
local function ObjColor(o)
  if Game() then return o.done and GAME_DONE or GAME_OPEN end
  return o.done and "good" or (B.textSecondary or "textSecondary")
end

-- (13.11.2026, Daniel: "ich will in der questliste mit shift linksklick in die blizzard questliste kommen mit shift
-- rechtsklick ins questbuch. zum nachlesen ist irgendwie blizzards questlog schöner") the game's own quest log, opened
-- at a quest. False when this client has no quest log we know.
function ns.OpenGameQuestLog(questID)
  -- (Daniel's pictures 13.11.: Forever has the quest log in the world map, with a page per quest) that page first
  local open = rawget(_G, "QuestMapFrame_OpenToQuestDetails")
  if type(open) == "function" then
    local ok = pcall(open, questID)
    if ok then return true end
  end
  -- the classic quest log window
  local f = rawget(_G, "QuestLogFrame")
  if type(f) ~= "table" then return false end
  local idx = ns.Num(ns.Value(C_QuestLog and C_QuestLog.GetLogIndexForQuestID, questID))
  if not (idx and idx > 0) then idx = ns.Num(ns.Value(rawget(_G, "GetQuestLogIndexByID"), questID)) end
  local show = rawget(_G, "ShowUIPanel")
  if not (f.IsVisible and f:IsVisible()) then
    if type(show) == "function" then pcall(show, f) elseif f.Show then pcall(f.Show, f) end
  end
  if idx and idx > 0 then
    local sel, upd = rawget(_G, "QuestLog_SetSelection"), rawget(_G, "QuestLog_Update")
    if type(sel) == "function" then pcall(sel, idx)
    elseif type(rawget(_G, "SelectQuestLogEntry")) == "function" then pcall(rawget(_G, "SelectQuestLogEntry"), idx) end
    if type(upd) == "function" then pcall(upd) end
  end
  return true
end
-- a click with Shift on a quest of the list: left the game's quest log, right the quest book. True when it was one.
local function ShiftClick(questID, button)
  if not (questID and IsShiftKeyDown and IsShiftKeyDown()) then return false end
  -- (25.11.2026, Daniel) left with an open chat line: the quest's link into the chat instead
  if button ~= "RightButton" and ns.QuestToChat and ns.QuestToChat(questID) then return true end
  if button == "RightButton" or not ns.OpenGameQuestLog(questID) then ns.QuestBookOpenQuest(questID) end
  return true
end

ns.TrackerShiftClick = ShiftClick -- (Build is at Lua's limit of 60 upvalues)

local function CreateCard()
  local f = CreateFrame("Button", nil, UIParent)
  f:SetSize(280, 80)
  -- (02.11.2026) the Don card: card navy, a 3 px bright gold mark on the left, a muted gold line below; edge[1..4] stay
  -- (the plain switch hides fill and frame lines, the mark and the line below stay: variant A)
  f.bg = Tex(f, "BACKGROUND", CARD, 0.92)
  f.bg:SetAllPoints()
  f.edge = {}
  for i = 1, 4 do f.edge[i] = Tex(f, "BORDER", K.goldMuted or GOLD, 0.8) end
  f.edge[1]:SetPoint("TOPLEFT") f.edge[1]:SetPoint("TOPRIGHT") f.edge[1]:SetHeight(1)
  f.edge[2]:SetPoint("BOTTOMLEFT") f.edge[2]:SetPoint("BOTTOMRIGHT") f.edge[2]:SetHeight(1)
  f.edge[3]:SetPoint("TOPLEFT") f.edge[3]:SetPoint("BOTTOMLEFT") f.edge[3]:SetWidth(1)
  f.edge[4]:SetPoint("TOPRIGHT") f.edge[4]:SetPoint("BOTTOMRIGHT") f.edge[4]:SetWidth(1)
  f.mark = Tex(f, "ARTWORK", GOLD_L, 1)
  f.mark:SetPoint("TOPLEFT") f.mark:SetPoint("BOTTOMLEFT") f.mark:SetWidth(3)
  f.under = Tex(f, "ARTWORK", K.goldMuted or GOLD, 1)
  f.under:SetPoint("BOTTOMLEFT") f.under:SetPoint("BOTTOMRIGHT") f.under:SetHeight(1)
  f.compass = ns.NewCompass(f, COMPASS)
  f.compass:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
  f.dist = Font(f, 12, GOLD_L, "CENTER")
  f.dist:SetPoint("TOP", f.compass, "BOTTOM", 0, -1)
  f.dist:SetWidth(COMPASS + 18)
  -- (Daniel 12.10.: "In the obj..." cut off) two lines under the compass
  if f.dist.SetWordWrap then f.dist:SetWordWrap(true) end
  if f.dist.SetMaxLines then f.dist:SetMaxLines(2) end
  f.label = Font(f, 10, GOLD, "LEFT")
  f.label:SetPoint("TOPLEFT", f, "TOPLEFT", 11, -6)
  f.title = Font(f, 13, CREAM, "LEFT")
  f.title:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -2)
  f.lines, f.pips = {}, {}
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f:SetScript("OnClick", function(self, button)
    -- (Questdon review 3) right-click: the same menu as the rows (abandon, hide), the card's quest has no row
    if ShiftClick(self.questID, button) then return end
    if button == "RightButton" and self.questID and ns.TrackerQuestMenu then
      for _, e in ipairs(ns.TrackerEntries()) do if e.questID == self.questID then ns.TrackerQuestMenu(e) return end end
      return
    end
    -- (13.11.2026, Daniel: a waypoint of /way stood under the main quest; "klicke ich aber auf die hauptquest dann
    -- bleibt es") a left click is the same pick as on a row: the arrow leaves a clicked target for this quest
    if button ~= "RightButton" and self.questID and ns.TrackerPick then ns.TrackerPick(self.questID) end
  end)
  f:SetScript("OnEnter", function(self)
    if not self.questID then return end
    local lines = { { L["Distance"], f.dist:GetText() or "" } }
    local hint = ns.QuestHint and ns.QuestHint(self.questID)
    if hint then lines[#lines + 1] = "|cffdcc17f" .. L["Hint"] .. ":|r " .. hint end
    Style.Tooltip(self, ns.QuestTitle(self.questID), lines,
      L["Shift-click: the game's quest log. Shift-right-click: the quest book."] .. " " .. L["Right-click: abandon or hide."])
  end)
  f:SetScript("OnLeave", function(self) Style.HideTooltip(self) end)
  -- the compass follows the arrow 20 times a second
  local elapsed = 0
  f:SetScript("OnUpdate", function(self, dt)
    elapsed = elapsed + (tonumber(dt) or 0)
    if elapsed < 0.05 then return end
    elapsed = 0
    ns.SafeCall("trackerCompass", ns.TrackerCompassTick)
  end)
  -- (Questdon review 1) hidden until the list places it: with the list off it ran 20 times a second
  f:Hide()
  return f
end

local function Line(i)
  local fs = card.lines[i]
  if not fs then fs = Font(card, 11, SECOND, "LEFT") card.lines[i] = fs end
  fs:Show()
  return fs
end
local npip = 0
local function Pip()
  npip = npip + 1
  local i = npip
  local t = card.pips[i]
  if not t then t = Tex(card, "ARTWORK", GOLD, 1) card.pips[i] = t end
  t:Show()
  return t
end

function ns.TrackerCompassTick()
  if not card then return end
  local st = ns.ArrowState and ns.ArrowState() or {}
  local facing = ns.Num(ns.Value(GetPlayerFacing))
  local arrived = st.seal and true or false
  card.compass:Arrived(arrived)
  if st.needle and st.angle and facing then
    -- (Daniel 12.10.) towards the quest target itself (the way around: the dots on the minimap); else the
    -- arrow's angle, which is -(bearing + facing)
    local bearing = type(st.bearing) == "number" and st.bearing or (-st.angle - facing)
    card.compass:Point(bearing, facing, st.nearness)
  else
    card.compass:Point(nil, facing)
  end
  local text = st.distText or ""
  -- "240 yards, the way around": the distance on the card, the rest as a hint below the title
  -- (review 3: from the arrow's own parts, not parsed from the translated text)
  local short, way = st.distShort, st.distWay
  if not short then short, way = ns.SplitDistance(text) end
  card.dist:SetText(st.t and (short or text) or "")
  if st.distColor and st.distColor ~= "textSecondary" and ns.Look and ns.Look.SetColor then
    ns.Look.SetColor(card.dist, st.distColor)
  else
    Color(card.dist, GOLD_L)
  end
  way = st.t and way or nil
  -- (review 3) the arrow leads to something that is not the card's quest (your corpse, a spot you clicked): say what
  -- (Questdon review 5) also a clicked '!' or dot of another quest: the card names where its needle points
  if st.t and st.t.questID ~= card.questID and type(st.t.label) == "string" and st.t.label ~= "" then
    way = way and (st.t.label .. ", " .. way) or st.t.label
  end
  if card.way then card.way:SetText(way or "") end
end

-- Lays the card out for one quest and returns its height.
local soonest -- (review 2) the timed quest with the least time left in the list (Build)
-- (Questdon review 1/2) a timed quest's time left, coloured (red in the last minute); nil without a timer
local function Clock(e)
  local left = not e.failed and not e.complete and ns.QuestTimeLeft(e.questID)
  if not left then return nil end
  return Style.Colorize(("%d:%02d"):format(math.floor(left / 60), left % 60), left < 60 and "critical" or "warning")
end

local function FillCard(e, width)
  card.questID = e and e.questID
  for _, fs in ipairs(card.lines) do fs:Hide() end
  for _, t in ipairs(card.pips) do t:Hide() end
  npip = 0
  -- (1.3.7, Daniel 13.10.: "switch the option off and the compass in the list should be gone") the compass only
  -- with "Compass in the quest list"
  local withCompass = DB().trackerCompass ~= false
  if withCompass then card.compass:Show() card.dist:Show() else card.compass:Hide() card.dist:Hide() end
  local textW = withCompass and (width - COMPASS - 24) or (width - 16)
  card:SetWidth(width)
  -- (12.11.2026) the game look: the title on top ("[level] title"), the status line below it only when there is one
  local game = Game()
  -- (12.11.2026, Daniel to the picture of the card: "oben dürfte es auch eingerückt sein") the game look: the lines
  -- below the title indented like the rows of the list
  local ind = game and 12 or 0
  card.label:ClearAllPoints()
  card.title:ClearAllPoints()
  if game then
    card.title:SetPoint("TOPLEFT", card, "TOPLEFT", 11, -6)
    card.label:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", ind, -2)
  else
    card.label:SetPoint("TOPLEFT", card, "TOPLEFT", 11, -6)
    card.title:SetPoint("TOPLEFT", card.label, "BOTTOMLEFT", 0, -2)
  end
  Color(card.title, game and GAME_PICK or CREAM)
  -- (13.11.2026, Daniel: "oben die hauptquest könnte man auch vielleicht so groß, wie die anderen machen? und dann nur
  -- mit einem balken senkrecht davor markieren") the game look: the picked quest's title as big as its lines and the
  -- other quests (11), the gold bar on the card's left marks it (ApplyTrackerChrome)
  -- (13.11.2026, Daniel: "Beides nachziehen") the Don look too
  local tsize = 11
  if card._titleSize ~= tsize then
    card._titleSize = tsize
    if card.title.SetFont then pcall(function() local p = card.title:GetFont() if p then card.title:SetFont(p, tsize, "") end end) end
  end
  if not e then
    card.label:SetText(L["Quest log empty"])
    card.title:SetText("")
    return COMPASS + 38
  end
  -- (Questdon review 1) a timed quest: its time left behind; (review 2) a failed one says so
  local clock = Clock(e)
  -- (review 2) another quest's timer runs: its time and name behind (the rows that show it may be collapsed)
  local other = soonest and soonest ~= e and Clock(soonest)
  card.label:SetWidth(textW - ind)
  local status
  if game then
    status = (e.failed and Style.Colorize(L["Failed"], "critical") or "") .. (clock and ((e.failed and "  " or "") .. clock) or "")
      .. (other and ("  " .. other .. " " .. (soonest.title or "")) or "")
    card.label:SetText(status)
  else
    card.label:SetText((ns.QuestLevelTag(e.questID) or "") .. (e.failed and Style.Colorize(L["Failed"], "critical")
      or e.complete and L["Ready to turn in"] or L["Picked"]) .. (clock and ("  " .. clock) or "")
      .. (other and ("  " .. other .. " " .. (soonest.title or "")) or ""))
  end
  if Style.FitText then Style.FitText(card.label, textW - ind) end
  card.title:SetWidth(textW)
  card.title:SetText(game and GameTitle(e) or (e.title or ""))
  if Style.FitText then Style.FitText(card.title, textW) end
  local y = game and (6 + 14 + 4 + (status ~= "" and 14 or 0)) or (6 + 12 + 2 + 14 + 4)
  local n = 0
  local shown = 0
  for _, o in ipairs(e.objs) do
    if shown >= MAX_OBJ then break end
    shown = shown + 1
    n = n + 1
    local fs = Line(n)
    fs:SetWidth(textW - ind)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", card, "TOPLEFT", 11 + ind, -y)
    fs:SetText(ObjText(o))
    Color(fs, game and (o.done and GAME_DONE or GAME_OPEN) or (o.done and GREEN or SECOND))
    if Style.FitText then Style.FitText(fs, textW - ind) end
    y = y + 14
    -- blocks for small counts (the game's x/y), a thin bar for big ones; (12.11.2026) none in the game look
    if o.need and o.need > 1 and not o.done and not game then
      local have = math.max(0, math.min(o.need, o.have or 0))
      if o.need <= 12 then
        local gap = 2
        local w = (textW - gap * (o.need - 1)) / o.need
        for k = 1, o.need do
          local t = Pip()
          t:ClearAllPoints()
          t:SetPoint("TOPLEFT", card, "TOPLEFT", 11 + (k - 1) * (w + gap), -y)
          t:SetSize(math.max(1, w), 4)
          if k <= have then t:SetVertexColor(YELLOW[1], YELLOW[2], YELLOW[3], 1) else t:SetVertexColor(1, 1, 1, 0.10) end
        end
      else
        local back = Pip()
        back:ClearAllPoints() back:SetPoint("TOPLEFT", card, "TOPLEFT", 11, -y) back:SetSize(textW, 4)
        back:SetVertexColor(1, 1, 1, 0.10)
        if have > 0 then
          local fill = Pip()
          fill:ClearAllPoints() fill:SetPoint("TOPLEFT", card, "TOPLEFT", 11, -y) fill:SetSize(math.max(1, textW * have / o.need), 4)
          fill:SetVertexColor(YELLOW[1], YELLOW[2], YELLOW[3], 1)
        end
      end
      y = y + 8
    end
  end
  if e.complete or #e.objs == 0 then
    local who = TurnInName(e.questID)
    if who then
      n = n + 1
      local fs = Line(n)
      fs:SetWidth(textW - ind)
      fs:ClearAllPoints()
      fs:SetPoint("TOPLEFT", card, "TOPLEFT", 11 + ind, -y)
      fs:SetText(L["Turn in: %s"]:format(who))
      Color(fs, e.complete and GREEN or HINT)
      y = y + 14
    end
  end
  -- (12.11.2026, Daniel: "Partyabgleich in Klassenfarben der Spieler und nur den Vornamen, das muss dann kurz gehalten
  -- werden") the group members with this quest in one line: "Mae 5/8  Tova done"
  local group = ns.PartyQuestLine and ns.PartyQuestLine(e.questID)
  if group then
    n = n + 1
    local fs = Line(n)
    fs:SetWidth(textW - ind)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", card, "TOPLEFT", 11 + ind, -y)
    fs:SetText(group)
    Color(fs, game and GAME_OPEN or SECOND)
    if Style.FitText then Style.FitText(fs, textW - ind) end
    y = y + 14
  end
  -- the way around / first to the way in (from the arrow)
  if not card.way then card.way = Font(card, 10, GOLD, "LEFT") end
  card.way:SetWidth(textW - ind)
  card.way:ClearAllPoints()
  card.way:SetPoint("TOPLEFT", card, "TOPLEFT", 11 + ind, -y)
  y = y + 13
  return math.max(y + 4, withCompass and (COMPASS + 38) or 0)
end

---------------------------------------------------------------------------
-- The whole quest to read (also for Leveldon: QuestdonAPI.ShowQuestText)
---------------------------------------------------------------------------
-- (1.3.6) the game's texts are saved when a quest giver shows them (QUEST_DETAIL, QUEST_PROGRESS,
-- QUEST_COMPLETE): readable later, also for quests not in the log
local function SaveText(field, fn)
  local id = ns.Num(ns.Value(GetQuestID))
  if not id or id == 0 then return end
  local text = ns.Value(fn)
  if type(text) ~= "string" or text == "" then return end
  local db = DB()
  db.questTexts = db.questTexts or {}
  local t = db.questTexts[id] or {}
  t[field] = text
  db.questTexts[id] = t
end
ns.On("QUEST_DETAIL", function()
  SaveText("d", GetQuestText)
  SaveText("o", GetObjectiveText)
end)
ns.On("QUEST_PROGRESS", function() SaveText("p", GetProgressText) end)
ns.On("QUEST_COMPLETE", function() SaveText("c", GetRewardText) end)

-- the description and objective text of a quest in the log, from the game
local function LogText(id)
  if not (C_QuestLog and ns.InQuestLog(id)) then return nil end
  local old = C_QuestLog.GetSelectedQuest and ns.Num(ns.Value(C_QuestLog.GetSelectedQuest))
  if C_QuestLog.SetSelectedQuest then pcall(C_QuestLog.SetSelectedQuest, id) end
  local ok, desc, obj = pcall(GetQuestLogQuestText)
  if old and C_QuestLog.SetSelectedQuest then pcall(C_QuestLog.SetSelectedQuest, old) end
  if not ok then return nil end
  desc = type(desc) == "string" and ns.Usable(desc) and desc ~= "" and desc or nil
  obj = type(obj) == "string" and ns.Usable(obj) and obj ~= "" and obj or nil
  if not (desc or obj) then return nil end
  return { d = desc, o = obj }
end

local reader
-- (Daniel 12.10.: "very small writing") the reader at 120 % like the list unless you changed it (Ctrl + wheel)
local function ReaderGet(key)
  local t = DB().readerPanel
  local v = type(t) == "table" and t[key] or nil
  if v == nil and key == "scale" then return (ns.defaults and ns.defaults.trackerScale) or 1 end -- (12.11.2026) the list's default, 100 %
  return v
end
local function ReaderSet(key, v) local db = DB() if type(db.readerPanel) ~= "table" then db.readerPanel = {} end db.readerPanel[key] = v end

-- (30.10.2026, Daniel's picture: German client, progress and completion text in English) Forever sends some quest
-- texts untranslated. Words that only English has; two of them make a text English.
local ENGLISH = { ["the"] = true, ["you"] = true, ["and"] = true, ["your"] = true, ["have"] = true, ["what"] = true,
  ["with"] = true, ["that"] = true, ["this"] = true, ["let"] = true, ["his"] = true, ["are"] = true, ["would"] = true,
  ["there"] = true, ["from"] = true, ["i'm"] = true, ["can't"] = true, ["don't"] = true, ["it's"] = true }
function ns.LooksEnglish(text)
  if type(text) ~= "string" then return false end
  local hits, seen = 0, {}
  for w in text:lower():gmatch("[%a']+") do
    if ENGLISH[w] and not seen[w] then
      seen[w], hits = true, hits + 1
      if hits >= 2 then return true end
    end
  end
  return false
end
-- a text the game gave in English in a client of another language: left out
local function InGameLanguage(text)
  if not text then return nil end
  local loc = ns.Value(GetLocale)
  if loc ~= "enUS" and loc ~= "enGB" and ns.LooksEnglish(text) then return nil end
  return text
end

function ns.QuestTextParts(id)
  local game = LogText(id)
  local saved = DB().questTexts and DB().questTexts[id] or nil
  local data = ns.QuestText and ns.QuestText(id) or nil
  return {
    description = (game and game.d) or (saved and saved.d) or nil,
    objective = (game and game.o) or (saved and saved.o) or (data and data.o) or nil,
    progress = InGameLanguage(saved and saved.p or nil),
    completion = InGameLanguage(saved and saved.c or nil),
  }
end

function ns.ShowQuestText(id)
  id = ns.Num(id)
  if not id then return end
  -- (Daniel 12.10.: "pressing it again should close the window") the same quest again: the reader closes
  if reader and reader._questID == id and reader:IsShown() then
    reader._questID = nil
    reader:FadeOut()
    return reader
  end
  if not reader then
    reader = Style.Panel("QuestdonQuestText", UIParent, {
      look = "book", media = MEDIA,
      title = Style.Wordmark("Quest", "don"), width = 400, close = true,
      get = ReaderGet, set = ReaderSet,
      defaultPoint = { "CENTER", "CENTER", 0, 60 },
      onClose = function(p) p._questID = nil p:FadeOut() end,
    })
    if reader._header and reader._header.EnableMouseWheel then
      reader._header:EnableMouseWheel(true)
      reader._header:SetScript("OnMouseWheel", function(_, delta)
        if IsControlKeyDown and IsControlKeyDown() then reader:SetPanelScale((reader._scale or 1) + (delta > 0 and 0.05 or -0.05)) end
      end)
    end
  end
  reader:ClearRows()
  local parts = ns.QuestTextParts(id)
  -- (20.10.) the quest's map colour as a dot in front of the title
  local dot = ""
  if ns.QuestColor then
    local r, g, b = ns.QuestColor(id)
    dot = ("|cff%02x%02x%02x\226\128\162|r "):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
  end
  Style.Header(reader, dot .. (ns.QuestLevelTag(id) or "") .. (ns.QuestTitle(id) or ""))
  local any = false
  if parts.description then
    Style.Row(reader):SetText(parts.description, B.textPrimary or "textPrimary")
    any = true
  end
  if parts.objective then
    Style.Header(reader, L["To do"]):SetGapBefore(6)
    Style.Row(reader):SetText(parts.objective, B.textPrimary or "textPrimary")
    any = true
  end
  local hintText = ns.QuestHint and ns.QuestHint(id)
  if hintText then
    Style.Header(reader, L["Hint"]):SetGapBefore(6)
    Style.Row(reader):SetText(hintText, B.textPrimary or "textPrimary")
    any = true
  end
  local objs = ns.InQuestLog(id) and FillObjectives({}, id) or {}
  for _, o in ipairs(objs) do
    Style.Row(reader):SetText("- " .. o.text, o.done and "good" or (B.textSecondary or "textSecondary")):SetIndent(8)
  end
  if parts.progress then
    Style.Header(reader, L["Progress"]):SetGapBefore(6)
    Style.Row(reader):SetText(parts.progress, B.textSecondary or "textSecondary")
  end
  if parts.completion then
    Style.Header(reader, L["Completion"]):SetGapBefore(6)
    Style.Row(reader):SetText(parts.completion, B.textSecondary or "textSecondary")
  end
  local rewards = ns.QuestRewardLines and ns.QuestRewardLines(id) or {}
  if #rewards > 0 then
    Style.Header(reader, L["Rewards"]):SetGapBefore(6)
    for _, r in ipairs(rewards) do Style.Row(reader):SetText(r, B.textPrimary or "textPrimary") end
  end
  if not any then
    Style.Row(reader):SetText(L["The game shows the whole text at the quest giver. Questdon keeps it from then on."], B.textHint or "textHint"):SetGapBefore(6)
  end
  reader._questID = id
  reader:Relayout()
  reader:FadeIn()
  return reader
end
ns.QuestTextFrame = function() return reader end -- (tests)

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local KEYS = { pos = "trackerPos", collapsed = "trackerCollapsed", scale = "trackerScale", alpha = "trackerAlpha",
  combatFade = "trackerCombatFade", shown = "trackerShown", locked = "trackerLocked" }
local function Get(key) local k = KEYS[key] return k and DB()[k] end
local function Set(key, value)
  local k = KEYS[key]
  if k and ns.db then ns.db[k] = value end
  -- (07.11.2026) moved or scaled: the room to the screen's edge is measured again
  if (key == "pos" or key == "scale") and screenCap then screenCap = nil lastSig = nil ns.QueueRefresh("tracker") end
end

-- (02.11.2026, Daniel: "eindeutige symbole für questbuch und questanzeigen") two plain symbols of the game, in both
-- clients, in the gold of the other head buttons: a scroll for the quest's whole text, a book for the quest book
Style.ICONS.qdRead = { atlas = {}, file = "Interface\\GossipFrame\\PetitionGossipIcon" }
-- (29.10., Daniel: the quest book button showed an X) defined in Panel.lua until round 7; without it the kit falls
-- back to the close icon
Style.ICONS.qdZoneList = { atlas = {}, file = "Interface\\GossipFrame\\TrainerGossipIcon" }

local function Mode() return ns.db.trackerMode == "zones" and "zones" or "near" end

-- (1.3.7, Daniel 13.10.: "right-click: a small menu with abandon quest, hide quest and show hidden quests")
-- Hidden quests are kept per character (QuestdonCharDB.hiddenQuests) and listed folded at the bottom.
function Hidden()
  local c = ns.charDB
  if type(c) ~= "table" then return {} end
  if type(c.hiddenQuests) ~= "table" then c.hiddenQuests = {} end
  return c.hiddenQuests
end
ns.TrackerHidden = Hidden -- (tests)
-- (13.11.2026, Daniel: "ich möchte auch das jede eigene quest einklappbar ist. am besten links neben den quests")
-- quests whose lines (objectives, turn-in) are folded away, per character (QuestdonCharDB.foldedQuests)
local function FoldedQuests()
  local c = ns.charDB
  if type(c) ~= "table" then return {} end
  if type(c.foldedQuests) ~= "table" then c.foldedQuests = {} end
  return c.foldedQuests
end
ns.TrackerFoldedQuests = FoldedQuests -- (tests)
-- (13.11.2026, Daniel: "by zone sollte immer zuerst die zone öffnen, in der man drin ist ansonsten die nächstgelegene")
-- the zone the tab "By zone" puts first and opens; shut: the player folded it himself (until the zone changes).
-- (13.11.2026, Daniel: "und by zone sollte alle zonen geschlossen öffnen, man scrollt da sonst jahre wenn alles offen
-- ist") every other zone is folded until you open it (QuestdonDB.trackerZoneOpen).
-- One table on ns: Build is at Lua's limit of 60 upvalues.
ns.TrackerFold = { IND = 20, shut = nil }
-- (12.11.2026) a grey or finished quest close by is listed in "Nearby" like the others: within 300 yards.
-- (13.11.2026, Daniel in Duskwood, a grey Duskwood quest 957 yards away and his finished ones folded away while "Nearby"
-- listed quests of other zones: "so würde ich denken, ich habe nicht mehr offen in duskwood", "dabei muss ich x quest
-- abgeben, die fertig sind", "und alles in der nähe") also every one of the zone you are in, and within 1000 yards
function ns.TrackerClose(e, zone)
  if e.dist and e.dist <= 1000 then return true end
  return zone ~= nil and e.zone == zone
end
-- (Questdon review 4) a hidden quest that leaves the log is shown again when you take it once more
ns.On("QUEST_REMOVED", function(_, questID) local id = ns.Num(questID) if id then Hidden()[id] = nil end end)
ns.On("QUEST_TURNED_IN", function(_, questID) local id = ns.Num(questID) if id then Hidden()[id] = nil end end)
local qmenu, qcatcher, armed
local function HideQuestMenu()
  armed = nil
  if qmenu then qmenu:Hide() end
  if qcatcher then qcatcher:Hide() end
end
-- what a menu entry does; "abandon" asks once (the entry turns red), the second click abandons
local function QuestMenuAction(e, what)
  if what == "abandon" then
    if armed ~= e.questID then armed = e.questID return false end
    HideQuestMenu()
    if ns.AbandonQuest then ns.AbandonQuest(e.questID) end
    return true
  elseif what == "hide" then
    Hidden()[e.questID] = not Hidden()[e.questID] or nil
    -- (Questdon review 4) hiding the picked quest: the game's track and a clicked arrow target go with it, so the
    -- list picks another quest (it stayed on the card before)
    if Hidden()[e.questID] then
      local st = C_SuperTrack and ns.Num(ns.Value(C_SuperTrack.GetSuperTrackedQuestID))
      if st == e.questID and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, 0) end
      local t = ns.ArrowTarget and ns.ArrowTarget()
      if type(t) == "table" and t.questID == e.questID and ns.ClearArrow then ns.ClearArrow() end
    end
  elseif what == "showhidden" then
    ns.db.trackerHiddenOpen = not ns.db.trackerHiddenOpen or nil
  end
  HideQuestMenu()
  ns.UpdateTracker(true)
  return true
end
ns.TrackerQuestMenuAction = QuestMenuAction -- (tests)
local function HiddenCount()
  local n = 0
  for id in pairs(Hidden()) do if ns.InQuestLog(id) then n = n + 1 else Hidden()[id] = nil end end
  return n
end
local function MenuRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(22)
  r.hover = r:CreateTexture(nil, "BACKGROUND")
  r.hover:SetAllPoints(r)
  r.hover:SetColorTexture(1, 1, 1, 0.07)
  r.hover:Hide()
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  r.text:SetPoint("LEFT", r, "LEFT", 8, 0)
  r.text:SetPoint("RIGHT", r, "RIGHT", -4, 0)
  r.text:SetJustifyH("LEFT")
  r:SetScript("OnEnter", function(self) self.hover:Show() end)
  r:SetScript("OnLeave", function(self) self.hover:Hide() end)
  return r
end
local function ShowQuestMenu(e)
  if not qmenu then
    qcatcher = CreateFrame("Button", nil, UIParent)
    qcatcher:SetAllPoints(UIParent)
    qcatcher:SetFrameStrata("DIALOG")
    qcatcher:RegisterForClicks("AnyUp")
    qcatcher:SetScript("OnClick", HideQuestMenu)
    qmenu = CreateFrame("Frame", "QuestdonQuestMenu", UIParent)
    qmenu:SetFrameStrata("DIALOG")
    local lvl = ns.Num(qcatcher.GetFrameLevel and qcatcher:GetFrameLevel())
    if lvl and qmenu.SetFrameLevel then qmenu:SetFrameLevel(lvl + 10) end
    qmenu:SetWidth(220)
    qmenu:EnableMouse(true)
    qmenu:SetClampedToScreen(true)
    local bg = qmenu:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(qmenu)
    bg:SetColorTexture(0.10, 0.11, 0.22, 0.97)
    qmenu.title = qmenu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    qmenu.title:SetPoint("TOPLEFT", qmenu, "TOPLEFT", 10, -8)
    qmenu.title:SetPoint("RIGHT", qmenu, "RIGHT", -10, 0)
    qmenu.title:SetJustifyH("LEFT")
    qmenu.rows = { MenuRow(qmenu), MenuRow(qmenu), MenuRow(qmenu) }
    for k, r in ipairs(qmenu.rows) do
      r:SetPoint("TOPLEFT", qmenu, "TOPLEFT", 4, -8 - 20 - (k - 1) * 22)
      r:SetPoint("TOPRIGHT", qmenu, "TOPRIGHT", -4, -8 - 20 - (k - 1) * 22)
    end
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "QuestdonQuestMenu") end
    qmenu:SetScript("OnHide", function() armed = nil if qcatcher then qcatcher:Hide() end end)
  end
  armed = nil
  qmenu.title:SetText(e.title or tostring(e.questID))
  local hid = Hidden()[e.questID]
  local n = HiddenCount()
  local items = {
    { "abandon", L["Abandon quest"] },
    { "hide", hid and L["Show this quest again"] or L["Hide quest"] },
  }
  if n > 0 then items[#items + 1] = { "showhidden", ns.db.trackerHiddenOpen and L["Fold hidden quests"] or L["Show hidden quests (%d)"]:format(n) } end
  for k, r in ipairs(qmenu.rows) do
    local it = items[k]
    if it then
      r.text:SetText(it[2])
      r.text:SetTextColor(1, 1, 1)
      r:SetScript("OnClick", function(self)
        if QuestMenuAction(e, it[1]) == false then
          self.text:SetText(L["Click again to abandon"])
          self.text:SetTextColor(1, 0.35, 0.3)
        end
      end)
      r:Show()
    else
      r:Hide()
    end
  end
  qmenu:SetHeight(8 + 20 + #items * 22 + 8)
  local x, y = 0, 0
  if GetCursorPosition then x, y = GetCursorPosition() end
  local sc = ns.Num(UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
  qmenu:ClearAllPoints()
  qmenu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (x or 0) / sc - 8, (y or 0) / sc + 8)
  qcatcher:Show()
  qmenu:Show()
end
ns.TrackerQuestMenu = ShowQuestMenu -- (tests)

local scrollMode, scrollMore = nil, 0 -- (20.10.) the mode the scroll belongs to, quests below the view
-- (09.12.2026, Daniel: "nicht direkt eine ganze Quest weiterspringt, sondern dann auch die Hälfte sieht ... als würde
-- man an einem Dokument scrollen") the quests lie in the panel's scroll zone (DonCore Style 20): all of them are built
-- (up to SCROLL_CAP), the view is as high as the first Limit() quests, the wheel moves it by SCROLL_STEP pixels without
-- a new build. The window keeps its height while it scrolls (08.12.2026, CurseForge: "jumping window sizes").
local SCROLL_CAP, SCROLL_STEP = 80, 24
-- (07.11.2026, Daniel: "liste so lang, dass ich unten keinen reiter mehr zum verschieben habe ... da müssen wir ein max
-- einbauen") the list never runs past the screen: when the window's bottom (with its size handle) would leave the
-- screen, fewer quests show (the rest under "+n more", the wheel scrolls). Not saved; it only ever shrinks while the
-- window stays put (dragging the handle down stops there, no flicker), moving or scaling the window measures again.
local SCREEN_MARGIN = 4
local function Limit()
  local lines = tonumber(ns.db.trackerLines)
  if screenCap and (not lines or screenCap < lines) then return screenCap end
  return lines
end
ns.TrackerScreenCap = function() return screenCap end -- (tests, /qd diag)
-- after the layout: past the screen's edge, fewer quests (estimated from the rows just laid out, then measured again)
local function CapToScreen(shown)
  -- the height just set (SetHeight) counts at once; GetBottom could still be the last frame's
  local top, h = ns.Num(ns.Value(panel.GetTop, panel)), ns.Num(ns.Value(panel.GetHeight, panel))
  local bottom = top and h and top - h
  if bottom and shown > 1 and not (panel.IsCollapsed and panel:IsCollapsed()) then
    local ps = ns.Num(ns.Value(panel.GetEffectiveScale, panel)) or 1
    local us = ns.Num(UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
    local screenTop = (ns.Num(ns.Value(UIParent.GetTop, UIParent)) or 768) * us / ps
    local over = math.max(SCREEN_MARGIN - bottom, top - screenTop)
    if over > 0 then
      local per = math.max(ROW, (top - bottom) / (shown + 2)) -- rough height of one quest with its lines
      screenCap = math.max(1, shown - math.max(1, math.ceil(over / per)))
      lastSig = nil
      ns.QueueRefresh("tracker")
    end
  end
end
-- (18.10., Daniel: "very tight between the quests") pixels above every quest row; (02.11.2026) 0: Don rows are 34 px with
-- a fine line below, the room is in the row now
local QUEST_GAP = 0
-- (20.10.) the quest's map colour as a dot in front of a name
local function ColorDot(questID)
  if not ns.QuestColor then return "" end
  local r, g, b = ns.QuestColor(questID)
  return ("|cff%02x%02x%02x\226\128\162|r "):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end
local COMPLETE_TEXT = { 0.62, 0.92, 0.62 }
-- (12.11.2026) the part in front: the dot and "[level]" in its colour
local function GameLead(e)
  local lv = e.level and e.level > 0 and e.level or nil
  local c = LevelRGB(lv, e.questID)
  return ColorDot(e.questID) .. ("|cff%02x%02x%02x[%s]|r"):format(math.floor((c[1] or 1) * 255 + 0.5), math.floor((c[2] or 1) * 255 + 0.5),
    math.floor((c[3] or 1) * 255 + 0.5), lv and tostring(lv) or "?")
end
GameTitle = function(e) return GameLead(e) .. " " .. (e.title or "") .. ns.GroupTag(e.questID) end
-- (02.11.2026) a Don row: title (with the group tag), the second line, its colour
local function QuestRowText(e)
  local title = (e.title or "") .. ns.GroupTag(e.questID)
  local sub, subColor
  if e.failed then sub, subColor = L["Failed"], "critical"
  elseif e.complete then
    local who = TurnInName(e.questID)
    sub, subColor = who and L["Turn in: %s"]:format(who) or L["Ready to turn in"], GREEN
  elseif e.open then sub, subColor = Short(e.open), HINT end
  -- (Questdon review 1) a timed quest: the time left in front (the game's tracker that shows it is hidden)
  local clock = Clock(e)
  if clock then sub = sub and (clock .. "  " .. sub) or clock end
  return title, e.complete and COMPLETE_TEXT or CREAM, sub, subColor
end
-- the quest's map colour (its pins on the maps) as the mark on the left, the level as a badge
local function MarkRGB(questID)
  if not ns.QuestColor then return nil end
  local r, g, b = ns.QuestColor(questID)
  return r and { r, g, b } or nil
end
local function DonRow(row, e)
  local title, tc, sub, sc = QuestRowText(e)
  -- (13.11.2026, Daniel: the Don look gets the fold button in "Nearby" too) a folded quest: its title only
  if ns.TrackerFoldedQuests and ns.TrackerFoldedQuests()[e.questID] then sub = nil end
  row:SetText(title, tc)
  row:SetSub(sub, sc)
  local lv = e.level and e.level > 0 and e.level or nil
  row:SetBadge("[" .. (lv and tostring(lv) or "?") .. "]", LevelRGB(lv, e.questID), true) -- (Daniel 02.11.2026) the level in its colour, no box, as on the card
  row:SetMark(MarkRGB(e.questID))
  return row
end
-- (23.10., Daniel's /qd mem 20.10.: the list made anew about every 10 s while questing, some 250 KB each time) a kill
-- (XP) or an objective counting up rebuilt every row, card and closure; now the rows that show progress are kept
-- here and only their texts are written again (UpdateProgress)
local progRows, progN = {}, 0 -- [1..progN] = { row = , e = , kind = "quest" | "obj" | "clock", i = objective }
-- (12.11.2026, Daniel: a button for each quest's usable item beside its row) the rows of the last build that can carry
-- an item button, top down: the card, the row of an item that starts a quest, the quest rows. ItemButton.lua owns the
-- buttons (protected: set by screen coordinates, never anchored to a row, only out of combat) and asks for the places.
local itemRows, itemRowN = {}, 0 -- [i] = { frame = a Style item (its _y and _h), questID = , itemID = (a quest starter) }
local function ItemSpot(frame, questID, itemID)
  if not frame then return end
  itemRowN = itemRowN + 1
  local r = itemRows[itemRowN]
  if not r then r = {} itemRows[itemRowN] = r end
  r.frame, r.questID, r.itemID = frame, questID, itemID
end
-- (Build is at Lua's limit of 60 upvalues: it reaches these two through ns)
ns.TrackerItemSpot = ItemSpot
function ns.TrackerItemReset() itemRowN = 0 end
local ITEM_GAP = 4
-- fn(questID, itemID, x, y, point) -> true when it took the place; x, y from the screen's bottom left in the list's own
-- scale; returns the scale (against UIParent) and the alpha the buttons take. Left of the window, right of it when the
-- window stands at the screen's left edge.
function ns.TrackerItemSpots(fn)
  if not panel or itemRowN == 0 or DB().tracker == false or not panel:IsShown() then return end
  if ns.TrackerSmall() then return 1, 0 end -- (23.12.2026) no spots; in a fight the buttons left turn invisible
  local body = panel._body
  local top = body and ns.Num(ns.Value(body.GetTop, body))
  local left, right = ns.Num(ns.Value(panel.GetLeft, panel)), ns.Num(ns.Value(panel.GetRight, panel))
  if not (top and left and right) then return end
  local size = ns.LIST_ITEM_SIZE or 26
  local point, x = "TOPRIGHT", left - ITEM_GAP
  if x - size < 0 then point, x = "TOPLEFT", right + ITEM_GAP end
  local last
  -- (09.12.2026) the scroll zone: its rows stand higher by the offset; a button that would stick out of the view waits
  local off, zTop, zH = 0, nil, nil
  if panel.GetScroll then
    local o, _, t, vh = panel:GetScroll()
    off, zTop, zH = tonumber(o) or 0, t, vh
  end
  for i = 1, itemRowN do
    local r = itemRows[i]
    local f = r.frame
    if f._inUse and f._y and f:IsShown() then
      local h = tonumber(f._h) or 0
      local fy = f._y - (f._scroll and off or 0)
      local inView = not (f._scroll and zTop and zH) or (fy >= zTop - 2 and fy + math.min(h, size) <= zTop + zH + 2)
      -- a row as high as the button or higher: near its top (a Don row: in its middle); a lower one: the button starts
      -- a little above it and reaches into the row below, the quest's first objective
      local y = top - fy + (h >= size and -math.min(4, (h - size) / 2) or 2)
      if last and y > last - 1 then y = last - 1 end -- never over the button above
      if inView and fn(r.questID, r.itemID, x, y, point) then last = y - size end
    end
  end
  local ps = ns.Num(ns.Value(panel.GetEffectiveScale, panel)) or 1
  local us = ns.Num(ns.Value(UIParent.GetEffectiveScale, UIParent)) or 1
  return us > 0 and ps / us or 1, ns.Num(ns.Value(panel.GetAlpha, panel)) or 1
end
function ns.TrackerItemRows() return itemRows, itemRowN end -- (tests)
local function KeepProgress(row, e, kind, i)
  progN = progN + 1
  local r = progRows[progN]
  if not r then r = {} progRows[progN] = r end
  r.row, r.e, r.kind, r.i = row, e, kind, i
end
-- (12.11.2026) the game look: one line "[level] title" in the game's gold and font size; the objectives follow as rows
-- (12.11.2026, Daniel on the laptop: "schrift sehr groß") the title as big as the objectives below it, as in the game's
-- own list; its gold sets it apart
local function GameRow(row, e)
  -- (12.11.2026, Daniel: "bei einer zweiten zeile gerne so eingerückt, dass es mit der oberen am gleichen punkt
  -- anfängt") dot and level as the row's lead (DonCore Style 18): a long title's second line starts under its first
  if row.SetLead then
    row:SetLead(GameLead(e))
    row:SetText((e.title or "") .. ns.GroupTag(e.questID), e.complete and COMPLETE_TEXT or GAME_GOLD)
  else
    row:SetText(GameTitle(e), e.complete and COMPLETE_TEXT or GAME_GOLD)
  end
  return row
end
local function TitleRow(row, e)
  if Game() then return GameRow(row, e) end
  return DonRow(row, e)
end
-- Shared by the nearby, zone, level, grey and hidden quest rows.
function ns.TrackerQuestTooltip(row, e)
  ns.partyTooltipRow, ns.partyTooltipQuest = row, e
  if ns.HoverQuestRow then ns.HoverQuestRow(row, e.questID) end
  local lines = {}
  for _, o in ipairs(e.objs) do lines[#lines + 1] = (o.done and "|cff66cc73" or "") .. o.text .. (o.done and "|r" or "") end
  if e.dist then lines[#lines + 1] = { L["Distance"], Yards(e.dist) } end
  local hint = ns.QuestHint and ns.QuestHint(e.questID)
  if hint then lines[#lines + 1] = "|cffdcc17f" .. L["Hint"] .. ":|r " .. hint end
  if ns.PartyQuestTooltipLines then
    for _, line in ipairs(ns.PartyQuestTooltipLines(e.questID)) do lines[#lines + 1] = line end
  end
  return e.title, lines, L["Click: pick it. Shift-click: the game's quest log. Shift-right-click: the quest book."] .. " " .. L["Right-click: abandon or hide."]
end
-- Replies can arrive while the mouse stays on the quest row.
function ns.RefreshPartyQuestTooltip()
  local row, e = ns.partyTooltipRow, ns.partyTooltipQuest
  if not (row and e and row.IsShown and row:IsShown() and row.IsMouseOver and row:IsMouseOver()) then return end
  if not (GameTooltip and ns.Value(GameTooltip.IsOwned, GameTooltip, row) == true) then return end
  local title, lines, hint = ns.TrackerQuestTooltip(row, e)
  local panel = row._panel
  local anchor = row._ttAnchor or (panel and (panel._tooltipAnchor or (panel._opts and panel._opts.tooltipAnchor))) or "auto"
  Style.Tooltip(row, title, lines, hint, anchor)
end
local GAME_GAP = 6
local function RowFor(e, focusID)
  local row = Style.Row(panel):SetGapBefore(Game() and GAME_GAP or QUEST_GAP)
  TitleRow(row, e)
  KeepProgress(row, e, "quest")
  ItemSpot(row, e.questID)
  if e.questID == focusID then row:SetActive(true) end
  row:SetOnClick(function(_, button)
    if ShiftClick(e.questID, button) then return end
    if button == "RightButton" then ShowQuestMenu(e) return end
    Pick(e.questID)
  end)
  row:SetTooltip(function()
    return ns.TrackerQuestTooltip(row, e)
  end)
  return row
end

-- (Questdon review 2) a failed quest, a timed quest's time left, the turn-in or the objectives as rows below a quest's
-- title: the zone and level tabs, and (12.11.2026) every tab of the game look
-- (13.11.2026) row: the quest's title row; it gets the fold button (DonCore Style 19), and a folded quest has no lines
local FOLD_IND = ns.TrackerFold.IND
local function FoldSpot(row, e)
  local shut = FoldedQuests()[e.questID] and true or false
  row:SetFoldButton(not shut, function()
    local f = FoldedQuests()
    f[e.questID] = not f[e.questID] or nil
    ns.UpdateTracker(true)
  end)
  return shut
end
ns.TrackerFold.Spot = FoldSpot -- (Build is at Lua's limit of 60 upvalues)
local function QuestLines(e, row)
  -- (13.11.2026) a quest under a section's head is indented (Build): its lines go with it
  local ind = 12 + (row and row._indent or 0)
  if row and row.SetFoldButton then
    if FoldSpot(row, e) then return end
    ind = ind + FOLD_IND
  end
  if e.failed then
    Style.Row(panel):SetText(L["Failed"], "critical"):SetIndent(ind)
  elseif e.complete then
    local who = TurnInName(e.questID)
    Style.Row(panel):SetText(who and L["Turn in: %s"]:format(who) or L["Ready to turn in"], "good"):SetIndent(ind)
  else
    local clock = Clock(e)
    if clock then KeepProgress(Style.Row(panel):SetText(clock):SetIndent(ind), e, "clock") end
    for i, o in ipairs(e.objs) do
      KeepProgress(Style.Row(panel):SetText(ObjText(o), ObjColor(o)):SetIndent(ind), e, "obj", i)
    end
  end
end

local function NeedleRow(row, e)
  row:SetValue(Yards(e.dist), Game() and GAME_OPEN or GOLD)
  -- (18.10., Daniel: "the small arrows beside the quests can go") no needle icon on the rows any more
  -- (17.10.) kept with its entry: the yards are written again without a rebuild when they change by 10
  rows[#rows + 1] = { row = row, target = e.target, e = e, b = TK.YardStep(e.dist) }
end
-- (17.10., /qd mem: the list 57 KB a second, rebuilt every second while walking) only the yards of the shown rows
local function UpdateYards()
  for _, r in ipairs(rows) do
    local e = r.e
    if e then
      r.target = e.target or r.target
      local b = TK.YardStep(e.dist) -- (22.11.2026) 10 yards near, coarser far away
      if b ~= r.b then
        r.b = b
        r.row:SetValue(Yards(e.dist), Game() and GAME_OPEN or (B.goldLight or "accent"))
      end
    end
  end
end
-- the order of the "Nearby" list for the rebuild check (quests about as far as each other changed places every second
-- while walking: a rebuild each time).
-- (22.11.2026, Ruckler, second DonMonitor report: the pass while moving still 12.5 ms) it was sorted anew every second
-- by distance in steps of 25 yards and compared: riding, some pair crossed a step nearly every pass, so the whole list
-- was drawn anew every ORDER_SECS. Now the entries stand as the last build listed them (orderLast) and the list is
-- built anew for its order only when a quest stands more than ORDER_YARDS (or a tenth of the distance) farther than the
-- one below it; a smaller disorder is put right after ORDER_LAZY seconds (and by any other rebuild). No sort per pass.
-- Riding (TK.fast, Entries) quests pass each other all the time: the order alone then rebuilds every ORDER_FAST seconds
-- at most (the yards of the rows stay current), on foot every ORDER_SECS as before.
local ORDER_SECS = 5
TK.ORDER_YARDS, TK.ORDER_LAZY, TK.ORDER_FAST, TK.FAST_YPS = 25, 15, 10, 9
local orderLast, orderAt = {}, nil
local nearbyRow, nearbyB -- the "new quests nearby" row of the last build and its yards / 10
local function ByDistance(a, b)
  if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
  if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
  return a.questID < b.questID
end
-- true: out of order by more than the tolerance; false, true: a little (ORDER_LAZY)
function TK.OrderOff(order)
  local lazy = false
  for i = 1, #order - 1 do
    local a, b = order[i].dist, order[i + 1].dist
    if a == nil then
      if b ~= nil then return true end
    elseif b and a > b then
      lazy = true
      local tol = b * 0.1
      if tol < TK.ORDER_YARDS then tol = TK.ORDER_YARDS end
      if a > b + tol then return true end
    end
  end
  return false, lazy
end
function TK.Order() return orderLast end -- (tests)
TK.NEW_RGB = { 0.96, 0.78, 0.26 }
function TK.NewText(n) return n == 1 and L["1 new quest nearby"] or L["%d new quests nearby"]:format(n) end

-- (Questdon review 5) the map's available quests are worked out again only when the log, the level or the zone changed,
-- or after AVAIL_SECS (they were worked out every second: 2 ms and 44 KB a tick, more with much learned data); the
-- distances every second
local AVAIL_SECS = 10
local availMap, availAt, availList, availGen, availSeen = nil, nil, nil, 0, -1
for _, e in ipairs({ "QUEST_TURNED_IN", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA" }) do
  ns.On(e, function() availGen = availGen + 1 end)
end
-- (23.10., /qd mem) a quest log event only when the log's state changed (a quest more or less, one complete): each
-- kill and loot worked the map's available quests out again
local availH, availN
ns.On("QUEST_LOG_UPDATE", function()
  local h, n = ns.QuestLogState()
  if h ~= availH or n ~= availN then availH, availN, availGen = h, n, availGen + 1 end
end)
-- (24.11.2026, Ruckler Runde 4, DonMonitor report from the laptop: "ticker Tracker.lua [nearby]" 4x avg 16, max 31 ms)
-- the step worked the map's available quests out in the pass every AVAIL_SECS. Where the game has the clock for it
-- (ns.SliceJob) that runs in slices of its own after the pass ("tracker nearby", the engine pauses every few quests
-- where it can, Questdon between the list and the world positions); meanwhile the pass counts with the list it has
-- (none yet on a new map), the new one is used from the next pass on (TK.redo). Without the clock: at once as before.
TK.EMPTY = {}
-- the world position of each available quest once per list (W[i] a kept target, W.n the list's length)
function TK.WorldOf(mapID, list, W, pause)
  for i, a in ipairs(list) do
    local t = W[i]
    if not t then t = {} W[i] = t end
    t.mapID, t.x, t.y, t._wc, t._wn, t._ww = mapID, a.x, a.y, nil, nil, nil
    if a.x and a.y and ns.WorldPos then
      local c, wn, ww = ns.WorldPos(mapID, a.x, a.y)
      if c then t._wc, t._wn, t._ww = c, wn, ww end
    end
    if pause and i % 32 == 0 then pause() end
  end
  W.n = #list
  return W
end
TK.stats.availSliced = 0
local function AvailableHere(mapID)
  local now = ns.Num(ns.Value(GetTime)) or 0
  if availMap ~= mapID or availSeen ~= availGen or not availAt or now - availAt > AVAIL_SECS or now < availAt then
    local job, gen = TK.availJob, availGen
    if job and job.map == mapID and job.gen == gen and ns.SliceJobOn("tracker nearby") then
      return availMap == mapID and availList or TK.EMPTY
    end
    local started = ns.SliceJob and ns.SliceJob("tracker nearby", function(pause)
      local list = ns.AvailableQuestsOnMap(mapID, pause) or {}
      pause()
      return { list, TK.WorldOf(mapID, list, { n = -1 }, pause) }
    end, function(r)
      TK.availJob = nil
      availMap, availAt, availSeen = mapID, ns.Num(ns.Value(GetTime)) or 0, gen
      availList, TK.world = r[1], r[2]
      TK.stats.availSliced = TK.stats.availSliced + 1
      TK.redo = true
    end)
    if started then
      TK.availJob = { map = mapID, gen = gen }
      return availMap == mapID and availList or TK.EMPTY
    end
    availMap, availAt, availSeen = mapID, now, availGen
    availList = ns.AvailableQuestsOnMap(mapID) or {}
    TK.world.n = -1 -- (22.11.2026) their world positions with them
  end
  return availList
end
local function NewNearby()
  local mapID = ns.Num(ns.Value(C_Map.GetBestMapForUnit, "player"))
  if not (mapID and ns.AvailableQuestsOnMap and ns.PlayerWorld) then return 0 end
  local pc, pn, pw = ns.PlayerWorld()
  if not pc then return 0 end
  local n, best = 0, nil
  local list = AvailableHere(mapID)
  -- (22.11.2026, Ruckler, DonMonitor report: ticker Tracker.lua:2616 avg 11.8 ms every second) each available quest's
  -- map position became a world position again every second (one shared target table: the engine's memory of the last
  -- target never fit). A kept target per quest of the list now, with its world position worked out once per list
  -- (AvailableHere; the engine's distance takes _wc, _wn, _ww as it does for the quests' points).
  local W = TK.world
  if W.n ~= #list then TK.WorldOf(mapID, list, W) end
  for i, a in ipairs(list) do
    if not a.dimmed and a.x and a.y then
      local d = ns.DistanceFrom(pc, pn, pw, W[i])
      if d and d <= NEAR_NEW then
        n = n + 1
        if not best or d < best then best = d end
      end
    end
  end
  return n, best
end

-- (1.3.8, Daniel 13.10.: the old Questdon window goes; what only it had comes to the bottom of the list) quests in
-- the log, quest items without their quest (two clicks destroy the first sure one), the group's progress
local destroyID, destroyUntil
local function FirstSure(orphans) for _, o in ipairs(orphans) do if o.sure then return o end end end
local function ItemName(o) return o.link and o.link:match("%[(.-)%]") or ("item:" .. tostring(o.itemID)) end
local function DestroyClick()
  if InCombatLockdown and InCombatLockdown() then return end
  local first = FirstSure(ns.OrphanQuestItems and ns.OrphanQuestItems() or {})
  if not first then return end
  local now = GetTime and GetTime() or 0
  if destroyID == first.itemID and destroyUntil and now < destroyUntil then
    destroyID = nil
    if ns.DestroyQuestItem and ns.DestroyQuestItem(first.itemID) then ns.Print(L["Destroyed: %s"]:format(first.link or first.itemID)) end
  else
    destroyID, destroyUntil = first.itemID, now + 4
    if ns.After then ns.After(4.1, function() ns.UpdateTracker(true) end) end
  end
  ns.UpdateTracker(true)
end
ns.TrackerDestroyClick = DestroyClick -- (tests)
-- (17.10., /qd mem) what the list shows, as plain values in a kept array (the signature was a new string of a few
-- hundred parts every second): Put adds one, SigChanged compares with the last build's and keeps the new one
local sigCur, sigOld, sigN, sigOldN = {}, {}, 0, -1
local NIL = {}
local function Put(v)
  sigN = sigN + 1
  if v == nil then v = NIL end
  sigCur[sigN] = v
end
local function SigChanged()
  local same = sigN == sigOldN
  if same then
    for i = 1, sigN do if sigCur[i] ~= sigOld[i] then same = false break end end
  end
  if same then return false end
  sigCur, sigOld, sigOldN = sigOld, sigCur, sigN
  return true
end
-- (23.10.) a second signature for what changes while questing without changing the rows: objective counts, the
-- time left of a timed quest, your XP. Only these changed: UpdateProgress writes the texts, no rebuild
local progCur, progOld, progSigN, progOldN = {}, {}, 0, -1
local function PutP(v)
  progSigN = progSigN + 1
  if v == nil then v = NIL end
  progCur[progSigN] = v
end
local function ProgChanged()
  local same = progSigN == progOldN
  if same then
    for i = 1, progSigN do if progCur[i] ~= progOld[i] then same = false break end end
  end
  if same then return false end
  progCur, progOld, progOldN = progOld, progCur, progSigN
  return true
end
local function ExtrasSig()
  local n, max if ns.QuestLogCount then n, max = ns.QuestLogCount() end
  local orphans = ns.OrphanQuestItemsSoon and ns.OrphanQuestItemsSoon() or NIL -- (24.11.2026) in slices
  local first = FirstSure(orphans)
  Put(n) Put(max) Put(#orphans) Put(first and first.itemID) Put(destroyID)
  if ns.db.partyProgress and ns.PartyMemberCount and ns.PartyMemberCount() > 0 and ns.PartyOverview then
    local po = ns.PartyOverview()
    Put(#po.shared) Put(#po.takeable)
    Put(ns.partyGen) -- (12.11.2026) the group line of the quest card
  else
    Put(nil) Put(nil)
  end
  -- (12.11.2026) the group line of the quest card: the game's data changes without a message
  Put(card and card.questID and ns.PartyQuestLine and ns.PartyQuestLine(card.questID) or nil)
  -- (Questdon review 5) the fight's state too: the destroy row built in combat is a plain row, rebuilt after it
  Put(InCombatLockdown and InCombatLockdown() and true or false)
end
local function Extras()
  local hint = B.textHint or "textHint"
  local n, max if ns.QuestLogCount then n, max = ns.QuestLogCount() end
  if max then
    Style.Row(panel):SetText(L["Quests in log"], hint):SetGapBefore(6)
      :SetValue(ns.Fraction(n, max), n >= max and "critical" or (n >= max - 3 and "warning") or hint)
  end
  local orphans = ns.OrphanQuestItemsSoon and ns.OrphanQuestItemsSoon() or {}
  if #orphans > 0 then
    local first = FirstSure(orphans)
    local confirm = first and destroyID == first.itemID and destroyUntil and GetTime() < destroyUntil
    local row = Style.Row(panel)
    if first and not (InCombatLockdown and InCombatLockdown()) then
      row:SetText(confirm and L["Click again: destroy %s"]:format(ItemName(first)) or (L["Destroy unneeded quest item"] .. L[": "] .. ItemName(first)),
        confirm and "critical" or "accent")
      row:SetOnClick(ns.Guard and ns.Guard("tracker", DestroyClick) or DestroyClick)
    else
      row:SetText(L["Quest items without quest"], hint)
    end
    row:SetValue(tostring(#orphans), "warning")
    row:SetTooltip(function()
      local lines = {}
      for i = 1, math.min(#orphans, 30) do
        local line = orphans[i].link or ("item:" .. orphans[i].itemID)
        if orphans[i].quest then line = line .. "  " .. orphans[i].quest end
        if not orphans[i].sure then line = line .. "  ?" end
        lines[#lines + 1] = line
      end
      return L["Probably no longer needed"], lines, first and L["Click twice within 4 seconds to destroy. This cannot be undone."] or nil
    end)
  end
  if ns.db.partyProgress and ns.PartyMemberCount and ns.PartyMemberCount() > 0 and ns.PartyOverview then
    local po = ns.PartyOverview()
    Style.Row(panel):SetText(L["Group progress"], hint)
      :SetValue(L["%d shared, %d to pick up"]:format(#po.shared, #po.takeable))
      :SetTooltip(function()
        local lines, count = {}, 0
        for _, id in ipairs(po.shared) do
          if count >= 30 then break end
          count = count + 1
          lines[#lines + 1] = { header = ns.QuestTitle(id) }
          lines[#lines + 1] = { "  " .. L["You"], ns.IsQuestComplete(id) and L["done"] or ns.QuestProgressText(id) or L["in log"],
            ns.IsQuestComplete(id) and "good" or "textPrimary" }
          for _, p in ipairs(ns.PartyProgress(id)) do
            lines[#lines + 1] = { "  " .. p.text, ns.PartyStateText(p), p.complete and "good" or (p.failed and "critical") or "textPrimary" }
          end
        end
        if #po.takeable > 0 then
          lines[#lines + 1] = { header = L["Your group has, you can pick up:"] }
          for i = 1, math.min(#po.takeable, 30) do
            local id = po.takeable[i]
            lines[#lines + 1] = { "  " .. ns.QuestTitle(id), table.concat(ns.PartyNamesText(id), ", ") }
          end
        end
        return L["Group progress"], lines, nil
      end)
  end
end

local footerBar, cardH -- (23.10.) the footer's XP bar and the card's height of the last build (UpdateProgress)
local function Footer()
  -- (1.3.7, Daniel 13.10.: "only with Questdon's XP bar off") the bar shows the same
  if ns.db.xpBar then return end
  local level = ns.PlayerLevel()
  local xp, max = ns.Num(ns.Value(UnitXP, "player")), ns.Num(ns.Value(UnitXPMax, "player"))
  local gain = ns.CompletedQuestXP and ns.CompletedQuestXP() or 0
  local row = Style.Row(panel):SetText(level and L["Level %d"]:format(level) or "", B.textHint or "textHint"):SetGapBefore(6)
  if gain and gain > 0 then row:SetValue(L["+%s XP on turn-in"]:format(Style.Number(gain)), "good") end
  if xp and max and max > 0 then
    -- (15.12.2026, CurseForge wish: "add rested xp and a tooltip when you mouse over the small one") rested XP as a
    -- pale part after the turn-in XP, like the big bar; the tooltip is the big bar's (ns.XPBarTooltip) without its
    -- drag hint
    local rested = ns.Num(ns.Value(GetXPExhaustion)) or 0
    footerBar = Style.Bar(row, { height = 4, segments = {
      { key = "xp", color = { 0.58, 0.40, 0.92 }, value = xp / max },
      { key = "gain", color = "good", alpha = 0.6, value = math.min(1, (gain or 0) / max) },
      { key = "rest", color = { 0.58, 0.40, 0.92 }, alpha = 0.35, value = math.min(1, rested / max) } } })
    row:SetTooltip(function()
      local title, lines = ns.XPBarTooltip()
      return title, lines
    end)
  end
end

-- (Daniel 12.10.: "the choice up top is not very clear": two small icons, one of them a dark square) three
-- tabs in words under the title: Nearby, By zone, By level. The one you are in is gold and underlined.
local tabs
local TAB_H = 24
local function TabActive(key)
  if key == "near" then return Mode() == "near" end
  if key == "zones" then return Mode() == "zones" and not ns.db.trackerSortLevel end
  return Mode() == "zones" and ns.db.trackerSortLevel and true or false
end
local function TabColors()
  for _, b in ipairs(tabs and tabs.b or {}) do
    local on = TabActive(b.key)
    b.on = on
    local game = Game() -- (12.11.2026) the game look: plain words, the active one in the game's gold, no line
    if game then Color(b.fs, on and GAME_GOLD or (b.hover and GAME_OPEN or GAME_DONE))
    else Color(b.fs, on and GOLD_L or (b.hover and CREAM or HINT)) end
    if on and not game then b.line:Show() else b.line:Hide() end
  end
end
local function Tabs()
  if not tabs then
    tabs = CreateFrame("Frame", nil, UIParent)
    tabs:SetHeight(TAB_H)
    tabs.b = {}
    local defs = { { "near", L["Nearby"] }, { "zones", L["By zone"] }, { "level", L["By level"] } }
    for i, d in ipairs(defs) do
      local b = CreateFrame("Button", nil, tabs)
      b.key = d[1]
      -- (02.11.2026) Don tabs: the head font in capitals, three equal parts of the width, the active one gold with a
      -- 2 px bright gold line under its text; (Daniel 02.11.: "den hintergrund komplett weglassen ... der strich darf nicht
      -- auf den rahmen laufen") no background, the line only as wide as the text
      b.fs = Kit and Kit.Text(b, "tab", HINT, "CENTER") or Font(b, 11, HINT, "CENTER")
      b.fs:SetPoint("CENTER", b, "CENTER", 0, 0)
      b.fs:SetText(Kit and Kit.Upper(d[2]) or d[2])
      b.full = d[2]
      b._w = math.floor((ns.Num(ns.Value(b.fs.GetStringWidth, b.fs)) or 60) + 14)
      b:SetSize(b._w, TAB_H)
      b.line = Tex(b, "ARTWORK", GOLD_L, 1)
      b.line:SetPoint("BOTTOM", b, "BOTTOM", 0, 1)
      b.line:SetHeight(2)
      b:SetScript("OnEnter", function(self)
        self.hover = true TabColors()
        if Style.FullText and Style.FullText(self.fs) then Style.Tooltip(self, self.full) end
      end)
      b:SetScript("OnLeave", function(self) self.hover = nil TabColors() Style.HideTooltip(self) end)
      b:SetScript("OnClick", function(self)
        if self.key == "near" then ns.db.trackerMode = "near"
        else ns.db.trackerMode, ns.db.trackerSortLevel = "zones", self.key == "level" end
        ns.UpdateTracker(true)
      end)
      tabs.b[i] = b
    end
  end
  -- (Daniel 12.10.: "the tabs in the middle of the window, also when the width changes"; 02.11.2026) three equal parts
  -- of the width, a text that does not fit is cut (whole text in the tooltip)
  -- (02.11.2026) 3 px inside the window's frame on both sides; the text set anew each time, so a cut from a narrower
  -- moment does not stay (Daniel's picture: "NEAR..." without background)
  local width = (panel and panel._width or 300)
  tabs:SetWidth(width)
  local inset = 3
  local each = math.floor((width - 2 * inset) / #tabs.b)
  for i, b in ipairs(tabs.b) do
    b:ClearAllPoints()
    b:SetPoint("LEFT", tabs, "LEFT", inset + (i - 1) * each, 0)
    b._w = each
    b:SetSize(each, TAB_H)
    b.fs:SetText((Kit and not Game()) and Kit.Upper(b.full) or b.full)
    if Style.FitText then Style.FitText(b.fs, each - 12, "cut") end
    local tw = math.floor(ns.Num(ns.Value(b.fs.GetStringWidth, b.fs)) or (each - 24))
    b.lineW = math.max(12, math.min(each - 12, tw + 8))
    b.line:SetWidth(b.lineW)
  end
  TabColors()
  return tabs
end
ns.TrackerTabs = function() return tabs end -- (tests)

-- (23.10.) only progress changed (signature above): the kept rows get their texts again, the card is filled again
-- (a different height: false, the caller rebuilds), the footer's bar moves. No new rows, cards or closures.
local function UpdateProgress(focus)
  if not ns.GuideActive() and cardH then
    if FillCard(focus, (panel._width or 300) - 16) ~= cardH then return false end
  end
  for i = 1, progN do
    local r = progRows[i]
    local e = r.e
    if r.kind == "quest" then TitleRow(r.row, e)
    elseif r.kind == "clock" then r.row:SetText(Clock(e) or "")
    else
      local o = e.objs[r.i]
      if not o then return false end
      r.row:SetText(ObjText(o), ObjColor(o))
    end
  end
  if footerBar then
    local xp, max = ns.Num(ns.Value(UnitXP, "player")), ns.Num(ns.Value(UnitXPMax, "player"))
    if xp and max and max > 0 then
      footerBar:SetValue(xp / max, 1)
      footerBar:SetValue(math.min(1, (ns.Num(ns.Value(GetXPExhaustion)) or 0) / max), 3)
    end
  end
  return true
end

-- (21.11.2026, Daniel: "sobald ich eine Instanz betrete, dass in der Questliste nur noch die Quests für das Dungeon
-- angezeigt werden ... darunter dann annehmbar Quest XY ... Wahlschalter für ganze Questliste oder nur Dungeon-Questliste
-- ... nur wenn man in der Instanz ist. Portet man sich raus, ist wieder die alte da") In a dungeon (ns.CurrentDungeon) the
-- list shows only its quests from the log (ns.QuestDungeon), in every tab and both looks; below them "Can be picked up":
-- first the quests whose giver stands inside, then grey the missed ones whose giver stands outside, with the giver as a
-- hint (ns.DungeonOverview, its rule ns.ShowAsAvailable with ns.CanTakeQuest). A switch "Whole list / Dungeon only"
-- (DonCore Kit.Segmented, the game's buttons in the game look) only inside; every loading screen sets it back to
-- "Dungeon only". Kept in one table: Build is at Lua's limit of 60 upvalues.
local DG = { buf = {}, pick = { inside = {}, missed = {} } }
ns.TrackerDungeon = DG
function DG.Here()
  local inst = ns.CurrentDungeon and ns.CurrentDungeon()
  if not inst then DG.full = nil end
  return inst
end
function DG.Active(inst) return inst ~= nil and DG.full ~= inst end
ns.On("PLAYER_ENTERING_WORLD", function() DG.full = nil end)
function DG.Name(inst)
  local name = ns.DungeonName and ns.DungeonName(inst)
  return type(name) == "string" and name ~= "" and name ~= "?" and name or nil
end
-- the log's entries of this dungeon (a kept array; the log's own list stays whole)
function DG.Filter(list, inst)
  local out, n = DG.buf, 0
  for _, e in ipairs(list) do
    if ns.QuestDungeon and ns.QuestDungeon(e.questID) == inst then n = n + 1 out[n] = e end
  end
  for i = #out, n + 1, -1 do out[i] = nil end
  return out
end
-- the card's quest: the one picked when it is a quest of this dungeon, else the nearest of them, else the first
function DG.FocusIn(list, id)
  for _, e in ipairs(list) do if e.questID == id then return id end end
  local best
  for _, e in ipairs(list) do
    if e.dist and not Hidden()[e.questID] and (not best or e.dist < best.dist) then best = e end
  end
  if best then return best.questID end
  for _, e in ipairs(list) do if not Hidden()[e.questID] then return e.questID end end
  return list[1] and list[1].questID
end
-- the quests to pick up: inside (giver in the dungeon) and missed (giver outside), worked out again with the log, the
-- level or after 10 seconds (the overview reads some 600 dungeon quests)
-- (21.11.2026, Ruckler) only this dungeon's quests (ns.DungeonAvailable, the overview's rule), and again only when the
-- log's quests (not their counters: each kill raised LogGen), a turn-in, the level or the dungeon changed
DG.doneGen = 0
ns.On("QUEST_TURNED_IN", function() DG.doneGen = DG.doneGen + 1 end)
function DG.LogKey()
  local gen = ns.LogGen and ns.LogGen()
  local fresh = QD_TEST_FRESH_LOG or not (ns.InScope and ns.InScope())
  if not fresh and gen ~= nil and DG.keyGen == gen then return DG.keyH, DG.keyN end
  local h, n = 0, 0
  for _, info in ipairs(ns.QuestLogEntries()) do
    local q = ns.Num(info.questID)
    if q then n = n + 1 h = (h * 31 + q) % 4294967291 end
  end
  DG.keyGen, DG.keyH, DG.keyN = not fresh and gen or nil, h, n
  return h, n
end
DG.pickLevel = {}
function DG.ByLevel(a, b)
  local lv = DG.pickLevel
  local la, lb = lv[a] or 0, lv[b] or 0
  if la ~= lb then return la < lb end
  return a < b
end
function DG.Pickups(inst)
  local p = DG.pick
  local now = ns.Num(ns.Value(GetTime)) or 0
  local h, n = DG.LogKey()
  local level = ns.PlayerLevel and ns.PlayerLevel()
  if p.inst == inst and p.h == h and p.n == n and p.dgen == DG.doneGen and p.level == level and p.at and now >= p.at
      and now - p.at < AVAIL_SECS then return p end
  p.inst, p.h, p.n, p.dgen, p.level, p.at = inst, h, n, DG.doneGen, level, now
  local inside, missed = {}, {}
  for _, id in ipairs(ns.DungeonAvailable and ns.DungeonAvailable(inst) or {}) do
    if ns.QuestStartsInside and ns.QuestStartsInside(id) then inside[#inside + 1] = id else missed[#missed + 1] = id end
  end
  -- (21.11.2026, Daniel: "Bereits erledigte Quests in diesem Dungeon, die können dann ja auch mit angezeigt werden ...
  -- grün ... Auch einklappbar wie alles andere") the dungeon's quests you turned in
  local done = {}
  for _, id in ipairs(ns.DungeonQuestIDs and ns.DungeonQuestIDs(inst) or {}) do
    if ns.IsQuestDone(id) and not ns.InQuestLog(id) then done[#done + 1] = id end
  end
  -- (21.11.2026, Ruckler) each quest's level read once, not in every comparison
  local lv = DG.pickLevel
  wipe(lv)
  for _, list in ipairs({ inside, missed, done }) do
    for _, id in ipairs(list) do lv[id] = ns.QuestLevel(id) end
  end
  table.sort(inside, DG.ByLevel)
  table.sort(missed, DG.ByLevel)
  table.sort(done, DG.ByLevel)
  p.inside, p.missed, p.done = inside, missed, done
  return p
end
function DG.Sig(inst)
  local p = DG.Pickups(inst)
  Put(#p.inside) for _, id in ipairs(p.inside) do Put(id) end
  Put(#p.missed) for _, id in ipairs(p.missed) do Put(id) end
  Put(#p.done) for _, id in ipairs(p.done) do Put(id) end
  local f = type(ns.db.trackerFolded) == "table" and ns.db.trackerFolded or {}
  Put(Game()) Put(f.dpick or false) Put(f.ddone or false)
end
-- the giver as a hint: "Name (Zone)", the name or the zone alone
function DG.Giver(id)
  local givers = ns.QuestGiverIDs and ns.QuestGiverIDs(id)
  local name = givers and ns.LocalNpcName and ns.LocalNpcName(givers[1])
  local learned = ns.db.learned and ns.db.learned[id]
  name = name or (learned and learned.start and learned.start.npc)
  local m = ns.QuestStart(id)
  local info = m and C_Map and ns.Value(C_Map.GetMapInfo, m)
  local zone = type(info) == "table" and type(info.name) == "string" and ns.Usable(info.name) and info.name ~= "" and info.name or nil
  if name and zone then return name .. " (" .. zone .. ")" end
  return name or zone
end
-- the switch under the tabs: Kit.Segmented, in the game look the game's buttons (DonCore Blizz)
function DG.Switch(inst)
  local game = Game()
  local key = game and "seg_game" or "seg_don"
  local seg = DG[key]
  if not seg then
    local maker = Kit
    if game then
      local Bz = LibStub("DonCore-1.0"):Get("Blizz", 5)
      local bk = Bz and Bz.Kit and Bz.Kit()
      if bk and bk.Segmented then maker = bk end
    end
    if not (maker and maker.Segmented) then return end
    seg = maker.Segmented(UIParent, {
      items = { { value = "all", text = L["Whole list"] }, { value = "dungeon", text = L["Dungeon only"] } },
      get = function() return DG.Active(DG.inst) and "dungeon" or "all" end,
      set = function(v)
        DG.full = v == "all" and DG.inst or nil
        ns.UpdateTracker(true)
      end,
    })
    DG[key] = seg
  end
  local other = DG[game and "seg_don" or "seg_game"]
  if other and other.Hide then other:Hide() end
  DG.inst = inst
  if ns.TrackerSmall() then seg:Hide() DG.TitleBack() return seg end -- (23.12.2026) folded: only the title bar
  if seg.Show then seg:Show() end
  local width = (panel and panel._width or 300)
  seg:Update()
  if DG.InHeader(seg, width) then return seg end
  -- too narrow even without the title: under the tabs, but small as in the header (22.11.2026, Daniel: "dachte die
  -- knöpfe sollten oben und kleiner sein?")
  if seg.SetParent and seg.GetParent and seg:GetParent() ~= UIParent then seg:SetParent(UIParent) end
  DG.Small(seg)
  seg:Layout(math.max(60, math.min(width - 16, DG.HEADER_MAX)))
  local holder = Style.Content(panel, seg, DG.HEADER_H + 4)
  if holder and holder.SetKeepWhenCollapsed then holder:SetKeepWhenCollapsed(ns.TrackerKeepsPicked()) end
  return seg
end
-- (21.11.2026, Daniel: "die knöpfe sind natürlich immens groß, bekommen wir die oben rechts neben 'Quests' hin? Sie dürfen
-- dann natürlich nicht die Buttons verdecken, die kommen beim drüber hovern") small in the header: right of the title's
-- text, left of the header's buttons (also the faded ones, they come back on hover). False when there is no room.
DG.HEADER_MIN, DG.HEADER_MAX, DG.HEADER_H = 110, 190, 16
function DG.InHeader(seg, width)
  local header, title = panel and panel._header, panel and panel._title
  if not (header and title and seg.SetParent) then return false end
  local S = Style.S or {}
  local gap, right = S.buttonGap or 4, S.buttonRight or 4
  local used, lead = right, nil
  for _, b in ipairs(panel._buttons or {}) do
    if b.IsShown and b:IsShown() then
      used = used + (ns.Num(ns.Value(b.GetWidth, b)) or 14) + gap
      lead = b
    end
  end
  local textW = ns.Num(ns.Value(title.GetStringWidth, title)) or 60
  -- (22.11.2026, Daniel: "muss man super breit ziehen dafür") the game look puts the title at the left edge without the
  -- Don mark (DonCore Style SetGameLook): its 24 px made the header look too narrow. Still too narrow: the switch takes
  -- the title's place while in the dungeon (the title comes back outside, DG.TitleBack)
  local titleX = (Game() and S.titleX) or panel._titleX or S.titleX or 8
  local room = math.floor(width - used - (titleX + textW + 10))
  local noTitle = room < DG.HEADER_MIN
  if noTitle then room = math.floor(width - used - (Game() and S.titleX or 8)) end
  if room < DG.HEADER_MIN then DG.TitleBack() return false end
  if title.SetAlpha then title:SetAlpha(noTitle and 0 or 1) end
  DG.noTitle = noTitle or nil
  local w = math.min(room, DG.HEADER_MAX)
  if seg:GetParent() ~= header then seg:SetParent(header) end
  DG.Small(seg)
  seg:ClearAllPoints()
  if lead then seg:SetPoint("RIGHT", lead, "LEFT", -gap - 2, 0)
  else seg:SetPoint("RIGHT", header, "RIGHT", -right, 0) end
  seg:Layout(w)
  if seg.SetFrameLevel and header.GetFrameLevel then seg:SetFrameLevel((header:GetFrameLevel() or 1) + 2) end
  seg:Show()
  DG.inHeader = true -- (tests)
  return true
end
function DG.TitleFS() return panel and panel._title end -- (tests)
function DG.TitleBack()
  local title = panel and panel._title
  if DG.noTitle and title and title.SetAlpha then title:SetAlpha(1) end
  DG.noTitle = nil
end
-- the switch small: 16 high, the font 2 smaller (at most 10)
function DG.Small(seg)
  seg:SetHeight(DG.HEADER_H)
  for _, b in ipairs(seg.fields or {}) do
    if b.SetHeight then b:SetHeight(DG.HEADER_H) end
    local fs = b.text
    if fs and fs.GetFont and fs.SetFont and not b._smallFont then
      local ok, path, size, flags = pcall(fs.GetFont, fs)
      if ok and path then
        b._smallFont = true
        pcall(fs.SetFont, fs, path, math.max(8, math.min(10, (tonumber(size) or 12) - 2)), flags or "")
      end
    end
  end
end
ns.TrackerDungeonSwitch = function() return DG[Game() and "seg_game" or "seg_don"] end -- (tests)
-- one quest to pick up: the Don row (badge, title, the giver below) or the game's "[level] title" with a line below
local function PickRow(id, missed, ind)
  local title = ns.QuestTitle(id) .. ns.GroupTag(id)
  local lv = ns.QuestLevel(id)
  lv = lv and lv > 0 and lv or nil
  local giver = DG.Giver(id)
  local hint = giver and L["Quest giver: %s"]:format(giver) or (missed and L["Quest giver outside the dungeon"] or nil)
  local row = Style.Row(panel):SetGapBefore(Game() and GAME_GAP or QUEST_GAP):SetIndent(ind)
  if Game() then
    local c = missed and GAME_DONE or LevelRGB(lv, id)
    local lead = ("|cff%02x%02x%02x[%s]|r"):format(math.floor((c[1] or 1) * 255 + 0.5), math.floor((c[2] or 1) * 255 + 0.5),
      math.floor((c[3] or 1) * 255 + 0.5), lv and tostring(lv) or "?")
    if row.SetLead then row:SetLead(lead) row:SetText(title, missed and GAME_DONE or GAME_GOLD)
    else row:SetText(lead .. " " .. title, missed and GAME_DONE or GAME_GOLD) end
  else
    row:SetText(title, missed and HINT or CREAM)
    row:SetSub(hint, HINT)
    row:SetBadge("[" .. (lv and tostring(lv) or "?") .. "]", missed and HINT or LevelRGB(lv, id), true)
  end
  row.pickQuest, row.pickMissed = id, missed -- (tests)
  local m = ns.QuestStart(id)
  row:SetTooltip(function()
    local lines = {}
    if giver then lines[#lines + 1] = { L["Quest giver"], giver } end
    lines[#lines + 1] = missed and L["The quest giver stands outside the dungeon: pick it up there before you go in next time."]
      or L["The quest giver stands in this dungeon."]
    return ns.QuestTitle(id), lines, (m and not ns.QuestStartsInside(id)) and L["Click: show on the zone map"] or nil
  end)
  row:SetOnClick(function()
    if m and ns.ShowQuestGiver and not ns.QuestStartsInside(id) then ns.ShowQuestGiver(id) end
  end)
  if Game() and hint then
    Style.Row(panel):SetText(hint, GAME_DONE):SetIndent(ind + 12)
  end
  return row
end
-- below the dungeon's quests: a line when none is in the log, then "Can be picked up" (foldable, its place kept)
-- (22.11.2026, a player via Daniel: in the dungeon "liste kaputt", the window too big to reach) budget: how many rows the
-- list has left (its line limit or the screen cap, after the dungeon's own quests); the rows past it as "+n more".
-- Returns the rows shown, so the screen cap counts them (without that the window ran past the screen in a dungeon
-- with many quests and the cap took the player's own quests away instead)
function DG.Sections(inst, count, budget)
  budget = tonumber(budget) or math.huge
  local used = 0
  local ind = ns.TrackerFold.IND
  if count == 0 then
    Style.Row(panel):SetText(L["No quest of this dungeon in your log."], Game() and GAME_DONE or HINT):SetIndent(ind)
  end
  local p = DG.Pickups(inst)
  -- a foldable head (key in db.trackerFolded); true when its rows are to be shown
  local function Head(text, key, n)
    if n == 0 then return false end
    local folded = type(ns.db.trackerFolded) == "table" and ns.db.trackerFolded[key]
    local h = Style.Header(panel, (Kit and not Game()) and Kit.Upper(text) or text)
    if h and h.SetFold then
      h:SetFold(not folded, n, function()
        local f = type(ns.db.trackerFolded) == "table" and ns.db.trackerFolded or {}
        f[key] = not f[key] or nil
        ns.db.trackerFolded = next(f) and f or nil
        ns.UpdateTracker(true)
      end)
    end
    return not folded
  end
  local function More(n)
    if n > 0 then Style.Row(panel):SetText(L["+%d more quests"]:format(n), Game() and GAME_DONE or HINT):SetIndent(ind) end
  end
  -- (09.12.2026) each quest row is a unit of the scroll zone (the view counts them like the log's quests)
  local function Unit() if panel.ScrollUnit then panel:ScrollUnit() end end
  if Head(L["Can be picked up"], "dpick", #p.inside + #p.missed) then
    local over = 0
    for _, id in ipairs(p.inside) do if used < budget then Unit() PickRow(id, false, ind) used = used + 1 else over = over + 1 end end
    for _, id in ipairs(p.missed) do if used < budget then Unit() PickRow(id, true, ind) used = used + 1 else over = over + 1 end end
    More(over)
  end
  -- (21.11.2026) the turned in ones in green, last
  if Head(L["Done"], "ddone", #p.done) then
    local over = 0
    for _, id in ipairs(p.done) do if used < budget then Unit() DG.DoneRow(id, ind) used = used + 1 else over = over + 1 end end
    More(over)
  end
  return used
end
-- a quest of the dungeon you turned in: green, "done" below (Don look) or as the line under it (game look)
function DG.DoneRow(id, ind)
  local lv = ns.QuestLevel(id)
  lv = lv and lv > 0 and lv or nil
  local row = Style.Row(panel):SetGapBefore(Game() and GAME_GAP or QUEST_GAP):SetIndent(ind)
  local title = ns.QuestTitle(id) .. ns.GroupTag(id)
  if Game() then
    local lead = ("|cff%02x%02x%02x[%s]|r"):format(math.floor(COMPLETE_TEXT[1] * 255 + 0.5), math.floor(COMPLETE_TEXT[2] * 255 + 0.5),
      math.floor(COMPLETE_TEXT[3] * 255 + 0.5), lv and tostring(lv) or "?")
    if row.SetLead then row:SetLead(lead) row:SetText(title, COMPLETE_TEXT)
    else row:SetText(lead .. " " .. title, COMPLETE_TEXT) end
  else
    row:SetText(title, COMPLETE_TEXT)
    row:SetSub(L["done (turned in)"], GREEN)
    row:SetBadge("[" .. (lv and tostring(lv) or "?") .. "]", GREEN, true)
  end
  row.doneQuest = id -- (tests)
  row:SetTooltip(function() return ns.QuestTitle(id), { { L["Status"], L["done (turned in)"], "good" } } end)
  return row
end

local function Build()
  if not panel then return end
  local list = ns.MemPart("tracker log", Entries)
  local P = ns.TrackerPass -- (22.11.2026) the pass's kept state and its step timer (P.dps only with DonMonitor)
  if P.dps then P.Mark("entries") end
  -- (21.11.2026) in a dungeon only its quests (ns.TrackerDungeon above)
  local dg = ns.TrackerDungeon
  local dInst = dg.Here()
  local dOn = dg.Active(dInst)
  if dOn then list = dg.Filter(list, dInst) end
  local focusID = FocusID(list)
  if dOn then focusID = dg.FocusIn(list, focusID) end
  -- (Questdon review 3) the list's pick for the item and target buttons when the game tracks nothing (a turned in
  -- quest leaves the super track at 0 and the card picks the nearest)
  if focusID ~= ns.trackerFocus then
    ns.trackerFocus = focusID
    local st = C_SuperTrack and ns.Num(ns.Value(C_SuperTrack.GetSuperTrackedQuestID))
    if not (st and st > 0) then ns.QueueRefresh("itembutton", "targetbutton") end -- only then do they use it
  end
  soonest = nil
  local least
  for _, e in ipairs(list) do
    -- (22.11.2026) asked once per quest and pass (twice before: here and for the signature)
    local left = not e.failed and ns.QuestTimeLeft(e.questID) or nil
    e.tl = left
    if left and not e.complete and (not least or left < least) then soonest, least = e, left end
  end
  local focus
  for _, e in ipairs(list) do if e.questID == focusID then focus = e end end
  -- rebuild only when something we show changed (distances in steps of 10 yards)
  sigN, progSigN = 0, 0
  if P.dps then P.Mark("focus") end
  Put(Mode()) Put(ns.db.trackerSortLevel) Put(focusID) Put(ns.GuideActive()) Put(Limit()) Put(panel._width)
  Put(ns.db.trackerGreyOpen) Put(ns.db.trackerHideGrey) Put(ns.db.trackerHiddenOpen) Put(ns.db.xpBar)
  -- (12.11.2026) the item buttons: an item in the bags that starts a quest has a row of its own
  local starter, starterQuest
  if ns.db.trackerItemButtons and ns.ListStarterItem then starter, starterQuest = ns.ListStarterItem() end
  Put(starter) Put(starterQuest)
  -- (24.11.2026, Ruckler Runde 4) the slow log names the part of the signature: before it, the item rows, the extras
  if P.dps then P.Mark("sig items") end
  ExtrasSig()
  if P.dps then P.Mark("sig extras") end
  local hid = Hidden()
  local FoldS = ns.TrackerFold
  local fq = ns.TrackerFoldedQuests()
  -- (13.11.2026) "By zone": the zone you are in, else the zone of the nearest quest
  local here
  local zt = ns.Value(GetRealZoneText)
  zt = type(zt) == "string" and ns.Usable(zt) and zt ~= "" and zt or nil
  Put(zt or false)
  if Mode() ~= "near" and not ns.db.trackerSortLevel then
    local nearZ, nearD
    for _, e in ipairs(list) do
      if not hid[e.questID] and not (e.grey and not e.complete) then
        local z = e.zone or L["Other"]
        if zt and z == zt then here = z break end
        if e.dist and (not nearD or e.dist < nearD) then nearZ, nearD = z, e.dist end
      end
    end
    here = here or nearZ
    if dOn then here = dg.Name(dInst) or here end -- (21.11.2026) the dungeon's quests stand under its name: open
  end
  Put(dInst or false) Put(dOn)
  if dInst then dg.Sig(dInst) end
  if FoldS.shut ~= nil and FoldS.shut ~= here then FoldS.shut = nil end
  Put(here or false) Put(FoldS.shut or false)
  for _, e in ipairs(list) do
    Put(fq[e.questID] and true or false)
    Put(e.questID) Put(e.title) Put(e.level) Put(e.zone) Put(e.complete) Put(e.failed) Put(e.grey) Put(hid[e.questID] and true or false)
    local left = e.tl
    Put(e.dist ~= nil) Put(left ~= nil) Put(#e.objs)
    Put((e.grey or e.complete) and ns.TrackerClose(e, zt)) -- (12.11.2026) close by: listed on top in "Nearby"
    PutP(left)
    for _, o in ipairs(e.objs) do PutP(o.have) PutP(o.done) end
  end
  -- (17.10.) the distances count only through the order of the quests (their yards: UpdateYards)
  if P.dps then P.Mark("signature") end
  -- (22.11.2026, second report) the new quests around are a row of the tab "Nearby" only: asked there only, and only
  -- "any or none" counts for a rebuild (riding past quest givers their number changed every few seconds: the whole
  -- list drawn anew); the number itself is written into the kept row (below)
  local n, best = 0, nil
  if Mode() == "near" then n, best = ns.MemPart("tracker nearby", NewNearby) end
  Put(n > 0)
  if P.dps then P.Mark("nearby") end
  Put(ns.PlayerLevel()) -- (23.10.) the footer's level and bar size; the XP itself only moves the bar (UpdateProgress)
  PutP(ns.Num(ns.Value(UnitXP, "player")))
  -- (17.10.) a new order alone rebuilds at most every ORDER_SECS (walking past quests: every second before)
  local orderNew = false
  local now = ns.Num(ns.Value(GetTime)) or 0
  if Mode() == "near" then
    if #list ~= #orderLast then orderNew = true else
      local lazy
      orderNew, lazy = P.OrderOff(orderLast)
      if lazy and not orderNew and orderAt and (now - orderAt >= P.ORDER_LAZY or now < orderAt) then orderNew = true end
    end
  end
  local changed = ns.MemPart("tracker signature", SigChanged)
  local progNew = ProgChanged()
  if orderNew and not changed and lastSig and orderAt and now - orderAt < (P.fast and P.ORDER_FAST or ORDER_SECS) and now >= orderAt then orderNew = false end
  -- (12.11.2026) in a fight the item buttons cannot follow their rows: a new order alone waits for its end (the fight's
  -- end rebuilds the list, ExtrasSig)
  if orderNew and not changed and lastSig and ns.db.trackerItemButtons and InCombatLockdown and InCombatLockdown() then orderNew = false end
  if not changed and not orderNew and lastSig and (not progNew or ns.MemPart("tracker progress", UpdateProgress, focus)) then
    ns.MemPart("tracker yards", UpdateYards)
    local b = best and math.floor(best / 10)
    if nearbyRow and b ~= nearbyB then nearbyB = b nearbyRow:SetValue(Yards(best), GOLD) end
    if nearbyRow and n > 0 and n ~= P.nearN then P.nearN = n nearbyRow:SetText(P.NewText(n), P.NEW_RGB) end
    if P.dps then P.Mark("texts") end
    return
  end
  lastSig = true
  ns.MemCount("tracker rebuild") -- (18.10.) how often the rows are made anew
  if #list > 0 and next(fq) then -- (13.11.2026) a quest that left the log is open again when you take it once more
    local inLog = {}
    for _, e in ipairs(list) do inLog[e.questID] = true end
    for id in pairs(fq) do if not inLog[id] then fq[id] = nil end end
  end
  progN, footerBar, cardH = 0, nil, nil
  ns.TrackerItemReset()
  nearbyRow, nearbyB = nil, nil
  orderAt = now
  do -- the order this build lists the quests in (tab "Nearby"; the other tabs do not ask)
    local nb = Mode() == "near" and #list or 0
    for i = 1, nb do orderLast[i] = list[i] end
    for i = #orderLast, nb + 1, -1 do orderLast[i] = nil end
    table.sort(orderLast, ByDistance)
  end
  for k in pairs(rows) do rows[k] = nil end
  panel:ClearRows()
  local width = (panel._width or 300) - 16
  -- (Daniel 12.10.: make the window bigger or smaller) how many quests the list shows (the handle, down and up)
  -- (09.12.2026) with the scroll zone all quests are built, the view shows Limit() of them; without it (an older
  -- DonCore) Limit() quests as before
  local zoned = panel.BeginScroll and true or false
  local view = Limit()
  local left = zoned and SCROLL_CAP or (view or math.huge)
  local more = 0
  local modeKey = Mode() .. (ns.db.trackerSortLevel and "L" or "")
  if scrollMode ~= modeKey then
    scrollMode = modeKey
    if panel.SetScrollOffset then panel:SetScrollOffset(0) end
  end
  local shown = 0
  local dgUsed = 0 -- (22.11.2026) rows of the dungeon's sections (count for the screen cap)
  local function Take()
    if left > 0 then
      left, shown = left - 1, shown + 1
      if zoned then panel:ScrollUnit() end
      return true
    end
    more = more + 1
    return false
  end
  Style.Content(panel, Tabs(), TAB_H, { inset = false }) -- (02.11.2026) the tabs over the whole width
  if dInst then dg.Switch(dInst) else
    for _, k in ipairs({ "seg_don", "seg_game" }) do if dg[k] and dg[k].Hide then dg[k]:Hide() end end
    dg.TitleBack()
  end
  -- (1.3.6) with a guide's compass (Leveldon) the guide shows the way: no card of our own, all quests listed
  if not ns.GuideActive() then
    local h = FillCard(focus, width)
    cardH = h
    card:Show()
    local holder = Style.Content(panel, card, h)
    if holder and holder.SetKeepWhenCollapsed then holder:SetKeepWhenCollapsed(ns.TrackerKeepsPicked()) end
    if focus then ns.TrackerItemSpot(holder, focus.questID) end
    -- (18.10., Daniel: "Leveldon off and reloaded, Questdon showed only one quest though more were in the log") the
    -- list was folded: only the card stays then, which looked like a list of one. A line under the card says how many
    -- more there are; a click opens the list. (23.12.2026) only when the card stays (trackerKeepPicked)
    local others = #list - (focus and 1 or 0)
    if ns.TrackerKeepsPicked() and panel.IsCollapsed and panel:IsCollapsed() and others > 0 then
      local fold = Style.Row(panel):SetText(L["+%d more quests"]:format(others), B.textHint or "textHint")
        :SetValue("+", B.textHint or "textHint")
        :SetOnClick(function() ns.FoldTracker(false) end)
        :SetTooltip(function() return L["Collapse or expand"] end)
      if fold.SetKeepWhenCollapsed then fold:SetKeepWhenCollapsed(true) end
    end
  else
    card.questID = focusID
  end
  -- (12.11.2026, Daniel chose: a row of its own at the top) an item in the bags that starts a quest you can take: its
  -- button stands beside this row; the row itself cannot use the item (only a protected button can)
  if starter then
    local title = starterQuest and ns.QuestTitle(starterQuest)
    if title == "?" then title = nil end
    local srow = Style.Row(panel):SetText(title and L["Starts a quest: %s"]:format(title) or L["Starts a quest"], { 0.96, 0.78, 0.26 })
      :SetGapBefore(4)
      :SetTooltip(function()
        return ns.ItemName(starter), { title and L["Starts a quest: %s"]:format(title) or L["Starts a quest"] },
          L["Click the quest button"] .. "\n" .. L["Right-click: hide this item (Options: Hidden quest items)"]
      end)
      -- (23.11.2026, Daniel: "option rechtklick zum ausblenden") row and button go for this item (ItemButton.lua)
      :SetOnClick(function(_, button) if button == "RightButton" and ns.HideStarter then ns.HideStarter(starter) end end)
    ns.TrackerItemSpot(srow, nil, starter)
  end
  -- (12.11.2026, Daniel at level 27 in Northshire, the quests around him not in "Nearby": "nearby low leavel quest zeigt
  -- er gar nicht an?"; he chose: the near ones always on top) in the tab "Nearby" a grey or finished quest within
  -- 300 yards is listed by its distance like the others; farther ones stay folded (grey) or below (finished)
  if zoned then panel:SetScrollView(view) panel:BeginScroll() end
  local nearTab = Mode() == "near"
  local greys, hiddenQ, rest = {}, {}, {}
  for _, e in ipairs(list) do
    local free = e.questID ~= focusID or ns.GuideActive()
    if hid[e.questID] and free then hiddenQ[#hiddenQ + 1] = e
    -- (13.11.2026, Daniel in Duskwood, a grey Duskwood quest 957 yards away folded under "Grey quests" while "Nearby"
    -- listed quests of other zones: "so würde ich denken, ich habe nicht mehr offen in duskwood") a grey quest of the
    -- zone you are in is listed too
    elseif e.grey and free and not (nearTab and not ns.db.trackerHideGrey and ns.TrackerClose(e, zt)) then greys[#greys + 1] = e
    else rest[#rest + 1] = e end
  end
  list = rest
  -- the folded line of grey quests at the bottom (click: show or hide them)
  local function Greys()
    if #greys == 0 or ns.db.trackerHideGrey then return end
    local open = ns.db.trackerGreyOpen
    local function Toggle() ns.db.trackerGreyOpen = not ns.db.trackerGreyOpen or nil ns.UpdateTracker(true) end
    local r = Style.Row(panel):SetText(L["Grey quests"] .. " (" .. #greys .. ")", B.textHint or "textHint")
      :SetGapBefore(4):SetOnClick(Toggle)
      :SetTooltip(function() return L["Grey quests"], { L["No XP left for your level."] }, L["Click: show or hide them."] end)
    -- (13.11.2026) the fold button on the left (DonCore Style 19) instead of "+" and "-" on the right
    if r.SetFoldButton then r:SetFoldButton(open, Toggle) else r:SetValue(open and "-" or "+", B.textHint or "textHint") end
    if open then
      table.sort(greys, function(a, b) return (a.level or 0) < (b.level or 0) end)
      for _, e in ipairs(greys) do RowFor(e, focusID):SetIndent(FoldS.IND) end
    end
  end
  -- the quests you hid (right-click menu), folded the same way
  local function HiddenLine()
    if #hiddenQ == 0 then return end
    local open = ns.db.trackerHiddenOpen
    local function Toggle() ns.db.trackerHiddenOpen = not ns.db.trackerHiddenOpen or nil ns.UpdateTracker(true) end
    local r = Style.Row(panel):SetText(L["Hidden quests"] .. " (" .. #hiddenQ .. ")", B.textHint or "textHint")
      :SetGapBefore(4):SetOnClick(Toggle)
      :SetTooltip(function() return L["Hidden quests"], nil, L["Click: show or hide them."] end)
    if r.SetFoldButton then r:SetFoldButton(open, Toggle) else r:SetValue(open and "-" or "+", B.textHint or "textHint") end
    if open then
      for _, e in ipairs(hiddenQ) do RowFor(e, focusID):SetIndent(FoldS.IND) end
    end
  end
  -- (18.10., Daniel: "fold single sections of the list, e.g. the finished quests; folded they move down with their
  -- header") a click on a section's header folds it; folded sections stand at the bottom, header and count only
  local folded = type(ns.db.trackerFolded) == "table" and ns.db.trackerFolded or {}
  local foldedLater = {}
  local function Fold(key)
    local z = key:match("^z:(.*)$")
    if z then -- (13.11.2026) a zone: folded unless opened; the zone you are in open unless folded by hand
      if z == here then
        FoldS.shut = FoldS.shut ~= z and z or nil
      else
        local o = type(ns.db.trackerZoneOpen) == "table" and ns.db.trackerZoneOpen or {}
        o[z] = not o[z] or nil
        ns.db.trackerZoneOpen = next(o) and o or nil
      end
      ns.UpdateTracker(true)
      return
    end
    local f = type(ns.db.trackerFolded) == "table" and ns.db.trackerFolded or {}
    f[key] = not f[key] or nil
    ns.db.trackerFolded = next(f) and f or nil
    ns.UpdateTracker(true)
  end
  local function Head(text, key, count, open, fn)
    local h = Style.Header(panel, (Kit and not Game()) and Kit.Upper(text) or text)
    if h and h.SetFold then h:SetFold(open, count, fn or function() Fold(key) end) end
    return h
  end
  -- (22.11.2026, Daniel with a picture of "By zone": "ich kann die liste zonenansicht nicht kleiner machen"; chosen: a folded
  -- head counts as a row) the folded heads take rows from the handle's limit like quests; what does not fit stands
  -- under "+n more zones" and the mouse wheel scrolls to it
  local function FoldedHeads()
    local before = more
    for _, f in ipairs(foldedLater) do
      if Take() then Head(f[1], f[2], f[3], false) end
    end
    if more > before then
      Style.Row(panel):SetText(L["+%d more zones"]:format(more - before), B.textHint or "textHint"):SetIndent(FoldS.IND)
    end
    scrollMore = more
  end
  if Mode() == "near" then
    local done, others = {}, {}
    for _, e in ipairs(list) do
      if e.questID ~= focusID or ns.GuideActive() then
        -- (13.11.2026, Daniel: "vll sollte man ready to turn in nicht verstecken sondern ganz natürlich mit in die
        -- liste?", "vorher hat er ja lieber die 5000yards entfernten angezeigt"; chosen: by distance only) a finished
        -- quest stands among the others by its distance, no section of its own in this tab any more
        others[#others + 1] = e
      end
    end
    local function ByDist(a, b)
      if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
      if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
      return (a.title or "") < (b.title or "")
    end
    table.sort(done, ByDist)
    table.sort(others, ByDist)
    local function Group(head, list2, key)
      if #list2 == 0 then return end
      if folded[key] then foldedLater[#foldedLater + 1] = { head, key, #list2 } return end
      local headed = false
      for _, e in ipairs(list2) do
        if Take() then
          if not headed then Head(head, key, #list2, true) headed = true end
          -- (13.11.2026, Daniel to two pictures: "bei dem einen gar nicht eingerückt und bei dem style don halbherzig
          -- eingerückt die + und -") a quest under a head: its button starts where the head's words start
          local row = RowFor(e, focusID):SetIndent(FoldS.IND)
          NeedleRow(row, e)
          -- (13.11.2026) the Don look: the button folds the row's second line away (DonRow)
          if Game() then QuestLines(e, row) elseif row.SetFoldButton then FoldS.Spot(row, e) end
        end
      end
    end
    -- (02.11.2026, Daniel: "das was fertig ist, sollte nach unten wandern, wenn noch andere quests aktiv sind")
    Group(L["Nearby"], others, "near")
    Group(L["Ready to turn in"], done, "done")
    if more > 0 then Style.Row(panel):SetText(L["+%d more quests"]:format(more), B.textHint or "textHint"):SetIndent(FoldS.IND) end
    scrollMore = more
    if dOn then dgUsed = dg.Sections(dInst, #dg.buf, left) or 0 end -- (21.11.2026) "Can be picked up" below the dungeon's quests; (22.11.) within the rows left
    FoldedHeads()
    Greys()
    HiddenLine()
    if zoned then panel:EndScroll() end
    if n > 0 then
      nearbyRow, nearbyB = Style.Row(panel), best and math.floor(best / 10)
      P.nearN = n
      nearbyRow:SetText(P.NewText(n), P.NEW_RGB)
        :SetValue(Yards(best), B.goldLight or "accent"):SetIcon("Interface\\GossipFrame\\AvailableQuestIcon"):SetGapBefore(4)
    end
  else
    local shown = {}
    for _, e in ipairs(list) do if e.questID ~= focusID or ns.GuideActive() then shown[#shown + 1] = e end end
    if ns.db.trackerSortLevel then
      table.sort(shown, function(a, b)
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return (a.title or "") < (b.title or "")
      end)
    end
    -- a zone's quests counted for its header; a folded zone goes to the bottom
    local inZone = {}
    if not ns.db.trackerSortLevel then
      -- (13.11.2026, Daniel: "by zone sollte immer zuerst die zone öffnen, in der man drin ist ansonsten die
      -- nächstgelegene") that zone's quests first; it is open even when it was folded, until you fold it yourself
      if here then
        local first, others = {}, {}
        for _, e in ipairs(shown) do
          if (e.zone or L["Other"]) == here then first[#first + 1] = e else others[#others + 1] = e end
        end
        for _, e in ipairs(others) do first[#first + 1] = e end
        shown = first
      end
      for _, e in ipairs(shown) do local z = e.zone or L["Other"] inZone[z] = (inZone[z] or 0) + 1 end
      local kept = {}
      for _, e in ipairs(shown) do
        local z = e.zone or L["Other"]
        local open
        if z == here then open = FoldS.shut ~= z
        else open = type(ns.db.trackerZoneOpen) == "table" and ns.db.trackerZoneOpen[z] or false end
        if not open then
          if inZone[z] > 0 then foldedLater[#foldedLater + 1] = { z, "z:" .. z, inZone[z] } inZone[z] = -inZone[z] end
        else kept[#kept + 1] = e end
      end
      shown = kept
    end
    local zone = false -- (18.10.) not nil: quests without a zone first get their "Other" header too
    for _, e in ipairs(shown) do
     if Take() then
      if not ns.db.trackerSortLevel and e.zone ~= zone then
        zone = e.zone
        local z = zone or L["Other"]
        Head(z, "z:" .. z, inZone[z], true)
      end
      local row = Style.Row(panel):SetGapBefore(Game() and GAME_GAP or QUEST_GAP) -- (18.10.) the zone and level tabs too
      if not ns.db.trackerSortLevel then row:SetIndent(FoldS.IND) end -- (13.11.2026) under its zone's head, indented
      if Game() then GameRow(row, e) else
        -- (02.11.2026) a Don row without the second line: badge, map colour, title; the objectives follow below
        row:SetText((e.title or "") .. ns.GroupTag(e.questID), e.complete and COMPLETE_TEXT or CREAM)
        local lv = e.level and e.level > 0 and e.level or nil
        row:SetBadge("[" .. (lv and tostring(lv) or "?") .. "]", LevelRGB(lv, e.questID), true) -- (Daniel 02.11.2026) the level in its colour, no box, as on the card
        row:SetMark(MarkRGB(e.questID))
      end
      ns.TrackerItemSpot(row, e.questID)
      row:SetTooltip(function() return ns.TrackerQuestTooltip(row, e) end)
      row:SetOnClick(function(_, button)
        if ns.TrackerShiftClick(e.questID, button) then return end
        if button == "RightButton" then ShowQuestMenu(e) return end
        Pick(e.questID)
      end)
      QuestLines(e, row)
     end
    end
    if more > 0 then Style.Row(panel):SetText(L["+%d more quests"]:format(more), B.textHint or "textHint"):SetIndent(ns.db.trackerSortLevel and 0 or FoldS.IND) end
    scrollMore = more
    if dOn then dgUsed = dg.Sections(dInst, #dg.buf, left) or 0 end -- (21.11.2026) "Can be picked up" below the dungeon's quests; (22.11.) within the rows left
    FoldedHeads()
    Greys()
    HiddenLine()
  end
  if zoned then panel:EndScroll() end -- (09.12.2026) the rows below (footer) stand under the scroll zone
  P.rowsAll = shown + more -- (22.11.2026) quests and folded heads, where the handle starts and ends
  Extras()
  Footer()
  if P.dps then P.Mark("draw") end
  panel:Relayout() -- (09.12.2026) the scroll zone keeps its offset; a shorter list moves it back up (DonCore)
  CapToScreen(math.min(shown, view or shown) + dgUsed)
  if P.dps then P.Mark("layout") end
  if ns.SyncListItems then ns.SyncListItems() end -- (12.11.2026) the item buttons to their new rows (not in a fight)
  if P.dps then P.Mark("items") end
end

-- the small needles of the rows (5 times a second, no rebuild)
local function TurnNeedles()
  if not panel or not panel:IsShown() then return end
  local facing = ns.Num(ns.Value(GetPlayerFacing))
  if not facing then return end
  if not ns.PlayerWorld then return end
  local pc, pn, pw = ns.PlayerWorld() -- (all three: "a and f()" would keep only the first)
  if not pc then return end
  for _, r in ipairs(rows) do
    local _, bearing = ns.DistanceFrom(pc, pn, pw, r.target)
    if bearing and r.row.icon and r.row.icon.SetRotation then pcall(r.row.icon.SetRotation, r.row.icon, -(bearing + facing)) end
  end
end
ns.TrackerTurnNeedles = TurnNeedles -- (tests)

-- (1.3.6, Daniel 12.10.: both windows open at once, "dock it") With a guide window (Leveldon, QuestdonAPI.SetGuideFrame)
-- our list hangs right under it, as wide as it, and moves with it; it is not dragged on its own then. Without
-- the guide window it goes back to its own place and width.
local docked = false
local function Dock()
  if not panel then return end
  local g = ns.guideFrame
  local want = ns.db.trackerDock ~= false and type(g) == "table" and g.IsShown and g:IsShown() or false
  if want then
    local gs = ns.Num(ns.Value(g.GetEffectiveScale, g)) or 1
    local ts = ns.Num(ns.Value(panel.GetEffectiveScale, panel)) or 1
    local w = math.floor((ns.Num(g._width) or 300) * gs / ts + 0.5)
    if w > 0 and panel._width ~= w then panel:SetPanelWidth(w) lastSig = nil end
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", g, "BOTTOMLEFT", 0, -3)
    if not docked then docked = true panel:SetLocked(true, true) end
  elseif docked then
    docked = false
    panel:ApplySettings()
    panel:SetPanelWidth(TrackerWidth())
    lastSig = nil
  end
end
ns.TrackerDock = Dock
function ns.ResetTrackerPosition() if panel then panel:ResetPosition() Dock() end end
-- (06.11.2026, CurseForge brandonoboikovitz: the list gone, /qd list did not bring it back) /qd list reset: on, shown,
-- not folded, its place, size and lines as new, Blizzard's tracker hidden again
function ns.RescueTracker()
  local db = DB()
  db.tracker, db.trackerShown, db.trackerHideBlizz, db.trackerLines = true, true, true, nil
  db.trackerScale = nil
  if panel then
    panel:ResetPosition()
    if panel.SetCollapsed then panel:SetCollapsed(false) end
    if panel.ApplySettings then panel:ApplySettings() end
    Dock()
  end
  ns.SyncArrowWithList()
  ns.UpdateTracker(true)
  ns.Print(L["Quest list reset: on, at its place, full size."])
end
function ns.TrackerDocked() return docked end -- (tests)

function TK.Update(force)
  if force then lastSig = nil availGen = availGen + 1 end -- (review 5) a forced update works the quests out again
  if DB().tracker == false then
    if panel:IsShown() then panel:FadeOut() end
    ApplyBlizzTracker()
    if ns.ApplyArrowLook then ns.ApplyArrowLook() end
    return
  end
  Dock()
  if TK.dps then TK.Mark("dock") end
  -- (Questdon review 1) closed with its X: not built every second (all objective points of all quests)
  if not panel:IsShown() and DB().trackerShown == false then ApplyBlizzTracker() return end
  Build()
  if not panel:IsShown() and DB().trackerShown ~= false then
    panel:FadeIn()
    if ns.ApplyArrowLook then ns.ApplyArrowLook() end -- (1.3.7) the arrow runs for the list's compass
  end
  ApplyBlizzTracker()
  if TK.dps then TK.Mark("blizz") end
end
-- (22.11.2026, second report) with DonMonitor the pass names its slowest step (TK.Begin above); the ticker's pass
-- measures itself (TK.ticking)
function ns.UpdateTracker(force)
  if not panel then return end
  local mine = not TK.ticking and TK.Begin()
  TK.Update(force)
  if mine then TK.End() end
end

-- (22.11.2026, Ruckler, DonMonitor report: ticker Tracker.lua:2616 avg 11.8 ms every second, in and out of a fight)
-- The 1 s ticker's pass. It was the whole ns.UpdateTracker: every quest's nearest point out of all its spawn points,
-- the timers, the signature of some hundred values, the order, the available quests around, then mostly "nothing
-- changed". Now it asks first whether anything it alone would notice changed; if not, it only docks the list and
-- looks after Blizzard's tracker (as every second before). The whole pass still runs when
--   the player moved MOVE_YARDS or the log or level changed (TK.Still), at the latest after STILL_SECS,
--   a rebuild is due (lastSig), the list is off, closed or not shown yet,
--   a timed quest counts down (soonest), a fight began or ended (ExtrasSig), you are in a group (its progress
--   comes without a message), the arrow's quest or the game's tracked quest changed (FocusID), a guide's window.
-- Real changes come through the refresh part "tracker" (events) and ns.UpdateTracker(true) as before.
function TK.Keys()
  local t = ns.ArrowTarget and ns.ArrowTarget()
  local st = C_SuperTrack and ns.Num(ns.Value(C_SuperTrack.GetSuperTrackedQuestID)) or false
  return ns.True(ns.Value(InCombatLockdown)), type(t) == "table" and t.questID or false, st, ns.GuideActive()
end
function ns.TrackerTick()
  if not panel then return end
  TK.ticking = true -- (an error in the pass leaves it set: the next tick puts it right)
  local mon = TK.Begin()
  local fight, arrow, st, guide = TK.Keys()
  if lastSig and DB().tracker ~= false and panel:IsShown() and not soonest
      and fight == TK.fight and arrow == TK.arrow and st == TK.super and guide == TK.guide
      and not (ns.PartyMemberCount and ns.PartyMemberCount() > 0) then
    Dock()
    if mon then TK.Mark("dock") end
    if lastSig and TK.Still() then
      TK.stats.still = TK.stats.still + 1
      if mon then TK.Mark("still") end
      ApplyBlizzTracker()
      if mon then TK.Mark("blizz") TK.End() end
      TK.ticking = false
      return
    end
  end
  TK.fight, TK.arrow, TK.super, TK.guide = fight, arrow, st, guide
  TK.stats.full = TK.stats.full + 1
  TK.pass = true
  ns.UpdateTracker()
  TK.pass = false
  if mon then TK.End() end
  TK.ticking = false
end
function ns.TrackerTickStats() return TK.stats end -- (tests)

-- (Questdon review 4) the arrow window stands in for the list's compass while the list is off or closed, and goes
-- again when the list comes back if Questdon switched it on (two arrows before); an arrow you switched on stays
-- (Questdon review 5) the list shows the way only with its compass on: the compass switched off counts like the list
-- closed (before, the list's sync took the arrow away while the compass was off: no direction at all)
local function SyncArrowData(db)
  -- (05.11.2026) "Show the way with: None": no arrow stands in for the list
  if db.noWay then
    if db.arrowAuto then db.arrow, db.arrowAuto = false, nil end
    return
  end
  local listShowsWay = db.tracker ~= false and db.trackerShown ~= false and db.trackerCompass ~= false
  if not listShowsWay then
    if not db.arrow then db.arrow, db.arrowAuto = true, true end
  elseif db.arrowAuto then
    db.arrow, db.arrowAuto = false, nil
  end
end
ns.SyncArrowData = SyncArrowData
function ns.SyncArrowWithList()
  local db = DB()
  SyncArrowData(db)
  if ns.UpdateRecipeList then ns.UpdateRecipeList() end
  if ns.ApplyArrow then ns.ApplyArrow() end
  if ns.RefreshSettingsUI then pcall(ns.RefreshSettingsUI) end
end

function ns.ToggleTracker()
  local db = DB()
  -- (Questdon review 3) closed with its X ("/qd list brings it back"): back on, not switched off
  if db.tracker ~= false and db.trackerShown == false then
    db.trackerShown = true
    ns.SyncArrowWithList()
    ns.UpdateTracker(true)
    ns.Print(L["Quest list on."])
    return
  end
  db.tracker = db.tracker == false
  if db.tracker then db.trackerShown = true end
  -- (Questdon review 4) without the list its compass is gone: the arrow comes back, and goes with the list's return
  ns.SyncArrowWithList()
  ns.UpdateTracker(true)
  ns.Print(db.tracker and L["Quest list on."] or L["Quest list off: Blizzard's quest tracker is back."])
end
-- (25.10., Daniel: "can the quest list be switched off quickly?") a key for it (Bindings.xml); not in combat lockdown
-- trouble: the list is no secure frame
QuestdonToggleList = function() if ns.ToggleTracker then ns.SafeCall("list key", ns.ToggleTracker) end end
function ns.TrackerFrame() return panel end
function ns.TrackerCard() return card end -- (tests)

-- (22.11.2026, a player via Daniel: "Ctrl + mausrad macht nur größer", the window then too big to reach the handle) The
-- game scales a frame around its anchor's offsets: smaller moved the title bar away from the cursor, the next wheel turn
-- hit the list (scrolling) instead, only bigger kept working. The anchor's screen point stays now (offsets times old
-- scale through new scale) and is saved like after a drag. Docked under Leveldon the anchor is Leveldon's.
function ns.TrackerScale(scale, silent)
  if not panel then return end
  local s0 = ns.Num(panel._scale) or 1
  local ok, point, rel, relPoint, x, y = pcall(panel.GetPoint, panel, 1)
  panel:SetPanelScale(scale, silent)
  local s1 = ns.Num(panel._scale) or 1
  if docked or not ok or type(point) ~= "string" or s1 == s0 or (rel ~= nil and rel ~= UIParent) then return end
  x, y = (tonumber(x) or 0) * s0 / s1, (tonumber(y) or 0) * s0 / s1
  panel:ClearAllPoints()
  panel:SetPoint(point, UIParent, relPoint or point, x, y)
  if DB().trackerPos ~= nil or point:find("^TOP") then
    DB().trackerPos = { point, relPoint or point, math.floor(x + 0.5), math.floor(y + 0.5) }
  end
end

-- (1.3.6) Shift + mouse wheel over the title bar: the background's opacity, down to nothing
local function WheelAlpha(_, delta)
  if not panel then return end
  -- Ctrl + mouse wheel: text size (the whole window, 60 to 160 %, saved as trackerScale)
  if IsControlKeyDown and IsControlKeyDown() then
    ns.TrackerScale((panel._scale or 1) + (delta > 0 and 0.05 or -0.05))
    lastSig = nil
    Dock()
    return
  end
  if not (IsShiftKeyDown and IsShiftKeyDown()) then return end
  local a = tonumber(DB().trackerAlpha) or Style.DEFAULT_ALPHA
  a = math.max(0, math.min(1, a + (delta > 0 and 0.1 or -0.1)))
  panel:SetBackgroundAlpha(a)
end

-- (Daniel 12.10.: "only Questdon open, no way to make the window bigger or smaller") The handle at the
-- bottom right, as in Leveldon: right and left the width (240 to 600), down and up how many quests the
-- list shows (all when dragged past the last). Ctrl + mouse wheel: text size. (1.3.8, Daniel 15.10.: "the list
-- movable in height too, the width given by the docked Leveldon") Docked under Leveldon the handle sets only how
-- many quests show; the width is Leveldon's.
local function Cursor()
  local x, y = GetCursorPosition()
  local sc = ns.Num(ns.Value(panel.GetEffectiveScale, panel)) or 1
  return (tonumber(x) or 0) / sc, (tonumber(y) or 0) / sc
end
local function ApplySize(w, lines, total)
  w = math.max(MIN_W, math.min(MAX_W, math.floor((tonumber(w) or 300) + 0.5)))
  if docked then w = panel._width or w else ns.db.trackerWidth = w end
  if lines then
    lines = math.max(1, math.min(MAX_LINES, math.floor(lines)))
    if total and lines >= total then lines = nil end -- past the last: all of them
  end
  ns.db.trackerLines = lines
  if panel._width ~= w then panel:SetPanelWidth(w) end
  lastSig = nil
  Build()
end
ns.TrackerApplySize = ApplySize -- (tests)

-- (11.12.2026, Daniel's DonMonitor report: Questdon 15 to 50 ms in 37 frames in a row, Feralas 08:26:31, no slow call
-- noted) dragging the handle built the whole list anew in every frame the width moved by a pixel, outside every
-- SafeCall. Now at most every DRAG_EVERY seconds; a change in between waits (pending) and the release applies it.
local DRAG_EVERY = 0.1
local function DragStep(self, final)
  local d = self._drag
  if not d then return end
  local cx, cy = Cursor()
  local w = math.floor(d.w + (cx - d.x) + 0.5)
  local lines = d.lines + math.floor((d.y - cy) / ROW + 0.5)
  w = docked and (panel._width or w) or math.max(MIN_W, math.min(MAX_W, w))
  local cur = tonumber(ns.db.trackerLines) or d.total
  local want = (lines >= d.total) and d.total or math.max(1, lines)
  if w == panel._width and want == cur then d.pending = nil return end
  local now = tonumber(GetTime and GetTime()) or 0
  if not final and d.at and now - d.at < DRAG_EVERY then d.pending = true return end
  d.at, d.pending = now, nil
  ApplySize(w, lines, d.total)
end

function ns.TrackerAttachGrip()
  if grip or not panel then return grip end
  grip = CreateFrame("Button", "QuestdonTrackerGrip", panel)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -3, 3)
  if grip.SetFrameLevel and panel.GetFrameLevel then grip:SetFrameLevel((panel:GetFrameLevel() or 60) + 30) end
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:EnableMouse(true)
  if grip.EnableMouseWheel then grip:EnableMouseWheel(true) end
  grip:SetScript("OnMouseWheel", WheelAlpha)
  grip:SetScript("OnEnter", function(self)
    Style.Tooltip(self, L["Window size"], { docked and L["Drag down and up: how many quests. The width follows Leveldon."]
      or L["Drag: width (right, left) and how many quests (down, up)."],
      L["Ctrl + mouse wheel: text size."], L["Shift + mouse wheel: background opacity."] })
  end)
  grip:SetScript("OnLeave", function(self) if Style.HideTooltip then Style.HideTooltip(self) end end)
  grip:SetScript("OnMouseDown", function(self)
    -- the top left corner stays where it is while the size changes (docked: it hangs under Leveldon anyway)
    local l, t = panel:GetLeft(), panel:GetTop()
    if l and t and not docked then
      panel:ClearAllPoints()
      panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
      ns.db.trackerPos = { "TOPLEFT", "BOTTOMLEFT", math.floor(l + 0.5), math.floor(t + 0.5) }
    end
    local x, y = Cursor()
    -- (22.11.2026) the rows of the last build (quests and folded zone heads), not only the quests: in "By zone" with
    -- folded zones the handle started far above what showed and dragging up changed nothing
    local total = tonumber(TK.rowsAll) or #Entries()
    -- (05.11.2026, Daniel: "nach dem neu einloggen liste voll aufgeklappt") a list without a saved size shows all its
    -- quests: the handle starts from all of them. It started from 0 before (math.huge - math.huge), so the first drag,
    -- even one only in width, cut the list to 1 quest.
    self._drag = { x = x, y = y, w = panel._width or TrackerWidth(), lines = Limit() or total, total = total }
    self:SetScript("OnUpdate", function() DragStep(self) end)
  end)
  grip:SetScript("OnMouseUp", function(self)
    self:SetScript("OnUpdate", nil)
    if self._drag and self._drag.pending then DragStep(self, true) end
    self._drag = nil
  end)
  if panel.SetGrip then panel:SetGrip(grip) end -- (18.10.) hidden while folded, its own space
  return grip
end

-- (17.10., Daniel: "an option to hide background and borders") trackerPlain: the window without its background,
-- frame and title bar background, and the quest card without its gold fill and edge; text, compass and the title
-- bar's buttons stay
-- (12.11.2026) trackerGame with it: the game look (DonCore Style minor 16, panel:SetGameLook), the head says "Quests",
-- the card loses its gold mark and line too, and the list is built anew in the other look
local gameApplied
function ns.ApplyTrackerChrome()
  local plain = ns.db and ns.db.trackerPlain == true
  local game = Game()
  if panel then
    if panel.SetGameLook then panel:SetGameLook(game, plain) elseif panel.SetChromeHidden then panel:SetChromeHidden(plain) end
    if panel.SetButtonsFaded and not game then panel:SetButtonsFaded(false) end
    panel:SetTitle(game and (rawget(_G, "QUESTS_LABEL") or L["Quests"]) or "QUESTDON")
    -- (17.11.2026, Daniel: "eine blizzard option fuer mit und ohne hintergrund und frame") look 4: the game look on the
    -- game's tooltip box (DonCore Blizz PanelLook, as Dropdon's small window); the box follows the background opacity
    local box = game and DB().trackerGameBox == true
    local Bz = box and LibStub("DonCore-1.0"):Get("Blizz", 5)
    -- without the game's templates (an older client) the box fails: the game look without it, no error
    if box and Bz and Bz.PanelLook and pcall(Bz.PanelLook, panel, true) then
      panel:SetGameLook(true, plain)
      panel:SetBackgroundAlpha(tonumber(DB().trackerAlpha) or Style.DEFAULT_ALPHA)
    elseif panel.bzBox then
      panel.bzBox:Hide()
      panel.blizzLook = nil
    end
  end
  if card then
    for _, t in ipairs({ card.bg, card.edge[1], card.edge[2], card.edge[3], card.edge[4] }) do
      if plain then t:Hide() else t:Show() end
    end
    -- (13.11.2026) the gold bar on the left stays in the game look: it marks the picked quest
    card.mark:Show()
    if game then card.under:Hide() else card.under:Show() end
  end
  if gameApplied ~= nil and gameApplied ~= game and panel then lastSig = nil ns.QueueRefresh("tracker") end
  gameApplied = game
end
-- (12.11.2026) the look as one number for the options and the start window: 1 Don, 2 Don without background, 3 like the game
-- (17.11.2026) 4 like the game with background and frame (trackerGameBox); db.trackerLook keeps the number for the
-- dropdown in the game's settings (DonCore Settings 5 shows a choice with options there)
-- (18.11.2026, Daniel zum Dropdown: "Die Optionen wirken so undurchdacht"; gewaehlt: Questdon / Blizzard, je mit und
-- ohne) the names say the style and whether it has its box, and every place lists them in the same order: Questdon,
-- Questdon transparent, Blizzard, Blizzard transparent. The numbers stay (saved settings): LOOK_ORDER is the order
-- shown, LOOK_NAMES[number] the name.
ns.LOOK_ORDER = { 1, 2, 4, 3 }
ns.LOOK_NAMES = { "Questdon", "Questdon, transparent", "Blizzard, transparent", "Blizzard" }
function ns.TrackerLook()
  local db = DB()
  if db.trackerPlain == true and db.trackerGame == true then return db.trackerGameBox == true and 4 or 3 end
  return db.trackerPlain == true and 2 or 1
end
function ns.SetTrackerLook(i)
  local db = ns.db
  if not db then return end
  i = tonumber(i) or 1
  if i < 1 or i > 4 then i = 1 end
  db.trackerPlain, db.trackerGame = (i >= 2), (i >= 3) or nil
  db.trackerGameBox = (i == 4) or nil
  db.trackerLook = i
  ns.ApplyTrackerChrome()
  ns.UpdateTracker(true)
  if ns.UpdateRecipeList then ns.UpdateRecipeList() end
  if ns.RefreshSettingsUI then ns.RefreshSettingsUI() end
end
-- (12.11.2026) the game look: the head's buttons only while the mouse is over the list (the fold button stays)
local function FadeButtons()
  if not (panel and panel.SetButtonsFaded and Game()) then return end
  panel:SetButtonsFaded(not ns.True(ns.Value(panel.IsMouseOver, panel)))
end

-- (17.11.2026) the X of the list (was inline in Create; a gamepad test module that used it was withdrawn the same day:
-- reporting the list to the game's GamepadMode tainted the game's gamepad code, docs/handover doncore.md)
local function CloseList(p)
  ns.db.trackerShown = false
  ns.SyncArrowWithList() -- (review 4) closed with its X: the arrow shows the way meanwhile
  p:FadeOut()
  -- (11.12.2026, Daniel: the list gone in Barrow Deeps, only /qd list reset brought it back) say how it comes back
  ns.Print(L["Quest list closed. /qd list brings it back."])
  ns.After(0.3, function() ApplyBlizzTracker() if ns.ApplyArrowLook then ns.ApplyArrowLook() end end)
end

local function Create()
  card = CreateCard()
  panel = Style.Panel("QuestdonTracker", UIParent, {
    -- (02.11.2026, StyleKit 2) the Don look: 28 px head with the mark, gold frame
    look = "don", logo = LOGO,
    title = "QUESTDON", width = TrackerWidth(),
    close = true, collapse = true,
    closeTooltip = L["Hide the quest list (/qd list brings it back)"],
    buttons = {
      -- (Daniel 12.10.: "a button up top for the options too")
      -- (01.11.2026) the cog of every Don addon (DonCore Options, Style.Panel donOptions)
      { key = "options", donOptions = "Questdon", hint = L["/qd opens them too."] },
      { key = "read", kind = "qdRead", tooltip = { L["Read the whole quest"] },
        onClick = function() local id = card and card.questID if id then ns.ShowQuestText(id) end end },
      -- (1.3.8) the quest book button of the old window
      { key = "book", kind = "qdZoneList", tooltip = { L["Quest book"], nil, L["Your journal, the quests of the zone and a search over all quests. /qd journal, /qd zone"] },
        onClick = function() if ns.ToggleQuestBook then ns.ToggleQuestBook() end end },
    },
    get = Get, set = Set,
    defaultPoint = { "TOPRIGHT", "TOPRIGHT", -60, -240 },
    onCollapse = function() ns.TrackerFoldChanged() end, -- ListFold.lua
    onClose = CloseList,
  })
  if panel._header and panel._header.EnableMouseWheel then
    panel._header:EnableMouseWheel(true)
    panel._header:SetScript("OnMouseWheel", WheelAlpha)
    -- (29.10.2026, round 8 of the critique: nobody finds the wheel) the title bar says what it does
    panel._header:SetScript("OnEnter", function(self)
      local lines = { L["Ctrl + mouse wheel: text size."], L["Shift + mouse wheel: background opacity."] }
      if not docked then table.insert(lines, 1, L["Drag to move."]) end
      Style.Tooltip(self, L["Quest list"], lines)
    end)
    panel._header:SetScript("OnLeave", function(self) if Style.HideTooltip then Style.HideTooltip(self) end end)
  end
  -- (20.10., Daniel) the mouse wheel on the list: scroll through the quests when not all fit (the header's wheel stays the opacity)
  if panel.EnableMouseWheel then
    panel:EnableMouseWheel(true)
    -- (09.12.2026, Daniel: like a document) the wheel moves the scroll zone by pixels, no new build; the item buttons
    -- follow their rows (out of a fight; in one they wait as when the list changes)
    panel:SetScript("OnMouseWheel", function(_, delta)
      if not (panel.ScrollBy and tonumber(delta)) then return end
      if panel:ScrollBy(-delta * SCROLL_STEP) then
        if ns.SyncListItems then ns.SyncListItems() end
      end
    end)
  end
  ns.TrackerAttachGrip()
  ns.ApplyTrackerChrome()
  ns.UpdateTracker(true)
end

-- (24.11.2026) the refresh part keeps the nearest points of the quests whose state did not change (Entries, "sure")
ns.RegisterRefresh("tracker", function()
  TK.refresh = true
  ns.UpdateTracker()
  TK.refresh = false
end)
local function Queue() ns.QueueRefresh("tracker") end

ns.OnInit(function()
  -- (17.11.2026) the gamepad test module is gone: its saved switch with it
  if ns.db then ns.db.gamepad, ns.db.gamepadOffV1117 = nil, nil end
  Create()
  -- (24.11.2026, Ruckler, DonMonitor report from the laptop: Questdon 8 to 12 ms in a frame nearly every second, few
  -- single calls of 8 ms) one 0.2 s ticker for the list in five beats instead of a 1 s and a 0.2 s ticker that met in
  -- one frame every now and then: the first beat is the 1 s pass (distances, 22.11.2026: only when something moved)
  -- with the needles, the other four the needles, the buttons' fading, the item buttons and one nearest point
  -- (TK.Slice). It starts TK.PHASE seconds after the others: Questdon's other tickers of 1 s and 0.5 s are all made in
  -- this same frame at login, and the pass now falls between them (0.25 s after them) instead of on top of them.
  ns.After(TK.PHASE, function()
    ns.NewTicker(0.2, function()
      TK.beat = TK.beat % 5 + 1
      ns.SafeCall("trackerNeedles", TurnNeedles)
      if TK.beat == 1 then
        ns.TrackerTick() -- (last: its slow step, ns.slowDetail, is read when the ticker's call ends)
        return
      end
      ns.SafeCall("trackerButtons", FadeButtons)
      -- (12.11.2026) the item buttons follow the list: moved, folded, faded, closed (they hang on UIParent, not on it)
      if ns.SyncListItems then ns.SafeCall("trackerItems", ns.SyncListItems) end
      ns.SafeCall("trackerSlice", TK.Slice)
    end)
  end)
  -- (31.10.2026, LEISTUNG_PRUEFUNG B9) no own 0.5 s ticker for Blizzard's tracker any more: ns.UpdateTracker applies it
  -- on every refresh (quest log, zone, bags, group ...) and with the distances every second, which also catches the
  -- game showing it again; PLAYER_REGEN_ENABLED below after a fight
  ns.After(0, function() ns.UpdateTracker(true) end)
end)
ns.On("QUEST_LOG_UPDATE", Queue)
ns.On("SUPER_TRACKING_CHANGED", Queue)
ns.On("ZONE_CHANGED_NEW_AREA", Queue)
ns.On("PLAYER_ENTERING_WORLD", Queue)
ns.On("PLAYER_XP_UPDATE", Queue)
ns.On("BAG_UPDATE_DELAYED", function() TK.bagGen = TK.bagGen + 1 Queue() end) -- (1.3.8) quest items without quest; (24.11.2026) the kept points that depend on the bags
ns.On("GROUP_ROSTER_UPDATE", Queue) -- (1.3.8) group progress
ns.On("PLAYER_REGEN_ENABLED", function() ApplyBlizzTracker() end)
-- (15.11.2026) a recipe tracked or untracked: Blizzard's frame back with its recipes, or hidden again
local function RecipesChanged() recipeFlag = nil ApplyBlizzTracker() end
ns.On("TRACKED_RECIPE_UPDATE", function() RecipesChanged() ns.After(0.3, RecipesChanged) end)
ns.On("PLAYER_ENTERING_WORLD", function() ns.After(1, RecipesChanged) end)
