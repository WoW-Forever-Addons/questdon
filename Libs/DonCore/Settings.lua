---------------------------------------------------------------------------
-- Version (module "Version", minor 1, 01.01.2027, Daniel: "mache bei allen addons eine kurze chat notiz beim
-- spielstart, wenn die version nicht aktuell ist"; chosen: through other players). It lives in this file because every
-- Don addon loads Settings.lua; it is a module of its own with its own minor.
-- An addon cannot look at CurseForge, so the Don addons tell each other their version numbers: one unseen addon
-- message (prefix "DonVer", "v1 Questdon=1.15.0 Geardon=1.10.0 ...") to the guild and the group some seconds after the
-- login and on joining a group, and through a channel an addon names (AddChannel; Questdon's open channel). Who hears
-- an older version than their own answers once after a short random wait, unless somebody else did. The highest
-- version heard is kept in the addon's saved options (db.versionSeen); at the next start of the game one line in the
-- chat says so (switch db.versionNote, on; nil counts as on). Nothing else is shown, nothing during the session.
-- Settings:Attach registers every addon by itself: V:Register(addonName, getDB, say).
---------------------------------------------------------------------------
do
  local V = LibStub("DonCore-1.0"):NewModule("Version", 1)
  if V then
    V.addons = V.addons or {}     -- addon (folder name) -> { db = function, say = function }
    V.order = V.order or {}
    V.channels = V.channels or {} -- functions that give the id of a chat channel or nil
    V.sent = V.sent or {}         -- chat key -> time of the last line sent
    V.good = V.good or {}         -- chat key -> time of the last line heard with nothing older than ours
    V.pending = V.pending or {}
    local PREFIX, HEAD, MAXLEN = "DonVer", "v1", 240
    local GAP, START, LATE = 60, 15, 120
    V.PREFIX = PREFIX

    local MSG = "Version %s is out, you have %s. Update it where you got the addon."
    local OPT = "Note when a newer version is out"
    local TIP = "On: at the start of the game one line in the chat when another player has a newer version of %s. For that the Don addons tell their version numbers to your guild and group, unseen. Off: no note."
    local WORDS = {
      deDE = { [MSG] = "Version %s ist erschienen, du hast %s. Aktualisiere das Addon dort, wo du es herhast.",
        [OPT] = "Hinweis, wenn es eine neuere Version gibt",
        [TIP] = "An: beim Spielstart eine Zeile im Chat, wenn ein anderer Spieler eine neuere Version von %s hat. Dafür nennen die Don-Addons ihre Versionsnummern unsichtbar an Gilde und Gruppe. Aus: kein Hinweis." },
      esES = { [MSG] = "Ha salido la versión %s, tienes la %s. Actualiza el addon donde lo conseguiste.",
        [OPT] = "Avisar cuando haya una versión más reciente",
        [TIP] = "Activado: al iniciar el juego, una línea en el chat cuando otro jugador tiene una versión más reciente de %s. Para ello los addons Don comunican sus números de versión a tu hermandad y a tu grupo, sin que se vea. Desactivado: sin aviso." },
      esMX = { [MSG] = "Salió la versión %s, tienes la %s. Actualiza el addon donde lo conseguiste.",
        [OPT] = "Avisar cuando haya una versión más reciente",
        [TIP] = "Activado: al iniciar el juego, una línea en el chat cuando otro jugador tiene una versión más reciente de %s. Para ello los addons Don comunican sus números de versión a tu hermandad y a tu grupo, sin que se vea. Desactivado: sin aviso." },
      frFR = { [MSG] = "La version %s est sortie, vous avez la %s. Mettez l'addon à jour là où vous l'avez obtenu.",
        [OPT] = "Prévenir quand une version plus récente existe",
        [TIP] = "Activé : au lancement du jeu, une ligne dans le chat quand un autre joueur a une version plus récente de %s. Pour cela, les addons Don communiquent leurs numéros de version à votre guilde et à votre groupe, sans rien afficher. Désactivé : aucun message." },
      koKR = { [MSG] = "%s 버전이 나왔습니다. 현재 버전은 %s입니다. 애드온을 받은 곳에서 업데이트하세요.",
        [OPT] = "새 버전이 나오면 알림",
        [TIP] = "켜기: 다른 플레이어가 %s의 더 새로운 버전을 쓰고 있으면 게임을 시작할 때 대화창에 한 줄로 알립니다. 이를 위해 Don 애드온들은 버전 번호를 길드와 파티에 보이지 않게 전합니다. 끄기: 알림 없음." },
      ptBR = { [MSG] = "A versão %s foi lançada, você tem a %s. Atualize o addon onde você o obteve.",
        [OPT] = "Avisar quando houver uma versão mais recente",
        [TIP] = "Ligado: ao iniciar o jogo, uma linha no chat quando outro jogador tem uma versão mais recente do %s. Para isso os addons Don informam seus números de versão à sua guilda e ao seu grupo, sem aparecer. Desligado: sem aviso." },
      ruRU = { [MSG] = "Вышла версия %s, у вас %s. Обновите аддон там, где вы его получили.",
        [OPT] = "Сообщать о выходе новой версии",
        [TIP] = "Вкл.: при запуске игры одна строка в чате, если у другого игрока более новая версия %s. Для этого аддоны Don незаметно сообщают номера своих версий вашей гильдии и группе. Выкл.: без сообщения." },
      zhTW = { [MSG] = "版本 %s 已推出，你的版本是 %s。請到取得插件的地方更新。",
        [OPT] = "有新版本時提示",
        [TIP] = "開啟：其他玩家有較新版本的 %s 時，進入遊戲時在聊天視窗顯示一行提示。為此 Don 插件會把版本號碼以看不見的方式告訴你的公會和隊伍。關閉：不提示。" },
      zhCN = { [MSG] = "版本 %s 已发布，你的版本是 %s。请到获取插件的地方更新。",
        [OPT] = "有新版本时提示",
        [TIP] = "开启：其他玩家有较新版本的 %s 时，进入游戏时在聊天窗口显示一行提示。为此 Don 插件会把版本号以看不见的方式告诉你的公会和队伍。关闭：不提示。" },
    }
    V.MSG, V.OPT, V.TIP = MSG, OPT, TIP
    function V.Word(text)
      local loc = type(GetLocale) == "function" and GetLocale() or nil
      local t = type(loc) == "string" and WORDS[loc]
      return t and t[text] or text
    end

    local function Now() return type(GetTime) == "function" and (tonumber(GetTime()) or 0) or 0 end
    local function Secret(v)
      if type(issecretvalue) ~= "function" then return false end
      local ok, s = pcall(issecretvalue, v)
      return not ok or s == true
    end
    local function Yes(fn, ...)
      if type(fn) ~= "function" then return false end
      local ok, v = pcall(fn, ...)
      return ok and v == true and not Secret(v)
    end

    -- "1.13.5" (or "1.13") as a number to compare, nil for anything else
    function V.Parse(v)
      if type(v) ~= "string" or #v > 14 then return nil end
      local a, b, c = v:match("^(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?%d?)$")
      if not a then a, b = v:match("^(%d%d?%d?)%.(%d%d?%d?)$") c = "0" end
      if not a then return nil end
      return tonumber(a) * 1e7 + tonumber(b) * 1e4 + tonumber(c)
    end
    local Parse = V.Parse

    -- the version in the addon's toc, nil when it has none that can be compared
    function V.Mine(name)
      local get = (type(C_AddOns) == "table" and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
      if type(get) ~= "function" then return nil end
      local ok, v = pcall(get, name, "Version")
      if not ok or type(v) ~= "string" or Secret(v) or not Parse(v) then return nil end
      return v
    end

    function V:Register(name, getDB, say)
      if type(name) ~= "string" or not name:match("^[%w_]+$") or type(getDB) ~= "function" then return end
      if not self.addons[name] then self.order[#self.order + 1] = name end
      self.addons[name] = { db = getDB, say = say }
    end
    -- a chat channel all players of an addon share: fn() gives its id (number) or nil
    function V:AddChannel(fn)
      if type(fn) == "function" then self.channels[#self.channels + 1] = fn end
    end

    local function DBOf(a)
      local ok, t = pcall(a.db)
      return ok and type(t) == "table" and t or nil
    end

    -- another player has `version` of `name`: "newer" (kept), "older", "same", or nil (not ours, or no number)
    function V:Heard(name, version)
      local a = self.addons[name]
      local mine, n = a and Parse(V.Mine(name)), Parse(version)
      if not (mine and n) then return nil end
      if n == mine then return "same" end
      if n < mine then return "older" end
      local db = DBOf(a)
      if db and n > (Parse(db.versionSeen) or 0) then db.versionSeen = version end
      return "newer"
    end

    function V:Line()
      local s = HEAD
      for _, name in ipairs(self.order) do
        local v = V.Mine(name)
        if v and #s + #name + #v + 2 <= MAXLEN then s = s .. " " .. name .. "=" .. v end
      end
      return s ~= HEAD and s or nil
    end

    local function Raw(line, chat, target)
      local fn = type(C_ChatInfo) == "table" and C_ChatInfo.SendAddonMessage or SendAddonMessage
      if type(fn) ~= "function" then return false end
      local ok = pcall(fn, PREFIX, line, chat, target)
      return ok
    end

    -- the chats to tell right now: { key, chat, target }
    function V:Chats()
      local list = {}
      if Yes(IsInGuild) then list[#list + 1] = { "GUILD", "GUILD" } end
      if Yes(IsInGroup) then
        local chat = Yes(IsInRaid) and "RAID" or "PARTY"
        list[#list + 1] = { chat, chat }
      end
      for _, fn in ipairs(self.channels) do
        local ok, id = pcall(fn)
        id = ok and tonumber(id) or nil
        if id and id > 0 then list[#list + 1] = { "CHANNEL", "CHANNEL", tostring(id) } end
      end
      return list
    end

    -- tells the versions; only = a chat key to tell alone, fresh = only chats that heard nothing from us yet
    function V:Broadcast(only, fresh)
      local line, now, n, told = self:Line(), Now(), 0, {}
      if not line then return 0 end
      for _, c in ipairs(self:Chats()) do
        local key = c[1]
        local last = self.sent[key]
        if (not only or only == key) and not (fresh and last) and (not last or now - last >= GAP) then
          if Raw(line, c[2], c[3]) then n = n + 1 told[key] = true end
        end
      end
      for key in pairs(told) do self.sent[key] = now end
      return n
    end

    local function After(sec, fn)
      if type(C_Timer) == "table" and type(C_Timer.After) == "function" then C_Timer.After(sec, fn) else fn() end
    end

    -- a line of another player; key = the chat it came through
    function V:Take(msg, key)
      if type(msg) ~= "string" or Secret(msg) or #msg > 255 or msg:sub(1, #HEAD + 1) ~= HEAD .. " " then return end
      if type(key) ~= "string" or Secret(key) then key = "?" end
      local older, common, n = false, 0, 0
      for name, ver in msg:gmatch("([%w_]+)=([%d%.]+)") do
        n = n + 1
        if n > 40 then break end
        local r = self:Heard(name, ver)
        if r then common = common + 1 end
        if r == "older" then older = true end
      end
      if common == 0 then return end
      if not older then self.good[key] = Now() return end
      -- they are behind: answer once, unless somebody else does first
      if self.pending[key] or (self.sent[key] and Now() - self.sent[key] < GAP * 2) then return end
      self.pending[key] = true
      local asked = Now()
      local wait = key == "CHANNEL" and 5 + math.random() * 20 or 2 + math.random() * 6
      After(wait, function()
        self.pending[key] = nil
        if (self.good[key] or -1) >= asked then return end
        self.sent[key] = nil
        self:Broadcast(key)
      end)
    end

    -- the note at the start of the game: one line per addon that is behind; a version caught up with is forgotten
    function V:Note()
      local n = 0
      for _, name in ipairs(self.order) do
        local a = self.addons[name]
        local db, mine = DBOf(a), V.Mine(name)
        if db and mine then
          if db.versionNote == nil then db.versionNote = true end
          local seen = Parse(db.versionSeen)
          if db.versionSeen ~= nil and not (seen and seen > Parse(mine)) then
            db.versionSeen = nil
          elseif seen and db.versionNote ~= false and not a.told then
            a.told = true
            n = n + 1
            local text = V.Word(MSG):format(db.versionSeen, mine)
            if type(a.say) == "function" then pcall(a.say, text)
            elseif type(print) == "function" then print(name .. ": " .. text) end
          end
        end
      end
      return n
    end

    function V:Start()
      if self.started then return end
      self.started = true
      local reg = type(C_ChatInfo) == "table" and C_ChatInfo.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
      if type(reg) == "function" then pcall(reg, PREFIX) end
      After(START, function() self:Note() self:Broadcast() end)
      After(LATE, function() self:Broadcast(nil, true) end) -- a channel that was joined late
    end

    if type(CreateFrame) == "function" then
      local f = V.frame or CreateFrame("Frame")
      V.frame = f
      if type(f.RegisterEvent) == "function" then
        pcall(f.RegisterEvent, f, "PLAYER_LOGIN")
        pcall(f.RegisterEvent, f, "CHAT_MSG_ADDON")
        pcall(f.RegisterEvent, f, "GROUP_JOINED")
        f:SetScript("OnEvent", function(_, event, prefix, msg, chat)
          if event == "PLAYER_LOGIN" then
            V:Start()
          elseif event == "GROUP_JOINED" then
            if V.started then After(5, function() V:Broadcast(Yes(IsInRaid) and "RAID" or "PARTY") end) end
          elseif event == "CHAT_MSG_ADDON" then
            if type(prefix) == "string" and not Secret(prefix) and prefix == PREFIX then pcall(V.Take, V, msg, chat) end
          end
        end)
        if Yes(IsLoggedIn) then V:Start() end
      end
    end
  end
end

local M = LibStub("DonCore-1.0"):NewModule("Settings", 9)
if not M then return end
local Core = LibStub("DonCore-1.0")

-- (minor 9, 01.01.2027, Daniel: "kurze chat notiz beim spielstart, wenn die version nicht aktuell ist") Attach registers
-- the addon with the Version module above (its options table: ns.VersionDB() if the addon has one, else ns.db; its
-- words go through ns.Print) and gives ns.VersionOption(o): the one switch "Note when a newer version is out" on
-- db.versionNote, the same words in every Don addon and in the game's languages. o = { addon = display name, parent }.

-- (minor 8, 06.12.2026, Geardon "Stat weights": Options minor 10 knows kind = "number", a box to type the number in)
-- the game's settings have no such box: an item of kind "number" shows there as a slider (min, max, step; without a
-- step a hundredth of the range), so pages built for the game's settings (no Options module) keep working.
-- (minor 7, 24.11.2026, Fenstercheck, Daniel: "Bei den Optionen immer nur das Optionsfenster des jeweiligen Addons
-- aufmachen") with an Options module that opens one window per addon (Options minor 8, O.ownWindows) the game's AddOns
-- list keeps one short page per addon: only the button "Options / Open" that opens the addon's own window.
-- spec.fullPages no longer builds Blizzard's full pages then (no labels cut by the game's fixed column, no dark empty
-- check boxes, no status lines that were written once at login and grew old, no section heads with a hanging tooltip).
-- The look option's tip no longer says the options open in the game's settings.

-- (minor 6, 20.11.2026, Daniel after a player did not find the way back to the old look: "bei allen addons den namen der
-- option gleich machen", chosen: a choice Don / Blizzard) ns.LookOption(o): the one option item for the look of an
-- addon's windows, the same words in every Don addon and in the game's languages: a dropdown "Window style" with
-- "Don look" (false) and "Blizzard look" (true) on db.blizzLook (the stored value stays the boolean of the old checkbox).
-- o = { addon = display name (default the Attach name), category = the addon's name in the game's settings (default
-- addon), note = one more sentence of the addon, already in the game's language, onChange = function(value), key, parent }.
-- The item is donCommon: DonCore's Options window runs its onChange itself (Options minor 5), like the minimap switch.
-- M.LookWord(text) gives the words in the game's language. The tip also says that the windows keep the Don look where
-- the game lacks its templates (Classic Era), so no addon needs a note for that.
-- (minor 5, 17.11.2026, Daniel: the look of Questdon's quest list could only be picked in the start window) a "choice"
-- item with options() (list of { value, text }) shows here as a dropdown on db[key]; its onChange(value) applies it.
-- Choices without options() stay in the addon's window only.
-- (minor 5, 17.11.2026, Daniel: "ob da was an oder aus ist, sieht man auch nicht") a tool with state() (a switch in
-- DonCore's window: Questdon's "Only collect and share data", Leveldon's "Only record your run", the example guild) shows
-- as a checkbox with its state; a click runs the tool when the box differs from the state, then the real state is shown.

-- (minor 4, 16.11.2026, Blizzard look for Guildon, Guildon Crafts, Golddon) a dropdown takes the type of its default
-- (numbers stay numbers: Crafts' wish days, Golddon's money steps). The spec may name its own table and words, like
-- Options.Register: spec.db() (the table of the values, default ns.db), spec.default(key) (default ns.defaults[key]),
-- spec.changed(key, value) (after the item's onChange, for every option of the pages), spec.T(text) (the module's words
-- and the item texts, default ns.L).

-- (minor 2, 01.11.2026, STYLEKIT_PLAN.md "Schritt 3") with DonCore's Options module loaded (Libs\DonCore\Options.lua)
-- ns.BuildSettings(spec) puts the same pages into the one options window of all Don addons (Options.FromSettings) and
-- Blizzard's AddOns list keeps one page per addon: the status and a button that opens the window. spec.ownWindow = true:
-- the addon registers its tabs itself (Questdon, Leveldon, Luredon, Golddon), only the short page here. Without the
-- Options module the pages are built as before. ns.OpenDonOptions(tab) opens the window at the addon.

---------------------------------------------------------------------------
-- DonCore module "Settings" (minor 1, 30.10.2026, DONCORE_PLAN.md step 2).
-- Options in Blizzard's own settings (Esc > Options > AddOns), built the way
-- Blizzard builds its pages: a main page with status, buttons to the subpages
-- and tools, then one subpage per area. One source for the six SettingsUI.lua
-- copies (Questdon's 1.19 version: button items, onChange with the value,
-- RefreshSettingsUI, "choice" items skipped).
--
-- An addon attaches once, in Core.lua after its ns.Style line:
--   LibStub("DonCore-1.0"):Get("Settings", 1):Attach(addonName, ns)
-- Attach puts on ns: BuildSettings(spec), RefreshSettingsUI(), SettingsObjects(),
-- SettingVariable(key), Confirm(id, message). It reads ns.L, ns.db, ns.defaults,
-- ns.Guard (or ns.Safe) and ns.Print only when they are called, so the order of
-- the addon's files does not matter.
--
-- Every row goes in through Settings.RegisterInitializer, which inserts it from
-- Blizzard's secure code. Settings.CreateCheckbox / layout:AddInitializer would
-- insert from addon code and taint the settings search.
--
-- spec = {
--   name = "Questdon",
--   status = function() return { "line", ... } end,
--   tools  = { { label, button, onClick, tooltip }, ... },
--   pages  = { { title, tip, items = { item, ... } }, ... },
-- }
-- item = { header = "Text" }
--      | { key, name, tip, kind = "check"|"slider"|"dropdown", parent, blockedBy,
--          min, max, step, format, options, onChange(value) }
--      | { kind = "button", name, button, onClick, tip }   (tool in a page)
--      | { kind = "choice", ... }                          (addon window only, skipped here)
---------------------------------------------------------------------------

local function Available()
  return Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterVerticalLayoutSubcategory
    and Settings.RegisterAddOnSetting and Settings.RegisterInitializer and Settings.CreateCheckboxInitializer
    and Settings.RegisterAddOnCategory
end

local function VarType(kind, default)
  local types = Settings.VarType or {}
  if kind == "slider" or kind == "number" then return types.Number or "number" end -- (minor 8)
  if kind == "dropdown" then
    if type(default) == "number" then return types.Number or "number" end -- (minor 4)
    if type(default) == "boolean" then return types.Boolean or "boolean" end
    return types.String or type(default)
  end
  return types.Boolean or "boolean"
end

-- (minor 6) the words of the look choice; English is the key
local LOOK, LOOK_DON, LOOK_BLIZZ = "Window style", "Don look", "Blizzard look"
local LOOK_TIP = "Don look: %s's windows in the style of the Don addons. Blizzard look: the windows look like the game's own, with the game's frames, tabs, buttons and lists; the options window follows the choice. Where the game lacks its templates (Classic Era) the windows keep the Don look."
local LOOK_WORDS = {
  deDE = { [LOOK] = "Fensterstil", [LOOK_DON] = "Don-Look", [LOOK_BLIZZ] = "Blizzard-Look",
    [LOOK_TIP] = "Don-Look: die Fenster von %s im Stil der Don-Addons. Blizzard-Look: die Fenster sehen aus wie die des Spiels, mit Rahmen, Reitern, Knöpfen und Listen des Spiels; das Optionsfenster folgt der Wahl. Wo dem Spiel die Vorlagen fehlen (Classic Era), bleiben die Fenster im Don-Look." },
  esES = { [LOOK] = "Estilo de ventana", [LOOK_DON] = "Aspecto Don", [LOOK_BLIZZ] = "Aspecto Blizzard",
    [LOOK_TIP] = "Aspecto Don: las ventanas de %s con el estilo de los addons Don. Aspecto Blizzard: las ventanas se ven como las del juego, con sus marcos, pestañas, botones y listas; la ventana de opciones sigue esta elección. Donde el juego no tiene sus plantillas (Classic Era), las ventanas conservan el aspecto Don." },
  esMX = { [LOOK] = "Estilo de ventana", [LOOK_DON] = "Aspecto Don", [LOOK_BLIZZ] = "Aspecto Blizzard",
    [LOOK_TIP] = "Aspecto Don: las ventanas de %s con el estilo de los addons Don. Aspecto Blizzard: las ventanas se ven como las del juego, con sus marcos, pestañas, botones y listas; la ventana de opciones sigue esta elección. Donde el juego no tiene sus plantillas (Classic Era), las ventanas conservan el aspecto Don." },
  frFR = { [LOOK] = "Style des fenêtres", [LOOK_DON] = "Style Don", [LOOK_BLIZZ] = "Style Blizzard",
    [LOOK_TIP] = "Style Don : les fenêtres de %s dans le style des addons Don. Style Blizzard : les fenêtres ressemblent à celles du jeu, avec ses cadres, onglets, boutons et listes ; la fenêtre des options suit ce choix. Là où le jeu n'a pas ses modèles (Classic Era), les fenêtres gardent le style Don." },
  koKR = { [LOOK] = "창 스타일", [LOOK_DON] = "Don 스타일", [LOOK_BLIZZ] = "블리자드 스타일",
    [LOOK_TIP] = "Don 스타일: %s의 창을 Don 애드온의 스타일로 표시합니다. 블리자드 스타일: 창이 게임의 틀, 탭, 버튼, 목록을 사용해 게임 기본 창처럼 보입니다. 설정 창도 이 선택을 따릅니다. 게임에 해당 템플릿이 없는 경우(Classic Era) 창은 Don 스타일로 유지됩니다." },
  ptBR = { [LOOK] = "Estilo das janelas", [LOOK_DON] = "Visual Don", [LOOK_BLIZZ] = "Visual Blizzard",
    [LOOK_TIP] = "Visual Don: as janelas do %s no estilo dos addons Don. Visual Blizzard: as janelas ficam como as do jogo, com suas molduras, abas, botões e listas; a janela de opções segue essa escolha. Onde o jogo não tem seus modelos (Classic Era), as janelas mantêm o visual Don." },
  ruRU = { [LOOK] = "Стиль окон", [LOOK_DON] = "Стиль Don", [LOOK_BLIZZ] = "Стиль Blizzard",
    [LOOK_TIP] = "Стиль Don: окна %s в стиле аддонов Don. Стиль Blizzard: окна выглядят как окна игры, с её рамками, вкладками, кнопками и списками; окно настроек следует этому выбору. Там, где в игре нет нужных шаблонов (Classic Era), окна остаются в стиле Don." },
  zhTW = { [LOOK] = "視窗風格", [LOOK_DON] = "Don 風格", [LOOK_BLIZZ] = "暴雪風格",
    [LOOK_TIP] = "Don 風格：%s 的視窗使用 Don 插件的風格。暴雪風格：視窗看起來像遊戲內建視窗，使用遊戲的框架、分頁、按鈕和清單；選項視窗也會跟著這個選擇。遊戲缺少這些範本時（Classic Era），視窗維持 Don 風格。" },
  zhCN = { [LOOK] = "窗口风格", [LOOK_DON] = "Don 风格", [LOOK_BLIZZ] = "暴雪风格",
    [LOOK_TIP] = "Don 风格：%s 的窗口使用 Don 插件的风格。暴雪风格：窗口看起来像游戏自带窗口，使用游戏的框体、标签页、按钮和列表；选项窗口也会跟随这个选择。游戏缺少这些模板时（Classic Era），窗口保持 Don 风格。" },
}
function M.LookWord(text)
  local loc = type(GetLocale) == "function" and GetLocale() or nil
  local t = type(loc) == "string" and LOOK_WORDS[loc]
  return t and t[text] or text
end

function M:Attach(addonName, ns)
  assert(type(addonName) == "string" and type(ns) == "table", "DonCore Settings:Attach(addonName, ns)")
  local function Var(key) return addonName .. "_" .. key end
  -- (minor 4) the spec of the last BuildSettings: its own table, defaults, words and change callback
  local cur = {}
  local function L(key)
    if type(cur.T) == "function" then
      local ok, s = pcall(cur.T, key)
      if ok and s ~= nil then return s end
    end
    return ns.L and ns.L[key] or key
  end
  local function DB()
    if type(cur.db) == "function" then
      local ok, t = pcall(cur.db)
      if ok and type(t) == "table" then return t end
    end
    return ns.db
  end
  local function Default(key)
    if type(cur.default) == "function" then
      local ok, v = pcall(cur.default, key)
      if ok then return v end
    end
    return ns.defaults and ns.defaults[key]
  end
  -- Questdon, Vitaldon, Geardon, Dropdon have ns.Guard; Luredon has ns.Safe (same shape)
  local function Guard(context, fn)
    local g = ns.Guard or ns.Safe
    return g and g(context, fn) or fn
  end

  local function Tooltip(item)
    return function()
      local text = item.tip and L(item.tip) or nil
      local blocker = item.blockedBy and item.blockedBy()
      if blocker then
        local note = "|cffff4040" .. L("%s already does this, so it is off here."):format(blocker) .. "|r"
        text = text and (text .. "\n\n" .. note) or note
      end
      return text
    end
  end

  -- the settings objects, so ns.RefreshSettingsUI can show values the addon changed itself
  local settingsByKey, refreshing = {}, false
  local ToolSwitch -- (minor 5) below
  local toolSwitches, toolValues = {}, {} -- (minor 5) tools with state(): their checkboxes, values in a table of their own
  function ns.RefreshSettingsUI()
    refreshing = true
    local db = DB()
    for key, setting in pairs(settingsByKey) do
      local v = db and db[key]
      if setting.GetValue and setting.SetValue then
        local ok, cur = pcall(setting.GetValue, setting)
        if ok and cur ~= v then pcall(setting.SetValue, setting, v) end
      end
    end
    -- (minor 5) the tools with a state
    for key, sw in pairs(toolSwitches) do
      local ok, on = pcall(sw.state)
      on = ok and on and true or false
      toolValues[key] = on
      if sw.setting and sw.setting.GetValue and sw.setting.SetValue then
        local okG, cur = pcall(sw.setting.GetValue, sw.setting)
        if okG and cur ~= on then pcall(sw.setting.SetValue, sw.setting, on) end
      end
    end
    refreshing = false
  end
  ns.SettingsObjects = function() return settingsByKey end -- (tests)
  ns.SettingVariable = Var

  local function AddItem(category, item)
    -- tool button inside a page (e.g. "Reset position")
    if item.kind == "button" then
      if CreateSettingsButtonInitializer then
        Settings.RegisterInitializer(category, CreateSettingsButtonInitializer(L(item.name), L(item.button),
          Guard("tool", item.onClick), item.tip and L(item.tip) or nil, false))
      end
      return
    end
    if item.header then
      if CreateSettingsListSectionHeaderInitializer then
        Settings.RegisterInitializer(category, CreateSettingsListSectionHeaderInitializer(L(item.header)))
      end
      return
    end
    local kind = item.kind or "check"
    if kind == "number" then kind = "slider" end -- (minor 8) no box in the game's settings: a slider
    if kind == "choice" then -- (29.10.2026) only in Questdon's window; (minor 5) as a dropdown when it has options()
      if type(item.options) ~= "function" then return end
      kind = "dropdown"
    end
    local default = Default(item.key)
    if default == nil then default = item.default end -- (minor 9) an item of DonCore brings its own default (the version note)
    local db = DB()
    if db[item.key] == nil and default ~= nil then db[item.key] = default end -- (minor 4) a value never saved: its default
    local setting = Settings.RegisterAddOnSetting(category, Var(item.key), item.key, db,
      VarType(kind, default), L(item.name), default)
    if setting then settingsByKey[item.key] = setting end

    local init
    if kind == "slider" then
      if not (Settings.CreateSliderInitializer and Settings.CreateSliderOptions) then return end
      local lo, hi = tonumber(item.min) or 0, tonumber(item.max) or 1
      local step = tonumber(item.step) or (hi - lo) / 100 -- (minor 8) a number box has no step
      local options = Settings.CreateSliderOptions(lo, hi, step)
      if options.SetLabelFormatter and MinimalSliderWithSteppersMixin then
        local digits = item.kind == "number" and math.max(0, math.min(6, math.floor(tonumber(item.decimals) or 2))) -- (minor 8)
        options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, item.format or function(v)
          if digits then return ("%." .. digits .. "f"):format(v) end
          return ("%d%%"):format(v * 100 + 0.5)
        end)
      end
      init = Settings.CreateSliderInitializer(setting, options, Tooltip(item))
    elseif kind == "dropdown" then
      if not (Settings.CreateDropdownInitializer and Settings.CreateControlTextContainer) then return end
      init = Settings.CreateDropdownInitializer(setting, function()
        local container = Settings.CreateControlTextContainer()
        for _, option in ipairs(item.options()) do container:Add(option[1], option[2]) end
        return container:GetData()
      end, Tooltip(item))
    else
      init = Settings.CreateCheckboxInitializer(setting, nil, Tooltip(item))
    end

    if init.AddModifyPredicate then
      if item.blockedBy then
        init:AddModifyPredicate(function() return not item.blockedBy() end)
      end
      if item.parent then
        if init.Indent then init:Indent() end
        init:AddModifyPredicate(function() return DB()[item.parent] and true or false end)
        if init.AddEvaluateStateCVar then init:AddEvaluateStateCVar(Var(item.parent)) end
      end
    end
    Settings.RegisterInitializer(category, init)

    local changed = cur.changed -- (minor 4)
    if (item.onChange or changed) and Settings.SetOnValueChangedCallback then
      Settings.SetOnValueChangedCallback(Var(item.key), Guard("setting", function()
        if refreshing then return end -- a value shown again, not changed by the player
        local v = DB()[item.key]
        if item.onChange then item.onChange(v) end
        if changed then changed(item.key, v) end
      end))
    end
  end

  -- (minor 5) a tool with state() as a checkbox; false when the client cannot (then the button as before)
  ToolSwitch = function(category, t, n)
    if not (Settings.CreateCheckboxInitializer and Settings.SetOnValueChangedCallback) then return false end
    local key = "donTool" .. n
    local ok, on = pcall(t.state)
    toolValues[key] = ok and on and true or false
    local setting = Settings.RegisterAddOnSetting(category, Var(key), key, toolValues, VarType("check"), L(t[1]), false)
    if not setting then return false end
    toolSwitches[key] = { setting = setting, state = t.state }
    Settings.RegisterInitializer(category, Settings.CreateCheckboxInitializer(setting, nil, t[4] and L(t[4]) or nil))
    Settings.SetOnValueChangedCallback(Var(key), Guard("tool", function()
      if refreshing then return end
      local okS, now = pcall(t.state)
      if (okS and now and true or false) ~= (toolValues[key] == true) then t[3]() end
      ns.RefreshSettingsUI() -- the real state (a tool may refuse, e.g. in combat)
    end))
    return true
  end

  function ns.OpenDonOptions(tab)
    local Opt = Core:Get("Options", 1)
    if Opt and Opt.addons[ns.donOptionsId or addonName] then return Opt.Open(ns.donOptionsId or addonName, tab) end
  end

  function ns.BuildSettings(spec)
    cur = spec -- (minor 4)
    local Opt = Core:Get("Options", 1)
    -- (minor 3, 16.11.2026, Blizzard look) spec.fullPages: the addon wants its pages in Blizzard's settings as without
    -- the Options module (it opens them there, Options spec.redirect); DonCore's window keeps its tabs as well
    if Opt and spec.fullPages and not Opt.ownWindows then
      ns.donOptionsId = spec.name
      if not spec.ownWindow then Opt.FromSettings(spec, ns) end
    elseif Opt then
      ns.donOptionsId = spec.name
      if not spec.ownWindow then Opt.FromSettings(spec, ns) end
      if not Available() then return nil end
      local main = Settings.RegisterVerticalLayoutCategory(spec.name)
      -- (minor 7) the status lives in the addon's own window (fresh on every look); before, Options minor 8, here too
      local status = not Opt.ownWindows and spec.status and spec.status() or {}
      if CreateSettingsListSectionHeaderInitializer and not Opt.ownWindows then
        if #status > 0 then
          Settings.RegisterInitializer(main, CreateSettingsListSectionHeaderInitializer(L("Status")))
          for _, line in ipairs(status) do
            Settings.RegisterInitializer(main, CreateSettingsListSectionHeaderInitializer("|cffcccccc" .. line .. "|r"))
          end
        end
        Settings.RegisterInitializer(main, CreateSettingsListSectionHeaderInitializer(L("Settings")))
      end
      if CreateSettingsButtonInitializer then
        Settings.RegisterInitializer(main, CreateSettingsButtonInitializer(L("Options"), L("Open"), Guard("options", function()
          Opt.OpenFromBlizzard(spec.name)
        end), nil, false))
      end
      Settings.RegisterAddOnCategory(main)
      -- (minor 7) an addon that asked for the full pages (spec.fullPages) opens its options in the game's settings when it
      -- gets a category back (its ns.OpenGameOptions); with Options' own windows it gets nil, so its cog and slash
      -- command end in its own window, while the short page with the button stays in the AddOns list
      if spec.fullPages and Opt.ownWindows then return nil end
      return main
    end
    if not Available() then return nil end
    local main = Settings.RegisterVerticalLayoutCategory(spec.name)

    -- Status
    local status = spec.status and spec.status() or {}
    if #status > 0 and CreateSettingsListSectionHeaderInitializer then
      Settings.RegisterInitializer(main, CreateSettingsListSectionHeaderInitializer(L("Status")))
      for _, line in ipairs(status) do
        Settings.RegisterInitializer(main, CreateSettingsListSectionHeaderInitializer("|cffcccccc" .. line .. "|r"))
      end
    end

    -- Subpages
    local subpages = {}
    for _, page in ipairs(spec.pages) do
      local sub = Settings.RegisterVerticalLayoutSubcategory(main, L(page.title))
      subpages[#subpages + 1] = { page = page, category = sub }
      for _, item in ipairs(page.items) do AddItem(sub, item) end
    end
    if CreateSettingsButtonInitializer then
      if CreateSettingsListSectionHeaderInitializer then
        Settings.RegisterInitializer(main, CreateSettingsListSectionHeaderInitializer(L("Settings")))
      end
      for _, s in ipairs(subpages) do
        Settings.RegisterInitializer(main, CreateSettingsButtonInitializer(L(s.page.title), L("Open"), function()
          Settings.OpenToCategory(s.category:GetID())
        end, s.page.tip and L(s.page.tip) or nil, false))
      end
      -- Tools
      if spec.tools and #spec.tools > 0 then
        if CreateSettingsListSectionHeaderInitializer then
          Settings.RegisterInitializer(main, CreateSettingsListSectionHeaderInitializer(L("Tools")))
        end
        for n, t in ipairs(spec.tools) do
          if not (type(t.state) == "function" and ToolSwitch(main, t, n)) then
            Settings.RegisterInitializer(main, CreateSettingsButtonInitializer(L(t[1]), L(t[2]), t[3], t[4] and L(t[4]) or nil, false))
          end
        end
      end
    end

    Settings.RegisterAddOnCategory(main)
    return main
  end

  -- (minor 6) the look of the addon's windows as a choice of two named looks (see the head of the file)
  function ns.LookOption(o)
    o = type(o) == "table" and o or {}
    local addon = o.addon or addonName
    local tip = o.tip or M.LookWord(LOOK_TIP):format(addon, o.category or addon)
    if type(o.note) == "string" and o.note ~= "" then tip = tip .. " " .. o.note end
    return { key = o.key or "blizzLook", kind = "dropdown", parent = o.parent, donCommon = true,
      name = o.name or M.LookWord(LOOK), tip = tip,
      options = function() return { { false, M.LookWord(LOOK_DON) }, { true, M.LookWord(LOOK_BLIZZ) } } end,
      onChange = o.onChange }
  end

  -- (minor 9) the note about a newer version (module "Version" at the head of the file)
  local Ver = Core:Get("Version", 1)
  local function VersionDB()
    local t = type(ns.VersionDB) == "function" and ns.VersionDB() or nil
    if type(t) ~= "table" then t = ns.db end
    return t
  end
  if Ver then
    Ver:Register(addonName, VersionDB, function(text)
      if type(ns.Print) == "function" then ns.Print(text) elseif type(print) == "function" then print(addonName .. ": " .. text) end
    end)
  end
  function ns.VersionOption(o)
    o = type(o) == "table" and o or {}
    local W = Ver and Ver.Word or function(t) return t end
    local ok, t = pcall(VersionDB)
    if ok and type(t) == "table" and t[o.key or "versionNote"] == nil then t[o.key or "versionNote"] = true end -- on until switched off
    return { key = o.key or "versionNote", parent = o.parent, donCommon = true, default = true,
      name = o.name or W(Ver and Ver.OPT or "Note when a newer version is out"),
      tip = o.tip or (Ver and W(Ver.TIP):format(o.addon or addonName) or nil) }
  end

  -- Two clicks within 5 seconds for dangerous tools (no Blizzard popups).
  local confirmUntil = {}
  function ns.Confirm(id, message)
    local now = GetTime()
    if confirmUntil[id] and now < confirmUntil[id] then
      confirmUntil[id] = nil
      return true
    end
    confirmUntil[id] = now + 5
    ns.Print(message)
    return false
  end

  return ns
end
