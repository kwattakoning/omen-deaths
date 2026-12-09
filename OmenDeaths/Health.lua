-- Omen Deaths: how the addon is doing for each guildie (08-11-2026, wish of the player:
-- "if someone reports a bug, can I see it?").
-- Every addon tells its own health in one hidden guild message, at login and after each death:
--   H|owner|version|logged|missed|step|errors|lastError|post
-- logged = deaths in the measurement log (the last Death.LOG_KEEP), missed = of those without
-- killer and cause, step = where the latest missed one stopped, errors = errors caught in the
-- addon's own event handlers since this version, lastError = the text of the latest one,
-- post = how the guild chat line of the latest death went (Toast.Note; from v0.8.4).
-- Each player keeps what they heard per guild, in book.health[name].
local _, ns = ...
local Health = {}
ns.Health = Health

-- What my own addon would report now.
function Health.Mine()
    local db = ns.db or {}
    local log = db.recapLog or {}
    local missed, step = 0, nil
    for _, e in ipairs(log) do
        if not e.found then
            missed = missed + 1
            local tr = e.last or e.first
            step = tr and tr.step or "?"
        end
    end
    -- 0.9.20: only errors of this version; an older count stayed in the report until a new error
    -- (the user's own blocks of the 0.9.14 marker test still showed on 09-12-2026)
    local err = type(db.errors) == "table" and db.errors.v == ns.VERSION and db.errors or {}
    local lp = db.lastPost
    local post = lp and lp.r and (lp.r .. (lp.echo and ("/" .. string.format("%.2f", lp.echo)) or ""))
    local posts = ns.Toast and ns.Toast.PostLogText and ns.Toast.PostLogText(ns.Now(), ns.Comm.HEALTH_LOG_LEN)
    local cw = ns.Toast and ns.Toast.ClickWhyText and ns.Toast.ClickWhyText() or nil
    return { v = ns.VERSION, n = #log, miss = missed, step = step, err = err.n or 0, text = err.text, post = post, log = posts,
        cw = cw ~= "" and cw or nil }
end

-- The post log of a report in words (0.9.5): newest first, plus the biggest number of lines that
-- went out in the same second. "d35w12c" = death line 35 s before the report, waited 12 s, at a click.
Health.KINDS = { d = "death", b = "boss summary", a = "awards", u = "new version" }
function Health.PostLog(log)
    if type(log) ~= "string" then return nil end
    local lines, perSecond, burst = {}, {}, 0
    for k, age, rest in log:gmatch("(%a)(%d+)([%a%d]*)") do
        local w = rest:match("w(%d+)")
        local text = (Health.KINDS[k] or k) .. ", " .. age .. " s before the report"
        if w then text = text .. ", waited " .. w .. " s" end
        if rest:find("c", 1, true) then text = text .. ", at a click" end
        if rest:find("x", 1, true) then text = text .. ", REFUSED" end
        lines[#lines + 1] = text
        perSecond[age] = (perSecond[age] or 0) + 1
        if perSecond[age] > burst then burst = perSecond[age] end
    end
    return lines, burst
end

-- A report heard (or my own): kept with the time it came in.
function Health.Store(owner, h)
    if type(owner) ~= "string" or owner == "" or type(h) ~= "table" then return end
    local book = ns.Book()
    book.health = book.health or {}
    h.at = ns.Now()
    book.health[owner] = h
    ns.Changed()
end

-- Problems of a report: deaths without a cause plus errors.
function Health.Problems(h)
    return (h.miss or 0) + (h.err or 0)
end

-- The reports of this guild for the Health page: most problems first, then by name.
function Health.List(book)
    local list = {}
    for name, h in pairs(book.health or {}) do
        local p = book.players and book.players[name]
        if ns.Data.Shown(name) then
            list[#list + 1] = { name = name, class = p and p.class, count = Health.Problems(h), h = h }
        end
    end
    table.sort(list, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.name < b.name
    end)
    return list
end

-- The guild chat result in words, for the tooltip.
Health.POST_TEXT = {
    sent = "sent", off = "not sent: Guild chat is Off", bg = "not sent: battleground",
    boss = "not sent: counted as a boss fight", wait = "waiting: the game holds chat back",
    queued = "about to be sent", click = "waiting for a click (the line goes at the next click)", err = "failed: the game refused it (see latest error)",
    noguild = "not sent: not in a guild", sent = "sent, not seen in guild chat yet",
    arrived = "arrived in guild chat", retried = "arrived after a second try (at a click)", -- retried: up to 0.8.6
    lost = "did not arrive (from now on sent at a click)",
}
Health.POST_BAD = { err = true, boss = true, lost = true }

-- "arrived/0.50" -> "arrived in guild chat (after 0.50 s)", bad
function Health.PostText(post)
    local code, echo = post:match("^([^/]+)/?(.*)$")
    local text = Health.POST_TEXT[code] or code
    if echo and echo ~= "" then text = text .. " (after " .. echo .. " s)" end
    return text, Health.POST_BAD[code] == true
end

-- One line about a report: "v0.8.0 · 1 of 20 deaths without a cause (stopped at latest) · 0 errors".
function Health.Line(h)
    local v = "v" .. tostring(h.v or "?")
    if h.v and ns.Comm.Newer(ns.VERSION, h.v) then v = v .. " (old)" end
    local deaths = (h.n or 0) == 0 and "no deaths logged yet" or (h.miss or 0) > 0
        and ((h.miss .. " of " .. (h.n or 0) .. " without a cause") .. (h.step and (" (stopped at " .. h.step .. ")") or ""))
        or ((h.n or 0) .. " deaths, all with a cause")
    local err = (h.err or 0) == 1 and "1 error" or ((h.err or 0) .. " errors")
    return v .. " · " .. deaths .. " · " .. err
end
