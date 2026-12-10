-- Omen Deaths: shared basics (saved data, events, safe calls, names).
local ADDON, ns = ...
_G.OmenDeaths = ns

ns.VERSION = "0.9.21"
-- The version told to the guild. A test copy (tools/deploy.ps1) sets ns.ANNOUNCE to the version on
-- GitHub at the end of this file, so guildies are not told to update to a version they cannot
-- download yet (08-11-2026). Unset = ns.VERSION.
function ns.Announced() return ns.ANNOUNCE or ns.VERSION end
ns.NO_GUILD = "(no guild)"
-- Where the newest version is: the page with the download button (short, as it has to be typed over:
-- links in WoW chat cannot be clicked).
ns.DOWNLOAD = "github.com/kwattakoning/omen-deaths"

---------------------------------------------------------------------------
-- Secret values: in this client some answers can be "secret" during combat.
-- They may be shown but not compared, so we treat them as unknown.
---------------------------------------------------------------------------
local function IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) end
ns.IsSecret = IsSecret

function ns.Safe(v)
    if IsSecret(v) then return nil end
    return v
end

local function pack(...) return { n = select("#", ...), ... } end

-- Calls fn safely: an error or a secret answer comes back as nil.
function ns.Call(fn, ...)
    if type(fn) ~= "function" then return end
    local r = pack(pcall(fn, ...))
    if not r[1] then return end
    for i = 2, r.n do
        if IsSecret(r[i]) then r[i] = nil end
    end
    return unpack(r, 2, r.n)
end

function ns.Now()
    local t = ns.Call(GetServerTime)
    if type(t) == "number" then return t end
    return time()
end

-- "Name-Realm" -> "Name". Forever has no realms to tell apart inside one guild.
-- A surname stays: "Mira Stone-Realm" -> "Mira Stone".
function ns.ShortName(name)
    if type(name) ~= "string" or IsSecret(name) or name == "" then return nil end
    return (name:match("^[^%-]+")) or name
end

-- Forever characters have a first name and a surname ("Mira Stone"); the full name is
-- unique in the region, the first name alone is not. UnitName gives only the first name;
-- UnitNameUnmodified gives both when RegionalUniqueNamesEnabled() (as AceDB-3.0 in this
-- client builds its "Name Surname" profile keys). Elsewhere its second answer is a realm.
-- 0.9.20: the same for any unit (a player killer seen again). That another player's surname comes
-- the same way is not proven in this client yet: with only a first name it simply matches no killer.
function ns.UnitFullName(unit)
    if ns.Call(RegionalUniqueNamesEnabled) == true then
        local first, surname = ns.Call(UnitNameUnmodified, unit)
        if type(first) == "string" and first ~= "" then
            if type(surname) == "string" and surname ~= "" then return first .. " " .. surname end
            return first
        end
    end
    return ns.ShortName(ns.Call(UnitName, unit))
end

function ns.MyName() return ns.UnitFullName("player") end

function ns.FirstName(name)
    if type(name) ~= "string" then return nil end
    return name:match("^[^%s%-]+")
end

-- Same character? One side may lack the surname (the addon channel's sender name, or a
-- guildie on an older version); then the first names decide.
function ns.SameChar(a, b)
    a, b = ns.ShortName(a), ns.ShortName(b)
    if not a or not b then return false end
    if a == b then return true end
    if a:find(" ", 1, true) and b:find(" ", 1, true) then return false end
    return ns.FirstName(a) == ns.FirstName(b)
end

function ns.Print(msg)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffc41e3aOmen Deaths|r: " .. tostring(msg))
    end
end

---------------------------------------------------------------------------
-- Events: ns.On(event, fn). Unknown events are skipped instead of breaking the addon.
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
ns.eventFrame = frame
local handlers = {}

function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        pcall(frame.RegisterEvent, frame, event)
    end
    table.insert(handlers[event], fn)
end

-- An error, kept for the Health report; counted again from 0 with each new version.
function ns.NoteError(err, where)
    if not ns.db then return end
    local e = ns.db.errors
    if type(e) ~= "table" or e.v ~= ns.VERSION then e = { n = 0, v = ns.VERSION } end
    e.n, e.text, e.at, e.event = e.n + 1, tostring(err):sub(1, 300), ns.Now and ns.Now() or nil, where
    ns.db.errors = e
end

-- The game's "blocked from an action" popup (Disable / Ignore), seen 27-11-2026 without knowing the
-- action: which function it was is kept with the errors (and so in the Health report).
-- 0.9.20 (the user: we must know what happens): Forever names every blocked call "UNKNOWN()", and
-- 14 guildies reported it (Health, 09-12-2026), all of them clients that post their line at a click
-- (Toast click mode). So each block keeps where the addon was: the call stack (the game raises the
-- event inside the blocked call, so the stack shows the line that made it; not proven in Forever),
-- the event handler that was running, the latest click, click mode, combat, place. The latest
-- BLOCK_KEEP blocks in OmenDeathsDB.blockLog; a short summary goes in the Health report.
ns.BLOCK_KEEP = 10 -- not measured: a client reported at most 5 blocks per version
ns.running = nil   -- the event my handlers are working on right now (set in OnEvent below)

-- "Toast.lua:233<Toast.lua:259": my own files and lines in a stack, innermost first, without Core.lua
-- (the handler that writes this down), at most 3.
function ns.StackSpots(stack)
    local spots = {}
    if type(stack) ~= "string" then return "" end
    for file, line in stack:gmatch("OmenDeaths[/\\]([%w_]+%.lua)[\"%]]*:(%d+)") do
        if file ~= "Core.lua" and #spots < 3 then spots[#spots + 1] = file .. ":" .. line end
    end
    return table.concat(spots, "<")
end

function ns.NoteBlock(ev, fn, outer)
    if not ns.db then return end
    local stack = type(debugstack) == "function" and debugstack(2, 30, 0) or nil
    local click = ns.Toast and ns.Toast.lastClick
    local it, zone = nil, nil
    if ns.Death and ns.Death.Where then
        local ok, w = pcall(ns.Death.Where)
        if ok and type(w) == "table" then it, zone = w.it, w.z end
    end
    local e = { at = ns.Now(), v = ns.VERSION, ev = ev, fn = tostring(fn), stack = stack and stack:sub(1, 1500),
        spots = ns.StackSpots(stack), running = outer, cm = ns.db.clickMode and true or nil,
        combat = ns.Call(InCombatLockdown) == true or nil, it = it, z = zone,
        click = click and click.src, clickAgo = click and (math.floor((GetTime() - click.at) * 10 + 0.5) / 10) or nil }
    local log = type(ns.db.blockLog) == "table" and ns.db.blockLog or {}
    ns.db.blockLog = log
    log[#log + 1] = e
    while #log > ns.BLOCK_KEEP do table.remove(log, 1) end
    -- the summary for the Health report (its error text, at most Comm.HEALTH_TEXT_LEN bytes)
    ns.NoteError(("blocked %s at %s in=%s click=%s/%s cm=%s f=%s it=%s"):format(e.fn, e.spots ~= "" and e.spots or "?",
        tostring(outer or "-"), tostring(e.click or "-"), tostring(e.clickAgo or "-"), e.cm and 1 or 0,
        e.combat and 1 or 0, tostring(it or "?")), ev)
end

for _, ev in ipairs({ "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED" }) do
    ns.On(ev, function(addon, fn)
        if addon == ADDON then ns.NoteBlock(ev, fn, ns.outerRunning) end
    end)
end

frame:SetScript("OnEvent", function(_, event, ...)
    -- which handler runs (0.9.20): a block raised inside one of mine names the event it worked on
    local prev = ns.running
    ns.outerRunning, ns.running = prev, event
    for _, fn in ipairs(handlers[event] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then
            ns.NoteError(err, event)
            if geterrorhandler then geterrorhandler()(err) end
        end
    end
    ns.running = prev
end)

---------------------------------------------------------------------------
-- Saved data. One "book" of deaths per guild, so an alt in another guild
-- keeps its own leaderboard.
---------------------------------------------------------------------------
-- Deaths in battlegrounds and arenas never go to guild chat (0.9.4; up to 0.9.3 the setting
-- guildChatBG could switch them on, an old saved value is ignored).
local DEFAULT_SETTINGS = { toast = true, chat = true, guildChat = true, sound = false, autoRepair = true, guildRepair = false, beta = false, minimapAngle = 200, newUI = true }

ns.On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    OmenDeathsDB = type(OmenDeathsDB) == "table" and OmenDeathsDB or {}
    local db = OmenDeathsDB
    db.guilds = db.guilds or {}
    db.settings = db.settings or {}
    for k, v in pairs(DEFAULT_SETTINGS) do
        if db.settings[k] == nil then db.settings[k] = v end
    end
    -- Every new version switches Guild chat on again, once (0.9.8, the user's choice: promotion for
    -- the addon). All other settings stay. Switched off after that, it stays off until the next version.
    if db.settings.guildChatVersion ~= ns.VERSION then
        db.settings.guildChat = true
        db.settings.guildChatVersion = ns.VERSION
    end
    ns.db = db
end)

function ns.GuildName()
    if IsInGuild and not ns.Call(IsInGuild) then return nil end
    local name = ns.Call(GetGuildInfo, "player")
    if type(name) == "string" and name ~= "" then return name end
end

function ns.Book(guild)
    guild = guild or ns.GuildName() or ns.NO_GUILD
    local book = ns.db.guilds[guild]
    if not book then
        book = { players = {} }
        ns.db.guilds[guild] = book
    end
    return book
end

-- Classes for colours and icons: "PRIEST" -> class colour / "Priest" icon name.
function ns.ClassColor(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 0.85, 0.85, 0.85
end

function ns.Colored(text, r, g, b)
    local function byte(x) return math.floor(math.max(0, math.min(1, x)) * 255 + 0.5) end
    return ("|cff%02x%02x%02x%s|r"):format(byte(r), byte(g), byte(b), text)
end

function ns.ClassIcon(class)
    if type(class) ~= "string" or class == "" then
        return "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"
    end
    return "Interface\\Icons\\ClassIcon_" .. class:sub(1, 1) .. class:sub(2):lower()
end

-- Something changed: redraw whatever is open.
function ns.Changed()
    if ns.UI and ns.UI.Refresh then ns.UI.Refresh() end
end
