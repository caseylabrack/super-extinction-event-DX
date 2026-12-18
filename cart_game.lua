-- Cart: super-extinction-event.p8 (Main Gameplay Cart)
local M = require("p8_math")
local G = require("p8_gfx")
local Audio = require("p8_audio")
local Input = require("p8_input")
local Save = require("p8_save")
local Sh = require("shared")

local Cart = {}

local abs, flr, ceil, mid, sgn, min, max = M.abs, M.flr, M.ceil, M.mid, M.sgn, M.min, M.max
local cos, sin, atan2 = M.cos, M.sin, M.atan2
local rnd, add, del, deli, all, split, tonum = M.rnd, M.add, M.del, M.deli, M.all, M.split, M.tonum

local cls, camera, color, line, rect, polyfill, circ, circfill, pset, pal, spr, sspr =
    G.cls, G.camera, G.color, G.line, G.rect, G.polyfill, G.circ, G.circfill, G.pset, G.pal, G.spr, G.sspr
local sfx, music, astat = Audio.sfx, Audio.music, Audio.stat
local btn, btnp = Input.btn, Input.btnp
local cartdata, dget, dset = Save.cartdata, Save.dget, Save.dset

local LEFT, RIGHT, BTN_X = 0, 1, 5

local cvstring, texttick = Sh.cvstring, Sh.texttick
local anykey, polartocart, distt, disto, distot, rndr, tconcat =
    Sh.anykey, Sh.polartocart, Sh.distt, Sh.disto, Sh.distot, Sh.rndr, Sh.tconcat
local sad, easeinexpo, easeinoutcubic, cprint = Sh.sad, Sh.easeinexpo, Sh.easeinoutcubic, Sh.cprint
local translate, rotate, gpos, gposr, addchild, renderpoly, render_ent, ent2lineparts =
    Sh.translate, Sh.rotate, Sh.gpos, Sh.gposr, Sh.addchild, Sh.renderpoly, Sh.render_ent, Sh.ent2lineparts
local rexgoals, diamgoals = Sh.rexgoals, Sh.diamgoals

local EXT_PAL = split("7,130,14,132,133,134,135,136,137,138,139,140,141,142,143,0")

local DIAMOND_ROID_PACE_FRAMES = 300

local CFG = {
    BRONTO = 1, RAPTOR = 2, SPINO = 3, MAMMAL = 4,
    NORMAL = 0, REXMODE = 1, DIAMONDMODE = 2,
    DIAMOND_ROID_PACE_FRAMES = DIAMOND_ROID_PACE_FRAMES,
}
local BRONTO, RAPTOR, SPINO, MAMMAL, NORMAL, REXMODE, DIAMONDMODE =
    CFG.BRONTO, CFG.RAPTOR, CFG.SPINO, CFG.MAMMAL, CFG.NORMAL, CFG.REXMODE, CFG.DIAMONDMODE
local DEFAULT_CHALLENGE = BRONTO
local DEFAULT_MODE = NORMAL

-- Vector sprite coordinate tables
local bronto_idle = split("-4.32,-4.1,-8.39,-3.08,-2.28,-10.2,1.79,-10.2,3.82,-20.38,7.89,-20.38,7.89,-17.32,5.86,-17.32,4.84,-9.18,4.33,-1.04,2.81,-1.3,1.79,-4.1,-1.26,-4.1,-1.77,-1.04,-3.3,-0.79")
local bronto_run1 = split("-4.34,-3.73,-8.62,-3.73,-2.2,-10.15,2.08,-10.15,6.36,-16.57,10.64,-16.57,10.64,-13.36,8.5,-13.36,5.29,-9.08,7.97,-1.59,6.36,-0.79,2.08,-3.73,-1.13,-3.73,-3.8,-0.52,-5.41,-0.25")
local bronto_run2 = split("-4.38,-3.69,-8.7,-3.69,-2.22,-10.18,2.1,-10.18,6.43,-16.66,10.75,-16.66,10.75,-13.42,8.59,-13.42,5.35,-9.1,3.72,-0.45,1.02,-0.72,2.1,-3.69,-1.14,-3.69,-0.6,-0.45,-3.3,-0.18")

local spino_idle         = split("10.26,-12.41,1.23,-12.29,-1.24,-11.86,-1.69,-6.53,-5.01,-10.97,-7.97,-11,-8.3,-8.11,-10.77,-7.95,-8.95,-3.92,-13.93,1.9,-8.41,-1.98,-6.07,-0.01,-5.59,-3,-2.01,-3.29,1.16,-0.31,1.51,-3.63,0.94,-6.67,1.17,-9.41,11.41,-11.1")
local spino_catch        = split("-0.531,-19.007,-2.241,-10.545,-1.676,-6.532,-4.993,-10.968,-7.962,-11.001,-8.287,-8.114,-10.754,-7.949,-9.153,-3.923,-13.918,1.899,-8.397,-1.984,-6.059,-0.01,-5.576,-3.005,-1.994,-3.29,1.169,-0.311,1.519,-3.628,0.95,-6.674,2.422,-9.406,3.767,-18.827,0.344,-11.447")
local spino_walkin_down  = split("10.259,-12.415,1.229,-12.293,-1.238,-11.862,-1.689,-6.532,-5.006,-10.968,-7.975,-11.001,-8.3,-8.114,-10.767,-7.949,-8.947,-3.923,-13.931,1.899,-8.41,-1.984,-4.218,-0.242,-5.589,-3.005,-2.006,-3.29,-2.009,-0.465,1.507,-3.628,0.937,-6.674,1.174,-9.406,11.411,-11.102")
local spino_walkin_up    = split("-0.53,-19.01,-2.24,-10.54,-1.68,-6.53,-4.99,-10.97,-7.96,-11,-8.29,-8.11,-10.75,-7.95,-9.15,-3.92,-13.92,1.9,-8.4,-1.98,-4.21,-0.24,-5.58,-3.01,-1.99,-3.29,-2,-0.47,1.52,-3.63,0.95,-6.67,2.42,-9.41,3.77,-18.83,0.34,-11.45")
local spino_walkout_down = split("10.26,-12.42,1.23,-12.29,-1.24,-11.86,-1.69,-6.53,-5.01,-10.97,-7.97,-11,-8.3,-8.11,-10.77,-7.95,-8.95,-3.92,-13.93,1.9,-8.41,-1.98,-7.77,0.3,-5.59,-3.01,-2.01,-3.29,3.09,-0.39,1.51,-3.63,0.94,-6.67,1.17,-9.41,11.41,-11.1")
local spino_walkout_up   = split("-0.53,-19.01,-2.24,-10.54,-1.68,-6.53,-4.99,-10.97,-7.96,-11,-8.29,-8.11,-10.75,-7.95,-9.15,-3.92,-13.92,1.9,-8.4,-1.98,-7.76,0.3,-5.58,-3.01,-1.99,-3.29,3.1,-0.39,1.52,-3.63,0.95,-6.67,2.42,-9.41,3.77,-18.83,0.34,-11.45")

local fish_idle    = split("2.97,0.36,0.31,-1.97,-2.49,-0.15,-4.46,-1.42,-3.64,2.15,-2.31,0.94,0.08,2.29")
local shark_fin    = split("-3.3,-28.9,1.2,-33.5,5.5,-35.4,5.9,-34,5.4,-31.8,5.6,-29.5,7.1,-27.3,-3.3,-27.5")
local shark_attack = split("22.2,-15.4,15.5,-16.4,-2.4,-27,-4.9,-27.5,-1.3,-28.7,0.1,-33.5,-3.7,-32.9,-4.1,-35.8,-6.8,-35,-7.8,-38.1,-6,-45.5,-2.3,-41,4.8,-35.2,10.1,-37.1,15.4,-37.5,12.9,-32.9,12.8,-28")

local ovi_idle = split("6.51,-10.95,7.8,-10.5,8.36,-13.14,5.16,-12.97,3.82,-9.27,-5.49,-13.08,-12.33,-12.07,-5.88,-11.51,-3.42,-7.7,-5.83,-6.18,-8.01,-1.19,-5.27,-0.46,-4.99,-1.7,-6.22,-2.2,-4.65,-4.61,-0.39,-6.07,-1.34,-4,1.35,-0.3,3.03,-0.63,0.4,-4.16,3.93,-6.8,5.11,-4.33,4.77,-2.37,6.28,-3.44,8.41,-3.1,7.69,-5.4,5.61,-6.69")
local ovi_run1 = split("7.197,-8.871,9.272,-8.703,9.833,-11.338,6.636,-11.17,3.103,-9.432,-13.047,-12.235,-4.131,-7.861,-5.981,-5.618,-8.729,-1.356,-7.103,-0.571,-4.972,-3.712,-0.598,-5.001,0.636,-3.319,4.617,-1.469,6.3,-1.805,2.542,-4.609,3.944,-6.067,7.085,-5.618,8.206,-6.628,5.627,-7.525")
local ovi_run2 = split("7.309,-8.888,9.384,-8.72,9.945,-11.355,6.748,-11.187,3.215,-9.449,-12.935,-12.253,-4.019,-7.879,-1.818,-4.71,-2.617,-3.112,-2.449,-1.57,-1.159,-1.43,-0.177,-3.589,1.617,-1.766,2.598,-1.85,1.421,-4.991,4.141,-6.533,7.197,-5.635,8.318,-6.645,5.739,-7.542")

local mams_idle = split("-1.2,-0.7,-1.5,-2.5,-0.7,-5.3,-1.1,-7.1,2.6,-7.9,1.3,-5,2.6,-3.1,1.1,-3,1.8,-0.7,-0.4,0.2,-3,0.7")
local mams_run1 = split("-3.3,-3.4,-1.8,-4.4,1.1,-4.7,2.6,-5.8,4.8,-2.8,1.7,-2.7,0.4,-0.9,-0.2,-2.2,-1.1,-0.8,-2.7,-2.3,-6.4,-2.4")
local mams_run2 = split("-3.3,-3.4,-1.8,-4.4,1.1,-4.7,2.6,-5.8,4.8,-2.8,1.7,-2.7,2.4,-0.8,-0.2,-2.2,-2.8,-0.6,-2.7,-2.3,-6.4,-2.4")

local grub1 = split("-3,0,-3,-2,0,-4,3,-2,3,0,0,-2")
local grub2 = split("-3,0,-3,-2,0,-2,3,-2,3,0,0,0")

local earthconts = split("-2.3,-22.75,-3.06,-20.37,-2.26,-20.17,0.72,-20.33,0.33,-21.7,3.23,-21.5,6.95,-19.3,4.9,-17.93,3.36,-12.59,2.03,-10.94,0.41,-9.76,-1.83,-9.37,-3.79,-8.26,-2.69,-5.77,-0.62,-4.86,3.07,-0.01,11.13,-0.7,21.76,5.83,18.57,14.49,5.58,26.4,4.94,26.52,4.47,25.11,7.72,15.24,7.16,12.86,3.94,8.1,1.47,2.56,-4.44,-2.21,-8.94,-4.73,-14.4,-12.8,-14.56,-14.2,-13.54,-17,-13.51,-20.38,-14.03,-20.94,-14.76,-21.27,-16.85,-20.8,-14.58,-22.98,-11.51,-23.99,-10.41,-23.44,-3,-23.4,-2.3,-22.75")

local trexidle = split("4.51,-13.52,0.51,-8.52,0.51,-4.52,-1.49,-3.52,-3.49,-1.52,-5.95,-1.58,-8.65,0.07,-2.49,1.48,-3.12,4.48,-1.66,4.48,1.02,2.3,1.67,4.48,4.51,4.48,3.48,0.05,4.51,-1.52,7.51,-3.52,3.51,-3.52,4.51,-8.52,6.25,-6.14,7.51,-8.52,11.51,-7.52,11.51,-11.52,4.51,-13.52")
local trexrun1 = split("5.51,-11.52,1.51,-6.52,0.51,-4.52,-1.49,-3.52,-3.49,-1.52,-5.95,-1.58,-9.49,-1.52,-2.49,1.48,-5.12,4.48,-3.66,4.48,1.02,2.3,4.67,4.48,7.51,4.48,3.48,0.05,4.51,-0.52,9.51,-1.52,3.51,-3.52,5.51,-6.52,7.25,-4.14,8.51,-6.52,12.51,-5.52,12.51,-9.52,5.51,-11.52")
local trexrun2 = split("5.51,-11.52,1.51,-6.52,0.51,-4.52,-1.49,-3.52,-3.49,-1.52,-5.95,-1.58,-9.49,-1.52,-2.49,1.48,-1.12,4.48,0.34,4.48,1.02,2.3,-0.33,4.48,2.51,4.48,3.48,0.05,4.51,-0.52,9.51,-1.52,3.51,-3.52,5.51,-6.52,7.25,-4.14,8.51,-6.52,12.51,-5.52,12.51,-9.52,5.51,-11.52")

local treepts    = split("3.62,-8.69,3.04,-10.49,12.04,-11.49,10.04,-15.49,3.04,-16.49,2.04,-14.49,0.56,-18.11,-1.87,-19.29,-9.1,-16.13,-9.48,-13.86,-7.96,-11.49,-5.96,-13.49,0.04,-11.49,-1.66,-9.52,-2.83,-5.74,-3.07,0.17,-0.96,5.51,4.04,4.4,2.78,-0.14,2.92,-5.38,3.62,-8.69")
local roidspr1   = split("-0.42,3.68,2.88,3.27,3.37,0.02,2.73,-2.77,-0.02,-2.77,-2.98,-3.36,-2.4,-0.33,-1.99,1.4,-0.42,3.68")
local roidspr2   = split("0.82,-3.25,-2.2,-2.21,-3.42,0.8,-1.36,2.98,0.82,4.09,2.99,2.97,3.6,0.8,2.66,-1.04,0.82,-3.25")
local impactpts  = translate(split("9.2,.81,12.47,4.96,17.7,5.71,15.74,10.62,17.7,15.53,12.47,16.29,9.2,20.44,5.93,16.29,.7,15.53,2.66,10.62,.7,5.71,5.93,4.96,9.2,.81"), 8, 10)
local volcanopts = split("0.51,-5.58,3.95,-7.66,4.34,-4.68,5.81,-0.56,8.39,5.51,-6.37,5.51,-4.72,0.53,-4.49,-3.49,-3,-2.73,-2.58,-6.88,0.51,-5.58")
local bigonepts  = split("18.92,8.7,20.12,3.75,20.72,-1.4,18.32,-6.02,16.48,-10.76,13.25,-14.89,8.92,-18.11,3.65,-19.48,-1.56,-17.79,-6.97,-17.98,-10.78,-14.16,-14.98,-11.13,-18.29,-6.89,-18.43,-1.49,-19.49,2.59,-18.3,8.97,-15.9,13.87,-11.33,16.87,-6.82,19.43,-1.91,21.44,3.23,19.79,8.03,18.66,12.79,16.82,16.76,13.44,18.92,8.7")
local pteropts1  = split("-9.49,2.5,-1.18,-2.28,-0.49,-8.5,3.91,-0.48,5.51,-1.5,4.51,-4.5,7.51,-3.5,9.51,-1.5,12.51,0.5,7.51,0.5,5.9,1.66,3.51,1.5,0.41,3.03,-1.62,0.75,-2.49,1.5,-4.53,1.14,-9.49,2.5")
local pteropts2  = split("-10.49,1.5,-2.18,-3.28,2.91,-1.48,4.51,-2.5,3.51,-5.5,6.51,-4.5,8.51,-2.5,11.51,-0.5,6.51,-0.5,4.9,0.66,2.51,0.5,6.51,3.5,4.51,3.5,1.02,8.36,-1.44,3.97,-0.59,2.03,-2.62,-0.25,-3.49,0.5,-5.53,0.14,-10.49,1.5")
local eggpts     = split("1.51,2.5,2.51,1.5,2.51,-1.5,0.51,-3.5,-1.49,-1.5,-1.49,1.5,-0.49,2.5,1.51,2.5")
local crownpts   = split("-4,-4,-2,-2,0,-4,2,-2,4,-4,4,2,-4,2,-4,-4")
local tiarapts   = split("-1.2,-2.6,-2,-1.8,-0.5,0,-1.1,0,-3.8,-0.4,-3,-1.4,-3.5,-1.9,-5,-1.9,-5.5,-1.4,-4.1,1.6,4,1.6,5.5,-1.4,5,-1.9,3.5,-1.9,3,-1.4,3.8,-0.4,1.1,0,0.5,0,2,-1.8,1.2,-2.6")
local diampts    = split("-3,-5,-5,-3,0,2,5,-3,3,-5")

local earth_poly = {}
for i = 0, 15 do
    local a = i / 16
    add(earth_poly, cos(a) * 29)
    add(earth_poly, sin(a) * 29)
end

local S = {}
local host = nil

local function new_ent()
    return {
        x = 0, y = 0, r = 0, a = 0, da = 0, d = 1, fr = 1, enabled = true,
        dx = 0, dy = 0, dr = 0,
    }
end

local function song_pitch(delta)
    for i = 0, 8 do
        Audio.shiftSfxPitch(i, delta)
    end
end

local function musicreset()
    Audio.resetBank()
end

-- Spawners
local function spawngrubs()
    local grub = new_ent()
    grub.frames = { grub1, grub2 }
    grub.state = "rising"
    grub.m = 26
    grub.t = 0
    grub.c = 7
    grub.hpm = 40
    grub.hp = grub.hpm
    add(S.gbs, grub)
    addchild(S.e, grub)
end

local function spawntree()
    local a = rnd()
    local t = {
        x = cos(a) * 30, y = sin(a) * 30,
        r = a + 0.75, d = 1, c = 10, enabled = true,
        ec = 0, fr = 1, frames = { treepts },
    }
    addchild(S.e, t)
    add(S.trees, t)
end

local function spawnfish()
    local f = {
        x = 0, y = 0, c = 3,
        s = 0.0075, m = 30, dm = 0, da = 0,
        enabled = true, d = 1, scale = 0.1,
        t = 0, state = "swim",
        ph = 0, cable = false,
        fr = 1, frames = { fish_idle },
    }
    local a = rnd()
    f.x = cos(a) * 24
    f.y = sin(a) * 24
    f.r = a + 0.5
    f.d = (rnd() > 0.5) and -1 or 1
    add(S.fs, f)
end

local function spawntrex()
    local t = new_ent()
    t.frames = { trexidle, trexrun1, trexrun2 }
    t.c = 14
    t.s = 0.005
    t.m = 34
    t.a = 0.75
    t.x = 0
    t.y = 34
    t.r = 0.5
    addchild(S.e, t)
    add(S.trexs, t)
end

local function spawnvolcano()
    local v = {}
    local a = rnd()
    v.x, v.y = cos(a) * 32, sin(a) * 32
    v.r = a + 0.75
    v.c = 6
    v.parent = S.e
    v.fr = 1
    v.enabled = true
    v.frames = { volcanopts }
    add(S.vs, v)
end

local function spawnptero()
    local p = {}
    local a = rnd()
    p.x, p.y = cos(a) * 55, sin(a) * 55
    p.enabled = true
    p.r = a + 0.75
    p.state = "fly"
    p.t = 0
    p.f_t = rndr(60, 180)
    p.sa = a
    p.ea = a + rndr(0.5, 1.5)
    p.c = 7
    p.fr = 1
    p.frames = { pteropts1, pteropts2 }
    p.d = -1
    p.tpct = 0
    add(S.ebirds, p)
end

local function doparticles()
    for part in all(S.parts) do
        part.t = part.t - 1
        if part.t < 0 then
            del(S.parts, part)
        end
        if part.type == "line" then
            part.a = part.a + (part.dr or 0)
        end
        if part.g then
            local a = atan2(part.x, part.y)
            part.dx = part.dx + cos(a + 0.5) * part.g
            part.dy = part.dy + sin(a + 0.5) * part.g
        end
        part.x = part.x + part.dx
        part.y = part.y + part.dy
        part.dx = part.dx * (part.f or 1)
        part.dy = part.dy * (part.f or 1)
    end
end

local function drop_fish(pa, diff)
    local p = S.ps[1]
    if not p or not p.cf or not p.jaw then return end
    pa = pa or atan2(gpos(p))
    diff = diff or 1
    for fish in all(p.cf) do
        local f = new_ent()
        f.x, f.y = gpos(p.jaw)
        f.dx = cos(pa + 0.5) * 5
        f.dy = sin(pa + 0.5) * 5
        f.t = 0
        f.from = "spino"
        f.state = "jump"
        f.dm = 1.5 + rnd()
        f.dr = rnd() * 0.1 - 0.05
        f.da = rnd(0.0025) * sgn(diff)
        f.m = distot(p)
        f.frames = { fish_idle }
        f.c = 3
        add(S.fs, f)
        del(p.cf, fish)
        add(S.scores, -1)
    end
end

local function playerdied(id)
    if S.chal == BRONTO then S.streak = 0 end
    if S.chal == MAMMAL then S.pstreaks[id] = 0 end
    local p = S.ps[id]
    p.enabled = false
    p.dm, p.m, p.gr = 0, 37, true
    local px, py = gpos(p)
    local dinoparts = ent2lineparts(p)
    for dp in all(dinoparts) do
        dp.dx = (px - p.lpx) * rnd() / 2
        dp.dy = (py - p.lpy) * rnd() / 2
        dp.t = 40 + rndr(-20, 20)
        dp.dr = 0.0025
        add(S.parts, dp)
    end

    local cr = S.crs[id]
    if cr.enabled then
        cr.enabled = false
        local crparts = ent2lineparts(cr)
        for cp in all(crparts) do
            cp.dx = (px - p.lpx) * rnd() / 2
            cp.dy = (py - p.lpy) * rnd() / 2
            cp.t = 40 + rndr(-20, 20)
            cp.dr = 0.0025
            add(S.parts, cp)
        end
    end

    if S.mode == DIAMONDMODE and S.suddendeath then
        if not S.ending then
            S.ending = true
            S.pcur = 0
            S.ptarget = 0
            musicreset()
            music(17)
            for pdead in all(S.pdeads) do
                pdead.enabled = false
                pdead.t = 0
            end
        end
    else
        S.pdeads[id].enabled = true
        S.ptarget = -24
    end
end

local function reinit()
    S.t = 0
    S.g_t = 0
    S.bo_t = 999
    S.e_t = 0
    S.score = 0
    S.rscore = 0
    S.nscore = 0
    S.streak = 0
    S.pstreaks = { 0, 0 }
    S.pscores = { {}, {} }
    S.ptotals = { 0, 0 }
    S.prscores = { 0, 0 }
    S.m_queue = {}
    S.mvp_shown = false
    S.shake = 0
    S.gameover = false
    S.suddendeath = false
    S.sd_t = 0
    S.ending = false
    S.lethalroids = false
    S.pcur = 0
    S.ptarget = 0

    musicreset()

    S.trexs = {}
    S.trees = {}
    S.sks = {}
    S.vs = {}
    S.ss = {}
    S.rs = {}
    S.last_roid_angles = {}
    S.gbs = {}
    S.fs = {}
    S.fs_t = 0
    S.parts = {}
    S.bo = {
        x = cos(0.375) * 78, y = sin(0.375) * 78, r = 0, c = 6, enabled = true,
        fr = 1, frames = { bigonepts },
    }
    S.eggs = {}
    S.ebirds = {}
    S.scores = {}
    S.gtxt = {}
    add(S.gtxt, cvstring("final score:", 0, -32, 6, 1, false))
    add(S.gtxt, cvstring("10", 20, -32, 6, 1, false))

    S.e = {
        x = 0, y = 0, a = 0, r = 0, s = 0.01, d = 1, c = 130,
        enabled = true, fr = 1, frames = { earthconts },
    }

    S.ps = {}
    for i = 1, 2 do
        add(S.ps, {
            x = 64, y = 29, r = 0, state = "idle", enabled = true, dx = 0, dy = 0,
            a = 0.25, da = 0, m = 30, dm = 0,
            tm = 30, gr = true,
            s = 0.004, d = 1, c = (i == 1 and 15 or 7),
            lpx = 0, lpy = 0,
            rcr = 8,
            fr = 1, frames = { bronto_idle, bronto_run1, bronto_run2 },
            id = i,
        })
    end

    S.pdeads = {}
    for i = 1, 2 do
        add(S.pdeads, {
            x = 0, y = S.ps[i].tm * (i == 1 and -1 or 1),
            -- r = (i == 1 and 0 or 0.5), c = S.ps[i].c,
            r = (i == 1 and 0 or 0.5), c = S.ps[i].c,
            t = 0, enabled = false, fr = 1, frames = {},
        })
    end

    S.ps[1].x, S.ps[1].y = 0, -30
    S.ps[2].x, S.ps[2].y = 0, 30
    S.ps[1].parent = S.e
    S.ps[2].parent = S.e
    S.ps[2].enabled = false

    S.crs = {}
    for i = 1, 2 do
        local crown = {
            x = 0, y = 0, r = 0, enabled = false,
            fr = 1, frames = { crownpts, tiarapts }, c = 7,
        }
        addchild(S.ps[i], crown)
        crown.y = -24
        crown.x = 6
        add(S.crs, crown)
    end

    local params = split(host.stat6())
    S.chal = tonum(params[1]) or DEFAULT_CHALLENGE
    S.mode = tonum(params[2]) or DEFAULT_MODE
    S.oldhs = dget(S.chal + S.mode * 10)

    if S.mode == REXMODE or S.mode == DIAMONDMODE then
        S.crs[1].enabled = true
        S.crs[2].enabled = true
        S.lethalroids = true
        if S.mode == DIAMONDMODE then
            S.crs[1].fr = 2
            S.crs[1].c = 1
            S.crs[2].fr = 2
            S.crs[2].c = 1
        end
    end

    if S.chal == BRONTO then
        spawntrex()
        spawntree()
    end

    if S.chal == RAPTOR then
        local p = S.ps[1]
        p.frames = { ovi_idle, ovi_run1, ovi_run2 }
        p.rcr = 4
        S.crs[1].y = -17
        spawnvolcano()
        spawnptero()
    end

    if S.chal == SPINO then
        local p = S.ps[1]
        p.frames = { spino_idle, spino_catch, spino_walkin_down, spino_walkin_up, spino_walkout_down, spino_walkout_up }
        p.dino = "spino"
        p.cf = {}
        p.jaw = new_ent()
        addchild(p, p.jaw)
        p.jaw.x, p.jaw.y = 0, -12
        S.crs[1].x, S.crs[1].y = 0, 0
        addchild(p.jaw, S.crs[1])
        S.crs[1].x, S.crs[1].y = 1, -4
    end

    if S.chal == MAMMAL then
        S.ps[1].frames = { mams_idle, mams_run1, mams_run2 }
        S.ps[2].frames = { mams_idle, mams_run1, mams_run2 }
        S.ps[1].c, S.ps[2].c = 3, 10
        S.pdeads[1].c, S.pdeads[2].c = 3, 10
        S.ps[1].rcr, S.ps[2].rcr = 4, 4
        S.ps[2].enabled = true
        local a1, a2 = 0.25 + 1 / 12, 0.25 - 1 / 12
        S.ps[1].x, S.ps[1].y = cos(a1) * S.ps[1].tm, sin(a1) * S.ps[1].tm
        S.ps[1].r, S.ps[1].d = a1 + 0.75, 1
        S.ps[2].x, S.ps[2].y = cos(a2) * S.ps[2].tm, sin(a2) * S.ps[2].tm
        S.ps[2].r, S.ps[2].d = a2 + 0.75, -1
        S.pdeads[1].x, S.pdeads[1].y, S.pdeads[1].r, S.pdeads[1].d = S.ps[1].x, S.ps[1].y, S.ps[1].r, S.ps[1].d
        S.pdeads[2].x, S.pdeads[2].y, S.pdeads[2].r, S.pdeads[2].d = S.ps[2].x, S.ps[2].y, S.ps[2].r, S.ps[2].d
        S.crs[1].y = -12
        S.crs[1].x = 0
        S.crs[2].y = -12
        S.crs[2].x = 0
        spawntrex()
        spawngrubs()
    end

    S.pdeads[1].frames[1] = S.ps[1].frames[1]
    S.pdeads[2].frames[1] = S.ps[2].frames[1]

    S.stars = {}
    local phi2 = 1.324717957244746;
    local a1 = 1 / phi2;
    local a2 = 1 / (phi2 * phi2)
    local z = rnd()
    for i=0,25 do
        add(S.stars, {x = ((.5 + z + i * a1) % 1) * 128, y = ((.5 + z + i * a2) % 1) * 128, a = rnd() / 10, dr = rnd() > .5 and -1 or 1, t = flr(rnd() * -360)})
    end

    sfx(34)
    -- music(0)
end

-- =========================================================================
-- Cart lifecycle hooks
-- =========================================================================

function Cart.init(host_api)
    host = host_api
    S = {}
    S.oldscores = {}

    cartdata("save")
    host.menuitem(1, "back to menu", function()
        host.load("main", "menu")
    end)

    pal(EXT_PAL, 1)
    reinit()
end

function Cart.update()

    S.t = S.t + 1

    for s in all(S.stars) do
        s.t = s.t + 1
        local d = 0
        if s.t > 0 then
            if s.t >= 10 then
                s.t = -360 + flr(rnd()*20)
            else
                d = (s.t / 10) * 1.25
                s.a = (s.a + .05 * s.dr) % 1
            end     
        end
        s.x0 = s.x - cos(s.a) * d
        s.y0 = s.y - sin(s.a) * d
        s.x1 = s.x + cos(s.a) * d
        s.y1 = s.y + sin(s.a) * d
    end

    if S.t < 30 then return end

    if S.t == 30 then music(0) end

    -- Dynamic pitch shift
    if S.pcur ~= S.ptarget then
        S.pcur = S.pcur + sgn(S.ptarget - S.pcur)
        musicreset()
        if S.pcur ~= 0 then
            song_pitch(S.pcur)
        end
    end

    local note = astat(50)
    local patt = astat(54)
    local bo_prog = 0
    if S.mode == CFG.DIAMONDMODE then
        if S.ending then
            bo_prog = 1
            if patt == 17 and note >= 0 then
                S.g_t = note / 16
                S.bo_t = -note
            elseif S.t > 10 then
                S.g_t = 1
                S.bo_t = -16
            end
        elseif S.suddendeath then
            bo_prog = 1
            S.g_t = 0
            S.bo_t = 999
        else
            S.g_t = 0
            S.bo_t = 999
            if patt >= 14 or (patt < 0 and S.t > 10) then
                S.suddendeath = true
                bo_prog = 1
                Audio.music(15)
            elseif patt >= 0 and note >= 0 then
                bo_prog = (patt * 32 + note) / (14 * 32)
            end
        end
    else
        if patt >= 0 and note >= 0 then
            S.g_t = (patt * 32 + note) / (15 * 32 - 16)
            S.bo_t = (14 * 32) - (patt * 32 + note)
        elseif S.t > 10 then
            S.g_t = 1
            S.bo_t = -16
        end
        bo_prog = S.g_t
    end

    if S.suddendeath then
        S.sd_t = S.sd_t + 1
        if not S.gameover then
            S.bo.enabled = S.ending or ((S.sd_t - 1) % 10 < 5)
        end
    end
    S.e.x, S.e.y = 0, 0

    -- Big One asteroid approach
    local pct = 1 - mid(0, bo_prog, 1)
    local startdist = 78
    local d = startdist * pct
    S.bo.x = cos(0.375) * d
    S.bo.y = sin(0.375) * d

    -- Big one shaking on approach
    if S.bo_t < 0 then
        local spct = abs(S.bo_t) / 16
        spct = spct * spct * spct
        local mx = 12 * spct
        local a = rnd()
        S.bo.x = S.bo.x + cos(a) * mx
        S.bo.y = S.bo.y + sin(a) * mx
    end

    -- Game Over trigger when Big One impacts
    if S.g_t >= 1 and not S.gameover then
        S.gameover = true
        S.e_t = 0

        S.score = 0
        S.rscore = 0
        S.nscore = #S.scores
        if S.chal == CFG.MAMMAL then
            S.ptotals = { 0, 0 }
            S.prscores = { 0, 0 }
            S.m_queue = {}
            S.mvp_shown = false
            for pid = 1, 2 do
                for sc in all(S.pscores[pid]) do
                    S.ptotals[pid] = S.ptotals[pid] + sc
                    add(S.m_queue, { sc = sc, pid = pid })
                end
            end
            S.score = S.ptotals[1] + S.ptotals[2]
        else
            for sc in all(S.scores) do
                S.score = S.score + sc
            end
            if S.chal == CFG.SPINO and S.ps[1].cf then
                S.score = #S.ps[1].cf
            end
        end
        if S.score > S.oldhs then
            dset(S.chal + S.mode * 10, S.score)
        end

        for pdead in all(S.pdeads) do
            pdead.enabled = false
            pdead.t = 0
        end

        local todestroy = tconcat(
            { S.bo, S.e }, S.crs, S.ps, S.rs, S.vs, S.trexs,
            S.trees, S.ebirds, S.ss, S.eggs, S.gbs, S.sks, S.fs, S.ps[1].cf
        )

        for ent in all(todestroy) do
            if ent.enabled ~= false then
                ent.enabled = false
                local lines = ent2lineparts(ent)
                for part in all(lines) do
                    local a = atan2(part.x, part.y)
                    local pd = disto(part.x, part.y)
                    if pd < 0.5 then pd = 0.5 end
                    local f = (1 / pd) * 60
                    part.dx, part.dy = cos(a) * f, sin(a) * f
                    part.f = rndr(0.9, 0.95)
                    part.t = rndr(10, 60)
                    part.dr = rndr(-0.005, 0.005)
                    add(S.parts, part)
                end
            end
        end
    end

    doparticles()

    if S.gameover then
        S.e_t = S.e_t + 1
        if S.e_t > 120 then
            if anykey() then
                add(S.oldscores, S.score)
                if S.mode == CFG.NORMAL and S.score >= rexgoals[S.chal] and S.oldhs < rexgoals[S.chal] then
                    host.load("crown", tostring(S.chal))
                    return
                end
                if S.mode == CFG.REXMODE and S.score >= diamgoals[S.chal] and S.oldhs < diamgoals[S.chal] then
                    host.load("diamond", tostring(S.chal))
                    return
                end
                if btnp(BTN_X) then
                    host.load("main", "menu")
                    return
                else
                    reinit()
                    return
                end
            end
        end
        return
    end

    -- Spin Earth
    S.e.r = S.e.r + 0.01

    local p1 = S.ps[1]

    -- Megalodon sharks (Spinosaurus challenge)
    if S.chal == CFG.SPINO and #S.sks == 0 then
        if rnd() > 0.98 then
            local shark = new_ent()
            shark.c = 7
            shark.d = -1
            shark.frames = { shark_fin, shark_attack }
            shark.fr = 1
            shark.r = rnd()
            shark.t = 0
            shark.enabled = true
            shark.state = "rising"
            add(S.sks, shark)
        end
    end

    for s in all(S.sks) do
        s.t = s.t + 1
        if s.state == "rising" then
            s.fr = 1
            s.r = s.r - 0.0006
            s.scale = mid(0, s.t / 120, 1)
            if s.t > 120 then
                s.state = "idle"
                s.t = 0
            end
        end
        if s.state == "idle" then
            s.r = s.r - 0.0006
            local x, y = gposr(p1)
            local pa = atan2(x, y)
            local diff = sad(pa, s.r + 0.25)
            if abs(diff) < 0.05 then
                s.state = "warmup"
                s.t = 0
                local a = s.r + 0.25 + rndr(-0.05, 0.05)
                add(S.parts, {
                    x = cos(s.r + 0.25) * 30, y = sin(s.r + 0.25) * 30,
                    t = 30, c = 7,
                    dx = cos(a) * rndr(2, 4), dy = sin(a) * rndr(2, 4),
                    f = 0.8, type = "text", label = "!",
                })
                a = a + 0.05
                add(S.parts, {
                    x = cos(s.r + 0.25) * 30, y = sin(s.r + 0.25) * 30,
                    t = 30, c = 7,
                    dx = cos(a) * rndr(2, 4), dy = sin(a) * rndr(2, 4),
                    f = 0.8, type = "text", label = "?",
                })
            end
        end
        if s.state == "warmup" then
            local a = rnd()
            s.x = cos(a) * rnd() * 2
            s.y = sin(a) * rnd() * 2
            if s.t == 60 then
                s.state = "attack"
                s.t = 0
            end
        end
        if s.state == "attack" then
            s.fr = 2
            s.r = s.r - 0.01
            s.scale = mid(1, 1 - s.t / 90, 0)

            local x, y = gposr(p1)
            local pa = atan2(x, y)
            local diff = sad(pa, s.r + 0.25)
            if s.t < 26 and diff < 0.06 and diff > 0 and p1.enabled then
                if not S.suddendeath then 
                    drop_fish(pa, diff) 
                else
                    S.ps[1].cf = {}
                end
                playerdied(p1.id)
            end
            if s.t == 90 then
                del(S.sks, s)
            end
        end
    end

    -- Flying fish (Spinosaurus challenge)
    if S.chal == CFG.SPINO then S.fs_t = S.fs_t + 1 end
    if S.fs_t > 30 then
        S.fs_t = -30 + rnd() * -100
        spawnfish()
    end

    for fish in all(S.fs) do
        local a = atan2(fish.x, fish.y)
        fish.t = fish.t + 1
        if fish.from == "spino" then
            fish.enabled = (S.t % 6 < 2)
        end

        if fish.state == "swim" then
            local fm = fish.m
            fish.ph = fish.ph + 1
            fm = fm + sin(fish.ph / 25 - 0.25) * 6
            fish.da = fish.s * fish.d
            a = a + fish.da
            fish.x = cos(a) * fm
            fish.y = sin(a) * fm
            fish.r = a + 0.25
            fish.scale = mid(fish.t / 45, 0, 1)

            if fish.t > 120 and fish.ph % 25 == 0 then
                fish.x, fish.y = gpos(fish)
                fish.parent = nil
                fish.state = "jump"
                fish.t = 0
                fish.dm = 2
                fish.dr = rnd() * 0.1 - 0.05
                fish.da = fish.d * rnd(0.0025)
            end
        end

        if fish.state == "jump" then
            if fish.t > 30 then fish.cable = true end
            local ja = atan2(fish.x, fish.y)
            local df = (fish.from == "spino") and 0.5 or 1
            fish.dm = fish.dm - 0.075 * df
            fish.m = fish.m + fish.dm * df
            ja = ja + fish.da * df
            fish.x = cos(ja) * fish.m
            fish.y = sin(ja) * fish.m
            fish.r = fish.r + fish.dr
            if distot(fish) < 30 then
                del(S.fs, fish)
                for i = 1, 12 do
                    local fp = {}
                    local a2 = rnd()
                    fp.x, fp.y = fish.x + cos(a2) * 5, fish.y + sin(a2) * 5
                    local sp = rndr(-0.1, 0.1)
                    addchild(S.e, fp)
                    local fa = atan2(fp.x, fp.y)
                    fp.dx, fp.dy = cos(fa + sp) * 3, sin(fa + sp) * 3
                    fp.type = "point"
                    fp.t = 8
                    fp.c = 12
                    fp.f = 0.99
                    fp.g = 0.75
                    add(S.parts, fp)
                end
            end
        end
    end

    -- Egg pterodactyls (Oviraptor challenge)
    for eb in all(S.ebirds) do
        eb.t = eb.t + 1
        if eb.state == "fly" then
            if eb.t < eb.f_t then
                local t = easeinoutcubic(eb.t / eb.f_t)
                eb.tpct = t
                local a = (eb.ea - eb.sa) * t + eb.sa
                eb.x, eb.y = cos(a) * 55, sin(a) * 55
            else
                eb.state = "drop"
                eb.t = 0
            end
        elseif eb.state == "drop" then
            if eb.t == 1 then
                local a = atan2(eb.x, eb.y)
                add(S.eggs, {
                    x = eb.x, y = eb.y,
                    dx = cos(a + 0.5) / 3, dy = sin(a + 0.5) / 3,
                    r = a + 0.75, c = 7, enabled = true,
                    fr = 1, frames = { eggpts },
                })
                eb.f_t = rndr(60, 180)
                eb.sa = a
                eb.ea = a + rndr(0.5, 1.5)
                eb.state = "fly"
                eb.t = 0
            end
        end
        local a = atan2(eb.x, eb.y)
        eb.r = a + 0.75
        local flapr = 30 - (1 - abs(0.5 - (eb.tpct or 0))) * 16
        eb.fr = (S.t % flapr < flapr / 2) and 1 or 2
    end

    -- Falling eggs
    for egg in all(S.eggs) do
        egg.x = egg.x + egg.dx
        egg.y = egg.y + egg.dy
        egg.r = egg.r + 0.01

        local gpx, gpy = gpos(p1)
        local ga = atan2(gpx, gpy)
        local ea = atan2(egg.x, egg.y)

        if p1.enabled and distt(egg, S.e) < 35 and abs(sad(ga, ea)) < 0.04 then
            S.streak = S.streak + 1
            add(S.scores, S.streak)
            add(S.parts, {
                x = egg.x + cos(ea) * 20, y = egg.y + sin(ea) * 20,
                t = 30, c = 9,
                dx = cos(ea) * 2, dy = sin(ea) * 2,
                f = 0.8, type = "text", label = "+" .. S.streak,
            })
            del(S.eggs, egg)
        elseif distt(egg, S.e) < 30 then
            S.streak = 0
            local lines = ent2lineparts(egg)
            for part in all(lines) do
                part.dx = egg.dx * -6
                part.dy = egg.dy * -6
                part.f = 0.7
                part.g = 0.1
                part.t = rndr(10, 30)
                part.dr = rndr(-0.05, 0.05)
                add(S.parts, part)
            end
            del(S.eggs, egg)
        end
    end

    -- Grubs (2P Mammals challenge)
    for gb in all(S.gbs) do
        gb.t = gb.t + 1
        if gb.state == "rising" then
            gb.fr = 2
            local gpct = gb.t / 15
            if gpct > 1 then
                gb.state = "crawling"
                gb.d = (rnd() > 0.5) and 1 or -1
            else
                gb.m = 23 + (29 - 23) * gpct
            end
        end
        if gb.state == "crawling" then
            gb.fr = flr(S.t / 10) % 2 + 1
            gb.da = gb.d * 0.001
        end

        local toucher = nil
        local best_d = 0.05
        if gb.state == "crawling" then
            for p in all(S.ps) do
                if p.enabled then
                    local pa = atan2(p.x, p.y)
                    local d = abs(sad(pa, gb.a))
                    if d < best_d then
                        best_d = d
                        toucher = p
                    end
                end
            end
        end
        if toucher then
            gb.hp = gb.hp - 1
            gb.da = 0
            local lp = {}
            lp.x, lp.y = gpos(gb)
            lp.t = 10
            lp.c = gb.c
            lp.type = "line"
            lp.a = rnd()
            lp.dr = rndr(-0.04, 0.04)
            lp.d = rndr(0.7, 1.4)
            addchild(S.e, lp)
            lp.dx = cos(gb.a + rndr(-0.1, 0.1)) * 2
            lp.dy = sin(gb.a + rndr(-0.1, 0.1)) * 2
            lp.f = 0.9
            add(S.parts, lp)
        end
        if gb.hp < 0 then
            gb.state = "cooling"
            gb.m = 23
            gb.t = 0
            gb.hp = gb.hpm
            local pid = toucher and toucher.id or 1
            S.pstreaks[pid] = S.pstreaks[pid] + 1
            local pts = S.pstreaks[pid]
            add(S.pscores[pid], pts)
            add(S.scores, pts)

            local gx, gy = gpos(gb)
            local ga = atan2(gx, gy)
            add(S.parts, {
                x = gx + cos(ga) * 20, y = gy + sin(ga) * 20,
                t = 30, c = S.ps[pid].c,
                dx = cos(ga) * 2, dy = sin(ga) * 2,
                f = 0.8, type = "text", label = "+" .. pts,
            })
        end
        if gb.state == "cooling" and gb.t > 30 then
            gb.state = "rising"
            gb.t = 0
        end

        gb.a = gb.a + gb.da
        gb.r = gb.a + 0.75
        polartocart(gb)
    end

    -- Asteroids
    local roid_pace = 10
    if S.mode == CFG.DIAMONDMODE and S.suddendeath then
        roid_pace = M.max(1, 10 - flr(S.sd_t / CFG.DIAMOND_ROID_PACE_FRAMES))
    end
    if S.t % roid_pace == 0 then
        local margin = 15 / 360
        local a = rnd()
        while (S.last_roid_angles[1] and abs(sad(a, S.last_roid_angles[1])) < margin)
           or (S.last_roid_angles[2] and abs(sad(a, S.last_roid_angles[2])) < margin) do
            a = rnd()
        end
        S.last_roid_angles[2] = S.last_roid_angles[1]
        S.last_roid_angles[1] = a
        add(S.rs, {
            x = cos(a) * 70, y = sin(a) * 70,
            dx = cos(a + 0.5), dy = sin(a + 0.5),
            r = rnd(), c = 141, enabled = true,
            fr = ceil(rnd() + 0.5), frames = { roidspr1, roidspr2 },
        })
    end

    for roid in all(S.rs) do
        roid.x = roid.x + roid.dx
        roid.y = roid.y + roid.dy

        if distt(roid, S.e) < 30 then
            del(S.rs, roid)
            local s = {
                t = 0, x = roid.x, y = roid.y, r = 0,
                d = 1, fr = 1, c = 9, enabled = true,
                frames = { impactpts },
            }
            addchild(S.e, s)
            add(S.ss, s)

            local sa = atan2(s.x, s.y)
            for p in all(S.ps) do
                local pa = atan2(p.x, p.y)
                local diff = sad(sa, pa)
                if abs(diff) < 0.1 and p.gr then
                    local kpct = 1 - abs(diff) / 0.1
                    kpct = kpct * kpct
                    p.da = p.da + kpct * 0.075 * sgn(diff)
                    p.gr = false
                    p.dm = mid(0, p.dm + 6 * kpct, 6)
                end
                if abs(diff) < 0.04 and p.id == 1 then
                    if not S.suddendeath then 
                        drop_fish(pa, diff) 
                    else
                        S.ps[1].cf = {}
                    end
                end
                if S.lethalroids and abs(diff) < 0.04 and p.enabled then
                    playerdied(p.id)
                end
            end
        end
    end

    -- Impact explosions
    for splode in all(S.ss) do
        splode.t = splode.t + 1
        if splode.t > 40 then
            del(S.ss, splode)
        else
            splode.c = rnd({ 8, 9 })
            local spct = 1 - splode.t / 40
            splode.scale = easeinexpo(spct)
        end
    end

    -- Dead player respawn timers
    for pdead in all(S.pdeads) do
        if pdead.enabled then
            pdead.t = pdead.t + 1
        end
    end

    -- Players update
    for p in all(S.ps) do
        p.lpx, p.lpy = gpos(p)

        if p.enabled then
            p.state = "idle"
            if btn(LEFT, p.id - 1) then
                if p.gr then p.da = p.da + p.s; p.d = -1 end
                p.state = "run"
            end
            if btn(RIGHT, p.id - 1) then
                if p.gr then p.da = p.da - p.s; p.d = 1 end
                p.state = "run"
            end

            if p.state == "idle" then
                p.fr = 1
            else
                p.fr = (S.t % p.rcr < p.rcr / 2) and 2 or 3
            end

            if S.chal == CFG.MAMMAL and p.gr then
                if p.state == "run" then
                    local a = atan2(p.x, p.y)
                    p.m = p.tm + sin(a * 10)
                else
                    p.m = p.tm
                end
            end

            if p.dino == "spino" then
                p.d = 1
                local rst = 0
                if p.state == "run" then rst = rst + 1 end
                local pa = atan2(gpos(p))
                for fish in all(S.fs) do
                    if fish.state == "jump" then
                        local fa = atan2(fish.x, fish.y)
                        if abs(sad(pa, fa)) < 0.25 then
                            rst = rst + 2
                            break
                        end
                    end
                end
                local rframe
                if p.da > 0 then
                    rframe = (S.t % 8 < 4) and 0 or 2
                else
                    rframe = (S.t % 4 < 2) and 0 or 2
                end
                if rst == 0 then p.fr = 1; p.jaw.r = 0 end
                if rst == 1 then p.fr = 3 + rframe; p.jaw.r = 0 end
                if rst == 2 then p.fr = 2; p.jaw.r = 0.2 end
                if rst == 3 then p.fr = 4 + rframe; p.jaw.r = 0.2 end

                -- Catch jumping fish
                for fish in all(S.fs) do
                    local fa = atan2(gpos(fish))
                    local gpa = atan2(gpos(p))
                    if fish.state == "jump" and fish.cable and distot(fish) < 38 and abs(sad(fa, gpa)) < 0.05 then
                        del(S.fs, fish)
                        local f = new_ent()
                        f.x, f.y, f.r, f.frames, f.scale = p.x, p.y, rnd(), { fish_idle }, 0.5
                        f.c = 3
                        addchild(p.jaw, f)
                        f.x = 4 + 8 * rnd()
                        f.y = rnd() * 3
                        add(p.cf, f)
                        add(S.scores, 1)

                        for particle in all(S.parts) do
                            if particle.id == "fish" then
                                del(S.parts, particle)
                            end
                        end

                        local tx, ty = gpos(fish)
                        local ta = atan2(tx, ty)
                        add(S.parts, {
                            x = tx, y = ty, t = 30, c = 10,
                            dx = cos(ta) * 2, dy = sin(ta) * 2,
                            f = 0.8, type = "text", id = "fish",
                            label = tostring(#p.cf),
                        })
                    end
                end
            end

            -- Rising and falling
            if not p.gr then
                p.dm = p.dm - 1
                p.m = p.m + p.dm
                if p.m < p.tm then
                    p.gr = true
                    p.m = p.tm
                    p.dm = 0
                end
            end

            -- Volcano collision
            for v in all(S.vs) do
                local va = atan2(v.x, v.y)
                local pa = atan2(p.x, p.y)
                local vdiff = sad(va, pa)
                if sgn(vdiff) ~= sgn(p.da) then
                    if abs(p.da) > abs(vdiff) - 0.05 then
                        p.da = 0
                    end
                end
            end
        else
            -- Respawn check
            local pdead = S.pdeads[p.id]
            if pdead.t > 60 then
                local pda = atan2(pdead.x, pdead.y)
                local op = (p.id == 1) and S.ps[2] or S.ps[1]
                local opx, opy = gpos(op)
                local diff = sad(pda, atan2(opx, opy))
                if anykey(p.id) and (not op.enabled or abs(diff) > 0.075) then
                    p.enabled = true
                    p.parent = nil
                    p.x, p.y, p.da = pdead.x, pdead.y, 0
                    p.dx, p.dy, p.dm, p.gr = 0, 0, 0, true
                    p.m = p.tm
                    p.d = pdead.d or 1
                    addchild(S.e, p)
                    pdead.enabled = false
                    pdead.t = 0
                    if S.chal ~= CFG.MAMMAL or (S.ps[1].enabled and S.ps[2].enabled) then
                        S.ptarget = 0
                    end
                    if S.mode == CFG.REXMODE or S.mode == CFG.DIAMONDMODE then S.crs[p.id].enabled = true end
                end
            end
        end

        -- Eat trees (Brontosaurus challenge)
        if p.enabled then
            for tree in all(S.trees) do
                local myangle = atan2(tree.x, tree.y)
                local pangle = atan2(p.x, p.y)
                if abs(sad(myangle, pangle)) < 0.1 then
                    tree.ec = tree.ec + 1
                    if tree.ec < 60 then
                        local tpct = tree.ec / 60
                        local ta = atan2(tree.x, tree.y)
                        tree.x = cos(ta + 0.5) * (-30 + 18 * tpct)
                        tree.y = sin(ta + 0.5) * (-30 + 18 * tpct)
                        tree.r = ta + 0.75 + rndr(-0.05, 0.05)

                        local lp = {}
                        lp.x, lp.y = gpos(p)
                        lp.t = 4
                        lp.c = tree.c
                        lp.type = "line"
                        lp.a = rnd()
                        lp.dr = rndr(-0.06, 0.06)
                        lp.d = rndr(0.7, 1.3)
                        addchild(S.e, lp)
                        local pa = atan2(p.x, p.y)
                        lp.x = lp.x + cos(pa) * 16 + cos(pa + 0.25) * 10 * p.d * -1
                        lp.y = lp.y + sin(pa) * 16 + sin(pa + 0.25) * 10 * p.d * -1
                        lp.dx = rndr(-2, 2)
                        lp.dy = rndr(-2, 2)
                        lp.f = 0.8
                        lp.g = 0.25
                        add(S.parts, lp)
                    else
                        S.streak = S.streak + 1
                        add(S.scores, S.streak)
                        local tx, ty = gpos(tree)
                        local ta = atan2(tx, ty)
                        add(S.parts, {
                            x = tx + cos(ta) * 20, y = ty + sin(ta) * 20,
                            t = 30, c = tree.c,
                            dx = cos(ta) * 2, dy = sin(ta) * 2,
                            f = 0.8, type = "text", label = "+" .. S.streak,
                        })
                        del(S.trees, tree)
                        spawntree()
                    end
                end
            end
        end
    end

    -- 2P player bounce collision
    if S.ps[1].enabled and S.ps[2].enabled then
        local a1 = atan2(S.ps[1].x, S.ps[1].y) + S.ps[1].da
        local a2 = atan2(S.ps[2].x, S.ps[2].y) + S.ps[2].da
        if abs(sad(a1, a2)) < 0.025 then
            local old_da = S.ps[1].da
            S.ps[1].da = S.ps[2].da
            S.ps[2].da = old_da
            S.ps[1].gr, S.ps[2].gr = false, false
            S.ps[1].dm = mid(0, S.ps[1].dm + 6, 6)
            S.ps[2].dm = mid(0, S.ps[2].dm + 6, 6)
        end
    end

    -- Integrate player angular positions around Earth
    for p in all(S.ps) do
        if p.enabled then
            local a = atan2(p.x, p.y) + p.da
            p.x = cos(a) * p.m
            p.y = sin(a) * p.m
            p.r = a + 0.75
            p.da = p.da * 0.75
        end
    end

    -- T-Rex chase AI
    for t in all(S.trexs) do
        local best_pa = 0.5
        for p in all(S.ps) do
            if p.enabled then
                local plyra = atan2(p.x, p.y)
                local tpdiff = sad(t.a, plyra)
                if abs(tpdiff) < abs(best_pa) then
                    best_pa = tpdiff
                end
                if abs(tpdiff) < 0.05 then
                    playerdied(p.id)
                end
            end
        end

        t.fr = 1
        if abs(best_pa) < 0.3 then
            t.da = sgn(best_pa) * t.s
            t.d = sgn(t.da) * -1
            t.a = t.a + t.da
            t.r = t.a + 0.75
            polartocart(t)
            t.fr = (S.t % 8 < 4) and 2 or 3
            if S.t % 8 == 5 then S.shake = 12 end
        end
    end
end

local function draw_bar_avoiding(x0, x1, y, col, centers, r)
    if x1 <= x0 then return end
    local gaps = {}
    for cx in all(centers) do
        local gl, gr = cx - r, cx + r
        if gr > x0 and gl < x1 then
            add(gaps, { gl, gr })
        end
    end
    table.sort(gaps, function(a, b) return a[1] < b[1] end)
    local cur = x0
    for g in all(gaps) do
        if g[1] > cur then
            line(cur, y, g[1], y, col)
        end
        if g[2] > cur then
            cur = g[2]
        end
    end
    if cur < x1 then
        line(cur, y, x1, y, col)
    end
end

function Cart.draw()
    cls()

    for s in all(S.stars) do
        line(s.x0, s.y0, s.x1, s.y1, 7)
    end

    camera(-64, -64)

    if S.shake > 0 then
        local a = rnd()
        local mag = (S.shake / 8) ^ 2
        S.e.x, S.e.y = cos(a) * mag, sin(a) * mag
        S.shake = S.shake - 1
    end

    for splode in all(S.ss) do render_ent(splode) end
    for tree in all(S.trees) do render_ent(tree) end
    for v in all(S.vs) do render_ent(v) end
    for egg in all(S.eggs) do render_ent(egg) end
    if S.t >= 30 then
        for cr in all(S.crs) do render_ent(cr) end
    end
    for s in all(S.sks) do render_ent(s) end
    for gb in all(S.gbs) do render_ent(gb) end

    -- Earth surface (16-sided vector polygon, filled black)
    if not S.gameover then
        local ep = translate(rotate(earth_poly, S.e.r), -S.e.x, -S.e.y)
        polyfill(ep, 0)
        renderpoly(ep, S.e.c)
    end

    -- Players & blinking respawn ghosts
    for p in all(S.ps) do
        if p.enabled and S.t >= 30 then
            render_ent(p)
        else
            local pdead = S.pdeads[p.id]
            local intro_blink = p.enabled and S.t < 30
            if (intro_blink or (pdead.enabled and pdead.t > 60)) and S.t % 12 < 6 then
                local was_enabled = pdead.enabled
                pdead.enabled = true
                render_ent(pdead)
                pdead.enabled = was_enabled
                if S.chal == CFG.MAMMAL or intro_blink then
                    local pda = atan2(pdead.x, pdead.y)
                    local lr = (S.chal == CFG.MAMMAL) and 44 or ((S.chal == CFG.BRONTO) and 56 or 49)
                    cprint("p" .. p.id, cos(pda) * lr, sin(pda) * lr - 2.5, pdead.c)
                end
            end
        end
    end

    -- Spino caught fish
    for p in all(S.ps) do
        for f in all(p.cf) do
            render_ent(f)
        end
    end

    for fish in all(S.fs) do render_ent(fish) end
    for roid in all(S.rs) do render_ent(roid) end

    render_ent(S.e)
    for t in all(S.trexs) do render_ent(t) end
    for eb in all(S.ebirds) do render_ent(eb) end

    render_ent(S.bo)
    if S.bo.enabled ~= false then
        if S.suddendeath then
            cprint("sudden", S.bo.x, S.bo.y - 8.5 + 5, S.bo.c)            
            cprint("death!", S.bo.x, S.bo.y - 2.5 + 5, S.bo.c)            
        else  
            cprint("the", S.bo.x, S.bo.y - 8.5, S.bo.c)
            cprint("big", S.bo.x, S.bo.y - 2.5, S.bo.c)
            cprint("one", S.bo.x, S.bo.y + 3.5, S.bo.c)
        end
    end

    -- Particles
    for part in all(S.parts) do
        if part.type == "line" then
            local px, py = gpos(part)
            local pa = part.a + (part.parent and (part.parent.r or 0) or 0)
            local ox = cos(pa) * part.d
            local oy = sin(pa) * part.d
            line(px + ox, py + oy, px - ox, py - oy, part.c)
        elseif part.type == "point" then
            local px, py = gpos(part)
            pset(px, py, part.c)
        elseif part.type == "text" then
            local px, py = gpos(part)
            cprint(part.label, px, py, part.c)
        end
    end

    -- Game Over animated score bar
    if S.gameover then
        local y = 0

        S.gtxt[1] = cvstring("final score: ", -5, y - 42, 6, 2, false)
        S.gtxt[2] = cvstring(tostring(S.rscore), 35, y - 42, 6, 2, false)

        local endline = (S.mode == CFG.DIAMONDMODE)
            -- and max(1, max(S.score, S.oldhs))
            and max(10, max(S.score, S.oldhs))
            or max(S.score, max(S.oldhs, rexgoals[S.chal]))

        local rpct = mid(0, S.e_t / 30, 1)
        local rad = 128 - 65 * rpct
        local rot = -S.e_t / 360
        local go_poly = {}
        for i = 0, 19 do
            local a = i / 20 + rot
            add(go_poly, cos(a) * rad)
            add(go_poly, sin(a) * rad)
        end
        renderpoly(go_poly, 2)

        if S.e_t > 60 then
            texttick(S.gtxt)

            if S.chal == MAMMAL then
                if #S.m_queue > 0 and S.e_t % 4 == 0 then
                    local item = deli(S.m_queue, 1)
                    local sc, pid = item.sc, item.pid
                    S.prscores[pid] = S.prscores[pid] + sc
                    S.rscore = S.prscores[1] + S.prscores[2]
                    if sc > 0 then sfx(32) else sfx(33) end

                    add(S.parts, {
                        x = -34 + 68 * (S.rscore / endline),
                        y = y,
                        t = 30, c = S.ps[pid].c,
                        dx = rndr(-1.5, -0.5), dy = rndr(-2, 2),
                        f = 0.8, type = "text",
                        label = "+" .. sc,
                    })
                end
                if #S.m_queue == 0 and not S.mvp_shown then
                    S.mvp_shown = true
                    local mvptxt, mvpcol
                    if S.ptotals[1] > S.ptotals[2] then
                        mvptxt = "mvp: player 1 (" .. S.ptotals[1] .. ")"
                        mvpcol = S.ps[1].c
                    elseif S.ptotals[2] > S.ptotals[1] then
                        mvptxt = "mvp: player 2 (" .. S.ptotals[2] .. ")"
                        mvpcol = S.ps[2].c
                    else
                        mvptxt = "tie! (" .. S.ptotals[1] .. ")"
                        mvpcol = 6
                    end
                    add(S.gtxt, cvstring(mvptxt, 0, y - 36, mvpcol, 1, true))
                end
            elseif #S.scores > 0 and S.e_t % 4 == 0 then
                local sc = deli(S.scores, 1)
                S.rscore = S.rscore + sc
                if sc > 0 then sfx(32) else sfx(33) end

                local z = {
                    x = -34 + 68 * (S.rscore / endline),
                    y = y,
                    t = 30, c = 9,
                    dx = rndr(-1.5, -0.5), dy = rndr(-2, 2),
                    f = 0.8, type = "text",
                    label = "+" .. sc,
                }
                if S.chal == SPINO then
                    z.dx, z.dy = 0, rndr(-4, -2)
                end
                add(S.parts, z)
            end

            local mr = 1.5
            local scorep = S.rscore / endline
            local endpoint = -34 + 68 * scorep
            local split_x = (S.chal == MAMMAL) and (-34 + 68 * (S.prscores[1] / endline)) or nil
            local old_xs = {}
            local diamond_xs = { endpoint }
            if split_x then
                add(diamond_xs, split_x)
            end
            for os in all(S.oldscores) do
                local osx = -34 + 68 * (os / endline)
                add(old_xs, osx)
                add(diamond_xs, osx)
            end
            -- Track (unfilled portion to the right of the score diamond, avoiding all diamonds)
            draw_bar_avoiding(endpoint + mr, 34, y, 5, diamond_xs, mr)
            if S.chal == MAMMAL then
                -- 2P: gray old score diamonds above track, beneath current score lines & diamonds
                for osx in all(old_xs) do
                    renderpoly({ osx, y - mr, osx + mr, y, osx, y + mr, osx - mr, y }, 5)
                end
                if split_x - mr > -34 then
                    line(-34, y, split_x - mr, y, S.ps[1].c)
                end
                if endpoint - mr > split_x + mr then
                    line(split_x + mr, y, endpoint - mr, y, S.ps[2].c)
                end
                if S.prscores[2] > 0 then
                    renderpoly({ split_x, y - mr, split_x + mr, y, split_x, y + mr, split_x - mr, y }, S.ps[1].c)
                    renderpoly({ endpoint, y - mr, endpoint + mr, y, endpoint, y + mr, endpoint - mr, y }, S.ps[2].c)
                else
                    renderpoly({ endpoint, y - mr, endpoint + mr, y, endpoint, y + mr, endpoint - mr, y }, S.ps[2].c)
                    renderpoly({ split_x, y - mr, split_x + mr, y, split_x, y + mr, split_x - mr, y }, S.ps[1].c)
                end
            else
                -- 1P: score line, then darker green old score diamonds, then current score diamond
                if endpoint - mr > -34 then
                    line(-34, y, endpoint - mr, y, 10)
                end
                for osx in all(old_xs) do
                    renderpoly({ osx, y - mr, osx + mr, y, osx, y + mr, osx - mr, y }, 11)
                end
                renderpoly({ endpoint, y - mr, endpoint + mr, y, endpoint, y + mr, endpoint - mr, y }, 10)
            end

            local col = 6
            if S.score > S.oldhs then
                if S.e_t % 6 == 0 then col = 9 end
                if S.e_t == 90 then
                    add(S.gtxt, cvstring("new best!", 0, y + 16, col, 1, true))
                end
            end
            if S.oldhs > 0 then
                local hspct = S.oldhs / endline
                local hsx = -34 + 68 * hspct
                -- Upward vector caret below the bar pointing at the previous best
                color(col)
                line(hsx - 1.5, y + 4.5, hsx, y + 3)
                line(hsx + 1.5, y + 4.5)
                if S.e_t == 61 then
                    add(S.gtxt, cvstring("best", flr(hsx + 1), y - 3, col, 1, true))
                end
            end

            if S.mode ~= CFG.DIAMONDMODE then
                local goals = (S.mode == CFG.NORMAL) and rexgoals or diamgoals
                local goalpct = goals[S.chal] / endline
                local goalx = -34 + 68 * goalpct
                local goalcr = translate(S.mode == CFG.NORMAL and crownpts or diampts, -goalx, y + 8)
                local gcol = 6
                if S.score >= goals[S.chal] then
                    if S.e_t % 6 == 0 then gcol = 9 end
                    local msg = (S.mode == CFG.NORMAL) and "beat the rex score!" or "beat the diamond score!"
                    if S.oldhs < goals[S.chal] then
                        msg = (S.mode == CFG.NORMAL) and "unlocked rex mode!" or "beat the diamond score!"
                    end
                    if S.e_t == 90 then
                        add(S.gtxt, cvstring(msg, 0, y + 8, gcol, 1, true))
                    end
                end

                renderpoly(goalcr, gcol)
                -- Downward vector caret above the bar pointing at the goal
                color(gcol)
                line(goalx - 1.5, y - 4.5, goalx, y - 3)
                line(goalx + 1.5, y - 4.5)
            end

            if S.e_t == 120 then
                add(S.gtxt, cvstring("arrow keys to play again", 0, 28, 2, 1))
                add(S.gtxt, cvstring("press x for menu", 0, 36, 2, 1))
            end
        end
    end

    camera()
    color(7)
    pal(EXT_PAL, 1)
end

Cart._state = function() return S end

return Cart
