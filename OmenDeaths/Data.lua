-- Omen Deaths: the death records and the leaderboards built from them.
--
-- book.players[name] = { class = "PRIEST", deaths = { [t] = record } }
-- record = { t = server time, c = class, l = level, it = instance type ("none", "party", "raid",
--            "pvp", "arena", ...), id = instance ID, d = difficulty ID, z = zone or instance name,
--            k = killer name, s = spell or cause, b = raid boss of the fight it happened in (v0.8.7),
--            r = role: "tank", "healer", "dps" (v0.8.9, nil = unknown),
--            g = gender: "m", "f" (v0.9.0, for the death sound; nil = unknown),
--            kt = colour of the killer's level: "skull", "red", "gray" (own deaths only, not sent),
--            ni = NPC number of the killer, kc = class of a player killer ("PLAYER" = class unknown) (v0.9.8),
--            kl = level of the killer, -1 = "??" (v0.9.11, nil = unknown),
--            fd = true: the character's very first death (v0.9.11),
--            kf = faction of a player killer: "A" Alliance, "H" Horde (v0.9.20, nil = unknown) }
-- A death is known by its owner and its second (t): nobody dies twice in one second.
local _, ns = ...
local Data = {}
ns.Data = Data

local FIELDS = { "c", "l", "it", "id", "d", "z", "k", "s", "b", "r", "g", "ni", "kc", "kl", "fd", "kf" }

-- Killers from before 0.9.8 have no NPC number. book.npcs[name] = { id, at } holds the numbers learned
-- by seeing that NPC in the game (target, mouseover, nameplate). Only killers still lacking one are
-- looked for: `wanted` is built once per book and kept up to date, so a nameplate costs one table look-up.
local wantedBook, wanted, haveKiller
local NoteFaction -- below, with the factions (0.9.20)

local function Wanted(book)
    if wantedBook == book then return wanted end
    wantedBook, wanted, haveKiller = book, {}, {}
    for _, p in pairs(book.players) do
        for _, r in pairs(p.deaths) do
            if r.k then
                if r.ni or r.kc then haveKiller[r.k] = true else wanted[r.k] = true end
            end
        end
    end
    for name in pairs(haveKiller) do wanted[name] = nil end
    for name in pairs(book.npcs or {}) do wanted[name] = nil end
    return wanted
end

function Data.NoteKiller(book, r)
    NoteFaction(book, r)
    if wantedBook ~= book or not r.k then return end
    if r.ni or r.kc then
        haveKiller[r.k] = true
        wanted[r.k] = nil
    elseif not haveKiller[r.k] and not (book.npcs and book.npcs[r.k]) then
        wanted[r.k] = true
    end
end

function Data.NeedsNpc(book, name) return Wanted(book)[name] == true end

-- The faction of a player killer (0.9.20, asked by the user: an Alliance or Horde logo behind the
-- name). New deaths keep it (kf). Older ones never did: book.factions[name] = { f, at } holds the
-- factions learned by seeing that player in the game (target, mouseover, nameplate), as with NPC
-- numbers above. A killer who is in the guild has the guild's faction: a guild has one faction.
Data.FACTION_CODE = { Alliance = "A", Horde = "H" }
local fBook, fWanted, fHave

local function WantedFaction(book)
    if fBook == book then return fWanted end
    fBook, fWanted, fHave = book, {}, {}
    for _, p in pairs(book.players) do
        for _, r in pairs(p.deaths) do
            if r.k and r.kc then
                if r.kf then fHave[r.k] = true else fWanted[r.k] = true end
            end
        end
    end
    for name in pairs(fHave) do fWanted[name] = nil end
    for name in pairs(book.factions or {}) do fWanted[name] = nil end
    for name in pairs(book.players) do fWanted[name] = nil end
    return fWanted
end

NoteFaction = function(book, r)
    if fBook ~= book or not r.k or not r.kc then return end
    if r.kf then
        fHave[r.k] = true
        fWanted[r.k] = nil
    elseif not fHave[r.k] and not (book.factions and book.factions[r.k]) and not book.players[r.k] then
        fWanted[r.k] = true
    end
end

function Data.NeedsFaction(book, name) return WantedFaction(book)[name] == true end

-- True when this name was not known yet.
function Data.LearnFaction(book, name, f, at)
    if type(name) ~= "string" or name == "" or (f ~= "A" and f ~= "H") or type(at) ~= "number" then return false end
    book.factions = type(book.factions) == "table" and book.factions or {}
    if book.factions[name] then return false end
    book.factions[name] = { f = f, at = at }
    if fBook == book then fWanted[name] = nil end
    return true
end

function Data.FactionSummary(book)
    local count, latest = 0, 0
    for _, e in pairs(book.factions or {}) do
        count = count + 1
        if e.at > latest then latest = e.at end
    end
    return count, latest
end

-- Learned at or after `from`, oldest first (at most `max`): { name, f, at }.
function Data.FactionsFrom(book, from, max)
    local list = {}
    for name, e in pairs(book.factions or {}) do
        if e.at >= from then list[#list + 1] = { name = name, f = e.f, at = e.at } end
    end
    table.sort(list, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.name < b.name
    end)
    if max then for i = #list, max + 1, -1 do list[i] = nil end end
    return list
end

-- My own faction as "A" or "H", nil when the game does not say.
function Data.MyFaction() return Data.FACTION_CODE[ns.Call(UnitFactionGroup, "player") or ""] end

-- The faction of a player killer from what is known without its record: learned, or a guildie.
function Data.KnownFaction(book, name)
    if type(name) ~= "string" then return end
    local learned = book.factions and book.factions[name]
    if learned then return learned.f end
    if book.players[name] then return Data.MyFaction() end
end

-- True when this name was not known yet.
function Data.LearnNpc(book, name, id, at)
    if type(name) ~= "string" or name == "" or type(id) ~= "number" or type(at) ~= "number" then return false end
    book.npcs = type(book.npcs) == "table" and book.npcs or {}
    if book.npcs[name] then return false end
    book.npcs[name] = { id = id, at = at }
    if wantedBook == book then wanted[name] = nil end
    return true
end

function Data.NpcSummary(book)
    local count, latest = 0, 0
    for _, e in pairs(book.npcs or {}) do
        count = count + 1
        if e.at > latest then latest = e.at end
    end
    return count, latest
end

-- Learned at or after `from`, oldest first (at most `max`): { name, id, at }.
function Data.NpcsFrom(book, from, max)
    local list = {}
    for name, e in pairs(book.npcs or {}) do
        if e.at >= from then list[#list + 1] = { name = name, id = e.id, at = e.at } end
    end
    table.sort(list, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.name < b.name
    end)
    if max then for i = #list, max + 1, -1 do list[i] = nil end end
    return list
end

-- Adds or completes a record. `authoritative` = the owner sent it, so it may overwrite.
-- Returns "new", "updated" or nil (nothing changed).
function Data.Add(book, owner, rec, authoritative)
    if type(owner) ~= "string" or owner == "" or type(rec) ~= "table" or type(rec.t) ~= "number" then return nil end
    local p = book.players[owner]
    if not p then
        p = { deaths = {} }
        book.players[owner] = p
    end
    if rec.c and rec.c ~= "" then p.class = rec.c end
    local old = p.deaths[rec.t]
    if not old then
        local copy = { t = rec.t }
        for _, f in ipairs(FIELDS) do copy[f] = rec[f] end
        p.deaths[rec.t] = copy
        Data.NoteKiller(book, copy)
        return "new"
    end
    local changed = false
    for _, f in ipairs(FIELDS) do
        local v = rec[f]
        if v ~= nil and v ~= "" and old[f] ~= v and (authoritative or old[f] == nil or old[f] == "") then
            old[f] = v
            changed = true
        end
    end
    if changed then Data.NoteKiller(book, old) end
    return changed and "updated" or nil
end

-- Guild duels as reported (0.9.7, measurement for a duel ranking). Every report is kept apart, also
-- when both duelists report the same duel: comparing them is what this measures.
-- KEEP 2000 (0.9.12): the duel ranking is played again from these reports, so a longer history keeps
-- it right. About 100 bytes a report (as before): 2000 = about 200 KB saved. 200 held 3 guild duels
-- in the first week (26-11-2026); the user agreed to 2000.
Data.DUEL_KEEP = 2000
function Data.DuelKey(d) return d.by .. "/" .. d.t .. "/" .. d.w .. "/" .. d.l end

function Data.AddDuel(book, d)
    book.duels = type(book.duels) == "table" and book.duels or {}
    local key = Data.DuelKey(d)
    if book.duels[key] then return false end
    book.duels[key] = { by = d.by, w = d.w, l = d.l, k = d.k, t = d.t, wl = d.wl, ll = d.ll }
    -- sorted only when over the limit: with 2000 kept a sort on every report would be slow
    local n = 0
    for _ in pairs(book.duels) do n = n + 1 end
    if n > Data.DUEL_KEEP then
        local list = Data.DuelsAfter(book, -1)
        for i = 1, #list - Data.DUEL_KEEP do book.duels[Data.DuelKey(list[i])] = nil end
    end
    return true
end

-- Reports newer than `after`, oldest first (at most `max`).
function Data.DuelsAfter(book, after, max)
    local list = {}
    for _, d in pairs(book.duels or {}) do
        if d.t > after then list[#list + 1] = d end
    end
    table.sort(list, function(a, b)
        if a.t ~= b.t then return a.t < b.t end
        return Data.DuelKey(a) < Data.DuelKey(b)
    end)
    if max then for i = #list, max + 1, -1 do list[i] = nil end end
    return list
end

function Data.LatestDuel(book)
    local latest = 0
    for _, d in pairs(book.duels or {}) do
        if d.t > latest then latest = d.t end
    end
    return latest
end

-- The game's own "Total deaths" statistic of a player: { total, at = server time it was read,
-- bg = of those, deaths in battlegrounds (nil = not known, sent by v0.8.4 and later) }.
-- Counts from the character's first day, so it covers deaths from before the addon.
-- A newer reading wins; returns true when it was taken.
function Data.SetStat(book, owner, total, at, class, bg)
    if type(owner) ~= "string" or owner == "" or type(total) ~= "number" or type(at) ~= "number" then return false end
    if type(bg) ~= "number" or bg < 0 or bg > total then bg = nil end
    local p = book.players[owner]
    if not p then
        p = { deaths = {} }
        book.players[owner] = p
    end
    if class and class ~= "" and not p.class then p.class = class end
    -- the same reading again, now with the battleground part (an older version passed it on without)
    if p.stat and p.stat.at == at and p.stat.bg == nil and bg then
        p.stat.bg = bg
        return true
    end
    if p.stat and p.stat.at >= at then return false end
    p.stat = { total = total, at = at, bg = bg }
    return true
end

-- All Time: the game's statistic fills in deaths from before the addon. Everywhere = all deaths
-- minus those in battlegrounds (Everywhere leaves battlegrounds out); Battlegrounds = those.
-- Other places and periods: nil, the statistic has no date and no zone.
local function UsesStats(period, scope)
    local kind = scope and scope.kind or "all"
    return period == "all" and (kind == "all" or kind == "pvp")
end
Data.UsesStats = UsesStats
function Data.StatCount(stat, period, scope)
    if not stat or not UsesStats(period, scope) then return nil end
    if scope and scope.kind == "pvp" then return stat.bg end
    return stat.total - (stat.bg or 0)
end

-- Who is in the guild now (from the guild roster, Comm.ReadRoster). Players who left keep their
-- deaths in the book but are not shown. nil = roster not read yet: everyone is shown.
Data.members = nil
function Data.SetMembers(guild, names)
    local m = { guild = guild, full = {}, first = {}, loose = {} }
    for _, name in ipairs(names) do
        m.full[name] = true
        local first = ns.FirstName(name)
        if first then
            m.first[first] = true
            -- a roster name without surname matches any surname (as ns.SameChar)
            if not name:find(" ", 1, true) then m.loose[first] = true end
        end
    end
    Data.members = m
end
function Data.Shown(name)
    local m = Data.members
    if not m or m.guild ~= ns.GuildName() then return true end
    if m.full[name] or ns.SameChar(name, ns.MyName()) then return true end
    local first = ns.FirstName(name)
    if not first then return false end
    if m.loose[first] then return true end
    return not name:find(" ", 1, true) and m.first[first] == true
end

-- Before v0.5 deaths were kept under the first name only. Moves this character's from
-- "Mira" to "Mira Stone" (only our own: for others we cannot tell which surname).
function Data.MoveToFullName(book, first, full)
    if not first or not full or first == full then return false end
    local old = book.players[first]
    if not old then return false end
    local p = book.players[full] or { deaths = {} }
    for t, r in pairs(old.deaths) do
        if not p.deaths[t] then p.deaths[t] = r end
    end
    if old.stat and (not p.stat or old.stat.at > p.stat.at) then p.stat = old.stat end
    p.class = p.class or old.class
    book.players[full] = p
    book.players[first] = nil
    return true
end

-- How many deaths of `owner` this book holds, the latest second, and how many are at or before `upTo`.
function Data.Summary(book, owner, upTo)
    local p = book.players[owner]
    local count, latest, before = 0, 0, 0
    if p then
        for t in pairs(p.deaths) do
            count = count + 1
            if t > latest then latest = t end
            if upTo and t <= upTo then before = before + 1 end
        end
    end
    return count, latest, before
end

-- Records of `owner`, oldest first.
function Data.Records(book, owner)
    local list = {}
    local p = book.players[owner]
    if p then
        for _, r in pairs(p.deaths) do list[#list + 1] = r end
    end
    table.sort(list, function(a, b) return a.t < b.t end)
    return list
end

---------------------------------------------------------------------------
-- Periods. Day and week follow the game's own reset times when the client
-- tells them (raid weeks line up with the leaderboard week); month is the calendar month.
---------------------------------------------------------------------------
local DAY, WEEK = 86400, 604800
Data.PERIODS = { "day", "week", "month", "all" }
Data.PERIOD_LABEL = { day = "Today", week = "This Week", month = "This Month", all = "All Time" }

local function LocalMidnight(now)
    local d = date("*t", now)
    return time({ year = d.year, month = d.month, day = d.day, hour = 0, min = 0, sec = 0 })
end

function Data.PeriodStart(period, now)
    now = now or ns.Now()
    if period == "day" then
        local api = C_DateAndTime
        local left = api and ns.Call(api.GetSecondsUntilDailyReset)
        if type(left) ~= "number" then left = ns.Call(GetQuestResetTime) end
        if type(left) == "number" and left > 0 and left <= DAY then return now + left - DAY end
        return LocalMidnight(now)
    elseif period == "week" then
        local api = C_DateAndTime
        local left = api and ns.Call(api.GetSecondsUntilWeeklyReset)
        if type(left) == "number" and left > 0 and left <= WEEK then return now + left - WEEK end
        -- no answer from the client: Monday 00:00 local
        local d = date("*t", now)
        local back = (d.wday + 5) % 7 -- wday 1 = Sunday
        return LocalMidnight(now) - back * DAY
    elseif period == "month" then
        local d = date("*t", now)
        return time({ year = d.year, month = d.month, day = 1, hour = 0, min = 0, sec = 0 })
    end
    return 0
end

---------------------------------------------------------------------------
-- Places. "all" leaves out battlegrounds and arenas: dying there is part of the game.
---------------------------------------------------------------------------
function Data.InScope(rec, scope)
    local kind = scope and scope.kind or "all"
    local it = rec.it or "none"
    if kind == "all" then return it ~= "pvp" and it ~= "arena" end
    if kind == "world" then return it == "none" or it == "" end
    if kind == "party" then return it == "party" end
    if kind == "raid" then return it == "raid" end
    if kind == "pvp" then return it == "pvp" or it == "arena" end
    if kind == "instance" then return rec.id == scope.id end
    if kind == "boss" then return rec.id == scope.id and rec.b == scope.b end
    return true
end

-- The list the location button cycles through: fixed kinds, then every raid seen in the book,
-- each followed by its bosses that have deaths (v0.8.7: "Molten Core - Lucifron").
function Data.Scopes(book)
    local list = {
        { kind = "all", label = "Everywhere" },
        { kind = "world", label = "Open World" },
        { kind = "party", label = "Dungeons" },
        { kind = "raid", label = "All Raids" },
        { kind = "pvp", label = "Battlegrounds" },
    }
    local raids, seen, bosses = {}, {}, {}
    for _, p in pairs(book.players) do
        for _, r in pairs(p.deaths) do
            if r.it == "raid" and r.id then
                if not seen[r.id] then
                    seen[r.id] = true
                    bosses[r.id] = {}
                    raids[#raids + 1] = { kind = "instance", id = r.id, label = r.z or ("Raid " .. r.id) }
                end
                if r.b then bosses[r.id][r.b] = true end
            end
        end
    end
    table.sort(raids, function(a, b) return a.label < b.label end)
    for _, raid in ipairs(raids) do
        list[#list + 1] = raid
        local names = {}
        for b in pairs(bosses[raid.id]) do names[#names + 1] = b end
        table.sort(names)
        for _, b in ipairs(names) do
            -- short: what the place field shows (about 130 px wide; the full label is the key)
            list[#list + 1] = { kind = "boss", id = raid.id, b = b, label = raid.label .. " - " .. b, short = b }
        end
    end
    return list
end

local function Each(book, period, scope, now, fn)
    local from = Data.PeriodStart(period, now)
    for name, p in pairs(book.players) do
        if Data.Shown(name) then
            for _, r in pairs(p.deaths) do
                if r.t >= from and Data.InScope(r, scope) then fn(name, p, r) end
            end
        end
    end
end

-- Cause of death as shown: the killer, else the spell or kind of damage (falling, lava...).
function Data.Cause(r)
    if r.k and r.k ~= "" then return r.k end
    if r.s and r.s ~= "" then return r.s end
    return nil
end

-- Equal scores (0.9.20, the user): whoever reached the score first stays ahead; someone who only
-- catches up does not pass. A score of n is reached at the n-th death of the view, the latest one
-- counted. A count from the game's statistic alone (no death seen by the addon) was reached at the
-- latest when the statistic was read. The name only decides when even the second is the same.
local function Earlier(a, b)
    local x, y = a.reached or math.huge, b.reached or math.huge
    if x ~= y then return x < y end
    return a.name < b.name
end
Data.Earlier = Earlier

-- Players by deaths: { name, class, count, last = latest record, reached }, most deaths first.
function Data.Leaderboard(book, period, scope, now)
    local by = {}
    Each(book, period, scope, now, function(name, p, r)
        local row = by[name]
        if not row then
            row = { name = name, class = p.class, count = 0, causes = {} }
            by[name] = row
        end
        row.count = row.count + 1
        if not row.last or r.t > row.last.t then row.last = r end
        local cause = Data.Cause(r)
        if cause then row.causes[cause] = (row.causes[cause] or 0) + 1 end
    end)
    if UsesStats(period, scope) then
        for name, p in pairs(book.players) do
            local tracked = by[name] and by[name].count or 0
            local fromStat = Data.Shown(name) and Data.StatCount(p.stat, period, scope)
            if fromStat and fromStat > tracked then
                local row = by[name] or { name = name, class = p.class, causes = {} }
                row.tracked, row.count, row.fromStats = tracked, fromStat, true
                row.statAt = p.stat and p.stat.at
                by[name] = row
            end
        end
    end
    local list = {}
    for _, row in pairs(by) do
        local best, n = nil, 0
        for cause, c in pairs(row.causes) do
            if c > n or (c == n and cause < best) then best, n = cause, c end
        end
        row.nemesis, row.nemesisCount = best, n
        row.reached = row.last and row.last.t or row.statAt
        list[#list + 1] = row
    end
    table.sort(list, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return Earlier(a, b)
    end)
    return list
end

-- What killed us: { name, count, victims = { name = n } }, deadliest first. Unknown causes are one row,
-- and in All Time the deaths only the game's statistic knows (from before the addon) are another.
Data.UNKNOWN = "Unknown causes"
Data.BEFORE = "Before Omen Deaths"
local function Tail(name) return name == Data.UNKNOWN and 1 or name == Data.BEFORE and 2 or 0 end
function Data.Killers(book, period, scope, now)
    local by = {}
    Each(book, period, scope, now, function(name, _, r)
        local cause = Data.Cause(r) or Data.UNKNOWN
        local row = by[cause]
        if not row then
            row = { name = cause, count = 0, victims = {} }
            by[cause] = row
        end
        row.count = row.count + 1
        row.victims[name] = (row.victims[name] or 0) + 1
        -- when each victim reached its count, for equal counts in "Victims:" (0.9.20)
        row.victimAt = row.victimAt or {}
        if not row.victimAt[name] or r.t > row.victimAt[name] then row.victimAt[name] = r.t end
        if not row.last or r.t > row.last.t then row.last = r end
        -- what the killer is, from any death that knows it (deaths before 0.9.8 do not)
        row.ni, row.kc = row.ni or r.ni, row.kc or r.kc
        row.kf = row.kf or r.kf -- 0.9.20
    end)
    if UsesStats(period, scope) then
        for _, row in ipairs(Data.Leaderboard(book, period, scope, now)) do
            if row.fromStats and row.count > row.tracked then
                local before = by[Data.BEFORE] or { name = Data.BEFORE, count = 0, victims = {} }
                by[Data.BEFORE] = before
                before.count = before.count + row.count - row.tracked
                before.victims[row.name] = row.count - row.tracked
            end
        end
    end
    local list = {}
    for _, row in pairs(by) do
        local learned = book.npcs and book.npcs[row.name]
        if learned and not row.ni and not row.kc then row.ni = learned.id end
        if row.kc and not row.kf then row.kf = Data.KnownFaction(book, row.name) end
        row.reached = row.last and row.last.t
        list[#list + 1] = row
    end
    table.sort(list, function(a, b)
        if Tail(a.name) ~= Tail(b.name) then return Tail(a.name) < Tail(b.name) end
        if a.count ~= b.count then return a.count > b.count end
        return Earlier(a, b)
    end)
    return list
end

-- Total deaths in the view (with the game's statistics where they apply).
function Data.Total(book, period, scope, now)
    local n = 0
    for _, row in ipairs(Data.Leaderboard(book, period, scope, now)) do n = n + row.count end
    return n
end

-- How many deaths `name` has in a period (all places except battlegrounds), for toasts.
function Data.CountFor(book, name, period, now)
    local p = book.players[name]
    if not p then return 0 end
    local from, n = Data.PeriodStart(period, now), 0
    for _, r in pairs(p.deaths) do
        if r.t >= from and Data.InScope(r, nil) then n = n + 1 end
    end
    return n
end
