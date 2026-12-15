-- Disc golf: the phone app's pages (Vodka\scripts\lib\discgolf_phone.luau).
-- discgolf_course.luau loads this with require() and hands it its drawing helpers (kept out of the main file:
-- VISE won't load a script over 262144 bytes). Page 1 is the shop: TreeKiss Disc Co.'s ad for the Disc Golf Bag
-- (Mike approved the look and the jokes 21:43). The jokes are our own.
--
-- Pictures on the phone's own screen: vise.gameui.picture_load(path, name) puts a picture in the game's texture
-- store (docs/ui/pictures.md: a dictionary keyed by the returned key, holding one texture named joaat(name),
-- up to 2048 pixels a side, at most 16 pictures). The script draws it with the same sprite call it uses for the
-- game's font picture. The disc files are the ones the bag list uses (discgolf\discs\<name>.png). The shop
-- background is discgolf\shop_bg.png (690 x 1206, Mike's Gemini art); without it the banner is drawn instead.
-- Each picture's load is written to vise.log once. A disc that won't draw shows as a circle in its colour.

local M = {}

M.TABS = { "Shop", "Courses", "Scorecard", "Map" }

M.JOKES = {
    ["pocket-change"] = "For putts you'll miss.",
    ["sunset-turn"] = "Turns right. Won't stop.",
    ["ocean-drive"] = "Straighter than you.",
    ["undertow"] = "Drags you down.",
    ["night-glide"] = "Lose it at night too.",
    ["causeway"] = "Straight into the lake.",
    ["hurricane"] = "Insurance won't cover it.",
}

local WHITE, MUTED, DIM = { 1, 1, 1 }, { 0.62, 0.66, 0.74 }, { 0.35, 0.38, 0.45 }
local BG, PANEL, BORDER = { 0.02, 0.03, 0.06 }, { 0.06, 0.08, 0.12 }, { 0.20, 0.24, 0.32 }
local ORANGE, PEACH, CREAM = { 0.98, 0.38, 0.10 }, { 1.0, 0.75, 0.59 }, { 1.0, 0.90, 0.78 }
local GREEN = { 0.45, 1.0, 0.55 }
local TEAL, MINT = { 0.16, 0.67, 0.55 }, { 0.75, 0.92, 0.86 }

-- name -> { key, tex } once loaded, false when it can't be, nil before trying
M.pics = {}
M.queue = nil

local function joaat32(c, name)
    return c.i32(vise.joaat(name))
end

-- One picture a call, so opening the app never stalls a frame for long.
function M.loadStep(c)
    if M.queue == nil then
        M.queue = { { "shop_bg", "discgolf/shop_bg.png" }, { "courses_bg", "discgolf/courses_bg.png" },
            { "scorecard_bg", "discgolf/scorecard_bg.png" } }
        for _, dd in ipairs(c.DISCS) do
            table.insert(M.queue, { dd.icon, "discgolf/discs/" .. dd.icon .. ".png" })
        end
    end
    local job = table.remove(M.queue, 1)
    if not job then return end
    local g = vise.gameui
    if type(g) ~= "table" or type(g.picture_load) ~= "function" then
        M.pics[job[1]] = false
        vise.log("Disc golf: phone pages: no picture_load in this VISE, " .. job[2] .. " not loaded")
        return
    end
    local name = "discgolf_pic_" .. job[1]
    local ok, key, why = pcall(g.picture_load, job[2], name)
    if ok and key ~= nil and key ~= false and key ~= 0 then
        M.pics[job[1]] = { key = key, tex = joaat32(c, name) }
        vise.log("Disc golf: phone pages: picture " .. job[2] .. " loaded (key " .. tostring(key) .. ")")
    else
        M.pics[job[1]] = false
        vise.log("Disc golf: phone pages: picture " .. job[2] .. " not loaded ("
            .. (ok and tostring(why or key) or ("FAILED " .. tostring(key))) .. ")")
    end
end

-- Draws a loaded picture; false when it can't (not loaded, or not drawing on the phone's own screen).
local function pic(c, name, x, y, w, h)
    local p = M.pics[name]
    if not p or not c.screen() then return false end
    c.spr(p.key, p.tex, x, y, w, h, WHITE, 1)
    return true
end

-- face: "plain", "bold", "condensed" or "heavy" (the game's GTA Art Deco family, from the font atlas)
local function ctext(c, x, w, y, t, col, px, face)
    c.font(px, face)
    c.text(x + (w - c.tw(t)) / 2, y, t, col)
end

function M.tabs(c, x, y, w, page)
    local tabw = (w - 20) / #M.TABS
    for i, t in ipairs(M.TABS) do
        ctext(c, x + 10 + (i - 1) * tabw, tabw, y + 10, string.upper(t), i == page and WHITE or MUTED, 22, "condensed")
        if i == page then c.rect(x + 10 + (i - 1) * tabw + 16, y + 40, tabw - 32, 4, ORANGE, 1) end
    end
    c.rect(x + 8, y + 48, w - 16, 1, BORDER, 1)
    c.font(nil)
    return 50
end

function M.footer(c, x, y, w, h)
    local t = (c.crs and c.crs.page == 2) and "D-PAD UP / DOWN: PICK   LEFT / RIGHT: PAGES   B: CLOSE"
        or "D-PAD LEFT / RIGHT: PAGES        B: CLOSE"
    ctext(c, x, w, y + h - 26, t, DIM, 15, "condensed")
    c.font(nil)
end

function M.shop(c, x, y, w, h)
    local own = c.own
    local hasBg = pic(c, "shop_bg", x, y, w, h)
    if not hasBg then
        c.rect(x, y, w, h, BG, 1)
        -- banner: orange fading to dark, in strips
        for i = 0, 25 do
            local t = i / 25
            local col = { ORANGE[1] * (1 - t) + 0.16 * t, ORANGE[2] * (1 - t) + 0.055 * t, ORANGE[3] * (1 - t) + 0.016 * t }
            c.rect(x, y + 56 + i * 5, w, 5, col, 1)
        end
        ctext(c, x, w, y + 60, "TREEKISS DISC CO. PRESENTS", CREAM, 15, "condensed")
        ctext(c, x, w, y + 74, "DISC GOLF BAG", WHITE, 52, "heavy")
        ctext(c, x, w, y + 130, "Golf for people who can't afford golf.", WHITE, 20, "bold")
        ctext(c, x, w, y + 156, "7 DISCS. ZERO TALENT REQUIRED.", CREAM, 19, "heavy")
    else
        -- Mike's banner (Gemini, 21:49) ends about 385 px down the 1206: the second line goes under it.
        ctext(c, x, w, y + 281, "7 DISCS. ZERO TALENT REQUIRED.", CREAM, 19, "heavy")
    end

    -- Discs: putter, then mids, then drivers, between the banner and the price.
    local top = y + (hasBg and 310 or 196)
    local priceY = y + 731
    local sect = math.floor((priceY - 6 - top) / 3)
    local p = math.clamp(sect - 81, 56, 80)
    local function disc(cx, dy, dd)
        if not pic(c, dd.icon, cx - p / 2, dy, p, p) then
            c.dot(cx, dy + p / 2, p / 2, dd.rgb, 1)
        end
        ctext(c, cx - 82, 164, dy + p + 1, string.upper(dd.title or dd.name), WHITE, 19, "heavy")
        ctext(c, cx - 82, 164, dy + p + 22, string.format("%d | %d | %d | %d", dd.speed, dd.glide, dd.turn, dd.fade), MUTED, 15, "plain")
        ctext(c, cx - 82, 164, dy + p + 39, M.JOKES[dd.icon] or "", PEACH, 15, "condensed")
    end
    local groups = { { "PUTTER", { 1 } }, { "MID RANGE", { 2, 3, 4 } }, { "DRIVERS", { 5, 6, 7 } } }
    local sy = top
    for _, gr in ipairs(groups) do
        ctext(c, x, w, sy - 2, gr[1], ORANGE, 18, "heavy")
        local n = #gr[2]
        for k, i in ipairs(gr[2]) do
            local dd = c.DISCS[i]
            if dd then
                local cx = (n == 1) and (x + w / 2) or (x + w / 6 + (k - 1) * w / 3)
                disc(cx, sy + 18, dd)
            end
        end
        sy += sect
    end

    -- Price and button
    local py = priceY
    c.rect(x + 14, py, w - 28, 1, BORDER, 1)
    py += 6
    local msg = (own.msg and c.clock() < (own.msgUntil or 0)) and own.msg or nil
    if not own.owned then
        c.font(46, "heavy"); c.text(x + 24, py - 2, "$" .. tostring(c.price), WHITE)
        c.font(16, "condensed"); c.text(x + 140, py + 2, "Paid from your bank. Cash is for tips.", MUTED)
        c.text(x + 140, py + 21, "Trees not included. They're everywhere.", MUTED)
        c.font(13, "plain"); c.text(x + 140, py + 40, "Lost discs are your problem. No refunds.", DIM)
        py += 60
        c.rect(x + 14, py, w - 28, 46, ORANGE, 1)
        if msg then
            ctext(c, x, w, py + 12, msg, WHITE, 20, "bold")
        else
            ctext(c, x, w, py + 8, "X / ENTER:  TAKE MY MONEY", WHITE, 26, "heavy")
        end
    else
        c.font(24, "heavy"); c.text(x + 24, py + 2, "CONGRATS. YOU'RE A DISC GOLFER NOW.", GREEN)
        local sub = c.bag.down and "Bag on the ground. Go get it."
            or (own.worn and "Bag on your back. Everyone can tell." or "Bag put away. Your secret is safe.")
        c.font(17, "condensed"); c.text(x + 24, py + 32, sub, MUTED)
        py += 60
        c.rect(x + 14, py, w - 28, 46, PANEL, 1)
        c.outline(x + 14, py, w - 28, 46, BORDER, 1, 2)
        if msg then
            ctext(c, x, w, py + 12, msg, ORANGE, 20, "bold")
        else
            local b = c.bag.down and "PICK THE BAG UP FIRST" or (own.worn and "X / ENTER:  PUT BAG AWAY" or "X / ENTER:  WEAR BAG")
            ctext(c, x, w, py + 8, b, ORANGE, 26, "heavy")
        end
    end
    c.font(nil)
end

---------------------------------------------------------------- page 2: Course finder
-- Mike approved the look 22:00 (his park banner, Gemini, discgolf\courses_bg.png; without it a teal header is
-- drawn). Distances are flat (x, y) from you to the course's nearest tee or basket. HERE = within 200 m.
local HERE_M = 200

local function distText(m)
    if not m then return "NOT SET" end
    local ft = m * 3.28084
    if ft < 1000 then return string.format("%d FT", math.floor(ft + 0.5)) end
    return string.format("%.1f MI", m / 1609.34)
end

local function flatM(a, b)
    return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

-- Per course: name, holes, par, best, near (m), tee1 (m)
local function info(c, ci)
    local crs = c.crs
    local cr, me = crs.list[ci], crs.me
    local r = { name = cr.name, holes = #cr.holes, par = 0, near = nil, tee1 = nil }
    for i, h in ipairs(cr.holes) do
        r.par += h.par or 3
        if me then
            for _, sp in ipairs({ h.tee, h.basket }) do
                if sp then
                    local d = flatM(me, sp)
                    if not r.near or d < r.near then r.near = d end
                    if i == 1 and sp == h.tee then r.tee1 = d end
                end
            end
        end
    end
    local best = (ci == crs.idx and crs.best) or cr.bestRound
    if best then
        local d = best - r.par
        r.best = string.format("%d (%s)", best, d == 0 and "E" or (d > 0 and ("+" .. d) or tostring(d)))
    else
        r.best = "-"
    end
    return r
end

function M.coursesBg(c, x, y, w, h)
    if not pic(c, "courses_bg", x, y, w, h) then c.rect(x, y, w, h, BG, 1) end
end

function M.courses(c, x, y, w, h)
    local crs = c.crs
    local hasBg = M.pics.courses_bg and c.screen()
    local top
    if hasBg then
        ctext(c, x, w, y + 58, "BROUGHT TO YOU BY TREEKISS DISC CO.", MINT, 13, "condensed")
        top = y + 304 -- under Mike's banner (it ends about 408 px down the 1206)
    else
        for i = 0, 23 do
            local t = i / 23
            local col = { TEAL[1] * (1 - t) + 0.03 * t, TEAL[2] * (1 - t) + 0.12 * t, TEAL[3] * (1 - t) + 0.10 * t }
            c.rect(x, y + 56 + i * 5, w, 5, col, 1)
        end
        ctext(c, x, w, y + 62, "COURSE FINDER", WHITE, 44, "heavy")
        ctext(c, x, w, y + 112, "Public parks. Free to play. Trees bite.", CREAM, 19, "condensed")
        ctext(c, x, w, y + 136, "BROUGHT TO YOU BY TREEKISS DISC CO.", MINT, 13, "condensed")
        top = y + 186
    end
    local n = #crs.list
    if n == 0 then c.font(nil); return end
    local all, nearest = {}, crs.idx
    for ci = 1, n do
        all[ci] = info(c, ci)
        if all[ci].near and (not all[nearest].near or all[ci].near < all[nearest].near) then nearest = ci end
    end
    local sel = math.clamp(crs.csel or crs.idx, 1, n)

    -- Nearest course
    local yy = top
    c.font(17, "heavy"); c.text(x + 18, yy, "NEAREST COURSE", ORANGE); yy += 24
    local nr = all[nearest]
    c.rect(x + 14, yy, w - 28, 118, PANEL, 1)
    c.outline(x + 14, yy, w - 28, 118, TEAL, 1, 2)
    c.font(34, "heavy"); c.text(x + 30, yy + 10, string.upper(nr.name), WHITE)
    if nr.near and nr.near < HERE_M then
        c.font(15, "heavy")
        local bw = c.tw("YOU'RE HERE") + 20
        c.rect(x + w - 30 - bw, yy + 16, bw, 26, GREEN, 1)
        c.text(x + w - 30 - bw + 10, yy + 19, "YOU'RE HERE", BG)
    else
        c.font(26, "heavy")
        local t = distText(nr.near)
        c.text(x + w - 30 - c.tw(t), yy + 14, t, WHITE)
    end
    c.font(18, "condensed")
    c.text(x + 30, yy + 52, string.format("%d HOLE%s   PAR %d   HOLE 1 TEE: %s", nr.holes, nr.holes == 1 and "" or "S",
        nr.par, distText(nr.tee1)), MUTED)
    c.text(x + 30, yy + 78, "Best round: " .. nr.best, WHITE)
    if nearest == crs.idx then
        c.font(15, "condensed")
        local t = "Your scorecard is waiting."
        c.text(x + w - 30 - c.tw(t), yy + 80, t, PEACH)
    end
    yy += 118 + 22

    -- All courses (as many rows as fit, scrolled so the picked one shows)
    local by = y + h - 26 - 6 - 50
    c.font(17, "heavy"); c.text(x + 18, yy, "ALL COURSES", ORANGE)
    local rows = math.max(1, math.floor((by - 50 - yy - 24) / 66))
    if n > rows then
        c.font(15, "condensed")
        local t = string.format("%d OF %d", sel, n)
        c.text(x + w - 18 - c.tw(t), yy + 2, t, DIM)
    end
    yy += 24
    local first = math.clamp(sel - rows + 1, 1, math.max(1, n - rows + 1))
    for ci = first, math.min(n, first + rows - 1) do
        local r = all[ci]
        c.rect(x + 14, yy, w - 28, 58, PANEL, 1)
        c.outline(x + 14, yy, w - 28, 58, ci == sel and ORANGE or BORDER, 1, 2)
        c.font(22, "heavy"); c.text(x + 30, yy + 7, string.upper(r.name), WHITE)
        local here = r.near and r.near < HERE_M
        local d = here and "HERE" or distText(r.near)
        c.text(x + w - 30 - c.tw(d), yy + 9, d, WHITE)
        c.font(15, "condensed")
        c.text(x + 30, yy + 33, string.format("%d HOLE%s   PAR %d   BEST %s", r.holes, r.holes == 1 and "" or "S", r.par, r.best), MUTED)
        local st = (ci == crs.idx) and "PLAYING NOW" or (here and "NEAR YOU" or "AWAY")
        c.font(13, "condensed")
        c.text(x + w - 30 - c.tw(st), yy + 35, st, (ci == crs.idx or here) and GREEN or DIM)
        yy += 66
    end

    -- Tip and Start button
    ctext(c, x, w, by - 48, "Far away? Start a round and the map", MUTED, 15, "condensed")
    ctext(c, x, w, by - 30, "marks the first tee for you.", MUTED, 15, "condensed")
    c.rect(x + 14, by, w - 28, 50, ORANGE, 1)
    if crs.startMsg and c.clock() < (crs.startUntil or 0) then
        ctext(c, x, w, by + 13, crs.startMsg, WHITE, 20, "bold")
    else
        ctext(c, x, w, by + 10, "X / ENTER:  START " .. string.upper(all[sel].name), WHITE, 26, "heavy")
    end
    c.font(nil)
end

---------------------------------------------------------------- page 3: Scorecard
-- Mike approved the look 22:11. Header art: discgolf\scorecard_bg.png (Mike's Gemini, no text in it: the course
-- name, par, best and tagline are drawn on top); without it an orange header is drawn.
-- Score colours (Mike, 22:11): ace gold circle (always, even when it's also an eagle), eagle blue circle, birdie
-- green circle, par grey square, bogey bright red square, double bogey dark red square, triple bogey purple square,
-- +4 or worse dark purple square.
local PAPER, INK, INK2, LINEC, SHADE = { 0.965, 0.933, 0.863 }, { 0.12, 0.125, 0.15 }, { 0.43, 0.39, 0.33 },
    { 0.80, 0.75, 0.66 }, { 1.0, 0.84, 0.71 }
M.MARKS = {
    { "ACE", { 0.82, 0.62, 0.04 }, true },
    { "EAGLE", { 0.13, 0.42, 0.93 }, true },
    { "BIRDIE", { 0.16, 0.59, 0.27 }, true },
    { "PAR", { 0.56, 0.56, 0.58 }, false },
    { "BOGEY", { 0.96, 0.10, 0.10 }, false },
    { "DOUBLE", { 0.55, 0.05, 0.05 }, false },
    { "TRIPLE", { 0.58, 0.22, 0.78 }, false },
    { "+4 OR MORE", { 0.30, 0.08, 0.40 }, false },
}
function M.markFor(score, par)
    local d = score - par
    if score == 1 then return M.MARKS[1] end
    if d <= -2 then return M.MARKS[2] end
    if d == -1 then return M.MARKS[3] end
    if d == 0 then return M.MARKS[4] end
    return M.MARKS[math.min(d, 4) + 4]
end

-- See-through shape (a light fill in its colour, then its outline), drawn before the number so the number sits
-- on top in dark ink (Mike, 22:12: "Let's see the numbers through the shapes").
local function drawMark(c, cx, cy, mk)
    if mk[3] then
        c.dot(cx, cy, 15, mk[2], 0.25)
        c.ring(cx, cy, 15, mk[2], 1, 2.5)
    else
        c.rect(cx - 15, cy - 15, 30, 30, mk[2], 0.25)
        c.outline(cx - 15, cy - 15, 30, 30, mk[2], 1, 2.5)
    end
end

local function diffText(d)
    return d == 0 and "E" or (d > 0 and ("+" .. d) or tostring(d))
end

function M.scoreBg(c, x, y, w, h)
    c.rect(x, y, w, h, BG, 1)
    pic(c, "scorecard_bg", x, y, w, h)
end

function M.scorecard(c, x, y, w, h)
    local crs, r = c.crs, c.round()
    local holes = r.holes
    local n = #holes
    local cpar, pars = 0, {}
    for i = 1, n do pars[i] = r.par(i); cpar += pars[i] end
    local total, played, ppar = 0, 0, 0
    for i = 1, n do
        if r.scores[i] then total += r.scores[i]; played += 1; ppar += pars[i] end
    end
    local final = n > 0 and played == n

    -- Header. With Mike's clipboard art (22:13; the paper runs about 129 to 249 down the card) the words are written
    -- on the paper in dark ink over a soft paper-coloured plate that quiets its grid. Without it: an orange band.
    local art = M.pics.scorecard_bg and c.screen()
    local name = crs.list[crs.idx] and crs.list[crs.idx].name or "Disc golf"
    local bestT = crs.best and string.format("%d (%s)", crs.best, diffText(crs.best - cpar)) or "-"
    local info = string.format("%d HOLE%s   PAR %d   YOUR BEST: %s", n, n == 1 and "" or "S", cpar, bestT)
    local yy
    if art then
        c.rect(x + 30, y + 134, w - 60, 104, PAPER, 0.8)
        ctext(c, x, w, y + 136, string.upper(name), INK, 42, "heavy")
        ctext(c, x, w, y + 184, info, INK2, 17, "condensed")
        ctext(c, x, w, y + 207, "Every throw counts. Unfortunately.", { 0.70, 0.25, 0.06 }, 18, "condensed")
        yy = y + 262
    else
        for i = 0, 23 do
            local t = i / 23
            local col = { ORANGE[1] * (1 - t) + 0.16 * t, ORANGE[2] * (1 - t) + 0.055 * t, ORANGE[3] * (1 - t) + 0.016 * t }
            c.rect(x, y + 56 + i * 5, w, 5, col, 1)
        end
        ctext(c, x, w, y + 60, string.upper(name), WHITE, 44, "heavy")
        ctext(c, x, w, y + 108, info, CREAM, 17, "condensed")
        ctext(c, x, w, y + 134, "Every throw counts. Unfortunately.", WHITE, 18, "condensed")
        yy = y + 190
    end

    -- Round box and hole box
    local bw = (w - 28 - 12) / 2
    local d = total - ppar
    c.rect(x + 14, yy, bw, 132, PANEL, 1); c.outline(x + 14, yy, bw, 132, BORDER, 1, 2)
    c.font(17, "heavy"); c.text(x + 28, yy + 10, final and "FINAL" or "ROUND", ORANGE)
    ctext(c, x + 14, bw, yy + 28, diffText(d), d < 0 and GREEN or (d == 0 and WHITE or PEACH), 64, "heavy")
    local sub = final and string.format("%d THROWS. FRAME IT.", total)
        or (played == 0 and "NOTHING ON THE CARD YET" or string.format("%d THROUGH %d", total, played))
    ctext(c, x + 14, bw, yy + 102, sub, MUTED, 16, "condensed")
    local x2 = x + 14 + bw + 12
    c.rect(x2, yy, bw, 132, PANEL, 1); c.outline(x2, yy, bw, 132, final and BORDER or ORANGE, 1, 2)
    if final then
        c.font(17, "heavy"); c.text(x2 + 14, yy + 10, "NEW BEST?", ORANGE)
        ctext(c, x2, bw, yy + 40, crs.roundNewBest and "YES!" or "NOPE.", crs.roundNewBest and GREEN or WHITE, 48, "heavy")
        ctext(c, x2, bw, yy + 102, (crs.roundNewBest and "Your new best: " or "Best is still ") .. bestT .. ".", MUTED, 16, "condensed")
    else
        local hi = r.hole
        local hc = holes[hi]
        c.font(17, "heavy"); c.text(x2 + 14, yy + 10, "HOLE " .. hi, ORANGE)
        local len = (hc and hc.tee and hc.basket) and string.format("   %d FT", math.floor(flatM(hc.tee, hc.basket) * 3.28084 + 0.5)) or ""
        c.font(16, "condensed")
        local pt = "PAR " .. (pars[hi] or 3) .. len
        c.text(x2 + bw - 14 - c.tw(pt), yy + 10, pt, MUTED)
        local now = r.scores[hi] or r.throws
        ctext(c, x2, bw, yy + 28, tostring(now), WHITE, 64, "heavy")
        local s2 = r.scores[hi] and string.format("IN FOR %d", r.scores[hi])
            or ("THROWS SO FAR" .. (r.toBasket and string.format("   %d FT TO GO", math.floor(r.toBasket * 3.28084 + 0.5)) or ""))
        ctext(c, x2, bw, yy + 102, s2, MUTED, 16, "condensed")
    end
    yy += 132 + 18

    -- The paper scorecard: 9 holes at a time (front / back nine), the one you're on shaded
    c.font(17, "heavy"); c.text(x + 18, yy, "SCORECARD", ORANGE)
    c.font(13, "condensed")
    local brand = "TREEKISS DISC CO.  OFFICIAL-ISH"
    c.text(x + w - 18 - c.tw(brand), yy + 2, brand, DIM)
    yy += 24
    local ph = 4 * 40 + 16
    c.rect(x + 14, yy, w - 28, ph, PAPER, 1)
    local first = (final or r.hole <= 9) and 1 or (math.floor((r.hole - 1) / 9) * 9 + 1)
    local cols = math.max(1, math.min(9, n - first + 1))
    local lw, tw = 56, 52
    local cw = (w - 28 - lw - tw) / cols
    local labels = { "HOLE", "FT", "PAR", "MIKE" }
    for row = 1, 4 do
        local ry = yy + 8 + (row - 1) * 40
        if row > 1 then c.rect(x + 20, ry - 1, w - 40, 1, LINEC, 1) end
        c.font(row < 4 and 16 or 18, "heavy"); c.text(x + 24, ry + 9, labels[row], row < 4 and INK2 or INK)
        for k = 1, cols do
            local i = first + k - 1
            local cx = x + 14 + lw + cw * (k - 1) + cw / 2
            local hc = holes[i]
            if i == r.hole and not final then
                c.rect(x + 14 + lw + cw * (k - 1) + 1, row > 1 and (ry - 1) or (ry - 4), cw - 2, row > 1 and 40 or 43, SHADE, 1)
            end
            if row == 1 then
                ctext(c, cx - cw / 2, cw, ry + 7, tostring(i), INK, 18, "heavy")
            elseif row == 2 then
                local ft = (hc and hc.tee and hc.basket) and tostring(math.floor(flatM(hc.tee, hc.basket) * 3.28084 + 0.5)) or "-"
                ctext(c, cx - cw / 2, cw, ry + 9, ft, INK2, 15, "condensed")
            elseif row == 3 then
                ctext(c, cx - cw / 2, cw, ry + 9, tostring(pars[i]), INK2, 15, "condensed")
            else
                local sc = r.scores[i]
                if sc then
                    drawMark(c, cx, ry + 20, M.markFor(sc, pars[i]))
                    ctext(c, cx - cw / 2, cw, ry + 7, tostring(sc), INK, 22, "heavy")
                elseif i == r.hole and not final and r.throws > 0 then
                    ctext(c, cx - cw / 2, cw, ry + 7, tostring(r.throws), INK2, 22, "heavy")
                end
            end
        end
        local tx = x + w - 14 - tw
        local tt = (row == 1 and "TOT") or (row == 3 and tostring(cpar)) or (row == 4 and (played > 0 and tostring(total) or "-")) or ""
        ctext(c, tx, tw, ry + (row == 4 and 7 or 9), tt, INK, row == 4 and 20 or 16, "heavy")
    end
    c.rect(x + 14 + lw - 2, yy + 6, 1, ph - 12, LINEC, 1)
    c.rect(x + w - 14 - tw, yy + 6, 1, ph - 12, LINEC, 1)
    yy += ph + 10

    yy += 6

    -- This hole's history (or the round saved)
    c.rect(x + 14, yy, w - 28, 62, PANEL, 1); c.outline(x + 14, yy, w - 28, 62, BORDER, 1, 2)
    if final then
        c.font(15, "heavy"); c.text(x + 28, yy + 8, "ROUND SAVED", ORANGE)
        c.font(18, "condensed"); c.text(x + 28, yy + 30, "Hole averages and bests updated.", WHITE)
    else
        local hc = holes[r.hole] or {}
        local plays = hc.plays or 0
        c.font(15, "heavy"); c.text(x + 28, yy + 8, "HOLE " .. r.hole .. " HISTORY", ORANGE)
        local avg = plays > 0 and string.format("%.1f", (hc.total or 0) / plays) or "-"
        c.font(18, "condensed")
        c.text(x + 28, yy + 30, string.format("Best %s   Average %s   Played %d time%s", hc.best and tostring(hc.best) or "-",
            avg, plays, plays == 1 and "" or "s"), WHITE)
        c.font(15, "condensed")
        local quip = plays == 0 and "A clean slate. For now." or "It remembers you."
        c.text(x + w - 28 - c.tw(quip), yy + 31, quip, PEACH)
    end

    -- Button
    local by = y + h - 26 - 6 - 46
    c.rect(x + 14, by, w - 28, 46, PANEL, 1); c.outline(x + 14, by, w - 28, 46, BORDER, 1, 2)
    local bt
    if crs.startMsg and c.clock() < (crs.startUntil or 0) then
        bt = crs.startMsg
    elseif not crs.on then
        bt = "X / ENTER:  START MY ROUND"
    elseif final then
        bt = "X / ENTER:  FINISH MY ROUND"
    elseif crs.restartAsk and c.clock() - crs.restartAsk < 4 then
        bt = "PRESS AGAIN TO FINISH"
    else
        bt = "X / ENTER:  FINISH MY ROUND (PRESS TWICE)"
    end
    ctext(c, x, w, by + 10, bt, ORANGE, 22, "heavy")
    c.font(nil)
end

function M.soon(c, x, y, w, h, name)
    ctext(c, x, w, y + h * 0.4, string.upper(name), WHITE, 30, "heavy")
    ctext(c, x, w, y + h * 0.4 + 44, "Coming next.", MUTED, 18, "condensed")
    c.font(nil)
end

-- Page 4: the course map, north up (Mike liked preview 1, 22:15). Under it: the course's map photo when there is one
-- (discgolf\maps\<course key>.png, Mike's screenshot from the editor's map photo mode, lined up with the map = { ... }
-- numbers that mode saves with the course); otherwise plain green. Facing: front = (-sin h, cos h), the same rule the
-- main script uses to point tees (GET_ENTITY_HEADING read as radians there).
local FTM = 3.28084
local DIRS = { "NORTH", "NORTH-EAST", "EAST", "SOUTH-EAST", "SOUTH", "SOUTH-WEST", "WEST", "NORTH-WEST" }
local function dirName(dx, dy)
    local a = math.deg(math.atan2(dx, dy)) % 360
    return DIRS[math.floor((a + 22.5) / 45) % 8 + 1]
end

local function mapPic(c, key)
    local name = "map_" .. key
    if M.pics[name] == nil then
        local g = vise.gameui
        M.pics[name] = false
        if type(g) == "table" and type(g.picture_load) == "function" then
            local path = "discgolf/maps/" .. key .. ".png"
            local ok, k, why = pcall(g.picture_load, path, "discgolf_pic_" .. name)
            if ok and k ~= nil and k ~= false and k ~= 0 then
                M.pics[name] = { key = k, tex = joaat32(c, "discgolf_pic_" .. name) }
            end
            vise.log("Disc golf: phone map: picture " .. path .. (M.pics[name] and " loaded" or
                (" not there (" .. tostring(ok and (why or k) or k) .. "), plain map used")))
        end
    end
    return M.pics[name]
end

function M.map(c, x, y, w, h)
    local crs, r = c.crs, c.round()
    local cur = crs.list[crs.idx]
    local H, hole, me = r.holes, r.hole, r.me
    c.font(26, "heavy")
    c.text(x + 18, y + 58, string.upper(cur.name), WHITE)
    c.font(16, "condensed")
    local joke = "You are here. The basket is not."
    c.text(x + w - 18 - c.tw(joke), y + 64, joke, PEACH)
    local mx, my, mw, mh = x + 14, y + 96, w - 28, h - 96 - 150
    -- the area shown: the whole course plus a margin, as tall as the map box
    local x0, x1, y0, y1 = math.huge, -math.huge, math.huge, -math.huge
    for _, hh in ipairs(H) do
        for _, t in ipairs({ hh.tee or false, hh.basket or false }) do
            if t then x0, x1, y0, y1 = math.min(x0, t.x), math.max(x1, t.x), math.min(y0, t.y), math.max(y1, t.y) end
        end
    end
    if x0 == math.huge then
        c.rect(mx, my, mw, mh, { 0.08, 0.17, 0.11 }, 1)
        ctext(c, mx, mw, my + mh / 2 - 12, "NO TEES OR BASKETS YET", MUTED, 22, "heavy")
        c.font(nil)
        return
    end
    local ww, wh = (x1 - x0) * 1.15 + 40, (y1 - y0) * 1.15 + 40
    if wh < ww * mh / mw then wh = ww * mh / mw else ww = wh * mw / mh end
    local cx, cy, sc = (x0 + x1) / 2, (y0 + y1) / 2, mw / ww
    local function P(p) return mx + mw / 2 + (p.x - cx) * sc, my + mh / 2 - (p.y - cy) * sc end

    local m, pic = cur.map, nil
    if type(m) == "table" and c.screen() and cur.key and cur.key ~= "" then pic = mapPic(c, cur.key) end
    if pic then
        local ua, ub = m[1] + m[2] * (cx - ww / 2), m[1] + m[2] * (cx + ww / 2)
        local va, vb = m[3] + m[4] * (cy + wh / 2), m[3] + m[4] * (cy - wh / 2)
        c.spr(pic.key, pic.tex, mx, my, mw, mh, WHITE, 1, math.min(ua, ub), math.min(va, vb), math.max(ua, ub), math.max(va, vb))
    else
        c.rect(mx, my, mw, mh, { 0.08, 0.17, 0.11 }, 1)
        for gx = mx, mx + mw, 40 do c.line(gx, my, gx, my + mh, WHITE, 0.05, 1) end
        for gy = my, my + mh, 40 do c.line(mx, gy, mx + mw, gy, WHITE, 0.05, 1) end
    end
    c.clip(mx, my, mw, mh)
    -- The next tee: this hole's before its first throw, or once this hole is done, the next one not played.
    local nxt = (r.throws or 0) == 0 and not r.scores[hole] and hole or nil
    if r.scores[hole] then
        for k = 1, #H do
            local i = (hole + k - 1) % #H + 1
            if not r.scores[i] then nxt = i; break end
        end
    end
    local n0 = c.sprN and c.sprN() or 0
    -- Fairways. Mike, 14:35: the page showed the lines and nothing after them (no you, tees or info). A slanted
    -- line is drawn as up to 61 small squares, so 9 of them came to about 550 pictures in one frame; the guess is
    -- the game stops drawing past some number of them. So the other holes are now dotted (a dot every 14 px).
    for i, hh in ipairs(H) do
        if hh.tee and hh.basket then
            local tx, ty = P(hh.tee)
            local bx, by = P(hh.basket)
            if i == hole and not nxt then c.line(tx, ty, bx, by, ORANGE, 1, 4)
            else
                local n = math.clamp(math.floor(math.sqrt((bx - tx) ^ 2 + (by - ty) ^ 2) / 14), 1, 30)
                local col = i == nxt and GREEN or WHITE
                for k = 0, n do
                    c.dot(tx + (bx - tx) * k / n, ty + (by - ty) * k / n, i == nxt and 2.5 or 1.6, col,
                        i == nxt and 1 or (r.scores[i] and 0.3 or 0.7))
                end
            end
        end
    end
    local nLines = (c.sprN and c.sprN() or 0) - n0
    for i, hh in ipairs(H) do
        local a = r.scores[i] and 0.45 or 1
        if hh.basket then
            local bx, by = P(hh.basket)
            c.dot(bx, by, 9, i == hole and ORANGE or WHITE, a)
            c.dot(bx, by, 7, PANEL, a)
            c.dot(bx, by, 3, WHITE, a)
        end
        if hh.tee then
            local tx, ty = P(hh.tee)
            if i == nxt then c.ring(tx, ty, 19, GREEN, 1, 3) end
            local col = (i == nxt) and GREEN or (i == hole and not nxt and ORANGE or { 0.80, 0.80, 0.80 })
            c.rect(tx - 11, ty - 9, 22, 18, col, a)
            c.font(15, "heavy")
            c.text(tx - c.tw(tostring(i)) / 2, ty - 9, tostring(i), BG)
            if i == nxt then
                c.font(14, "heavy")
                local bw = c.tw("NEXT TEE") + 12
                c.rect(tx - bw / 2, ty - 44, bw, 20, GREEN, 1)
                c.text(tx - bw / 2 + 6, ty - 43, "NEXT TEE", BG)
            end
        end
    end
    if r.disc and (r.throws or 0) > 0 then
        local dx, dy = P(r.disc)
        c.dot(dx, dy, 7, WHITE, 1)
        c.dot(dx, dy, 5.5, { 0.27, 0.59, 1.0 }, 1)
    end
    if me then
        local px, py = P(me)
        px, py = math.clamp(px, mx + 10, mx + mw - 10), math.clamp(py, my + 10, my + mh - 10)
        if r.meH then
            local fx, fy = -math.sin(r.meH), -math.cos(r.meH) -- page down = south
            for k = -3, 3 do
                local s2 = k * 0.09
                c.line(px, py, px + (fx * math.cos(s2) - fy * math.sin(s2)) * 22, py + (fx * math.sin(s2) + fy * math.cos(s2)) * 22,
                    WHITE, 0.55, 3)
            end
        end
        c.dot(px, py, 11, BG, 1)
        c.dot(px, py, 9, WHITE, 1)
        c.dot(px, py, 6.5, ORANGE, 1)
        c.font(14, "heavy")
        local yw = c.tw("YOU") + 10
        local ly = py + 14 > my + mh - 24 and py - 34 or py + 14
        c.rect(px - yw / 2, ly, yw, 20, WHITE, 1)
        c.text(px - yw / 2 + 5, ly + 1, "YOU", BG)
    end
    c.unclip()
    -- compass and 100 ft scale
    local nx, ny = mx + mw - 30, my + 30
    c.dot(nx, ny, 17, BG, 0.7)
    c.line(nx, ny - 13, nx - 6, ny + 3, ORANGE, 1, 3)
    c.line(nx, ny - 13, nx + 6, ny + 3, ORANGE, 1, 3)
    c.font(13, "heavy")
    c.text(nx - c.tw("N") / 2, ny + 1, "N", WHITE)
    local s100 = 100 / FTM * sc
    if s100 < mw - 80 then
        local sy2 = my + mh - 18
        c.line(mx + 16, sy2, mx + 16 + s100, sy2, WHITE, 0.8, 2)
        c.line(mx + 16, sy2 - 5, mx + 16, sy2 + 5, WHITE, 0.8, 2)
        c.line(mx + 16 + s100, sy2 - 5, mx + 16 + s100, sy2 + 5, WHITE, 0.8, 2)
        c.text(mx + 22 + s100, sy2 - 10, "100 FT", WHITE)
    end
    c.outline(mx, my, mw, mh, BORDER, 1, 2)
    -- info panel
    local iy = my + mh + 12
    c.rect(x + 14, iy, w - 28, 96, PANEL, 1)
    c.outline(x + 14, iy, w - 28, 96, nxt and TEAL or ORANGE, 1, 2)
    local done = 0
    for i = 1, #H do if r.scores[i] then done += 1 end end
    c.font(16, "condensed")
    local dn = string.format("%d OF %d DONE", done, #H)
    c.text(x + w - 30 - c.tw(dn), iy + 12, dn, MUTED)
    local hc = H[hole] or {}
    local function far(t)
        if not (me and t) then return "" end
        return string.format("%d FT %s", math.floor(math.sqrt((t.x - me.x) ^ 2 + (t.y - me.y) ^ 2) * FTM + 0.5),
            dirName(t.x - me.x, t.y - me.y))
    end
    if nxt then
        local nh = H[nxt] or {}
        c.font(26, "heavy")
        c.text(x + 30, iy + 10, string.format("NEXT: HOLE %d TEE", nxt), GREEN)
        c.font(22, "heavy")
        c.text(x + 30, iy + 44, far(nh.tee), WHITE)
        c.font(16, "condensed")
        local len = (nh.tee and nh.basket) and string.format("   %d FT TO THE BASKET",
            math.floor(math.sqrt((nh.tee.x - nh.basket.x) ^ 2 + (nh.tee.y - nh.basket.y) ^ 2) * FTM + 0.5)) or ""
        c.text(x + 30, iy + 70, string.format("PAR %d", r.par(nxt)) .. len, MUTED)
    else
        c.font(26, "heavy")
        c.text(x + 30, iy + 10, string.format("HOLE %d   THROW %d", hole, (r.throws or 0) + 1), ORANGE)
        c.font(22, "heavy")
        c.text(x + 30, iy + 44, "BASKET: " .. far(hc.basket), WHITE)
        c.font(16, "condensed")
        c.text(x + 30, iy + 70, "Blue dot: where your disc landed.", MUTED)
    end
    c.font(nil)
    if not M.mapLogged and c.sprN then
        M.mapLogged = true
        vise.log(string.format("Disc golf: phone map: drawn with %d pictures this frame (%d for the fairways); you %s, "
            .. "next tee %s", c.sprN(), nLines, me and string.format("at %.0f, %.0f", me.x, me.y) or "not known",
            nxt and ("hole " .. nxt) or "none (mid hole)"))
    end
end

return M
