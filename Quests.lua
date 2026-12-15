local _, ns = ...
local C_QuestLog = ns.QL or C_QuestLog -- (25.10.2026) Era shims, Core.lua ApiProxy
local L = ns.L

-- (1.3.5, Daniel 10.10.) Repeatable quests (hand in more cloth, again and again) are never
-- turned in automatically: the dialog comes back after each turn-in, so it would hand in every
-- stack. The data's flag or the client's own "repeatable" answer.
-- (Questdon review 3) the client's flag is remembered for the quest (this session): the progress and reward dialogs
-- that follow have only the quest ID, and a repeatable quest the data does not flag was handed in stack after stack
-- (review 4) kept in the saved variables, so the map hides its ! like that of a repeatable quest of the data
local function Repeatable(questID, clientFlag)
  questID = ns.Num(questID)
  if clientFlag ~= nil and (not ns.Usable(clientFlag) or clientFlag == true) then
    if questID and clientFlag == true and ns.db then
      ns.db.clientRepeatable = type(ns.db.clientRepeatable) == "table" and ns.db.clientRepeatable or {}
      ns.db.clientRepeatable[questID] = true
    end
    return true
  end
  return questID ~= nil and questID > 0 and ns.IsRepeatableQuest and ns.IsRepeatableQuest(questID) or false
end
ns.SkipAutoTurnIn = Repeatable

-- (12.12.2026, Daniel at Archmage Celindra, More Unstable Magic: "gibt nicht selbstständig ab"; chose a switch, off by
-- default) "Also turn in repeatable quests": then they are handed in stack after stack. One that cannot be completed
-- (the items ran out) or that would be taken into the log is not opened again by this NPC for a few minutes, so its
-- dialog stays yours instead of coming back in a loop
local REPEAT_HOLD = 300
if type(ns.defaults) == "table" and ns.defaults.turnInRepeatable == nil then ns.defaults.turnInRepeatable = false end
local repeatStuck, repeatOpened = {}, {}
local function NpcKey()
  local guid = UnitGUID and ns.Value(UnitGUID, "npc")
  return ns.Usable(guid) and guid or "?"
end
local function RepeatStuck(questID)
  local h = questID and repeatStuck[questID]
  return h ~= nil and h.npc == NpcKey() and (GetTime and GetTime() or 0) - h.t < REPEAT_HOLD
end
local function HoldRepeat(questID)
  if questID then repeatStuck[questID] = { npc = NpcKey(), t = GetTime and GetTime() or 0 } end
end
-- true: the turn-in is left to you (a repeatable quest without the switch, or one held as above)
local function SkipTurnIn(questID, clientFlag)
  if not Repeatable(questID, clientFlag) then return false end
  if not (ns.db and ns.db.turnInRepeatable) then return true end
  return RepeatStuck(ns.Num(questID))
end
ns.SkipTurnIn = SkipTurnIn

-- (15.12.2026, Daniel at Duke Nicholas Zverenhoff, Scourgestones: "wenn ich hier ne quest anklicke und automatisch
-- abgeben an habe soll er es auch einlösen") a repeatable quest you picked yourself from this NPC's list is turned in
-- by auto turn-in, with or without the switch above: the list was shown here a moment ago and Questdon did not open it.
-- A quest the NPC opens directly (no list) stays yours as before.
local PICK_WINDOW = 300
local listAt, pickedByYou = nil, {}
local function MarkList() listAt = { npc = NpcKey(), t = GetTime and GetTime() or 0 } end
ns.On("GOSSIP_SHOW", MarkList)
ns.On("QUEST_GREETING", MarkList)
local function PickedByYou(questID)
  questID = ns.Num(questID)
  if not questID or repeatOpened[questID] then return false end
  if pickedByYou[questID] then return true end
  return listAt ~= nil and listAt.npc == NpcKey() and (GetTime and GetTime() or 0) - listAt.t < PICK_WINDOW
end

-- (07.12.2026, Daniel: "mehrere questabgaben zum auswählen nimmt questdon immer den ersten") quests of one exclusive group
-- (only one of them can be taken: Gnome or Goblin Engineering, the three Qiraji paths ...) offered together are your
-- choice: the set of those IDs, auto accept leaves them. Without DonData's table (older DonData) nothing is left out.
local function ExclChoice(ids)
  local byGroup, out = {}, {}
  if not ns.QuestExclGroup then return out end
  for _, id in pairs(ids) do
    local g = id and ns.QuestExclGroup(id)
    if g then byGroup[g] = (byGroup[g] or 0) + 1 end
  end
  for _, id in pairs(ids) do
    local g = id and ns.QuestExclGroup(id)
    if g and byGroup[g] > 1 then out[id] = true end
  end
  return out
end

---------------------------------------------------------------------------
-- (05.11.2026, Malte on a Steam Deck with a gamepad, after a group invite: "Questdon has been blocked from an action
-- only available to the Blizzard UI", only Disable worked) Questdon's automatic steps (take, confirm, turn in, pick a
-- reward, loot, sell, share) start game actions whose own dialog code then runs inside Questdon's call. Done while a
-- Blizzard dialog is open (group invite, ready check), that dialog is tainted, and its button (AcceptGroup) is then
-- blamed on Questdon, above all when pressed with a gamepad. So while such a dialog is open Questdon waits and does
-- the step once it is closed (the NPC or merchant window still open), and /qd diag keeps what the game blocked.
---------------------------------------------------------------------------
local OTHER_DIALOGS = { "ReadyCheckFrame", "LFGDungeonReadyPopup", "LFDRoleCheckPopup", "LFGInvitePopup" }
local function Shown(f)
  return type(f) == "table" and type(f.IsShown) == "function" and ns.True(ns.Value(f.IsShown, f))
end
-- The open Blizzard dialog (its frame name) or nil. except: the popup kind left out (the escort's own question).
function ns.BlizzardDialogOpen(except)
  for i = 1, ns.Num(rawget(_G, "STATICPOPUP_NUMDIALOGS")) or 4 do
    local f = rawget(_G, "StaticPopup" .. i)
    if Shown(f) and not (except and f.which == except) then return "StaticPopup" .. i end
  end
  for _, name in ipairs(OTHER_DIALOGS) do
    if Shown(rawget(_G, name)) then return name end
  end
  return nil
end

local waiting = {}
local dialogStats = { waited = 0, done = 0, dropped = 0 }
local lastStep, lastStepAt
local waitTicker
local WAIT_MAX = 120 -- seconds; a step still waiting then is dropped (left to the player)
-- Notes the automatic step Questdon is about to start (for the blocked log).
function ns.NoteAutoStep(label)
  lastStep, lastStepAt = label, ns.Num(ns.Value(GetTime))
end
local function RunWaiting()
  if ns.BlizzardDialogOpen() then
    local now = ns.Num(ns.Value(GetTime)) or 0
    for key, w in pairs(waiting) do
      if now > w.untilT then waiting[key] = nil dialogStats.dropped = dialogStats.dropped + 1 end
    end
    if next(waiting) then return end
  end
  if waitTicker then waitTicker:Cancel() waitTicker = nil end
  local list = waiting
  waiting = {}
  for key, w in pairs(list) do
    dialogStats.done = dialogStats.done + 1
    ns.SafeCall("after dialog " .. key, w.fn)
  end
end
-- Runs fn now, or once no Blizzard dialog is open any more (one waiting step per key, the newest).
function ns.WhenNoDialog(key, fn)
  local open = ns.BlizzardDialogOpen()
  if not open then fn() return true end
  waiting[key] = { fn = fn, untilT = (ns.Num(ns.Value(GetTime)) or 0) + WAIT_MAX }
  dialogStats.waited = dialogStats.waited + 1
  dialogStats.lastDialog = open
  if not waitTicker then waitTicker = ns.NewTicker(0.5, RunWaiting) end
  return false
end
-- A window closed: its waiting steps go.
function ns.DropWaiting(...)
  for i = 1, select("#", ...) do
    local key = select(i, ...)
    if waiting[key] then waiting[key] = nil dialogStats.dropped = dialogStats.dropped + 1 end
  end
end

-- What the game blocked (any addon, the newest 5), kept over a reload: Disable reloads the UI.
local BLOCKED_KEEP = 5
local function OnBlocked(kind)
  return function(_, addon, fn)
    local db = rawget(_G, "QuestdonDB")
    if type(db) ~= "table" then return end
    db.blockedLog = type(db.blockedLog) == "table" and db.blockedLog or {}
    local now = ns.Num(ns.Value(GetTime))
    local ago = (now and lastStepAt) and ("%.1fs"):format(now - lastStepAt) or "-"
    table.insert(db.blockedLog, 1, ("%s %s: %s %s, dialog %s, last step %s %s before"):format(
      ns.Today and ns.Today() or "?", kind, tostring(ns.Usable(addon) and addon or "?"), tostring(ns.Usable(fn) and fn or "?"),
      tostring(ns.BlizzardDialogOpen() or "none"), tostring(lastStep or "none"), ago))
    for i = #db.blockedLog, BLOCKED_KEEP + 1, -1 do db.blockedLog[i] = nil end
  end
end
ns.On("ADDON_ACTION_FORBIDDEN", OnBlocked("forbidden"))
ns.On("ADDON_ACTION_BLOCKED", OnBlocked("blocked"))

function ns.DialogDiag()
  local db = rawget(_G, "QuestdonDB")
  local log = type(db) == "table" and type(db.blockedLog) == "table" and db.blockedLog or {}
  return ("waited %d, done after %d, dropped %d, last dialog %s, last step %s; blocked: %s"):format(dialogStats.waited,
    dialogStats.done, dialogStats.dropped, tostring(dialogStats.lastDialog or "none"), tostring(lastStep or "none"),
    #log > 0 and table.concat(log, " | ") or "none")
end

-- An NPC dialog event whose automatic step waits for open Blizzard dialogs.
local function OnNpc(event, fn)
  ns.On(event, function(...)
    local args, n = { ... }, select("#", ...)
    ns.WhenNoDialog(event, function() fn(unpack(args, 1, n)) end)
  end)
end
ns.On("GOSSIP_CLOSED", function() ns.DropWaiting("GOSSIP_SHOW") end)
ns.On("QUEST_FINISHED", function()
  ns.DropWaiting("QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "reward")
end)

-- (Questdon review 1) never pay gold automatically, also not in the reward dialog (a server may open it right
-- away, or the player clicked on in the progress dialog): the cost the dialog shows, the one the quest log has,
-- or one seen in the progress dialog of the quest; a cost that cannot be read counts as a cost
local costSeen = {}
-- (05.12.2026, Daniel: "pala mount epic quest wurden direkt 150g abgegeben") the server may take the gold as a
-- negative reward instead of showing it as required money: quests with a gold cost in All The Things' Forever data
-- (tools/gold_cost_quests.py prints this line) and a negative reward count as costing gold too
local GOLD_COST = { [2948] = true, [2950] = true, [3644] = true, [3645] = true, [3646] = true, [3647] = true, [4463] = true, [4481] = true, [4482] = true, [4483] = true, [4484] = true, [5063] = true, [5067] = true, [5068] = true, [5464] = true, [7637] = true, [7642] = true, [7645] = true, [8763] = true, [8799] = true, [8921] = true, [9078] = true, [9079] = true, [9080] = true, [9081] = true, [9083] = true, [9084] = true, [9121] = true, [9122] = true, [9211] = true, [9213] = true, [9232] = true, [9234] = true, [9235] = true, [9236] = true, [9237] = true, [9238] = true, [9239] = true, [9240] = true, [9241] = true, [9242] = true, [9243] = true, [9244] = true, [9245] = true, [9246] = true, [84150] = true, [84160] = true, [84208] = true, [97175] = true, [97179] = true, [97186] = true, [97411] = true, [97414] = true, [97447] = true }
function ns.QuestCostsGold(questID, progress)
  questID = ns.Num(questID)
  if questID and GOLD_COST[questID] then return true end
  if GetRewardMoney then
    local reward = ns.Num(ns.Value(GetRewardMoney))
    if reward and reward < 0 then return true end
  end
  if GetQuestMoneyToGet then
    local money = ns.Num(ns.Value(GetQuestMoneyToGet))
    -- the progress dialog's cost is the quest's cost (the reward dialog may read 0)
    if progress and questID and money then costSeen[questID] = money > 0 or nil end
    if not money or money > 0 then return true end
  end
  if questID and costSeen[questID] then return true end
  if questID and questID > 0 and C_QuestLog and C_QuestLog.GetRequiredMoney then
    local m = ns.Value(C_QuestLog.GetRequiredMoney, questID)
    if m ~= nil and (ns.Num(m) or 0) > 0 then return true end
  end
  return false
end

-- (1.3.6, Daniel 11.10.) With Leveldon guiding: quests outside its route are not accepted automatically,
-- they are left to you (Leveldon says whether one you take yourself fits the route).
local function LeftToPlayer(questID)
  questID = ns.Num(questID)
  local api = rawget(_G, "LeveldonAPI")
  if not (questID and questID > 0 and type(api) == "table" and type(api.WantsQuest) == "function") then return false end
  local ok, wants = pcall(api.WantsQuest, questID)
  return ok and wants == false
end
ns.LeftToPlayer = LeftToPlayer

-- Trivial (grey) for your level? Also for quests the NPC opens directly, without a list.
-- Without a readable answer from the client (missing API, not answered for a
-- quest that is not in the log yet, secret value): only quests far below your
-- level by the bundled data count as trivial.
local function IsTrivial(questID)
  questID = ns.Num(questID)
  if not (questID and questID > 0) then return false end
  local trivial = ns.Value(C_QuestLog.IsQuestTrivial, questID)
  if type(trivial) == "boolean" then return trivial end
  return ns.IsLowLevelQuest and ns.IsLowLevelQuest(questID, nil, true) or false
end

-- (1.3.8, F3) A breadcrumb you can still take leads to this quest: once you take the quest it is gone (and its XP).
-- Said once per quest; auto accept leaves such a quest to you. Not when Leveldon's route wants the quest, and not for
-- grey breadcrumbs.
local crumbSaid = {}
local function OpenCrumb(questID)
  questID = ns.Num(questID)
  if not (questID and questID > 0 and ns.OpenBreadcrumbs) then return nil end
  local api = rawget(_G, "LeveldonAPI")
  local routeWants = false
  if type(api) == "table" and type(api.WantsQuest) == "function" then
    local ok, wants = pcall(api.WantsQuest, questID)
    routeWants = ok and wants == true
  end
  for _, id in ipairs(ns.OpenBreadcrumbs(questID) or {}) do
    if not IsTrivial(id) then
      if not routeWants then return id end
      local ok, w = pcall(api.WantsQuest, id) -- (review 6) the route takes the breadcrumb too
      if ok and w == true then return id end
    end
  end
end
local function SayCrumb(questID, crumb, held)
  if crumbSaid[questID] then return end
  crumbSaid[questID] = true
  local zone = ns.JournalMapName and ns.QuestStart and ns.JournalMapName((ns.QuestStart(crumb)))
  local name = "\"" .. ns.QuestTitle(crumb) .. "\"" .. (zone and " (" .. zone .. ")" or "")
  ns.Print((held and L["Not accepted automatically: the breadcrumb %s leads to this quest and is gone once you take it."]
    or L["The breadcrumb %s leads to this quest and is gone once you take it."]):format(name))
end
-- In the NPC's list: such a quest is not opened automatically (it would open again after each decline).
local function HeldForCrumb(questID)
  local crumb = OpenCrumb(questID)
  if crumb then SayCrumb(ns.Num(questID), crumb, true) return true end
  return false
end


-- Gossip window (modern NPC dialog with quest list)
local VENDOR_ICON = 132060 -- Interface\GossipFrame\VendorGossipIcon, the bag of "I want to browse your goods"
if type(ns.defaults) == "table" and ns.defaults.skipVendorGossip == nil then ns.defaults.skipVendorGossip = true end
-- (21.11.2026) dialog chains before a quest: the speech bubble of a plain chat choice, steps per visit
local CHAT_ICON = 132053 -- Interface\GossipFrame\GossipGossipIcon
local CHAT_STEPS = 10
if type(ns.defaults) == "table" and ns.defaults.skipQuestGossip == nil then ns.defaults.skipQuestGossip = true end
-- per NPC: a new NPC or a minute without a step starts afresh (not GOSSIP_CLOSED: a server may close between steps)
local chatSteps = { n = 0 }
local function ChatSteps()
  local guid = UnitGUID and UnitGUID("npc")
  local now = GetTime and GetTime() or 0
  if chatSteps.guid ~= guid or now - (chatSteps.at or now) > 60 then chatSteps = { n = 0, guid = guid } end
  chatSteps.at = now
  return chatSteps
end

-- The NPC of the open dialog gives, by the data, a quest you can take now (not done, not in your log).
function ns.NpcHasQuestForYou()
  local cr = ns.CreatureIDFromGUID and ns.CreatureIDFromGUID(UnitGUID and UnitGUID("npc"))
  if not cr or not ns.CreatureQuestIndex then return false end
  local _, gives = ns.CreatureQuestIndex(cr)
  for _, questID in ipairs(gives or {}) do
    if not ns.IsQuestDone(questID) and not ns.InQuestLog(questID) and ns.CanTakeQuest(questID) then return true end
  end
  return false
end
OnNpc("GOSSIP_SHOW", function()
  if ns.IsPaused() or not C_GossipInfo then return end
  local db = ns.db

  -- (18.11.2026, Neidhardt on CurseForge: "if an NPC has both an available quest and a completed quest ready to be
  -- turned in, the quest pickup prompt takes priority") complete also by the quest log (the NPC's list may not say so),
  -- and while something is ready to hand in here, auto accept opens nothing (the turn-in is yours if auto turn-in is off)
  local readyHere = false
  if C_GossipInfo.GetActiveQuests then
    for _, q in ipairs(ns.Value(C_GossipInfo.GetActiveQuests) or {}) do
      -- (1.23) secret flags count as "no" (like everywhere else)
      local id = type(q) == "table" and ns.Num(q.questID)
      if id and id > 0 and (ns.True(q.isComplete) or ns.IsQuestComplete and ns.IsQuestComplete(id) == true) then
        readyHere = true
        if ns.Active("autoTurnIn") and not SkipTurnIn(id, q.repeatable) then
          ns.NoteAutoStep("C_GossipInfo.SelectActiveQuest(id)") C_GossipInfo.SelectActiveQuest(id)
          return
        end
      end
    end
  end
  if readyHere then return end

  -- (12.12.2026) "Also turn in repeatable quests": a repeatable turn-in the NPC offers (More Unstable Magic, cloth)
  if ns.Active("autoTurnIn") and db.turnInRepeatable and C_GossipInfo.GetAvailableQuests then
    local offered = ns.Value(C_GossipInfo.GetAvailableQuests) or {}
    local ids = {}
    for i, q in ipairs(offered) do ids[i] = type(q) == "table" and ns.Num(q.questID) or nil end
    local choice = ExclChoice(ids)
    for _, q in ipairs(offered) do
      local id = type(q) == "table" and ns.Num(q.questID)
      if id and id > 0 and not ns.True(q.isIgnored) and not choice[id]
          and Repeatable(id, q.repeatable) and not SkipTurnIn(id, q.repeatable) then
        ns.NoteAutoStep("C_GossipInfo.SelectAvailableQuest(repeatable)") repeatOpened[id] = true
        C_GossipInfo.SelectAvailableQuest(id)
        return
      end
    end
  end

  -- Quest log full: keep the dialog usable instead of opening a quest that cannot be taken.
  if ns.Active("autoAccept") and C_GossipInfo.GetAvailableQuests and not ns.QuestLogFull() then
    local offered = ns.Value(C_GossipInfo.GetAvailableQuests) or {}
    local ids = {}
    for i, q in ipairs(offered) do ids[i] = type(q) == "table" and ns.Num(q.questID) or nil end
    local choice = ExclChoice(ids)
    for _, q in ipairs(offered) do
      local id = type(q) == "table" and ns.Num(q.questID)
      -- (review 3) a repeatable quest is left to you here too (it opened on every visit)
      -- (07.12.2026) and one of several offered quests of which only one can be taken
      if id and id > 0 and not ns.True(q.isIgnored) and not LeftToPlayer(id) and not Repeatable(id, q.repeatable)
          and not choice[id] then
        -- (1.23) a secret "trivial" flag counts as trivial: left to the player
        local trivial = q.isTrivial ~= nil and (not ns.Usable(q.isTrivial) or q.isTrivial == true)
        -- (07.12.2026, Opal_MadScholar) no flag from the client: judge by the quest itself (game, then the data), so a
        -- vendor's grey quest does not take over the dialog
        if q.isTrivial == nil then trivial = IsTrivial(id) end
        if not (db.skipTrivial and trivial) and not HeldForCrumb(id) then
          ns.NoteAutoStep("C_GossipInfo.SelectAvailableQuest(id)") C_GossipInfo.SelectAvailableQuest(id)
          return
        end
      end
    end
  end

  -- (18.11.2026, Daniel with a picture of a vendor's greeting: "kann questdon bei händlern das bitte überspringen?")
  -- the only choice is "I want to browse your goods" and the NPC has no quest here: open the goods right away
  if db.skipVendorGossip and C_GossipInfo.GetOptions then
    local quests = #(ns.Value(C_GossipInfo.GetActiveQuests) or {}) + #(ns.Value(C_GossipInfo.GetAvailableQuests) or {})
    local opts = ns.Value(C_GossipInfo.GetOptions)
    local o = quests == 0 and type(opts) == "table" and #opts == 1 and opts[1]
    if type(o) == "table" and (ns.Num(o.overrideIconID) or ns.Num(o.icon)) == VENDOR_ICON then
      local id, index = ns.Num(o.gossipOptionID), ns.Num(o.orderIndex)
      if id and C_GossipInfo.SelectOption then
        ns.NoteAutoStep("C_GossipInfo.SelectOption(id)") C_GossipInfo.SelectOption(id)
      elseif index and C_GossipInfo.SelectOptionByIndex then
        ns.NoteAutoStep("C_GossipInfo.SelectOptionByIndex(index)") C_GossipInfo.SelectOptionByIndex(index)
      end
      return
    end
  end

  -- (21.11.2026, Neidhardt on CurseForge: "an option to skip NPC dialogues ... very long conversations before you can
  -- accept a quest", Daniel: also several dialogs in a row, stop where there are several choices) the dialog has no
  -- quest yet and one plain chat choice, and by the data this NPC gives a quest you can take: click on. Each step of a
  -- chain is a new GOSSIP_SHOW; at most CHAT_STEPS steps per visit and never the same choice twice (loop).
  if db.skipQuestGossip and C_GossipInfo.GetOptions then
    local quests = #(ns.Value(C_GossipInfo.GetActiveQuests) or {}) + #(ns.Value(C_GossipInfo.GetAvailableQuests) or {})
    local opts = ns.Value(C_GossipInfo.GetOptions)
    local o = quests == 0 and type(opts) == "table" and #opts == 1 and opts[1]
    if type(o) == "table" and (ns.Num(o.overrideIconID) or ns.Num(o.icon)) == CHAT_ICON and ns.NpcHasQuestForYou() then
      local id, index = ns.Num(o.gossipOptionID), ns.Num(o.orderIndex)
      local key = id and ("id" .. id) or index and ("ix" .. index) or nil
      local steps = ChatSteps()
      if key and steps.n < CHAT_STEPS and not steps[key] then
        steps.n, steps[key] = steps.n + 1, true
        if id and C_GossipInfo.SelectOption then
          ns.NoteAutoStep("C_GossipInfo.SelectOption(chat)") C_GossipInfo.SelectOption(id)
        elseif index and C_GossipInfo.SelectOptionByIndex then
          ns.NoteAutoStep("C_GossipInfo.SelectOptionByIndex(chat)") C_GossipInfo.SelectOptionByIndex(index)
        end
      end
    end
  end
end)

-- Old style quest greeting window (NPC offers only quests)
OnNpc("QUEST_GREETING", function()
  if ns.IsPaused() then return end
  local db = ns.db

  -- (18.11.2026, Neidhardt) as in the gossip list: a turn-in ready here goes first, auto accept waits for it
  local readyHere = false
  for i = 1, ns.Num(ns.Value(GetNumActiveQuests)) or 0 do
    local ok, _, isComplete = pcall(GetActiveTitle, i)
    local id = ns.Num(ns.Value(GetActiveQuestID, i))
    if ok and (ns.True(isComplete) or id and ns.IsQuestComplete and ns.IsQuestComplete(id) == true) then
      readyHere = true
      if ns.Active("autoTurnIn") and not SkipTurnIn(id) then
        ns.NoteAutoStep("SelectActiveQuest(i)") SelectActiveQuest(i)
        return
      end
    end
  end
  if readyHere then return end

  -- (12.12.2026) "Also turn in repeatable quests", as in the gossip list
  if ns.Active("autoTurnIn") and db.turnInRepeatable then
    local ids = {}
    for i = 1, ns.Num(ns.Value(GetNumAvailableQuests)) or 0 do
      local okI, _, _, _, _, aid = pcall(GetAvailableQuestInfo, i)
      ids[i] = okI and ns.Usable(aid) and ns.Num(aid) or nil
    end
    local choice = ExclChoice(ids)
    for i = 1, ns.Num(ns.Value(GetNumAvailableQuests)) or 0 do
      local okR, _, _, isRepeat, _, rid = pcall(GetAvailableQuestInfo, i)
      rid = okR and ns.Usable(rid) and ns.Num(rid) or nil
      if okR and rid and not choice[rid] and Repeatable(rid, isRepeat)
          and not SkipTurnIn(rid, isRepeat) then
        ns.NoteAutoStep("SelectAvailableQuest(repeatable)") repeatOpened[rid] = true
        SelectAvailableQuest(i)
        return
      end
    end
  end

  if ns.Active("autoAccept") and not ns.QuestLogFull() then
    -- (07.12.2026) as in the gossip list: several offered quests of one exclusive group are your choice
    local ids = {}
    for i = 1, ns.Num(ns.Value(GetNumAvailableQuests)) or 0 do
      local okI, _, _, _, _, aid = pcall(GetAvailableQuestInfo, i)
      ids[i] = okI and ns.Usable(aid) and ns.Num(aid) or nil
    end
    local choice = ExclChoice(ids)
    for i = 1, ns.Num(ns.Value(GetNumAvailableQuests)) or 0 do
      -- (1.28) a secret flag must not be tested as a boolean: it counts as trivial (left to the player), as in the gossip list
      -- (ns.Value would turn a secret into nil, which counts as "not trivial": read it directly)
      local okT, isTrivial, _, isRepeat, _, availID = pcall(GetAvailableQuestInfo, i)
      local trivial = okT and isTrivial ~= nil and (not ns.Usable(isTrivial) or isTrivial == true)
      local qid = okT and ns.Usable(availID) and availID or nil
      if okT and isTrivial == nil then trivial = IsTrivial(qid) end -- (07.12.2026) as in the gossip list
      if not (db.skipTrivial and trivial) and not LeftToPlayer(qid) and not (okT and Repeatable(qid, isRepeat))
          and not HeldForCrumb(qid) and not (qid and choice[ns.Num(qid)]) then
        ns.NoteAutoStep("SelectAvailableQuest(i)") SelectAvailableQuest(i)
        return
      end
    end
  end
end)

OnNpc("QUEST_DETAIL", function()
  local questID = ns.Num(ns.Value(GetQuestID))
  -- (12.12.2026) a repeatable quest opened for "Also turn in repeatable quests" that wants to go into the log: left to
  -- you, and not opened again by this NPC for a while
  if questID and repeatOpened[questID] then
    repeatOpened[questID] = nil
    HoldRepeat(questID)
    return
  end
  if ns.IsPaused() or not ns.Active("autoAccept") then
    local crumb = OpenCrumb(questID)
    if crumb then SayCrumb(questID, crumb, false) end
    return
  end
  if QuestGetAutoAccept and ns.True(ns.Value(QuestGetAutoAccept)) then -- (1.28) secret-safe
    if AcknowledgeAutoAcceptQuest then AcknowledgeAutoAcceptQuest() end
  elseif ns.db.skipTrivial and IsTrivial(ns.Value(GetQuestID)) then
    return -- left to you, like grey quests in the NPC's list
  elseif LeftToPlayer(ns.Value(GetQuestID)) then
    return -- (1.3.6) not in Leveldon's route: left to you
  elseif OpenCrumb(questID) then
    SayCrumb(questID, OpenCrumb(questID), true)
    return
  elseif ns.QuestLogFull() then
    ns.Warn(L["Quest log is full: quest not accepted."])
  else
    ns.NoteAutoStep("AcceptQuest()") AcceptQuest()
  end
end)

-- Escort quests started by another player
ns.On("QUEST_ACCEPT_CONFIRM", function()
  if ns.IsPaused() or not ns.Active("autoAccept") or ns.QuestLogFull() then return end
  -- (05.11.2026) its own question is a popup too: only another open dialog (group invite) leaves it to the player
  if ns.BlizzardDialogOpen("QUEST_ACCEPT") then return end
  ns.NoteAutoStep("ConfirmAcceptQuest()") ConfirmAcceptQuest()
end)

OnNpc("QUEST_PROGRESS", function()
  local pid = ns.Num(ns.Value(GetQuestID))
  local picked = PickedByYou(pid) -- (15.12.2026) before the mark below is gone
  if pid then repeatOpened[pid], pickedByYou[pid] = nil, nil end -- (12.12.2026) a turn-in, not a quest for the log
  if ns.IsPaused() or not ns.Active("autoTurnIn") then return end
  if not ns.True(ns.Value(IsQuestCompletable)) then
    -- (12.12.2026) the items of a repeatable quest ran out: its dialog stays yours, the NPC does not open it again
    local qid = ns.Num(ns.Value(GetQuestID))
    if qid and Repeatable(qid) then HoldRepeat(qid) end
    return
  end
  -- (1.3.5) left to you, (12.12.2026) unless switched on, (15.12.2026) or you picked it yourself
  if not picked and SkipTurnIn(ns.Value(GetQuestID)) then return end
  if picked and pid then pickedByYou[pid] = true end -- the reward dialog that follows
  -- Never spend gold automatically (unreadable cost: leave it to the player)
  if ns.QuestCostsGold(ns.Value(GetQuestID), true) then return end
  ns.NoteAutoStep("CompleteQuest()") CompleteQuest()
end)

OnNpc("QUEST_COMPLETE", function()
  local cid = ns.Num(ns.Value(GetQuestID))
  local picked = PickedByYou(cid) -- (15.12.2026) as in the progress dialog
  if cid then repeatOpened[cid], pickedByYou[cid] = nil, nil end
  if ns.IsPaused() or not ns.Active("autoTurnIn") then return end
  -- (1.3.5) left to you, (12.12.2026) unless switched on, (15.12.2026) or you picked it yourself
  if not picked and SkipTurnIn(cid) then return end
  if ns.QuestCostsGold(ns.Value(GetQuestID)) then return end -- (Questdon review 1) the reward dialog pays it
  local choices = ns.Num(ns.Value(GetNumQuestChoices))
  if not choices or choices > 1 then return end -- Rewards.lua decides (or the player)
  ns.NoteAutoStep("GetQuestReward(choices)") GetQuestReward(choices)
end)
