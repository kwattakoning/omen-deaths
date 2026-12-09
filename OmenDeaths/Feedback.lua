-- Omen Deaths: Feedback (0.9.16, the user's plan, 29-11-2026). A guildie writes a bug, an idea, a new
-- death line or something else. It goes unseen by the rest of the guild to the user's characters
-- (the inbox) and is kept there; only the inbox characters see the inbox.
--
-- Messages (prefix "OmenDeathsFB", through Comm's paced queue):
--   GUILD    FQ                          "who is an inbox?" (at login)
--   GUILD    FO|name;name;...            "I am an inbox, these too" (at login and as answer to FQ)
--   WHISPER  F|id|i|n|kind|t|version|part   part i of n of one message, to an inbox character
--   WHISPER  FK|id|saved                 "I have it"; saved 1 = kept from an earlier session, so on disk
--
-- Nothing gets lost: the writer keeps each message until the inbox answers FK with saved 1. The game
-- writes saved data only at logout or /reload, so a message that came in this session is not on disk
-- yet: it is sent again when the inbox logs in again, and then it is answered with saved 1.
-- Whispers only go to an inbox character the guild roster shows online (an offline name would give
-- the game's "No player named ..." line in chat).
local ADDON, ns = ...
local FB = {}
ns.Feedback = FB

FB.PREFIX = "OmenDeathsFB"
-- the user's choice (29-11-2026): 500 letters per message, 5 messages per player per day
FB.MAX, FB.PER_DAY = 500, 5
-- Inbox characters everyone knows from the start. The user's other characters are learned: each one
-- that logs in on the same account is added, and an inbox character tells the guild the whole list
-- (FO). A list is only taken from a character already known as an inbox, so nobody can make
-- themselves an inbox.
FB.SEED = { "Kwatta Koning" }
-- part of the text per message: 250 (Comm.MAX_LEN) - the fixed fields, at most 48 bytes
-- ("F|" + id 14 + 2 + 2 + kind 5 + time 10 + version 8 + 7 separators): 200 leaves room.
FB.PART = 200
-- Checked every 60 s whether an inbox is online; a message not answered is sent again after
-- 300 s at the earliest. Both not measured: feedback is not urgent, and a retry costs at most
-- 5 parts of 250 bytes.
FB.CHECK, FB.RETRY = 60, 300
-- after login: Comm's own sync goes first (as Duels.LOGIN_WAIT, not measured)
FB.LOGIN_WAIT = 15
-- a bug report takes the last error along, cut to 150 letters (the Health report keeps 300)
FB.ERROR_LEN = 150
FB.KINDS = {
    { id = "bug", label = "Bug", hint = "What happened, and what did you expect? Your version and the last error go along by themselves." },
    { id = "idea", label = "Idea", hint = "What should the addon do? The more you tell, the better." },
    { id = "line", label = "New line", hint = "A funny death line. Use {name} for who died and {killer} for what killed them." },
    { id = "other", label = "Other", hint = "Anything else you want to tell the maker of Omen Deaths." },
}
FB.KIND = {}
for _, k in ipairs(FB.KINDS) do FB.KIND[k.id] = k end

FB.session = nil -- when this session began: inbox entries from before it are on disk

---------------------------------------------------------------------------
-- Who is an inbox
---------------------------------------------------------------------------
local function Db()
    local db = ns.db
    db.feedback = type(db.feedback) == "table" and db.feedback or {}
    local f = db.feedback
    f.out = f.out or {}      -- my messages: id -> { id, from, k, text, t, v, state, tried }
    f.inbox = f.inbox or {}  -- inbox: "from/id" -> { from, id, k, text, t, v, got, session, new }
    f.owners = f.owners or {} -- inbox characters I learned (name -> true)
    f.mine = f.mine or {}    -- on the user's account: its characters (name -> true)
    return f
end
FB.Db = Db

function FB.IsInbox(name)
    if not name then return false end
    for _, s in ipairs(FB.SEED) do if ns.SameChar(s, name) then return true end end
    if not ns.db then return false end
    for n in pairs(Db().owners) do if ns.SameChar(n, name) then return true end end
    for n in pairs(Db().mine) do if ns.SameChar(n, name) then return true end end
    return false
end

-- Am I an inbox? A seed character makes the whole account one (the saved data is per account).
function FB.AmInbox()
    if not ns.db then return false end
    local f = Db()
    local me = ns.MyName()
    if not f.home and me then
        for _, s in ipairs(FB.SEED) do if ns.SameChar(s, me) then f.home = true end end
    end
    if f.home and me then f.mine[me] = true end
    return f.home == true
end

local function OwnerList()
    local names = {}
    for n in pairs(Db().mine) do names[#names + 1] = n end
    table.sort(names)
    return table.concat(names, ";")
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------
-- Letters, not bytes (é is 2 bytes, 1 letter).
function FB.Letters(s)
    local n = 0
    for _ in tostring(s or ""):gmatch("[^\128-\191]") do n = n + 1 end
    return n
end

-- What may be sent: no "|" (chat escape codes), trimmed, at most FB.MAX letters.
function FB.Clean(s)
    s = tostring(s or ""):gsub("|", "/"):gsub("\r", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if FB.Letters(s) > FB.MAX then
        local n, cut = 0, #s
        for pos in s:gmatch("()[^\128-\191]") do
            n = n + 1
            if n > FB.MAX then cut = pos - 1 break end
        end
        s = s:sub(1, cut)
    end
    return s
end

-- New lines travel as "~n", a "~" itself as "~~".
function FB.Escape(s) return (s:gsub("~", "~~"):gsub("\n", "~n")) end
function FB.Unescape(s)
    return (s:gsub("~(.)", function(c) return c == "n" and "\n" or c end))
end

-- Cuts s into parts of at most `size` bytes, never inside a letter or an escape (~n, ~~).
function FB.Split(s, size)
    local parts, start = {}, 1
    while start <= #s do
        local stop = math.min(#s, start + size - 1)
        if stop < #s then
            while stop > start and s:byte(stop + 1) and s:byte(stop + 1) >= 128 and s:byte(stop + 1) < 192 do stop = stop - 1 end
            -- an escape is two bytes: do not end on its first "~"
            local tildes = 0
            local i = stop
            while i >= start and s:sub(i, i) == "~" do tildes = tildes + 1 i = i - 1 end
            if tildes % 2 == 1 then stop = stop - 1 end
        end
        parts[#parts + 1] = s:sub(start, stop)
        start = stop + 1
    end
    return parts
end

---------------------------------------------------------------------------
-- Writing
---------------------------------------------------------------------------
-- How many messages I wrote today (the game's daily reset, as Data's "Today").
function FB.SentToday(now)
    local me, from, n = ns.MyName(), ns.Data.PeriodStart("day", now), 0
    for _, m in pairs(Db().out) do
        if ns.SameChar(m.from, me) and m.t >= from then n = n + 1 end
    end
    return n
end

-- Writes a message. Returns the message, or nil and why not.
function FB.Write(kind, text)
    if not ns.db then return nil, "not loaded" end
    local me = ns.MyName()
    if not me then return nil, "no name" end
    if not FB.KIND[kind] then return nil, "Choose what kind of message it is." end
    text = FB.Clean(text)
    if text == "" then return nil, "Write something first." end
    local now = ns.Now()
    if FB.SentToday(now) >= FB.PER_DAY then return nil, "You sent " .. FB.PER_DAY .. " today. Tomorrow you can send more." end
    local f = Db()
    local n = 1
    while f.out[now .. "-" .. n] do n = n + 1 end
    local m = { id = now .. "-" .. n, from = me, k = kind, text = text, t = now, v = ns.VERSION, state = "waiting" }
    if kind == "bug" then
        local e = ns.db.errors
        if type(e) == "table" and e.text then m.err = tostring(e.text):gsub("|", "/"):sub(1, FB.ERROR_LEN) end
    end
    f.out[m.id] = m
    if FB.AmInbox() then
        -- the user writing to themselves: straight into the inbox
        FB.Keep(me, m.id, m.k, m.t, m.v, m.err and (m.text .. "\n\n[last error: " .. m.err .. "]") or m.text)
        m.state = "saved"
    else
        FB.Deliver(nil, true)
    end
    ns.Changed()
    return m
end

-- My messages, newest first.
function FB.Mine()
    local me, list = ns.MyName(), {}
    for _, m in pairs(Db().out) do
        if ns.SameChar(m.from, me) then list[#list + 1] = m end
    end
    table.sort(list, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.id > b.id end)
    return list
end

---------------------------------------------------------------------------
-- Sending
---------------------------------------------------------------------------
-- An inbox character the roster shows online (not me): the roster's own name, to whisper to.
function FB.OnlineInbox()
    local me = ns.MyName()
    local n = ns.Call(GetNumGuildMembers) or 0
    for i = 1, n do
        local name, _, _, _, _, _, _, _, online = ns.Call(GetGuildRosterInfo, i)
        local short = ns.ShortName(name)
        if online and short and not ns.SameChar(short, me) and FB.IsInbox(short) then return name end
    end
end

function FB.Parts(m)
    local body = m.err and (m.text .. "\n\n[last error: " .. m.err .. "]") or m.text
    local parts = FB.Split(FB.Escape(body), FB.PART)
    local out = {}
    for i, p in ipairs(parts) do
        out[i] = table.concat({ "F", m.id, i, #parts, m.k, m.t, m.v or "", p }, "|")
    end
    return out
end

-- Sends my unanswered messages to an inbox. target nil = whichever inbox is online.
-- all = also those already answered but not yet saved (the inbox has just logged in).
function FB.Deliver(target, all)
    if not ns.db or not ns.GuildName() or FB.AmInbox() then return 0 end
    target = target or FB.OnlineInbox()
    if not target then return 0 end
    local me, now, sent = ns.MyName(), GetTime(), 0
    for _, m in pairs(Db().out) do
        local due = m.state == "waiting" and (all or not m.tried or now - m.tried >= FB.RETRY)
            or (all and m.state == "delivered")
        if ns.SameChar(m.from, me) and due then
            m.tried = now
            for _, msg in ipairs(FB.Parts(m)) do ns.Comm.SendOn(FB.PREFIX, msg, target) end
            sent = sent + 1
        end
    end
    return sent
end

---------------------------------------------------------------------------
-- The inbox
---------------------------------------------------------------------------
local partial = {} -- "from/id" -> { n, got = count, parts = {} }

-- Messages from one writer that came in today (by their own time), for the daily limit.
local function FromToday(from, now)
    local start, n = ns.Data.PeriodStart("day", now), 0
    for _, e in pairs(Db().inbox) do
        if ns.SameChar(e.from, from) and e.t >= start then n = n + 1 end
    end
    return n
end

-- Keeps a whole message in the inbox. Returns true when it is new.
function FB.Keep(from, id, kind, t, v, text)
    local f = Db()
    local key = from .. "/" .. id
    if f.inbox[key] then return false end
    f.inbox[key] = { from = from, id = id, k = kind, t = t, v = v, text = text, got = ns.Now(), session = FB.session, new = true }
    return true
end

function FB.Saved(e) return e.session ~= FB.session end

local function Answer(target, id, saved)
    ns.Comm.SendOn(FB.PREFIX, "FK|" .. id .. "|" .. (saved and "1" or "0"), target)
end

function FB.HeardPart(msg, sender, target)
    local id, i, n, kind, t, v, part = msg:match("^F|([%d%-]+)|(%d+)|(%d+)|(%a+)|(%d+)|([^|]*)|(.*)$")
    i, n, t = tonumber(i), tonumber(n), tonumber(t)
    if not id or not i or not n or n < 1 or i > n or n > 10 or not FB.KIND[kind] then return end
    local key = sender .. "/" .. id
    local f = Db()
    local have = f.inbox[key]
    if have then
        if i == n then Answer(target, id, FB.Saved(have)) end
        return
    end
    local p = partial[key]
    if not p or p.n ~= n then p = { n = n, got = 0, parts = {} } partial[key] = p end
    if not p.parts[i] then p.parts[i], p.got = part, p.got + 1 end
    if p.got < n then return end
    partial[key] = nil
    local text = FB.Unescape(table.concat(p.parts))
    -- past the daily limit (an older or changed addon): not kept, but answered so it stops
    if FromToday(sender, ns.Now()) < FB.PER_DAY then
        FB.Keep(sender, id, kind, t, v, text)
        if ns.Print and ns.db.settings.chat then ns.Print("New feedback from " .. sender .. " (" .. FB.KIND[kind].label .. "). Open the Feedback tab to read it.") end
        ns.Changed()
    end
    Answer(target, id, false)
end

function FB.HeardAnswer(msg, sender)
    local id, saved = msg:match("^FK|([%d%-]+)|([01])$")
    if not id or not FB.IsInbox(sender) then return end
    local m = Db().out[id]
    if not m or m.state == "saved" then return end
    m.state = saved == "1" and "saved" or "delivered"
    ns.Changed()
end

-- The inbox, newest first; filter "new" = only those not marked done.
function FB.Inbox()
    local list = {}
    for _, e in pairs(Db().inbox) do list[#list + 1] = e end
    table.sort(list, function(a, b) if a.got ~= b.got then return a.got > b.got end return a.from .. a.id > b.from .. b.id end)
    return list
end

function FB.NewCount()
    local n = 0
    for _, e in pairs(Db().inbox) do if e.new then n = n + 1 end end
    return n
end

function FB.SetDone(e, done)
    e.new = not done
    ns.Changed()
end

function FB.Delete(e)
    Db().inbox[e.from .. "/" .. e.id] = nil
    ns.Changed()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
function FB.OnMessage(prefix, msg, channel, sender)
    if ns.IsSecret(prefix) or prefix ~= FB.PREFIX or ns.IsSecret(msg) or type(msg) ~= "string" then return end
    if not ns.db or ns.IsSecret(sender) or type(sender) ~= "string" then return end
    local short = ns.ShortName(sender)
    if not short or ns.SameChar(short, ns.MyName()) then return end
    if channel ~= "WHISPER" and channel ~= "GUILD" then return end
    if channel == "WHISPER" and msg:sub(1, 2) == "F|" then
        if FB.AmInbox() then FB.HeardPart(msg, short, sender) end
    elseif channel == "WHISPER" and msg:sub(1, 3) == "FK|" then
        FB.HeardAnswer(msg, short)
    elseif channel == "GUILD" and msg == "FQ" then
        -- the answer only to who asked: then only they send what they hold
        if FB.AmInbox() then ns.Comm.SendOn(FB.PREFIX, "FO|" .. OwnerList(), sender) end
    elseif msg:sub(1, 3) == "FO|" then
        do
            -- only from an inbox already known: then its list is believed
            if not FB.IsInbox(short) then return end
            local f = Db()
            for name in msg:sub(4):gmatch("[^;]+") do
                if not f.owners[name] then f.owners[name] = true end
            end
            -- an inbox has just logged in (or answered me): everything not yet saved goes to it
            FB.Deliver(sender, true)
        end
    end
end
ns.On("CHAT_MSG_ADDON", function(...) FB.OnMessage(...) end)

ns.On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    local api = C_ChatInfo
    local register = api and api.RegisterAddonMessagePrefix or RegisterAddonMessagePrefix
    if register then pcall(register, FB.PREFIX) end
end)

local function Tick()
    if ns.db and ns.GuildName() then pcall(FB.Deliver) end
    if C_Timer and C_Timer.After then C_Timer.After(FB.CHECK, Tick) end
end

-- 0.9.20 (the user: nobody has used the Feedback tab yet, it must be clear that it exists): one line
-- in my own chat after logging in or starting the game, not after a /reload. It waits HINT_DELAY
-- seconds so it comes below what other addons print while loading (10 = Stats.LOGIN_DELAY, the
-- addon's other login wait; when the others print is not measured). Not for the inbox characters
-- (the maker), and no more once this character has sent feedback: then they know the tab.
FB.HINT_DELAY = 10
FB.HINT = "|cffffd100NEW: Omen Deaths has a Feedback tab!|r Found a bug, have an idea or a funny death line? "
    .. "Send it to the maker right inside the addon: type |cffffd100/omen feedback|r (or minimap button > Feedback)."
function FB.ShowHint()
    if not ns.db or not ns.GuildName() or FB.AmInbox() or #FB.Mine() > 0 then return false end
    ns.Print(FB.HINT)
    return true
end
ns.On("PLAYER_ENTERING_WORLD", function(isLogin)
    if isLogin ~= true or FB.hinted then return end
    FB.hinted = true
    if C_Timer and C_Timer.After then C_Timer.After(FB.HINT_DELAY, FB.ShowHint) else FB.ShowHint() end
end)

ns.On("PLAYER_LOGIN", function()
    FB.session = ns.Now()
    local function start()
        if not ns.db or not ns.GuildName() then return end
        if FB.AmInbox() then
            ns.Comm.SendOn(FB.PREFIX, "FO|" .. OwnerList())
        else
            ns.Comm.SendOn(FB.PREFIX, "FQ")
        end
        Tick()
    end
    if C_Timer and C_Timer.After then C_Timer.After(FB.LOGIN_WAIT, start) else start() end
end)
