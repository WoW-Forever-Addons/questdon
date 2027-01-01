# Changes

## 1.15.0

- **Recipe list:** recipes you track in the profession window show in a window beside the quest list, with what you have and what you need. The X stops tracking, Shift-click on a reagent searches for it in the auction house. It takes the place of Blizzard's list (switch "Recipe list"). WoW Forever only.
- **A minimized quest list is really small:** only its head line stays, without the picked quest, compass or item buttons. New switches: "Keep the picked quest when minimized" (as before) and "Minimize in raids", both off by default.
- **Note about a newer version:** at the start of the game one line in the chat tells you when another player has a newer version of Questdon. A switch in the options turns it off.

## 1.14.5

- **Reward suggestion can be switched off:** "Suggest a reward for your class" is back in the options (Accept and turn in), on by default. Switch it off to drop the green glow on the suggested quest reward, for example when another addon already marks your rewards (thanks bigpaul2222).

## 1.14.4

- **Repeatable quests you pick yourself are turned in:** with "Auto turn in quests" on, a repeatable quest you click in an NPC's list (Scourgestones, cloth, reputation items) is now completed and handed in for you, also without "Also turn in repeatable quests". Quests with a gold cost or a choice of rewards stay yours as before.

## 1.14.3

- **Blood of Heroes on the minimap too:** a new switch under "Blood of Heroes on the map" (options, Map), off by default. While it is on, the places of Blood of Heroes in the Plaguelands show on the minimap around you as well; mouse over: what it is, click: the arrow leads you there. Shift-right-click on one of them hides them on the minimap only, the world map keeps them.

## 1.14.2

- **Small XP bar with rested XP and tooltip:** the thin XP bar at the bottom of the quest list (shown while the big XP bar is off) now also shows your rested XP as a pale part, and mousing over it shows the same details as the big bar: XP, still needed, finished quests, rested XP, XP per hour and time to the next level (thanks user_pv6qrz32ghuma5bc).

## 1.14.1

- **Each town symbol on its own:** under both town switches (options, Map, Towns) a list lets you switch off single kinds, for example the banks or the reagent vendors, and keep the rest. All are on by default.
- **Transmog in the towns:** the transmogrifiers of Stormwind, Orgrimmar and Dalaran with the game's own map symbol, under "Vendors and trainers on the map". Needs DonData 1.11.1.
- **Also turn in repeatable quests:** a new switch under "Auto turn in quests", off by default. While it is on, repeatable quests are turned in as well, stack by stack; when you run out of items or the quest wants to go into your log, that NPC is left alone for five minutes. Gold costs and reward choices stay yours.

## 1.14.0

- **Works with OpenMap:** quest givers (!), turn-ins (?), the objectives and areas of your tracked quests, rares, waypoints and NPC walks now stay on OpenMap's seamless map while you zoom and pan, also across zone borders and on the continent. Before, they vanished as soon as OpenMap switched to a neighbouring zone or the continent underneath (thanks bigpaul2222).
- **OpenMap's menu and dungeon cards:** three Questdon switches in OpenMap's menu (available quests, quest mobs and objectives, rares), and OpenMap's dungeon cards list Questdon's quests for that dungeon. `/qd diag` shows the OpenMap state.
- **Vendors and trainers on the map (off by default):** repair, food and drink, reagents, ammunition, stable masters, your class trainers and the profession trainers as town symbols with the game's tracking icons. Mouse over: who stands there; click: the arrow leads you there. Switch "Vendors and trainers on the map" (options, Map, Towns). Needs DonData 1.11.0.

## 1.13.7

- **Only quests of a level range:** a new switch in the options (Map, More settings) with two sliders "From level" and "To level". While it is on, the world map, the minimap and the dungeon list show only quests whose level lies in that range, whatever your own level is, so you can finish level 1 to 12 completely before you move on to 12 to 20. Quests above your own level still wait until you reach it. Off by default. Needs DonData 1.10.3.

## 1.13.6

- **No stutter while resizing the quest list:** dragging the size handle at the bottom right rebuilt the whole list in every frame the width moved by a pixel, which could cost 15 to 50 ms a frame for as long as you dragged. It now rebuilds at most ten times a second, and the final size is applied when you let go.

## 1.13.5

- **Quest list no longer closes by accident:** in the game look the buttons in the list's head stay hidden until the mouse is over it, but they could still be clicked. When the game stuttered, a click next to the fold button could hit the unseen X and close the list. Hidden buttons now take no clicks.
- Closing the list with its X now says in the chat how to bring it back: `/qd list`.
- Shared Don library updated.

## 1.13.4

- **Smooth scrolling in the quest list:** the mouse wheel now moves the list a little at a time, like a document, instead of jumping a whole quest. Quests at the top and bottom can show cut off while you scroll, the window keeps its height, and the quest item buttons follow their quests.
- The "Natural scrolling" switch from 1.13.3 is gone again: the wheel scrolls down when you turn it down.
- Shared Don library updated (scroll area for lists).

## 1.13.3

- **Blood of Heroes on the map:** the places of Blood of Heroes in the Western and Eastern Plaguelands now show on the world map, with the item's icon. Mouse over: what it is; click: the arrow leads you there. Classic spawn points, they may differ in WoW Forever. Shift-right-click a pin to hide them all; switch "Blood of Heroes on the map" (options, Map) brings them back. Needs DonData 1.9.3.
- **Quest list keeps its height while you scroll:** it no longer jumps when shorter entries come into view.
- **Natural scrolling:** a new switch for the quest list turns the mouse wheel around (off by default).
- New text in all languages; restart the game once after updating.

## 1.13.2

- **Repeatable turn-ins left to you:** at an NPC with several repeatable turn-ins (the Scourgestones of Argent Officer Pureheart in Chillwind Camp, the Arathi Basin and Alterac Valley turn-ins, Master Angler and others) auto turn-in no longer takes the first one; you choose. 22 such quests were not known as repeatable before.
- **Choices stay yours:** when an NPC offers several quests of which you can take only one (Gnome or Goblin Engineering, the three Qiraji paths, The Hunter's Path ...), auto accept leaves them to you.

## 1.13.1

- **Skip low level quests:** a new switch under "Auto accept quests", on by default. Grey quests (far below your level) are left to you, so a vendor or trainer that also has an old quest opens its normal window. Before, auto accept could still open such a quest when the game did not mark it grey in the NPC's list.
- **Drop chances (from 1.13.0):** hold Shift over a map card with drop rates to see where they come from.
- **Quest data:** updated (see DonData 1.9.0), among it the Paladin epic mount: the horse feed for Ancient Equine Spirit now points at Merideth Carlson in the Southshore stable instead of the inn.
- **Shared Don library:** updated to the current version of the Don addons (number fields in the options, tidier option pages).

## 1.13.0

- **Drop rates of quest items:** the map cards of quest objectives and item quests now show how often a mob drops the quest item, measured by WoW Forever players on ForeverDB.net. A rate from fewer than 50 looted mobs is a hint only and shown grey with a "~".
- **Rare mobs on the zone maps (WoW Forever, off by default):** switch "Rares on the map" on in the options. One symbol per rare on its usual spawn point; mouse over it for its level, respawn time and loot with the drop chance, and its other spawn points show faintly on the map. Click it and the arrow leads you there. Data from ForeverDB.net; needs DonData 1.8.0.
- **Tidier map cards:** loot is listed with its icon, the name on one line and the chance on the right.
- New text in all languages; restart the game once after updating.

## 1.12.1

- **No automatic turn-in that costs gold:** quests that take gold when you hand them in (the Paladin's epic mount, 150 gold) are now always left to you, also when the server takes the gold without showing it as required money.

## 1.12.0

- **Walking NPCs only when you need them:** the red dots of an NPC who walks a route now show on the world map and the minimap only for the quest the arrow leads to and for the quest under the mouse (a pin, an objective spot or a line of the quest list), no longer for every quest around you at once.
- **Item quests explained:** the card of a quest that starts from an item names the item, up to three mobs that drop it with their level in the game's difficulty colour, or the world drop, chest or object it comes from. New text in all languages; restart the game once after updating.
- **Shared quest data stays small:** when the shared data reaches its limit, Questdon now first drops entries the shipped data already knows, so new reports from other players are kept.

## 1.11.1

- **"?" above guild members:** on the world map Questdon's "?" now lies above the game's "!" and above guild member pins, so a member standing on a turn-in no longer hides it.
- **Wrong quest point from the game:** with DonData 1.7.0 a quest point the game places in a zone where the quest has nothing (A Taste of Home in Silverpine Forest) is no longer used for the arrow, the route or a map pin.

## 1.11.0

- **New pin cards:** the quest name shows in the game's difficulty colour with a small badge. Each objective gets its own entry with a small picture of the mob or item, its level in difficulty colour and a progress bar like 3/15 in the colour of its spots. The "!" cards show up to three objectives, and the "n objective spots" line is gone.
- **Quest colours like the game:** the list, the pins and the level tags take their colour from the game's own rating of each quest, so a quest looks the same everywhere. The "Grey quests" group follows the same rating, so a green quest no longer lands among the grey ones.
- **The arrow's target glows on the map:** the "!" or "?" of the quest the arrow leads to gets a pulsing golden ring, also in a group marker and on the continent map.
- **Hide a quest item:** right-click the "Starts a quest" line of an item to hide the line and its button for good. Options > Hidden quest items > Show again brings them all back.
- **Link a quest in chat:** with the chat line open, Shift+left-click on a quest in Questdon's list puts the quest link into the chat. Without an open chat line it opens the quest log as before.
- **One ring per dungeon entrance:** dungeons that share an entrance, such as Blackrock Depths and Spire, show one ring with a small picture, name and level for each.
- **Pictures for the new dungeons:** Krol'dok Stronghold, The Drowned City, Blackmaw Hold, Alcaz Prison, The Shaper's Terrace and Manor Mistmantle now have a picture too.
- **Calmer minimap pins:** the pins no longer jump around while you walk. Close spots are bundled in fixed cells, so a marker stays where it is.
- **Fewer wrong event quests:** an event quest remembered from the last time the event ran no longer stays on the map for good. Event quests show only while the game lists them or the giver offered them this session.
- **Fixed:** Questdon no longer offers to destroy a quest item that a later step of its quest chain still needs, such as the Top Piece of Lord Valthalak's Amulet. An item counts as unneeded only once the whole chain after its quest is over for your character.
- **Options in one window:** the options button, the gear, the minimap button and `/qd options` open only Questdon's own window with its pages and a search. The game's AddOns list keeps just a button to it.
- **List headers in the game's look:** in the Blizzard look the headers of a group use the game's own bar, with plus and minus on the right.
- **Smoother play:** fixed more short stutters. The quest list, the map, the minimap, the arrow and the sharing with other players now do their work in small steps spread over several frames.
- **Fixed:** the game's hidden quest list no longer catches clicks. The `/way` window stays open when a line is wrong, keeps it and shows an error with an example.

## 1.10.5

- **Smoother play:** fixed short stutters that came once a second. The quest list rebuilt itself every second to refresh the distances; now it does almost nothing while you stand still, and while you walk, ride or fly it only updates what changed. On a flight path it updates every 5 seconds.
- **Calmer list, map and arrow:** the list reorders only when a quest is clearly nearer than the one above it, and the quest picked for the map and the arrow no longer jumps back and forth between two quests that are about equally near. Distances far away are shown in coarser steps.
- **Sharing with other players:** building and tidying the shared data is spread over several frames instead of one long one.

## 1.10.4

- **Fixed: the dungeon switch was big and below the tabs:** in the Blizzard look Questdon counted room for its own logo next to "Quests" and thought the header was too narrow. "Whole list / Dungeon only" now sits small in the header at the normal width. In a narrow list it takes the place of the title "Quests" while you are in the dungeon, and the title comes back outside.

## 1.10.3

- **Fixed: error "Auras cannot be accessed when secret while tainted":** with a tracked recipe Questdon folded the quest part of the game's objective tracker, and the next tracker update of the game then ran as Questdon's (for example in Torghast or other scenarios). Questdon now only makes that part invisible and never folds it.

## 1.10.2

- **Fixed: the quest list inside a dungeon:** in a dungeon with many quests the sections "Available" and "Done" made the window taller than the screen, so its title bar and size handle were out of reach and your own quests were cut. They now keep to the room on the screen and the line limit, the rest shows as "+n more".
- **Fixed: Ctrl + mouse wheel only made the list bigger:** making the text smaller moved the title bar away from the mouse. The corner of the window now stays where it is, both ways. If your list is stuck too big, type /qd list reset.
- **Hall of Thanes:** the dungeon quest list now also appears there (the game names the instance "The Hall of Thanes").
- **Dungeon switch in the title row:** "Whole list / Dungeon only" sits small in the header next to "Quests" when the list is wide enough, otherwise under the tabs as before.

## 1.10.1

- **Smoother play:** fixed short stutters. In a dungeon the quest list no longer works out all dungeons after every kill or loot, only your dungeon when your quests change; the group line of a quest, the item buttons and the continent map do less work; the background check of quest levels no longer redraws the map twice a second.

## 1.10.0

- **Skip the talk before a quest:** when an NPC first wants to chat and has a quest for you, Questdon clicks through the talk for you, also several steps in a row. It stops when there is more than one answer to choose. Hold Shift to read the talk; switch it off under Accept and turn in > More ("Skip the talk before a quest").
- **Dungeon quests inside the dungeon:** in an instance the quest list shows only the quests of that dungeon, below them "Available" (givers inside first, missed ones with their giver outside in grey) and "Done" in green. A switch "Whole list / Dungeon only" under the tabs appears only inside an instance.
- **Elite, Dungeon and Raid marks:** the quest list and the quest book mark group quests with a red "Elite", "Dungeon" or "Raid", taken from the game itself where it knows the quest.
- **List by zone:** dungeon quests stand under their dungeon, not under the zone of the giver.
- **Right quest levels:** quests you do not have yet show the level the server uses (learned from quest logs) instead of an outdated value of the game client, on the maps, in the lists and on name plates.
- **One option for the window style:** the switch "Windows in the game's look" is now the choice "Window style" with "Don look" and "Blizzard look", named the same in every Don addon. Your setting stays as it was.
- **Data of 21 November:** more quest levels, objective places and paths through DonData.

## 1.9.0

- **Finished quests on the continent map:** zoom the world map out to Kalimdor or the Eastern Kingdoms and every quest that is ready to turn in shows its "?" there too, not only on the map of its zone. A click points the arrow to the exact spot.
- **Quest objectives before you accept:** hold Shift over a "!" on the world map or the minimap to read what the quest asks for.
- **Fixed:** an NPC with a quest to hand in and a new quest showed only the "!" on the world map. The marker now shows the "?" first, and Questdon's "?" lies above a "!" the game draws at the same spot.
- **Data of 19 November:** more quest levels, objective places and gathering finds through DonData.

## 1.8.1

- **Straight to the goods:** when browsing the goods is the only choice in a vendor's greeting and the vendor has no quest for you, Questdon opens the goods at once. Hold Shift to see the greeting; switch it off in the options ("Skip the greeting of vendors").
- **Quest book, journal:** the four tiles at the top show their texts in full; in a narrow book they sit in two rows. The quest card names the day as Today, Yesterday or the date, and the time in a line of its own.
- **Quest book, zones with a quest open:** in a narrow book the zone list folds into a slim bar while a quest card is open, so the zone name, the filter buttons and the quest names stay readable. The filter buttons wrap into a second row instead of being cut.
- **Data of 18 November:** more than 300 new quests from All The Things (Mount Hyjal and others) through DonData.

## 1.8.0

- **Pick the look of your quest list:** four looks with clear names, Questdon or Blizzard, each with or without background and frame, and a screenshot of each to choose from. Everybody is asked once after the update; new players get it as the second step of the start window, right after the look of the map. New installs start with Blizzard without background.
- **Group progress in the quest list:** hover a quest in any tab of the quest list to see every party member's progress, and for members with Questdon whether you can share it with them (already done, requirements not met, quest log full). Contributed by Djulio (pull request on GitHub), thank you!
- **Quest book and dialogs look like the game:** the quest book, the start window, the quest list look window, the `/way` window and the copy windows now use the game's own frames. Switch it in the Appearance tab of the options (on by default).
- **Options in the game's settings:** the options are now pages in the game's own Options > AddOns, with a dropdown for the look of the quest list and a checkbox that shows whether "Only collect and share data" is on. The gear button and `/qd` open them there.
- **Tracked recipes stay visible:** while you track a recipe, the game's tracker stays on screen for it and only its quest part is hidden, so the recipe list no longer disappears.
- **Quest level colours like the game:** the colour of a quest's level (grey, green, yellow, orange, red) now comes from the game itself, so it matches the game's own quest list in the list, the tooltips, the map and the quest book.
- **Copy link in the export window:** the link to share your data now has a button that puts it in the field to copy, and the hint above it no longer cuts the address off.
- **Fixed:** an NPC with a quest to hand in and a new quest offered the new quest first; now the turn-in comes first and auto accept waits until nothing is left to hand in.
- **Fixed:** the "ready to turn in" party line named a party member who had already finished as still open.
- **Fixed:** an error when the options switched the game's map markers back before the world map had ever been opened.
- **Fixed:** every quest pin on the world map was scaled and placed twice whenever the map was drawn; now once, so opening the map does half the work.
- **Fixed in the quest book:** the zone filters ran out of the window, the dungeon cards showed a doubled "fits your level" and an empty "prerequisites" button for dungeons without quests for you, and long names on cards did not fit.

## 1.7.0

- **Three looks for the quest list:** Don, Don without background and frame, or like the game's own quest list (one line per quest with its level, the objectives below, the distance on the right). A small window asks once which one you like; change it any time in the new **Appearance** tab of the options, which also holds the pin sizes, the arrow and the XP bar.
- **Item buttons in the quest list:** every quest with a usable item gets a button with that item right beside it, in every look and every tab. Items in your bags that start a quest get their own line on top. The single quest item button is still there as an option.
- **Fold single quests:** a button left of each quest folds it to its title, in every tab; sections fold the same way and show their count.
- **Party chat line:** when a quest of yours is ready to turn in, Questdon can say so in party chat with a clickable quest link, and players with Questdon share one line that says who is still open (switch it off with `/qd announce`). In a dungeon it says the quest is completed.
- **Group progress for everybody:** party members without Questdon show their progress too, read from the game's own quest tooltips; names show as first names in class colours.
- **Nearby tab:** finished and grey quests of your zone stand between the others by distance, so nothing you still have to hand in hides away.
- **By zone:** opens the zone you are in (or the nearest) and keeps the others closed until you open them.
- **Shift-click:** Shift-left-click a quest in the list opens it in the game's quest log, Shift-right-click in the quest book.
- **Quest book:** shows the quest levels the game gives.
- **Waypoints from `/way` are kept** for each character across /reload and logout; a click on the main quest's card picks it for the arrow.
- **New installs start at 100 %** for the list text and the pins; "!" and "?" on the world map are drawn a little smaller next to the other pins. Your own settings stay as they are.
- **Fixed:** a finished grey quest could miss its "?" on the world map.

## 1.6.0
- **Waypoints with `/way`:** `/way 45.2 61.8 Text` sets a marker on the world map and minimap, and the arrow leads you there with your text under it. A zone can go in front (`/way Westfall 45 58`), several `/way` in one line set several, and `/way` alone opens a window to paste a whole list. A waypoint goes when you reach it; right-click a marker to remove it, the ones of the zone or all (`/way clear`). The size of the markers is set under Map, More settings. With TomTom installed, use `/qd way`.
- **Fewer options:** the settings are down from 56 to 46 controls. Things nobody switched off are fixed now, and a few rarely used ones moved to "More settings".
- **Lighter:** two test tools from the first weeks are gone (`/qd xpcheck`, `/qd nettest`), and the TomTom waypoint only works while it is switched on.
- **Next to Questie:** Questdon does everything itself; the option to leave quest givers to Questie is gone.
- **The game's markers on the world map stay hidden:** with "Hide the game's markers on the world map" on, they no longer flash up for a moment, also in combat.
- **Quest list grows downwards:** after moving the quest list, it keeps its top edge and grows down instead of from the middle.
- **Quest book:** a click on the quest giver shows a marker on the map that goes when you close the map; Shift-click also sets the arrow.
- **Fixed:** taking quest items out of the bank, mail, a trade or the auction house no longer counts as a place where they are found.
- **Fixed:** the minimap pins are no longer gone for a moment when they are rebuilt.
- Needs DonData 1.2.6.

## 1.5.6
- **Turn-in "?" on the world map:** a finished quest gets its "?" again where the game draws its own marker only for some of your quests (it was missing in Thelsamar), and also when the game's option "Show Quest POIs & Blobs" is off.
- **The arrow points straight at the target:** no more detours around mountains or to cave entrances, and no yellow dots on the map and minimap.
- **Arrow with Leveldon:** the arrow follows the quest you picked in the quest list instead of Leveldon's step.
- Needs DonData 1.2.5.

## 1.5.5
- **Quest list stays on screen:** the list never grows past the bottom of the screen, so its handle stays in reach after a reload; it shows fewer quests and "+n more quests" instead.
- **Areas on the world map:** switching off the areas under the icons takes them away at once, also while the map is open.
- **Empty "!":** when a quest giver does not offer a quest and you are at the quest's level, its "!" goes away after one talk (undo: `/qd nothere undo`). The tooltip of a "!" says: Alt-click: no quest here, hide.
- **New option "Only tracked quests on the minimap"** (Map tab, off by default): the minimap shows mobs and objectives only for the quests you track; the world map stays as you set it.
- Needs DonData 1.2.4.

## 1.5.4
- **Quest book rewards:** each reward item is its own line with its icon and quality colour; hover shows the game's item tooltip, Shift-click links it. Choices are listed under "Choose one".
- **Dungeon quests in the quest book:** each dungeon card shows how many of its quests are already in your log; quests whose giver stands inside the dungeon say "Starts inside the dungeon"; click the quest giver's name to see them on the zone map.
- **OpenMap:** on OpenMap's map, Questdon no longer adds a second icon for dungeon entrances (OpenMap shows them itself).
- **Quest list gone?** `/qd list reset` turns the quest list on, puts it back in place at full size and hides Blizzard's tracker again; `/qd diag` shows the quest list's state.
- **Fixed:** with surnames hidden in WoW Forever's options, whispers between Questdon users went to the wrong name.

## 1.5.3
- **Fixed:** selling junk and repairing at a merchant work again on WoW Forever (broken in 1.5.2).
- **Show the way with: None:** no compass in the quest list and no arrow window.

## 1.5.2
- **Fixed for gamepad players (Steam Deck and others):** accepting a group invite could show "Questdon has been blocked from an action only available to the Blizzard UI". While a Blizzard dialog is open (group invite, ready check, dungeon finder), Questdon now waits: taking and handing in quests, picking the reward, sharing a quest, selling junk and repairing happen once the dialog is closed; fast loot leaves that loot window to the game.
- `/qd diag` shows the line "blizzard dialogs" (what waited, and what the game blocked).

## 1.5.1
- **Surnames on WoW Forever:** names are kept as first name and surname, as the game gives them: whispers between Questdon users reach the right player, group members are found again, and the chronicle keeps your entries (moved once to the new name).
- **Quest list:** after logging in, the handle of the quest list starts at all quests again instead of an empty list.

## 1.5.0
- **Options window for other addons:** drop-down lists (own list, the same on WoW Forever and Classic Era) and a picture or icon per tab. Luredon uses it for its options.
- **The Don look:** the quest book is a new window you can drag from 720x420 to 1300x900: Zones with zone header and zone bar, Dungeons as cards with the quests that lead there, a Journal with four tiles, search and a focus card with the quest chain. The quest list has the same look: level in the game's quest colours, the map colour as a mark, finished quests below the open ones.
- **Quest chains:** follow-up quests stand under their pre-quest; in an opened chain a finished part shows a green check and "Completed". Shift-click opens the quest book.
- `/qd dungeons` opens the quest book on Dungeons. All text windows (export, diagnostics) use one copy window; the export has a "Mark as sent" button.
- **Reward advice:** the suggested reward only shimmers.
- **Pin sizes:** new defaults 60 % on the world map and 85 % on the minimap (changed once for everybody).
- **Sharing sends only what is new:** quest turn-ins, drops, dungeon entrances, services and reward choices the data already has stay at home (with DonData 1.2.0). Fish and gathering finds count once per loot window.
- **Classic Era:** sharing works over yell (at most 6 an hour); `/qd diag` shows why something was not sent.
- **One options window for all Don addons:** switches, sliders, lists, a picture and an explanation for every option, a search over all Don addons. The gear button and the slash command open it on this addon's section. Blizzard's AddOns page only shows the status and a button.
- **Window size:** all Don windows share one scale, 80 % by default, set from 60 to 110 % under General > Window in the options window. Saved window sizes are reset once, places stay.
- **Minimap button:** new Q logo with a golden ring; the right-click menu ends with "Hide minimap button".
- **Addon list:** the addon has its own logo in the game's addon list.
- **Fixed:** map pins no longer jump to the upper left after a click when the pin size is below 100 %. Square minimaps (EllesmereUI, SexyMap and others) show points and pins in the corners. Counts read "16 / 17".
- **Update note:** new files, so restart the game after updating (a /reload is not enough).

## 1.4.0

- **New required addons: DonData and DonMap.** Questdon's quest database is now the addon **DonData**, its map pins, arrow and compass are the addon **DonMap**. The CurseForge app installs both for you. If you install by hand, download DonData and DonMap too and put their folders next to Questdon in `Interface\AddOns`, or Questdon does not load.
- **Update note:** new files, so restart the game after updating (a /reload is not enough).
- **Same quests, shared with Leveldon:** the quest data, and everything Questdon learned while you played, now live in DonData. It is loaded once for Questdon and Leveldon, and what you learned moves over by itself at your first login.
- **Map, arrow and compass from DonMap:** the quest pins on the world map and the minimap, the direction arrow, the compass and the way back to your corpse are drawn by DonMap. They look and work as before. The inn, auction house, flight master and bank symbols now also show in combat and no longer grow when you zoom the minimap. `/donmap questdon` and `/donmap services` switch them off and on.
- **Better reward advice:** the green frame now uses the same gear score as Geardon: the stats for your class and talent tree, plus armor and weapon damage. It marks the reward that gains the most over what you wear; the pick of other players of your class only shows when no reward beats your gear. No green frame on a one-hand weapon or a shield while you wear a two-hander. The gold coin for the most valuable reward stays.
- **Lighter:** learned and shared data takes about a third of the memory it took, quest texts are only read when you first need one (about 1 MB less after loading), turn-in names of finished quests no longer read all texts, and the minimap waypoints, the quest list and the XP bar no longer run timers of their own.
- **More Forever quests known:** quest IDs from the Forever game client fill gaps in the data.
- **Spawn fixes:** the Vile Fin murlocs of Silverpine Forest and the owlbeasts of Winterspring no longer show on the edge of the neighbouring zone; on Classic Era the Magenta Cap Clusters at the Uldaman entrance are in the Badlands.
- **Shared base:** options, minimap button and window style come from DonCore, the common base of the Don addons. Your button position and settings stay.

## 1.3.13

- **Update note:** new files, so restart the game after updating (a /reload is not enough).
- **Inns, auction houses, flight masters and banks on the map:** the world map shows them with the game's own tracking symbols, for your faction and the neutral towns (Booty Bay, Gadgetzan, Ratchet, Everlook and more). Mouse over: what it is; click: the arrow leads you there. One switch in Options > Map, on by default. Forever and Classic Era each use their own data (ForeverDB, CMaNGOS classic-db).
- **Quest chains at a glance** (thanks to L3Hummus for the idea): in the quest book's zone list the chain of the quest you open is drawn right under it as a diagram, with branches side by side, the parts you finished and the next step. A click on a part opens that quest; Shift-click a quest in your quest list to open it there.
- **Fewer options:** the options window went from 89 to about 50 switches. Things that every player should simply have are now fixed (for example confirmed quests only), the rest is sorted by what it is for. Compass and arrow are one choice now ("Show the way with": compass, arrow or both).
- **Clearer texts:** one name for each thing in all languages (Questdon's pins on the map, the game's markers), tooltips without references to the old Questdon window, and the title bar of the quest list tells you about Ctrl + mouse wheel (text size) and Shift + mouse wheel (opacity).
- **Look:** the quest book, the options window, the menus and the arrow take their colours from the same set as our other addons.
- **Classic Era:** the options button shows a gear instead of an empty square.
- **Small fixes:** the quest book button in the quest list header shows the book again instead of an X; removing a character from the journal asks once more before it goes.

## 1.3.12

- **Update note:** new files, so restart the game after updating (a /reload is not enough).
- **Arrow:** dungeon quests point to the entrance while you are outside; event and explore quests point to their place instead of the quest giver (Forever and Classic Era, for example the Fargodeep Mine).
- **Pin size:** Options can now scale the quest pins on the world map and the minimap (25 to 200 %).
- **Sizes for large screens:** on WQHD and 4K screens the XP bar and the quest list text start at 100 % and 90 % instead of 145 % and 120 % (only while you still use the defaults; your own values stay).
- **Options window:** headers are no longer cut off ("- W...", "Qu...").
- **Gathering places for the shared data:** when you gather herbs, mine ore, skin a creature or fish, Questdon notes the place, the node or creature and what you got, and shares it with the other learned data (option "Learn quest data"). Nothing new is shown in the game yet; the finds help the shipped data grow.
- **Complete quest lists:** Questdon notes which quests each character has completed, and /qd scan asks the server which quest IDs exist (in the background, a few hours, /qd scan status). Both help us find quests that are still missing in the data. Nothing new is shown in the game.
- **Data:** All The Things and ForeverDB updated (Forever build 70532); ForeverDB is now credited in the README.

## 1.3.11

- **Update note:** new files, so restart the game after updating (a /reload is not enough).
- **Now also for WoW Classic Era (and Hardcore):** the same download works in Classic Era with its own quest data from CMaNGOS classic-db on Era's maps. Sharing on Era uses its own channel, so Era and Forever data never mix.
- **Moments in the journal:** besides quests the journal now keeps the moments of your adventure: a screenshot (with place, quest and group; a click shows a card with a map dot and a note field), a death, a dungeon visit with its bosses, a new zone, rare loot or better, a new home inn and a new reputation rank. The filter "Moments" shows only them; options under Comfort > More settings.
- **Chapters and recap:** the filter "Chapters" sums up your time in each zone as a card (quests, levels, play time, deaths, who you played with); a click opens it. "Review" shows your numbers and records, the last week, your characters and a bar of play time per level. "Copy as text" at the bottom right gives the journal as text to paste, for example into Discord.
- **Only collect and share:** one switch turns off everything Questdon shows and does by itself (map markers, quest list, arrow, XP bar, tooltips, automation) and keeps learning and sharing on, so you help the quest data without seeing Questdon. A second click brings your settings back exactly as they were. In the start window, the minimap menu, Options > Sharing and data, or /qd collect.
- **Arrow and compass:** while Leveldon shows the compass in its window, Questdon's arrow and the list's compass stay aside. The rows "Show window" (direction arrow) and "Compass in the quest list" now say "Leveldon" instead of "on" then, and the explanation on the right tells how to see them again.
- **Arrow without plate:** Options > Quest list and arrow > "No background and frame" under Direction arrow hides the plate and frame behind the arrow's text, as for the quest list. This is now the default, and with this update the quest list and the arrow both go see-through once for everybody (switch the frame back on in the same place). The tab now has headers "Quest list" and "Direction arrow", so you can tell at a glance which option belongs to which.
- **For Leveldon:** the API has ArrowMode/SetArrowMode (arrow on, list compass off, the values before are kept) and ArrowPlain/SetArrowPlain, used by Leveldon's new option "Arrow instead of the compass".
- **Quest list on a key:** Key Bindings > AddOns > Questdon > "Show or hide the quest list".
- **Postcards for screenshots:** a screenshot in the journal now shows a picture made by the game itself, no helper needed: the map around the spot with a gold dot, your character in the gear you wore, the creature you had targeted, and a tint for the time of day.
- **The story:** the card of a quest you turned in shows what the quest giver told you at the turn-in (shortened; option "Story in the journal", on).
- **Quest levels and turn-ins:** levels the game showed in our players' quest logs are now part of the data, so colours and the grey folding follow them for quests outside your log too; more levels and turn-in places for quests that are new or changed in Forever.
- **Lighter:** the quest list and the minimap no longer rebuild on every quest log event when nothing they show changed, and zooming the world map back to a zoom step you saw before reuses its symbols.
- **Small fixes:** the line under Leveldon's target is no longer cut off in the objective area, the compass is never empty (the next objective also when it is further than 400 yards), a breadcrumb hint names the quest it leads to, and a pin's tooltip says "Chain: step 2 of 3".
- **Walking NPCs:** routes that players saw an NPC walk are marked as confirmed; an NPC seen far away from its route loses the doubtful route.

## 1.3.10

- **Symbols over the right mobs and items:** when the game lists a quest's goals in another order than Questdon's data (Slimy Menace and An Enticing Offer after a Forever update), Questdon now matches them by the names of the mobs and items, so what you still need gets its symbol and finished goals lose theirs. What Questdon had learned for these two quests in the wrong order is dropped once. Questdon also remembers the order it saw, and while a quest's order is unclear it learns nothing for it rather than something wrong.

- **Lighter while questing:** a kill or a loot no longer makes the quest list, the walking routes, the quest item check and the sounds work everything out again; counts and XP are written into the list in place, the arrow no longer makes new garbage at every frame while it follows a guide like Leveldon, and the world map no longer draws its pins anew while it is closed or when nothing on it changed. Fewer small stutters while you quest.

- **Better data from your play:** with "Learn quest locations" on, Questdon also notes what an NPC is when you use it (vendor, trainer, innkeeper, flight master, spirit healer) and adds it to /qd export, so Forever's new zones get their trainers and inns.

- **Open data only:** Questdon's quest data now comes only from open sources: All The Things, the open Classic database CMaNGOS (positions converted to Forever's maps with the client's own map frames), ForeverDB and what Questdon players record. Quest texts before you take a quest are in English; once a quest is in your log the game shows its own text in your language.

- **Fold sections of the quest list:** click a section header (Ready to turn in, Nearby, a zone) to fold it; folded sections move to the bottom with their header and the number of quests, a second click opens them again.

## 1.3.9

- **Questdon's own options window:** all options in tabs (Map, Quest list and arrow, Accept and turn in, XP bar, Comfort, Sharing and data, Help), each with a short explanation and an example picture, and a search over all of them. Open it with /qd, the cog in the quest list or the minimap button's menu.
- **First start:** a small window lets you pick how the map looks (Questdon's symbols, Questdon's dots or only the game's own map) and switch the arrow, the quest list, auto accept and a see-through quest list on or off. /qd setup brings it back.
- **Symbols on the map:** quest mobs, loot, objects to click, places to explore and items to use get their own symbols; spots close together are one symbol over a soft area in the quest's colour. Questdon can hide the game's own quest markers so the map is not drawn twice.
- **Walking quest NPCs:** NPCs who walk a route (for example quest givers on patrol) show their path as a red dotted line on the map and minimap. Questdon players' sightings confirm the routes; doubtful ones are left out.
- **See-through quest list:** for new players the list shows without background and frame, with outlined text that stays readable over any ground; one switch (start window or options) brings the frame back. Folded, the list says how many more quests it holds.
- **Play times for better data:** Questdon measures how long quests take in their objective area, how often quest items drop, how long flights take and which quests get abandoned, and shares these numbers like the other learned data (option "Share play times", only numbers, no names). They make the quest data and Leveldon's routes better.
- **Much lighter:** Questdon makes far less new memory while you stand and walk (quest list, arrow, minimap, sightings and the calls of other addons like Leveldon), which means fewer small stutters. /qd mem shows each part with its calls a second.
- **Fixes:** quest mob dots no longer go missing on the world map when many quests share a zone (northern Tirisfal murlocs), the game's markers come back at once when you switch their hiding off, the size handle no longer covers the X of the folded list, places learned right after a loading screen no longer land on the continent map, and "only the game's map" leaves the turn-in ? to the game as well.
- **Quest data:** chain fixes (warrior letters, Forever's own steps, quests that are one of two choices) and the newest places learned by players.

## 1.3.8

- **Smoother:** far less work in the background. The quest list no longer rebuilds all quest points every second, unchanged map and minimap dots are reused, the quest log is read again only when it changes, the player's position is read without making new tables, and in a fight Questdon updates at most once a second. This removes the small stutters some players had with 1.3.7. /qd mem measures how much memory the quest addons take and which part of Questdon makes new memory.
- **Breadcrumb warning:** when a breadcrumb you have not done leads to a quest, Questdon says so and leaves that quest to you instead of accepting it, because taking it makes the breadcrumb and its XP disappear. Breadcrumbs also leave the map once their quest is taken.
- **Objects and mobs apart:** objects to click (crates, plants, chests) are diamonds on the map and minimap, mobs stay round dots, and the arrow says "click the objects" when you are there. Where a quest item is used, the pin shows the item's icon.
- **Easier to read maps:** mouse over a dot and the other quests' dots step back; a dot you stand on fades so you see the mob itself.
- **The arrow leads to the mobs:** far away it leads to a group of spawns instead of a lone one that is a little nearer.
- **Quest item button:** a small watch shows that the button changes once the fight is over, the button shows charges and dims while you are far from where the item is used.
- **Other addons:** selling junk, repairing and fast loot are left to Leatrix Plus, ElvUI or a vendor or loot addon that already does them (Questdon says so once). With Geardon, rewards that are an upgrade for you are marked before you take the quest.
- **Quest log headings:** quests under a heading you collapsed in the game's quest log stay in Questdon's list and on the map.
- **Search:** the quest book search finds "ärger" in "Ärger" and Cyrillic words in any case.
- **A reward for your class:** a green frame marks the reward players of your class pick most often. Until enough of them have picked, it marks the one with the right armor and stats for your class, if it beats what you wear. The gold coin for the highest vendor price stays. What you pick yourself is shared anonymously (quest, class and item only).
- **Quest givers where they really stand:** where players take or hand in a quest somewhere else than the data says, Questdon now shows that place (for example Shhh! We're Hunting Kobolds in Northshire). Plus the newest places, follow-ups and objectives learned while playing.
- **Quest list under Leveldon:** docked under Leveldon's window, the handle at the bottom right sets how many quests the list shows; the width stays Leveldon's. Plus new ways over the hills in Elwynn Forest for the arrow.
- **Group quests marked:** elite and other group quests say (Group) behind their name in the quest list, in the colour of their level.
- **Timed quests:** the quest list shows the time left of a timed quest.
- **No gold paid by Questdon:** also when the game opens the reward window right away, a quest with a gold cost is left to you.
- **Undead start:** the arrow leads straight to Marla's grave (Death Knell's valley and Solliden Farmstead were taken for mountains), the ? of a quest handed in at a quest giver is no longer hidden under that giver's !, Discipline shows the Deathguards to punish, Fields of Grief all pumpkin patches and Scavenging Deathknell the equipment boxes.
- **Fixes:** the quest item button no longer gets stuck when you drag it into a fight, the turn-in ? stays when Questie is installed but switched off, a failed quest's item leaves the button, and a quest you accept in a fight is shared with your group afterwards.
- **Quest data:** many prerequisites, quest givers, levels and race and class rules corrected (warlock quests for every warlock race, hint quests no longer required).
- **Newest quest data:** ATT's latest Forever data with new quests in Teldrassil, Darkshore, the Barrens and Duskwood, and the Mulgore chains linked in the right order.

## 1.3.7

- **The old Questdon window is gone:** the quest list does its job now. At its bottom: quests in the log (yellow when nearly full), quest items no quest needs any more (click twice to destroy the first one) and your group's quest progress. The quest book button sits in the list's title bar, /qd panel switches the quest list. Dungeon quests: the minimap button, the quest book or /qd dungeons.
- **One ! on the minimap:** where the game marks a quest giver, Questdon draws no second ! or ?, now in the whole minimap view and not only close by.
- **Compass and arrow:** the quest list's compass and the separate direction arrow are two switches now. By default the list shows the compass and the arrow window is off; switch the list's compass off and the arrow comes back, or switch both on.
- **Grey quests in the quest list:** quests that give no XP for your level are folded into one line at the bottom; click it to show or hide them, or hide them completely with the option "Hide grey quests". Right-click a quest for a small menu: abandon it, hide it from the list, or show the quests you hid.
- **More known ways for the arrow:** the ways Questdon players walked, your own and the shared ones, now come with the data, so the way around mountains is known in more places.
- **Quest data:** more quest chains, turn-ins and objective places learned while playing, also from other Questdon players. Disrupt the Attacks (Barrens) shows for every Horde player from level 9; it waited for Journey to the Crossroads before, which is only a hint quest. The class sigils in Shadowglen show right after The Balance of Nature (1/2).

## 1.3.6

- **Update note:** new files, so restart the game after updating (a /reload is not enough).
- **Your own quest list:** Questdon's window replaces Blizzard's quest tracker. On top the quest you picked, with its objectives as small blocks and a compass that takes the place of the arrow. Below your other quests, finished ones first and the rest by distance with a small needle each, or by zone (also by level) like Blizzard's list. Click a quest to pick it. Three tabs on top switch between nearby, by zone and by level. A handle at the bottom right sets the width and how many quests it shows, Ctrl + mouse wheel the text size. The background can be made lighter down to no background at all. /qd list switches back to Blizzard's tracker.
- **Quest levels as the game shows them:** Questdon's lists and markers show the level from your quest log (the quest's own level), where they showed the level you may take it at before.
- **No more doubled ! and ? on nameplates:** quest givers and turn-ins keep only the game's own ! and ?. Questdon's pins over the mobs of your open objectives stay.
- **Read the whole quest:** Shift-click a quest (or the book button) and read its whole text, objectives and rewards; click again to close it. Texts of quest givers are kept, so you can read them again later.
- **Every dungeon entrance:** all 27 dungeons and raids now have their entrance on the map, also Uldaman, Blackrock Mountain, Dire Maul, Stratholme, Naxxramas, both Ahn'Qiraj raids, the Hall of Thanes, the Ruins of Lordaeron and the City of Dalaran. Where there are two ways in (Uldaman, Stratholme, Blackrock Mountain), both are marked and "Mark entrance" takes the nearer one. The Deadmines, Shadowfang Keep, Gnomeregan, Maraudon and the Wailing Caverns now show the spot where you walk in.
- **Entrances learned by players:** when you walk into a dungeon, Questdon notes the way in and shares it like other learned data. A way in nobody knew yet appears on the map once players confirmed it.
- **Markers where the NPCs stand:** quest givers, turn-ins and quest mobs now sit on Forever's maps of Mulgore, the Eastern Plaguelands, Stormwind and Redridge. Before, they were off by up to a tenth of the map in the Plaguelands and by up to 150 yards in Stormwind. Everywhere else markers sat a few yards too far to the top left; that is fixed too.
- **About 400 more quests:** classic quests that were missing, among them the Western Plaguelands, Maraudon, Scholomance, Zul'Gurub and other level 55 to 60 quests, and class quests for druids, priests and warlocks. They count as not confirmed until the game shows them.
- **Traditional Chinese:** what to do in a quest, for about 1,900 quests, NPC names come from the game.
- **Dungeon quests:** about 20 quests that belong to a dungeon (Uldaman, Stratholme, Dire Maul and others) now show in its list.
- **Turn-ins in the NPC tooltip:** mouse over an NPC and see which of your quests you hand in there, a yellow ? when finished, a grey one when not yet.
- **Ways around mountains:** where a way is known, the arrow leads around mountains and cliffs (down the ramp instead of over the edge) and says "the way around". Questdon notes where you walk and shares it like other learned data, so the ways of other Questdon players help too. The mountains of Mulgore, Elwynn Forest, Duskwood, Ashenvale, Tirisfal Glades, Teldrassil, Darkshore, Dun Morogh, Loch Modan, Westfall, Redridge Mountains, Wetlands, Hillsbrad Foothills and Zephras Isle come checked on the map. Elsewhere the arrow points straight until ways are known. A target deep in a cave or inside a building sends you to its way in first ("first to the way in"), then along the tunnels; Questdon learns the ways in where you walk. The way also shows as dots on the world map and the minimap (option "Show the way as dots").
- **New hover cards on the map:** mouse over a quest marker on the world map or the minimap and a small card in the quest book look shows the quest: the level as a coloured badge, a stripe in the marker's colour (gold: take, green: turn in, the quest's colour: objective, blue: dungeon) and only the lines that matter.
- **NPCs that walk around:** where you met a quest NPC at places far apart, its map pin says so, so you look nearby instead of at one spot.
- **Quest data:** turn-in places of about 350 more quests (also at objects like cauldrons and graves), about 50 more quest starts, spawn points of more quest mobs, and for about 30 quests that only name an item, who drops it or where it lies. About 20 quests now know the quest that comes before them. Newest All The Things data with more Wetlands and Mulgore quests. Turn-ins at an NPC who stands in several zones now point to the one in your quest's zone (Call of Earth for shamans, Grom'gol in Stranglethorn).

## 1.3.5

- **Update note:** new files, so restart the game after updating (a /reload is not enough).
- **Dungeons by your level:** the Dungeons tab sorts every dungeon by you ("Your level", "Coming up", done), with its level range, its picture and how many of its quests you have done. Below: what to take now, what to do first and what is not yet and why. "Mark entrance" leads the arrow there, "Show on map" opens the map at the entrance.
- **Dungeon entrances on the map:** every dungeon and raid with a known entrance shows on the world map, and on the minimap when you are close. Click: the dungeon in the quest book. Right-click: mark it for the arrow.
- **Quest mobs on the minimap:** every spawn point of your quest mobs and objects around you. Where a field has many dots, close ones are bundled into one slightly larger dot that lists its quests, on the minimap and the world map. Option "Thin out dense objective dots".
- **Quest mobs stand out:** a pin in the quest's colour with a golden rim above the nameplate of a mob you need.
- **Quest items that start a quest:** a looted book or letter that starts a quest now shows on the quest item button once you can take that quest, with a small note above it the first time. One click opens the quest.
- **Arrow moves on by itself:** after a turn-in, or once you arrived, the arrow points to the next quest to turn in or a nearby open objective.
- **Quest details for about 4,800 quests in every language:** what to do, who gives and takes the quest, where the objectives are, from which level, and the rewards. NPC names show in your game language.
- **"?" where you turn in,** also for quests you never turned in before.
- **Repeatable quests:** no longer turned in automatically and hidden on the map (option to show them).
- **Shared quest data reaches players who were offline:** what Questdon shares goes out again once a day.
- **Quest data:** turn-in places of about 2,800 more quests, about 70 corrected quest starts and about 500 more quest mobs with their spawn points.

## 1.3.4

- **New direction arrow:** a golden compass needle that shines brighter and glows as you get close, a golden seal that pulses gently when you have arrived, and the target on a dark blue plaque with a thin golden line, like the quest book. The distance stands out in gold.
- **Minimap button:** left click opens the quest book, right click a small menu with the most used switches (quest markers, quest mobs, arrow, auto accept and turn in, XP bar, window) and all options. Mouse over shows what the window showed: quests here, dungeon quests and your quest log. Drag it around the minimap. The Questdon window is now off for new players; switch it on in the menu. A new button in the window's title bar sends it to the minimap.
- **New look for the quest book:** a gold frame with ornaments, framed tabs, every line as a card, your zone's map round in a gold ring and the day's numbers as cards.
- **Quest details:** click a quest in the quest book and a card on the right shows everything at one glance: quest giver and place, what to do, where to turn it in, the quests before and after it, plus buttons for the arrow and the world map.
- **Dungeon quests step by step:** each dungeon quest stands out as the goal, with what to do inside. Below it the quests to do first, numbered in the order you walk them on a gold line (quests you can do side by side share a number), each with what to do and where. Quest givers now have their names.
- **Dungeons tab:** every dungeon as a card with how well it fits your level, what is in your log, what you can pick up and where. "Route" leads the arrow from quest giver to quest giver, nearest first, and moves on when you accept a quest.
- **Zones tab:** filter the quests of a zone (available, in your log, later, done) and sort them by distance. The zone list shows "12/48" next to each bar.
- **Journal:** accepting and turning in a quest is one line now, with how long it took. Each day shows its quests, XP and XP per hour, and a small chart shows your XP of the last seven days.
- **No second "!" on the minimap:** the game marks every quest giver near you on the minimap itself. Questdon now leaves those to the game (within about 80 yards), so the two "!" no longer sit on top of each other. Farther away Questdon draws as before. Option "No second ! or ? where the game shows one", on by default.
- **Profession quests:** quests that need a profession, such as "Camping 101: Tailoring", now show their "!" once you have learned that profession. Before, Questdon left them out completely. In the quest book they say "profession not learned" until then.
- **Dungeon chains:** a quest in two parts, such as "Destruction in Deadmines", no longer lists its whole chain twice. The second part only points to the first, a step shared by two quests stands under the first one, and parts with the same name show "(1/2)" and "(2/2)".
- **Optional objectives:** the arrow no longer leads to an optional objective such as "listen to ..." while the real objective is still open. On the map and minimap optional objectives are dimmed, and nameplates get no mark for them.
- **Bugged (Zephras Isle):** the Skyhoppers now show their spawn points.
- **The Missing Scholar (Zephras Isle):** the unconscious scholar is marked inside the cave, no longer at the quest giver in front of it.
- **Quest data:** the newest All The Things data with seven new Wetlands quests and corrections for Zephras Isle. On top, about 250 Forever quests that All The Things does not have yet: class quests of all classes, and quests in Desolace, Duskwood, the Wetlands, Stranglethorn Vale, Shen'dralas and more. And the turn-in places of more than 700 quests's Forever quest pages (the Alliance zones up to level 30 and Zephras Isle), so the arrow and the map know where to hand them in.
- **New dungeon City of Dalaran** (coming in a later beta update): its quests for both factions, with the quest givers in Stormwind, Undercity, Hillsbrad and Silverpine, and the quest that leads there. Also new: "Seeking Caitlin" for the Excavation Site, "Past Due" for the Scarlet Monastery and the shaman quest "Elemental Aid" for Razorfen Kraul.
- **Zone progress:** quests with a version for every start zone, such as "Camping 101", no longer count as done in zones you never visited.

## 1.3.3

- **Shorter quest tooltips:** on the world map and minimap the level stands in the title, "[6] Al'Aketh Assassins", in its difficulty colour. Below only what helps: quest giver, chain, dungeon, group, and a small "not confirmed yet" where only the data knows the quest. Hold Shift for where the data comes from.
- **Quest book, new tab "Dungeons":** every dungeon with its quests for you, sorted by level. Under each quest you see what to do first, with quest giver and zone, so you can pick up the whole chain before you go in.
- **Learned in the game:** more turn-ins, follow-up quests and objective spots from players' exports are bundled (Zephras Isle, Teldrassil, Elwynn Forest, Dun Morogh, Westfall, Redridge Mountains, Tirisfal Glades and more).
- **Export:** after sending an export, click "Mark as sent": the next `/qd export` only shows what is new or changed. `/qd export all` still shows everything, now also the list of quests the server doesn't know. The note to export before you log out is gone, the game keeps what Questdon learned.
- **Zephras Isle:** spawn points for the quest mobs and objects of the Skyborne start zone, and its quest givers' turn-ins.
- **Overlapping markers:** where quest givers stand close together, as on Zephras Isle, their "!" no longer cover each other on the world map and the minimap. They become one marker that lists all quests; zoomed in, they come apart again. And where the game draws its own "!", Questdon no longer puts a second one right next to it.
- **Window buttons:** the gear and the other buttons in the Questdon window can be clicked again when an action bar addon such as Bartender4 sits underneath.
- **Action bar addons:** with Bartender4, ElvUI or Dominos the ornament and the clickable reputation bar only show while the game's own bars are on screen, and they fade along with them.
- **QuestdonNet channel:** it no longer takes /1 from General. Questdon waits for the game's channels and moves its own channel behind them.

## 1.3.2

- **Blizzard's XP bar hidden:** while the Questdon XP bar is shown, the game's own XP bar is hidden (option, on by default). Your action bars stay where they are.
- **Ornament in its place:** an ornate band joins the two ends of the action bar where the game's XP bar was (option, on by default).
- **Clickable reputation bar:** a faction you track in the reputation list shows in Questdon's own bar in the same look; a click opens the reputation list (option, on by default).
- **Translations:** French, Spanish (Spain and Latin America), Brazilian Portuguese, Russian, Korean and Traditional Chinese.
- **Texts that fit:** long texts in the quest book shrink a little or are shortened, with the full text in the tooltip, so no language breaks the layout.

## 1.3.1

- **Minimap:** the quest objective dots have a dark ring, so they stay visible on green ground.

## 1.3.0

- **Quest book:** a new large window with three tabs. Open it with the button at the bottom of the Questdon window, /qd journal, /qd zone or /qd search.
  - **Journal:** your own quest diary per character. Accepted, turned in (with XP and money), abandoned and failed quests and your level-ups, with date and time. Today's quests, XP and money at the top, filters, and the quests you did before as "done earlier".
  - **Zones:** pick any zone of Kalimdor, the Eastern Kingdoms and Zephras Isle. Its map with the parts you explored, your progress and all its quests. Quests of a chain with the same name are one line that opens. Quests of the higher zones that are only in the older data are listed with a note until Forever confirms them.
  - **Search:** your journal, every quest and every zone by name, level or quest ID.
- **No second ? on the map:** where the game marks the turn-in of a finished quest itself, Questdon draws no learned turn-in point.

## 1.2.2

- **Spawn points for the Horde start zones:** Durotar (with the Valley of Trials), Mulgore (with Red Cloud Mesa), Tirisfal Glades (with Deathknell) and The Barrens now bring every spawn point of quest mobs and quest objects too. Together with 1.2.1 this covers both factions up to roughly level 30.
- **Spawn points up to level 60:** Desolace, Thousand Needles, Dustwallow Marsh, Alterac Mountains, Stranglethorn Vale, Swamp of Sorrows, Badlands, Feralas, Tanaris, The Hinterlands, Searing Gorge, Azshara, Blasted Lands, Un'Goro Crater, Felwood, Burning Steppes, Western and Eastern Plaguelands, Winterspring and Silithus too. Every leveling zone of Kalimdor and the Eastern Kingdoms now has them.
- **Learned in the game:** turn-ins, follow-up quests and objective spots from players' /qd export are bundled (for example, "Kobold Camp Cleanup" only shows after "A Threat Within", and "The Adventurer" in Tirisfal only after the start zone chain).
- **New Forever mobs and quests:** new Forever variants that drop quest items (Vile Fin in Tirisfal, Razormane and Oasis Snapjaws in The Barrens and more) count as quest mobs, and the new Forsaken paladin quests show their targets.

## 1.2.1

- **Spawn points for 14 zones:** every spawn point of quest mobs and quest objects, for Elwynn Forest (with Northshire), Dun Morogh (with Coldridge Valley), Teldrassil (with Shadowglen), Westfall, Loch Modan, Darkshore, Redridge Mountains, Wetlands, Duskwood, Ashenvale, Silverpine Forest, Hillsbrad Foothills, Arathi Highlands and Stonetalon Mountains. That is roughly level 1 to 30, mostly the Alliance side; the Horde quests of these zones are included. The Horde start zones and The Barrens follow in a later version.
- **New Forever quests and mobs:** the new Forever quests of these zones get their spawn points too, and new Forever mobs that also drop quest items (for example Dragonmaw in the Wetlands, Witherbark in Arathi) now count as quest mobs: icon, tooltip and spawn points.

## 1.2.0

- **Quests of the zone:** a new window lists every quest of the zone: in your log, available, later (with the reason) and done. Click one: the arrow points there and the map marks it. `/qd zone` or the new list button in the title bar.
- **More spawn points:** quest mobs show all their spawn points for the first quests (Elwynn, Westfall, Redridge and more), and Questdon now also learns where quest mobs are when they come close to you, shared with other players.
- **Title bar:** a gear button opens the options.
- **Back to your corpse:** after you release your spirit, the arrow leads to your corpse.
- **Learns new quest mobs:** mobs that gave credit for a quest without mob data (many new Forever quests) now get quest icons, tooltips and learned spots too.
- **XP only once:** while the XP bar is shown, the window leaves out its experience lines; the bar now also shows where in the level you land after turning in.

## 1.1.0

- **Learn together:** Questdon now shares what it learns with other Questdon players (only numbers, no names): your guild and group, and everyone else through a hidden channel. Turn-ins and objective spots that enough players reported show up for everyone. Both on by default, each with its own option.
- **Learns more while you play:** quest chains, quests that start at objects or from items, which mob, object or item counts for an objective, and where quest items drop.
- **Much more quest data:** many new Forever quests with start, turn-in and objectives for both factions, plus an updated quest database.
- **Quests that are not there:** when a quest giver never offers a quest, Questdon hides it for all your characters. For quest givers without a dialog, Alt-click the ! or target the NPC and type /qd nothere.
- **Nearest quest:** now off by default and, when on, only points to confirmed quests close to you.

## 1.0.0

First release on CurseForge.
