-- Cart: diamond.p8 (3D Wireframe Diamond Victory Cutscene)
local M = require("p8_math")
local G = require("p8_gfx")
local Audio = require("p8_audio")
local Input = require("p8_input")
local Save = require("p8_save")
local Sh = require("shared")

local Cart = {}

local abs, mid = M.abs, M.mid
local cos, sin, atan2 = M.cos, M.sin, M.atan2
local rnd, add, split, tonum = M.rnd, M.add, M.split, M.tonum

local cls, camera, line, pset = G.cls, G.camera, G.line, G.pset
local music = Audio.music
local btn, btnp = Input.btn, Input.btnp
local cartdata = Save.cartdata

local LEFT, RIGHT, UP, DOWN, BTN_X = 0, 1, 2, 3, 5

local cvstring, texttick = Sh.cvstring, Sh.texttick
local dist, translate, rotate, scale, renderpoly = Sh.dist, Sh.translate, Sh.rotate, Sh.scale, Sh.renderpoly

local DINOS = {
    split("-4.3165,-4.0968,-8.3866,-3.0792,-2.2815,-10.2019,1.7886,-10.2019,3.8236,-20.377,7.8937,-20.377,7.8937,-17.3245,5.8587,-17.3245,4.8412,-9.1843,4.3324,-1.0442,2.8061,-1.2986,1.7886,-4.0968,-1.2639,-4.0968,-1.7727,-1.0442,-3.299,-0.7898"),
    split("6.508674,-10.950344,7.798465,-10.501721,8.359244,-13.13738,5.162806,-12.969147,3.816937,-9.268008,-5.491988,-13.081302,-12.333487,-12.071901,-5.884533,-11.511122,-3.417107,-7.697828,-5.828455,-6.183725,-8.015492,-1.192796,-5.267677,-0.463784,-4.987287,-1.697496,-6.221,-2.202197,-4.65082,-4.613545,-0.388903,-6.07157,-1.342226,-3.996689,1.349511,-0.29555,3.031847,-0.632017,0.396187,-4.164922,3.929093,-6.800582,5.106728,-4.333156,4.770261,-2.370431,6.284363,-3.43591,8.415321,-3.099443,7.686309,-5.398635,5.611428,-6.688426"),
    split("10.2588,-12.4154,1.2287,-12.2932,-1.2379,-11.8621,-1.6886,-6.5319,-5.0059,-10.968,-7.9749,-11.0008,-8.2998,-8.1142,-10.767,-7.949,-8.9469,-3.9229,-13.9308,1.8989,-8.41,-1.9838,-6.0712,-0.0103,-5.5888,-3.0054,-2.0063,-3.2898,1.1567,-0.311,1.5067,-3.6278,0.9369,-6.6742,1.1741,-9.4058,11.4112,-11.1017"),
}

local S = {}
local host = nil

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
    line(a.x, a.y, b.x, b.y, rnd({ 6, 6, 7, 7, 7, 12 }))
end

function Cart.init(host_api)
    host = host_api
    S = {
        angle = 0.75,
        ax = 0.5,
        ay = 0,
        az = 0.5,
        ddist = 100,
        points = {},
        stars = {},
        bronto = {},
        ba = 0,
        t = 0,
        state = "hold",
        txts = {},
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

    pts[8]  = vec3( 1.00, 0.7,  0.00)
    pts[9]  = vec3( 0.71, 0.7,  0.71)
    pts[10] = vec3( 0.00, 0.7,  1.00)
    pts[11] = vec3(-0.71, 0.7,  0.71)
    pts[12] = vec3(-1.00, 0.7,  0.00)
    pts[13] = vec3(-0.71, 0.7, -0.71)
    pts[14] = vec3( 0.00, 0.7, -1.00)
    pts[15] = vec3( 0.71, 0.7, -0.71)

    for i = 8, 15 do
        pts[i].y = pts[i].y - 0.2
    end

    pts[16] = vec3(0.00, -1.0, 0.00)

    for i = 0, 100 do
        S.stars[i] = vec3(-1 + rnd() * 2, -1 + rnd() * 2, -1 + rnd() * 2)
    end

    local didx = tonum(host.stat6()) or 1
    S.didx = mid(1, didx, 3)
    S.dino_art = DINOS[S.didx]

    local b = translate(S.dino_art, 0, -6)
    b = rotate(b, S.ba)
    S.bronto = scale(b, 2, 2)

    music()
end

function Cart.update()
    S.t = S.t + 1

    if S.t == 60 and S.state == "hold" then
        S.state = "bronto"
        S.t = 0
    end

    if S.t == 30 and S.state == "bronto" then
        S.state = "diamond"
        S.t = 0
    end

    if btn(LEFT) then S.ax = S.ax - 0.01 end
    if btn(RIGHT) then S.ax = S.ax + 0.01 end
    if btn(UP) then S.ay = S.ay + 0.01 end
    if btn(DOWN) then S.ay = S.ay - 0.01 end

    S.ax = S.ax + 0.005
    S.ay = S.ay + 0.0025
    S.az = S.az + 0.001
    S.ba = S.ba + 0.001

    local bronto = translate(S.dino_art, 0, -6)
    bronto = rotate(bronto, S.ba)
    bronto = scale(bronto, 2, 2)

    if S.state == "bronto" then
        local pct = S.t / 60
        for i = 1, #bronto, 2 do
            local x, y = bronto[i], bronto[i + 1]
            local d = dist(x, y, 0, 0) / 8
            if d < 0.0001 then d = 0.0001 end
            local a = atan2(x, y)
            bronto[i] = mid(0, x - cos(a) * 200 * (1 / d) * pct, x)
            bronto[i + 1] = mid(0, y - sin(a) * 200 * (1 / d) * pct, y)
        end
    end
    S.bronto = bronto

    if S.state == "diamond" then
        S.ddist = mid(3, S.ddist * 0.97, 100)
    end

    if S.state == "hold" then
        if S.t == 30 then add(S.txts, cvstring("not just any", 64, -6, 8, 2, true)) end
        if S.t == 45 then add(S.txts, cvstring("crushed bit of carbon", 64, 4, 8, 2, true)) end
    end
    if S.state == "diamond" then
        if S.t == 120 then add(S.txts, cvstring("a diamond", 64, 114, 8, 3, true)) end
    end

    if S.t > 150 and btnp(BTN_X) then
        host.load("main", "menu")
        return
    end
end

function Cart.draw()
    cls()
    texttick(S.txts)

    camera(-64, -64)

    if S.state == "hold" or S.state == "bronto" then
        renderpoly(S.bronto, 15)
    end

    local rotationz = {
        [0] = { [0] = cos(S.az), -sin(S.az), 0 },
        [1] = { [0] = sin(S.az),  cos(S.az), 0 },
        [2] = { [0] = 0,          0,         1 },
    }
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
        rotated = matmul(rotationz, rotated)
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
        rotated = matmul(rotationz, rotated)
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

    if S.state == "diamond" then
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

        connect(8, 16, projected)
        connect(9, 16, projected)
        connect(10, 16, projected)
        connect(11, 16, projected)
        connect(12, 16, projected)
        connect(13, 16, projected)
        connect(14, 16, projected)
        connect(15, 16, projected)
    end

    camera()
end

Cart._state = function() return S end

return Cart
