-- Shared utilities, vector stroke font, 2D vector transforms, and progression goals
-- Ported from font-util.p8 (tab 2), super-extinction-event.p8 (tab 1), and main.p8 (tab 3)
local M = require("p8_math")
local G = require("p8_gfx")
local Input = require("p8_input")

local Shared = {}

local abs = math.abs
local cos, sin, atan2, sqrt = M.cos, M.sin, M.atan2, M.sqrt
local rnd, add, split = M.rnd, M.add, M.split
local band = M.band

-- Progression goals from main.p8 tab 3
Shared.rexgoals  = { 50, 10, 15, 50 }
Shared.diamgoals = { 50, 10, 15, 50 }

-- =========================================================================
-- Vector stroke font (from font-util.p8 tab 2)
-- =========================================================================
-- local fontdata = "~04286488|&804c88044084|'266a|(8044488c|)2064682c|*004c80088800|+1676p4943|,2042|-2666| |!4c46p4040|\"2a26p6a66|#0484626a88082a22|$62266ap4c40|%008cp2a28p6462|60c00808507|70c8c8640|800808c0c00p0686|9808c0c0785|:4848p4040|;4947p4512|<60266c|=1474p1878|.4040|/008c|000808c0c008c|1404c3a|20c8c87050080|30c8c8000p0686|40c0686p8c80|5008086070c8c|>20662c|?084c8844p4140|@844004084c884436|[60202c6c|\\0c80|]20606c2c|f000c8cp0666|g648480000c8c|h000cp0484p8c80|i0080p404cp0c8c|j0440808c|k000cp8c0680|l80000c|m000c488c80|^264c66|_0080|`2a66|a000c8c80p0484|b0080850500p0c6c66060c|c80000c8c|d000c4c88844000|e80000c8cp0666|v0c0440848c|w0c2044608c|x008cp0c80|y0c468cp4640|z0c8c0080p2666|{60424a6cp2646|}40626a4cp6686|n000c6c8880|o000c8c8000|p000c8c8404|q000c8c8400p4480|r000c8c8606p2680|s008086060c8c|t0c8cp4c40|u0c0240828c|"
-- local fontdata = [[~04286488|}40626a4cp6686|❎008cp0c80|*004c80088800|)2064682c|,2042|+1676p4943|&804c88044084|%008cp2a28p6462|(8044488c|'266a|"2a26p6a66|!4c46p4040|$62266ap4c40|#0484626a88082a22| |:4848p4040|9808c0c0785|<60266c|;4947p4512|60c00808507|5008086070c8c|800808c0c00p0686|70c8c8640|20c8c87050080|1404c3a|40c0686p8c80|30c8c8000p0686|.4040|-2666|000808c0c008c|/008c|>20662c|=1474p1878|@844004084c884436|?084c8844p4140|\0c80|[60202c6c|j0440808c|i0080p404cp0c8c|l80000c|k000cp8c0680|f000c8cp0666|e80000c8cp0666|h000cp0484p8c80|g648480000c8c|b0080860600p0c6c66060c|a000c8c80p0484|d000c4c88844000|c80000c8c|^264c66|]20606c2c|`2a66|_0080|z0c8c0080p2666|y0c468cp4640|{60424a6cp2646|v0c0440848c|u0c0240828c|x008cp0c80|w0c2044608c|r000c8c8606p2680|q000c8c8400p4480|t0c8cp4c40|s008086060c8c|n000c6c8880|m000c488c80|p000c8c8404|o000c8c8000|]]
local fontdata = [[y0c468cp4640|z0c8c0080p2666|w0c2044608c|x008cp0c80|u0c0240828c|v0c0440848c|s008086060c8c|t0c8cp4c40|}40626a4cp6686|~04286488|{60424a6cp2646|i0080p404cp0c8c|j0440808c|g648480000c8c|h000cp0484p8c80|e80000c8cp0666|f000c8cp0666|c80000c8c|d000c4c88844000|q000c8c8400p4480|r000c8c8606p2680|o000c8c8000|p000c8c8404|m000c488c80|n000c6c8880|k000cp8c0680|l80000c|a000c8c80p0484|b0080860600p0c6c66060c|_0080|`2a66|]20606c2c|^264c66|[60202c6c|\0c80|9808c0c0785|:4848p4040|70c8c8640|800808c0c00p0686|5008086070c8c|60c00808507|30c8c8000p0686|40c0686p8c80|?084c8844p4140|@844004084c884436|=1474p1878|>20662c|;4947p4512|<60266c|)2064682c|*004c80088800|'266a|(8044488c|%008cp2a28p6462|&804c88044084|#0484626a88082a22|$62266ap4c40|13080606c3a|20c8c87050080|/008c|000808c0c008c|-2666|.4040|+1676p4943|,2042|❎008cp0c80|!4c46p4040|"2a26p6a66| |]]

Shared.fontdata = fontdata
Shared.wordspacing  = { [1] = 2, [2] = 4, [3] = 7 }
Shared.chartracking = { [1] = 4, [2] = 6, [3] = 13 }
Shared.charwidth    = { [1] = 0.25, [2] = 0.5, [3] = 1 }
Shared.charendpad   = { [1] = 2, [2] = 2, [3] = 6 }

function Shared.font_parser(dstr)
    local f = {}
    for _, s in ipairs(split(dstr, "|", false)) do
        if #s >= 1 then
            f[s:sub(1, 1)] = s:sub(2)
        end
    end
    return f
end

Shared.fonts = Shared.font_parser(fontdata)

function Shared.texttick(texts)
    for _, text in ipairs(texts) do
        G.color(text.clr or 14)
        for _, seg in ipairs(text) do
            G.line()
            for _, pair in ipairs(seg) do
                if pair.t < 1 then
                    pair.t = pair.t + 0.05
                else
                    G.line(pair.x, pair.y)
                end
            end
        end
    end
end

function Shared.vstring(str, xoff, yoff, col, scale, animate)
    scale = scale or 2
    str = tostring(str or "")
    local segs = {}
    segs.clr = col

    local phi = 0
    local fonts = Shared.fonts
    local cw = Shared.charwidth[scale]
    local ws = Shared.wordspacing[scale]
    local ct = Shared.chartracking[scale]

    for i = 1, #str do
        local ch = str:sub(i, i)
        local letter = fonts[ch]
        if letter then
            local seg = {}
            local j = 1
            while j <= #letter do
                local h = letter:sub(j, j)
                if h == "p" then
                    add(segs, seg)
                    seg = {}
                    j = j + 1
                else
                    local h2 = letter:sub(j + 1, j + 1)
                    phi = phi + 0.61803398875
                    add(seg, {
                        x = (tonumber(h, 16) or 0) * cw + xoff,
                        y = 12 - (tonumber(h2, 16) or 0) * cw + yoff,
                        z = 0,
                        t = animate and (phi % 1) or 1,
                    })
                    j = j + 2
                end
            end
            add(segs, seg)
        end

        if ch == " " then
            xoff = xoff + ws
        else
            xoff = xoff + ct
        end
    end

    return segs
end

function Shared.cvstring(str, xoff, yoff, col, scale, animate)
    scale = scale or 2
    str = tostring(str or "")
    local width = 0
    local ws = Shared.wordspacing[scale]
    local ct = Shared.chartracking[scale]
    for i = 1, #str do
        if str:sub(i, i) == " " then
            width = width + ws
        else
            width = width + ct
        end
    end
    width = width - Shared.charendpad[scale]
    xoff = xoff - width / 2
    return Shared.vstring(str, xoff, yoff, col, scale, animate)
end

-- =========================================================================
-- Gameplay & 2D vector transform utilities (from super-extinction-event.p8 tab 1)
-- =========================================================================

function Shared.anykey(p)
    p = p or 1
    return band(Input.btn(), (p == 1) and 0x3f or 0x3f00) ~= 0
end

function Shared.polartocart(e)
    e.x = cos(e.a) * e.m
    e.y = sin(e.a) * e.m
end

function Shared.dist(x1, y1, x2, y2)
    local dx = x1 - x2
    local dy = y1 - y2
    return sqrt(dx * dx + dy * dy)
end

function Shared.distt(a, b)
    return Shared.dist(a.x, a.y, b.x, b.y)
end

function Shared.disto(x, y)
    return Shared.dist(x, y, 0, 0)
end

function Shared.distot(ent)
    return Shared.dist(ent.x, ent.y, 0, 0)
end

function Shared.rndr(low, high)
    return low + rnd(high - low)
end

-- Safe table concat skipping nil arguments (handles optional carried-fish arrays)
function Shared.tconcat(...)
    local result = {}
    local n = select("#", ...)
    for i = 1, n do
        local array = select(i, ...)
        if array then
            for _, v in ipairs(array) do
                add(result, v)
            end
        end
    end
    return result
end

-- Unsigned angle difference on [0, 1) circle
function Shared.uad(a, b)
    local phi = abs(a - b) % 1
    return phi < 0.5 and phi or (1 - phi)
end

-- Signed angle difference on [0, 1) circle
function Shared.sad(a, b)
    local phi = (b - a + 0.5) % 1 - 0.5
    if phi < -0.5 then
        return phi + 1
    else
        return phi
    end
end

function Shared.easeoutexpo(x)
    if x == 1 then
        return 1
    else
        return 1 - 2 ^ (-10 * x)
    end
end

function Shared.easeinexpo(x)
    if x == 0 then
        return 0
    else
        return 2 ^ (10 * x - 10)
    end
end

function Shared.easeoutcubic(x)
    return 1 - (1 - x) ^ 3
end

function Shared.easeinoutcubic(x)
    return x < 0.5 and (4 * x * x * x) or (1 - ((-2 * x + 2) ^ 3) / 2)
end

function Shared.cprint(str, x, y, col)
    str = tostring(str or ""):lower()
    if #str == 0 then return end
    -- Scale 1 vector glyphs span [yoff + 9, yoff + 12]; y - 8 centers them vertically on y + 2.5
    local segs = Shared.cvstring(str, x, y - 8, col, 1, false)
    G.color(segs.clr or 14)
    for _, seg in ipairs(segs) do
        G.line()
        for _, pair in ipairs(seg) do
            G.line(pair.x, pair.y)
        end
    end
end

function Shared.contains(xs, x)
    for _, thing in ipairs(xs) do
        if thing == x then
            return true
        end
    end
    return false
end

function Shared.p2ls(pts)
    local lx = {}
    for i = 1, #pts - 2, 2 do
        add(lx, { pts[i], pts[i + 1], pts[i + 2], pts[i + 3] })
    end
    return lx
end

function Shared.translate(ps, x, y)
    local os = {}
    for i = 1, #ps, 2 do
        add(os, ps[i] - x)
        add(os, ps[i + 1] - y)
    end
    return os
end

function Shared.jiggle(ps, a)
    local os = {}
    for _, p in ipairs(ps) do
        add(os, p + Shared.rndr(-a, a))
    end
    return os
end

function Shared.rotate(ps, a)
    local os = {}
    for i = 1, #ps, 2 do
        local x = ps[i]
        local y = ps[i + 1]
        local ang = atan2(x, y)
        local mag = Shared.disto(x, y)
        add(os, cos(ang + a) * mag)
        add(os, sin(ang + a) * mag)
    end
    return os
end

function Shared.scale(ps, sx, sy)
    local os = {}
    sx = sx or 1
    sy = sy or 1
    for i = 1, #ps, 2 do
        add(os, ps[i] * sx)
        add(os, ps[i + 1] * sy)
    end
    return os
end

function Shared.grote(e)
    local p = e.parent
    local myrote = e.r or 0
    if p then
        return (p.r or 0) + myrote
    end
    return myrote
end

function Shared.gposr(e)
    local obj = e
    local x, y, r = e.x, e.y, e.r or 0
    while obj.parent do
        local pd = obj.parent.d or 1
        local pr = obj.parent.r or 0
        local a = atan2(x * pd, y) + pr
        local d = Shared.disto(x * pd, y)
        x = obj.parent.x + cos(a) * d
        y = obj.parent.y + sin(a) * d
        r = pr + (obj.r or 0)
        obj = obj.parent
    end
    return x, y, r
end

function Shared.gpos(e)
    local x, y = Shared.gposr(e)
    return x, y
end

function Shared.global2local(g, l)
    local lx, ly = Shared.gpos(l)
    local d = Shared.distt(l, g)
    local a = atan2(g.x - lx, g.y - ly)
    local rote = a - Shared.grote(l)
    return cos(rote) * d, sin(rote) * d
end

function Shared.addchild(parent, child)
    local lx, ly = Shared.global2local(child, parent)
    child.x, child.y = lx, ly
    child.r = Shared.grote(child) - (parent.r or 0)
    child.parent = parent
end

function Shared.renderpoly(ps, c)
    G.color(c or 7)
    if not ps or #ps < 4 then return end
    G.line(ps[1], ps[2], ps[3], ps[4])
    for i = 5, #ps, 2 do
        G.line(ps[i], ps[i + 1])
    end
    G.line(ps[1], ps[2])
end

function Shared.pushtransforms(e)
    local es = e.scale or 1
    local frame = e.frames[e.fr]
    local scaled = Shared.scale(frame, (e.d or 1) * es, 1 * es)
    local x, y, r = Shared.gposr(e)
    local rotated = Shared.rotate(scaled, r)
    return Shared.translate(rotated, -x, -y)
end

function Shared.render_ent(e)
    if e.enabled == false then return end
    Shared.renderpoly(Shared.pushtransforms(e), e.c)
end

function Shared.ent2lineparts(e)
    local epoints = Shared.p2ls(Shared.pushtransforms(e))
    local eparts = {}
    for _, part in ipairs(epoints) do
        part.x, part.y = (part[3] + part[1]) / 2, (part[4] + part[2]) / 2
        part.c = e.c or 8
        part.t = 30
        part.a = atan2(part.x - part[1], part.y - part[2])
        part.d = Shared.dist(part[1], part[2], part[3], part[4]) / 2
        part.f = 1
        part.dx, part.dy = 0, 0
        part.type = "line"
        add(eparts, part)
    end
    return eparts
end

return Shared
