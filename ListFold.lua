local _, ns = ...
---------------------------------------------------------------------------
-- (23.12.2026, Daniel: "wenn ich questdonliste minimiere die verfolgte quest noch sehr präsent da ist. manchmal im raid
-- z.b. will ich möglichst wenig sehen") The folded quest list is only its title bar: no card, no compass, no
-- "+N more quests", no dungeon switch, no item buttons, no XP bar below. The big arrow does not stand in for the
-- compass then (Tracker.lua TrackerCompassActive is off, SyncArrowData does not look at the fold).
--   trackerKeepPicked  the old way: the card with its compass and "+N more quests" stay (off by default)
--   trackerRaidFold    folds the list on entering a raid and puts it back as it was on leaving (off by default)
-- (its own file: Tracker.lua is at Lua's limit of 200 locals)
---------------------------------------------------------------------------
if type(ns.defaults) == "table" then
  if ns.defaults.trackerKeepPicked == nil then ns.defaults.trackerKeepPicked = false end
  if ns.defaults.trackerRaidFold == nil then ns.defaults.trackerRaidFold = false end
end

local function Panel() return ns.TrackerFrame and ns.TrackerFrame() end

-- the picked quest's card stays while the list is folded
function ns.TrackerKeepsPicked() return ns.db ~= nil and ns.db.trackerKeepPicked == true end
-- the list is folded down to its title bar
function ns.TrackerSmall()
  local p = Panel()
  return p ~= nil and p.IsCollapsed ~= nil and p:IsCollapsed() == true and not ns.TrackerKeepsPicked()
end

-- everything that depends on the fold, at once: the rows, the compass (the arrow runs for it), the item buttons (in a
-- fight they only turn invisible, ItemButton.lua hides them after it), the recipe list beside it
function ns.TrackerFoldChanged()
  ns.UpdateTracker(true)
  if ns.ApplyArrowLook then ns.ApplyArrowLook() end
  if ns.SyncListItems then ns.SyncListItems() end
  if ns.UpdateRecipeList then ns.UpdateRecipeList() end
end
function ns.FoldTracker(on)
  local p = Panel()
  if not (p and p.SetCollapsed) then return end
  p:SetCollapsed(on and true or false)
  ns.TrackerFoldChanged()
end

---------------------------------------------------------------------------
-- Raids. db.trackerRaid = { was = folded before the raid }: set while the list is folded for a raid, saved, so a
-- /reload or a logout inside neither folds again what the player opened nor forgets how the list was.
---------------------------------------------------------------------------
local function InRaid()
  if type(IsInInstance) ~= "function" then return false end
  local ok, inside, kind = pcall(IsInInstance)
  return ok and ns.True(inside) and ns.Usable(kind) and kind == "raid" or false
end
function ns.TrackerRaidCheck()
  local db, p = ns.db, Panel()
  if not (db and p and p.IsCollapsed) then return end
  local state = type(db.trackerRaid) == "table" and db.trackerRaid or nil
  if db.trackerRaidFold == true and InRaid() then
    if state then return end -- folded for this raid already: what the player does now stays until he leaves
    db.trackerRaid = { was = p:IsCollapsed() and true or false }
    if not p:IsCollapsed() then ns.FoldTracker(true) end
  elseif state then
    db.trackerRaid = nil
    if (p:IsCollapsed() and true or false) ~= (state.was == true) then ns.FoldTracker(state.was == true) end
  end
end
ns.On("PLAYER_ENTERING_WORLD", function() ns.TrackerRaidCheck() ns.After(1, ns.TrackerRaidCheck) end)
ns.On("ZONE_CHANGED_NEW_AREA", function() ns.TrackerRaidCheck() end)
