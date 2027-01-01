local _, ns = ...
local L = ns.L

---------------------------------------------------------------------------
-- (17.10., Daniel: "a Questdon options window: everything easy to find, several tabs and example pictures for the UI
-- parts, instead of the cog and /qd options going to Blizzard's settings"; "clear enough for the least experienced
-- player") Questdon's own options window. The options themselves stay in Options.lua (ns.OPTION_PAGES: name, tip,
-- kind, onChange, parent); here they are sorted into tabs. Each tab shows its main switches with their explanation
-- right under the name (no tooltip needed), the rarely used ones folded under "More settings", a picture of what the
-- tab changes on the right, a search over all options at the top and "Reset this tab" at the bottom. Blizzard's
-- settings only keep a button that opens this window.
-- (01.11.2026, STYLEKIT_PLAN.md "Schritt 3") the window moved to DonCore (Options.lua) and takes the Don style; this file
-- keeps Questdon's tabs and hands them over.
---------------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\Questdon\\Media\\"
local TAB_ICONS = { map = "Interface\\Icons\\INV_Misc_Map_01", list = "Interface\\Icons\\INV_Misc_Note_01",
  accept = "Interface\\Icons\\INV_Letter_15", xp = "Interface\\Icons\\Spell_Holy_SurgeOfLight",
  comfort = "Interface\\Icons\\INV_Misc_Bag_08", share = "Interface\\Icons\\INV_Misc_GroupNeedMore",
  help = "Interface\\Icons\\INV_Misc_QuestionMark", look = "Interface\\Icons\\INV_Misc_Spyglass_03" }

-- the tabs: main switches first, the rest under "More settings"; buttons by their name; "tools" from the tool list
local TABS = {
  { key = "map", title = "Map", pic = "setup_questdon",
    text = "What Questdon shows on the world map and the minimap: quests you can pick up, the mobs and places of your quests, dungeon entrances.",
    -- (17.10., Daniel: "shouldn't map style be at the top under Map?") the start window's three map styles, first
    top = { "Map style and first steps" },
    -- (28.10.2026, Daniel: "die Optionen einfach teilweise zu viel ... Sollten wir einfach Sachen vorgeben") 89 switches
    -- down to 52, the hidden ones from 54 to 29; what we decide as developers is in ns.FIXED_OPTIONS (Options.lua)
    -- (10.11.2026, Daniel: the whole proposal) 25 main switches down to 18, 56 controls down to 47
    -- (03.12.2026) rares on the map (RarePins.lua) up front (05.12.2026, Daniel: no herb and ore nodes for now)
    -- (12.12.2026) vendors and trainers right under the inns, auction houses, flight masters and banks (its parent)
    -- (14.12.2026, Daniel) each kind on its own: a checklist under each of the two
    main = { "availablePins", "objectivePins", "learnPins", "minimapPins", "servicePins", "serviceKinds", "townsPins", "townsKinds", "rarePins", "objectPins", "objectPinsMinimap" },
    -- (11.12.2026, CurseForge Miako, Daniel chose from/to) the level range right under the low level quests
    more = { "showLowLevel", "levelRange", "levelRangeMin", "levelRangeMax", "objectivePinsTrackedOnly", "hideGamePOIs", "dungeonPins",
      "nameplateIcons", "minimapTrackedOnly", "minimapButton" } },
  { key = "list", title = "Quest list and arrow", pic = "opt_list",
    text = "Your quests in Questdon's list with a compass, and the arrow that leads you to the next objective.",
    -- (25.10., Daniel: "you cannot tell at first sight which option is for the list and which for the arrow") headers
    main = { "header:Quest list", "tracker", "trackerRaidFold", "trackerKeepPicked",
      "header:Direction arrow", "wayMode" },
    more = { "header:Quest list", "trackerHideGrey", "recipeList",
      "header:Direction arrow", "arrowLocked", "button:arrow",
      "header:Targeting and waypoints", "targetButton", "exportTomTom" } },
  -- (12.11.2026, Daniel: "einen Reiter ... der nur das Aussehen von Questdon inne hat. Also Liste, Pins, XP Leiste",
  -- gewaehlt: with the arrow) what only changes how Questdon looks; on and off and what things do stay in their tabs
  { key = "look", title = "Look", pic = "opt_list",
    text = "How Questdon looks: the quest list, the pins on the map, the arrow and the XP bar. What they do is in the other tabs.",
    -- the three that change the picture most up front; sizes and the arrow under "More settings" (10.11.: short main pages)
    main = { "header:Quest list", "trackerLook",
      "header:Map", "objectiveIcons",
      "header:XP bar", "xpBarText",
      -- (16.11.2026, Blizzard look as in Luredon 1.7.0, on by default) the quest book and the dialogs in the game's look;
      -- (20.11.2026) the choice "Window style": Don look / Blizzard look
      "header:Windows", "blizzLook" },
    more = { "header:Quest list", "trackerScale",
      "header:Map", "mapPinScale", "minimapPinScale", "wayPinScale",
      "header:Direction arrow", "arrowPlain", "arrowScale",
      "header:XP bar", "xpBarScale", "xpBarWidth",
      -- (01.01.2027) the note at the start of the game when a newer version is out (DonCore, ns.VersionOption)
      "header:Windows", "versionNote" } },
  { key = "accept", title = "Accept and turn in", pic = "opt_accept",
    text = "Quests taken and turned in for you, the reward that suits you marked, a sound when something is done.",
    -- (15.12.2026, CurseForge bigpaul2222) the reward suggestion back as a switch, under the turn-in
    main = { "autoAccept", "skipTrivial", "autoTurnIn", "turnInRepeatable", "suggestReward", "notifySound", "partyAnnounce" },
    more = { "notifyText", "shareQuests", "skipVendorGossip", "skipQuestGossip" } },
  { key = "xp", title = "XP bar", pic = "opt_xp",
    text = "Questdon's experience bar: XP, rested XP, finished quests, XP per hour and the time to the next level.",
    main = { "xpBar" },
    more = { "xpBarLocked", "button:xp" } },
  { key = "comfort", title = "Comfort", pic = "opt_comfort",
    text = "Small helpers: sell junk and repair at a merchant, fast loot, a button for quest items, and the journal.",
    main = { "sellJunk", "autoRepair", "fastLoot", "trackerItemButtons", "questItemButton" },
    more = { "useGuildRepair", "button:starters", "journalShots", "journalMoments", "journalLevelShot" } },
  { key = "share", title = "Sharing and data", pic = "opt_share",
    text = "What Questdon learns while you play and shares with other Questdon players (only quest and map numbers, never names).",
    top = { "Only collect and share data" }, -- (25.10.) Setup.lua ns.SetDataOnly
    -- (28.10.2026, Daniel: "Für Questdon und uns ist das Sammeln immens wichtig ... ab Werk an ist ein Muss") on by default
    main = { "learnQuests", "shareLearned", "shareChannel" },
    tools = { "Export learned data", "Quests hidden as not offered", "Delete learned quest data" } },
  { key = "help", title = "Help", pic = "opt_help",
    text = "Positions, reports for bug reports and the dungeon quests as text.",
    status = true,
    tools = { "Reset positions", "Reset XP session", "Diagnostics", "Dungeon quests" } },
}
ns.OPTION_TABS = TABS -- (tests)

-- a slider's value as text: its own format, else percent (as Blizzard's settings showed it)
function ns.OptionValueText(item, v)
  if item.format then return item.format(v) end
  return ("%d%%"):format(v * 100 + 0.5)
end
---------------------------------------------------------------------------
-- (01.11.2026, STYLEKIT_PLAN.md "Schritt 3") the window itself is DonCore's (Libs\DonCore\Options.lua): one window for
-- every Don addon in the Don style, Questdon only describes its tabs here. NewWindow(src) keeps the old way for other
-- addons (QuestdonAPI.NewOptionsWindow: Leveldon, Luredon): their tabs go into the same window, under their name.
-- src = { frameName, wordmark, media, tabs, pages(), tools(), db(), default(key), changed(key), T(text), status(),
-- help(), buttonKey(section) }; items may be kind = "dropdown" with options() -> { { value, label }, ... }
---------------------------------------------------------------------------
local Opt = LibStub("DonCore-1.0"):Get("Options", 1)
local ORDER = { QuestdonOptions = 1, LeveldonOptions = 2, LuredonOptions = 3 }
local function Plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function NewWindow(src)
  if not Opt then return nil end
  local id = Plain(src.name or src.wordmark or src.frameName)
  if id == "" then id = tostring(src.frameName or "Addon") end
  src.name = src.name or id
  src.order = src.order or ORDER[src.frameName]
  src.T = src.T or function(s) return L[s] end
  Opt.Register(id, src)
  return {
    Open = function(tab) return Opt.Open(id, tab) end,
    Toggle = function() return Opt.Toggle(id) end,
    Render = function() return Opt.Render() end,
    Preview = function() return Opt.Preview() end,
    Item = function(key) return Opt.Item(id, key) end,
    Frame = function() return Opt.Frame() end,
    Rows = function() return Opt.Rows() end, -- (tests)
    Search = function(text) return Opt.Search(text) end, -- (tests)
    Menu = function() local K = LibStub("DonCore-1.0"):Get("Kit", 1) return K and K._menu end, -- (tests)
  }
end

-- Questdon's own tabs (Options.lua's pages and tools, ns.db); the window's own words in Questdon's languages
local QD = NewWindow({
  frameName = "QuestdonOptions", name = "Questdon", wordmark = ns.Style.Wordmark("Quest", "don"), media = MEDIA, tabs = TABS,
  icons = TAB_ICONS, labels = function(s) return L[s] end,
  pages = function() return ns.OPTION_PAGES end, tools = function() return ns.OPTION_TOOLS end,
  db = function() return ns.db end, default = function(key) return ns.defaults and ns.defaults[key] end,
  changed = function(key) if ns.OptionChanged then ns.OptionChanged(key, true) end end, -- true: DonCore runs a donCommon item itself
  T = function(s) return L[s] end,
  status = function() return ns.OptionStatus and ns.OptionStatus() or {} end, help = function() return ns.HELP end,
  -- (24.11.2026) by the header the button stands under (Options.lua ns.OptionButtonKey): "Hidden quest items" under "Loot
  -- and items" took the arrow's key before and showed in place of the arrow's "Reset position"
  buttonKey = function(section) return ns.OptionButtonKey and ns.OptionButtonKey(section) end,
})
if Opt then Opt.onError = function(where, err) if ns.RecordError then ns.RecordError("options " .. tostring(where), err) end end end
ns.NewOptionsWindow = NewWindow
local function Q(fn) return function(...) if QD then return fn(...) end end end
function ns.OptionItem(key) return QD and QD.Item(key) end
ns.RenderOptions = Q(function() return QD.Render() end)
ns.RefreshOptionsPreview = Q(function() return QD.Preview() end)
ns.OpenOptionsWindow = Q(function(tab) return QD.Open(tab) end)
ns.ToggleOptionsWindow = Q(function() return QD.Toggle() end)
ns.OptionsWindowFrame = Q(function() return QD.Frame() end) -- (tests)
ns.OptionsWindowRows = Q(function() return QD.Rows() end) -- (tests)
ns.OptionsSearch = Q(function(text) return QD.Search(text) end) -- (tests)
