-- Cart: crown.p8 (3D Wireframe Crown Victory Cutscene)
local M = require("p8_math")
local G = require("p8_gfx")
local Audio = require("p8_audio")
local Input = require("p8_input")
local Save = require("p8_save")
local Sh = require("shared")

local Cart = {}

local abs, mid = M.abs, M.mid
local cos, sin = M.cos, M.sin
local rnd, add, split, tonum = M.rnd, M.add, M.split, M.tonum

local cls, camera, line, pset = G.cls, G.camera, G.line, G.pset
local music = Audio.music
local btn, btnp = Input.btn, Input.btnp
local cartdata = Save.cartdata

local LEFT, RIGHT, UP, DOWN, BTN_X = 0, 1, 2, 3, 5

local cvstring, texttick = Sh.cvstring, Sh.texttick
local translate, rotate, scale, renderpoly = Sh.translate, Sh.rotate, Sh.scale, Sh.renderpoly

local DINOS = {
    split("-4.008,-32.358,-8.078,-31.341,-1.973,-38.463,2.097,-38.463,4.133,-48.639,8.203,-48.639,8.203,-45.586,6.168,-45.586,5.15,-37.446,4.641,-29.306,3.115,-29.56,2.097,-32.358,-0.955,-32.358,-1.464,-29.306,-2.99,-29.051"),
    split("8.771,-39.857,10.061,-39.409,10.622,-42.044,7.426,-41.876,6.08,-38.175,-3.229,-41.988,-10.071,-40.979,-3.622,-40.418,-1.154,-36.605,-3.566,-35.091,-5.753,-30.1,-3.005,-29.371,-2.725,-30.604,-3.958,-31.109,-2.388,-33.521,1.874,-34.979,0.921,-32.904,3.612,-29.203,5.295,-29.539,2.659,-33.072,6.192,-35.708,7.369,-33.24,7.033,-31.277,8.547,-32.343,10.678,-32.006,9.949,-34.306,7.874,-35.595"),
    split("13.561,-41.488,4.53,-41.366,2.064,-40.935,1.613,-35.605,-1.704,-40.041,-4.673,-40.074,-4.998,-37.187,-7.465,-37.022,-5.645,-32.996,-10.629,-27.174,-5.108,-31.057,-2.769,-29.083,-2.287,-32.078,1.295,-32.362,4.458,-29.384,4.808,-32.701,4.239,-35.747,4.476,-38.479,14.713,-40.174"),
}
local CXS = { -28, -12, -38 }
local CYS = { -375, -336, -336 }
local NAMES = { "brontosaurus", "oviraptor", "spinosaurus" }

local EARTH = split("29.191,0,26.926,-11.324,20.635,-20.635,11.324,-26.926,0,-29.191,-11.324,-26.926,-20.635,-20.635,-26.926,-11.324,-29.191,0,-26.926,11.324,-20.635,20.635,-11.324,26.926,0,29.191,11.324,26.926,20.635,20.635,26.926,11.324")
local CONTS = split("-2.849,-22.285,-3.603,-20.02,-2.849,-19.768,0.171,-19.768,-0.332,-21.278,2.688,-21.026,6.462,-18.762,4.449,-17.503,2.688,-11.967,1.429,-10.457,-0.08,-9.199,-2.345,-8.947,-4.358,-7.689,-3.352,-5.173,-1.087,-4.418,2.436,0.615,10.489,-0.14,21.309,6.403,18.038,15.21,4.952,27.289,4.449,27.289,3.946,25.78,7.217,15.965,6.714,13.449,3.443,8.668,0.926,3.131,-5.113,-1.65,-9.643,-4.166,-15.179,-12.219,-15.179,-13.729,-14.173,-16.497,-14.173,-20.02,-14.676,-20.523,-15.431,-20.775,-17.696,-20.272,-15.179,-22.536,-12.159,-23.543,-11.153,-23.04,-3.603,-23.04")

local S = {}
local host = nil

local function lerp(a, b, t)
    return a + (b - a) * t
end

local function vec3(x, y, z)
    return { x = x, y = y, z = z }
end

local function vecmult(v, f)
    v.x = v.x * f
    v.y = v.y * f
    v.z = v.z * f
end

local function len(m)
    if m[0] ~= nil then
        return #m + 1
    else
        return #m
    end
end

local function vectomatrix(v)
    return {
        [0] = { [0] = v.x },
        [1] = { [0] = v.y },
        [2] = { [0] = v.z },
    }
end

local function matrixtovec(m)
    return vec3(m[0][0], m[1][0], len(m) > 2 and m[2][0] or 0)
end

local matmul
local function matmulvec(a, vec)
    local m = vectomatrix(vec)
    local r = matmul(a, m)
    return matrixtovec(r)
end

matmul = function(a, b)
    if b.z ~= nil then
        return matmulvec(a, b)
    end
    local colsa = len(a[0])
    local rowsa = len(a)
    local colsb = len(b[0])
    local result = {}
    for j = 0, rowsa - 1 do
        result[j] = {}
        for i = 0, colsb - 1 do
            local sum = 0
            for n = 0, colsa - 1 do
                sum = sum + a[j][n] * b[n][i]
            end
            result[j][i] = sum
        end
    end
    return result
end

local function connect(i, j, pts)
    local a = pts[i]
    local b = pts[j]
    line(a.x, a.y, b.x, b.y, rnd({ 7, 7, 7, 7, 8, 9 }))
end

local function update_scene_transforms()
    local pct = mid(0, S.t / S.dur, 1)
    S.bs = lerp(1, 6, pct)
    S.cy = lerp(-124, CYS[S.didx], pct)
    S.cx = lerp(-64, CXS[S.didx], pct)
    S.ba = lerp(0.05, 0, pct)
    S.hy = lerp(24, 40, pct)

    local dino = translate(S.dino_art, 0, 0)
    dino = rotate(dino, S.ba)
    S.dino = scale(dino, S.bs, S.bs)

    local e = translate(EARTH, 0, 0)
    S.e = scale(e, S.bs, S.bs)
    S.continents = scale(CONTS, S.bs, S.bs)
    S.ddist = lerp(50, 3, pct)
end

function Cart.init(host_api)
    host = host_api
    S = {
        dur = 120,
        ax = -0.2,
        ay = 0,
        az = 0,
        points = {},
        stars = {},
        bs = 1,
        ba = 0.05,
        t = 0,
        txts = {},
        cx = -64,
        cy = -64,
        hy = -64,
        ddist = 50,
    }

    cartdata("caseylabrack_superdino")

    local pts = S.points
    pts[0]  = vec3( 0.5,  1.0,  0)
    pts[1]  = vec3( 0.35, 1.0,  0.35)
    pts[2]  = vec3( 0.00, 1.0,  0.50)
    pts[3]  = vec3(-0.35, 1.0,  0.35)
    pts[4]  = vec3(-0.50, 1.0,  0.00)
    pts[5]  = vec3(-0.35, 1.0, -0.35)
    pts[6]  = vec3( 0.00, 1.0, -0.50)
    pts[7]  = vec3( 0.35, 1.0, -0.35)

    pts[8]  = vec3( 0.5,  0.5,  0)
    pts[9]  = vec3( 0.35, 0.0,  0.35)
    pts[10] = vec3( 0.00, 0.5,  0.50)
    pts[11] = vec3(-0.35, 0.0,  0.35)
    pts[12] = vec3(-0.50, 0.5,  0.00)
    pts[13] = vec3(-0.35, 0.0, -0.35)
    pts[14] = vec3( 0.00, 0.5, -0.50)
    pts[15] = vec3( 0.35, 0.0, -0.35)

    for i = 0, 100 do
        S.stars[i] = vec3(-1 + rnd() * 2, -1 + rnd() * 2, -1 + rnd() * 2)
    end

    local didx = tonum(host.stat6()) or 1
    S.didx = mid(1, didx, 3)
    S.dino_art = DINOS[S.didx]

    update_scene_transforms()
    music()
end

function Cart.update()
    S.t = S.t + 1

    local pct = mid(0, S.t / S.dur, 1)
    if pct == 1 then
        if btn(LEFT) then S.ay = S.ay - 0.01 end
        if btn(RIGHT) then S.ay = S.ay + 0.01 end
        -- if btn(UP) then S.ax = S.ax + 0.01 end
        -- if btn(DOWN) then S.ax = S.ax - 0.01 end
    end

    S.ay = S.ay + 0.0025

    update_scene_transforms()

    if S.t > S.dur - 40 and S.t <= S.dur then
        local apct = (S.t - (S.dur - 40)) / 40
        S.ax = lerp(-0.2, 0, apct)
    end

    if S.t == 20 then
        add(S.txts, cvstring(NAMES[S.didx], 64, 0, 8, 1, true))
    end
    if S.t == S.dur then
        add(S.txts, cvstring("rex", 64, 16, 8, 3, true))
    end

    if S.t > S.dur + 30 and btnp(BTN_X) then
        host.load("main", "menu")
        return
    end
end

function Cart.draw()
    cls()

    camera(S.cx, S.cy)
    renderpoly(S.dino, 15)
    renderpoly(S.e, 2)
    renderpoly(S.continents, 2)

    camera(-64, -S.hy)

    local rotationx = {
        [0] = { [0] = 1, 0, 0 },
        [1] = { [0] = 0, cos(S.ax), -sin(S.ax) },
        [2] = { [0] = 0, sin(S.ax),  cos(S.ax) },
    }
    local rotationy = {
        [0] = { [0] =  cos(S.ay), 0, sin(S.ay) },
        [1] = { [0] =  0,         1, 0 },
        [2] = { [0] = -sin(S.ay), 0, cos(S.ay) },
    }

    local projected = {}
    for i = 0, len(S.points) - 1 do
        local rotated = matmul(rotationy, S.points[i])
        rotated = matmul(rotationx, rotated)
        local denom = S.ddist - rotated.z
        if abs(denom) < 0.001 then denom = 0.001 end
        local z = 1 / denom
        local projection = {
            [0] = { [0] = z, 0, 0 },
            [1] = { [0] = 0, z, 0 },
        }
        local p2d = matmul(projection, rotated)
        vecmult(p2d, 128)
        projected[i] = p2d
    end

    for i = 0, len(S.stars) - 1 do
        local rotated = matmul(rotationy, S.stars[i])
        rotated = matmul(rotationx, rotated)
        local denom = 1 - rotated.z
        if abs(denom) > 0.01 then
            local z = 1 / denom
            local projection = {
                [0] = { [0] = z, 0, 0 },
                [1] = { [0] = 0, z, 0 },
            }
            local sp = matmul(projection, rotated)
            vecmult(sp, 128)
            pset(sp.x, sp.y, 2)
        end
    end

    connect(0, 1, projected)
    connect(1, 2, projected)
    connect(2, 3, projected)
    connect(3, 4, projected)
    connect(4, 5, projected)
    connect(5, 6, projected)
    connect(6, 7, projected)
    connect(7, 0, projected)

    connect(8, 9, projected)
    connect(9, 10, projected)
    connect(10, 11, projected)
    connect(11, 12, projected)
    connect(12, 13, projected)
    connect(13, 14, projected)
    connect(14, 15, projected)
    connect(15, 8, projected)

    connect(0, 8, projected)
    connect(1, 9, projected)
    connect(2, 10, projected)
    connect(3, 11, projected)
    connect(4, 12, projected)
    connect(5, 13, projected)
    connect(6, 14, projected)
    connect(7, 15, projected)

    camera()
    texttick(S.txts)
end

Cart._state = function() return S end

return Cart
