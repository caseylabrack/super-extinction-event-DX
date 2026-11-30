-- PICO-8 math, table, and utility functions for LÖVE2D
local M = {}

local floor = math.floor
local ceil = math.ceil
local abs = math.abs
local sqrt = math.sqrt
local min = math.min
local max = math.max
local msin = math.sin
local mcos = math.cos
local matan2 = math.atan2
local PI2 = math.pi * 2

M.flr = floor
M.ceil = ceil
M.abs = abs
M.sqrt = sqrt
M.min = min
M.max = max

function M.mid(a, b, c)
    if a > b then a, b = b, a end
    if b > c then b = c end
    if a > b then b = a end
    return b
end

function M.sgn(x)
    return x < 0 and -1 or 1
end

-- PICO-8 trig: angle 0..1 = full turn, sin is inverted for screen-space Y-down
function M.cos(a)
    return mcos((a or 0) * PI2)
end

function M.sin(a)
    return -msin((a or 0) * PI2)
end

-- PICO-8 atan2(dx, dy) -> 0..1 anticlockwise in screen-space
function M.atan2(dx, dy)
    return (matan2(-(dy or 0), dx or 0) / PI2) % 1
end

function M.rnd(x)
    if x == nil then
        return love.math.random()
    elseif type(x) == "table" then
        local n = #x
        if n == 0 then return nil end
        return x[love.math.random(1, n)]
    else
        return love.math.random() * x
    end
end

function M.srand(seed)
    love.math.setRandomSeed(seed or 0)
end

function M.tonum(v)
    if v == nil then return nil end
    if type(v) == "number" then return v end
    if type(v) == "string" then
        local hex = v:match("^0[xX]([%x]+)$")
        if hex then return tonumber(hex, 16) end
        return tonumber(v)
    end
    return nil
end

function M.add(tbl, val, idx)
    if tbl == nil then return nil end
    if idx then
        table.insert(tbl, idx, val)
    else
        tbl[#tbl + 1] = val
    end
    return val
end

function M.del(tbl, val)
    if tbl == nil then return nil end
    for i = 1, #tbl do
        if tbl[i] == val then
            return table.remove(tbl, i)
        end
    end
    return nil
end

function M.deli(tbl, idx)
    if tbl == nil then return nil end
    if idx == nil then idx = #tbl end
    if idx < 1 or idx > #tbl then return nil end
    return table.remove(tbl, idx)
end

function M.all(tbl)
    if tbl == nil or #tbl == 0 then
        return function() return nil end
    end
    local i = 0
    local prev = nil
    return function()
        if i == 0 or tbl[i] == prev then
            i = i + 1
        end
        while tbl[i] == nil and i <= #tbl do
            i = i + 1
        end
        prev = tbl[i]
        return prev
    end
end

function M.split(str, sep, convert_numbers)
    if str == nil then return {} end
    if sep == nil then sep = "," end
    if convert_numbers == nil then convert_numbers = true end
    local res = {}
    if sep == "" then
        for i = 1, #str do
            local ch = str:sub(i, i)
            if convert_numbers then
                local n = tonumber(ch)
                res[#res + 1] = n ~= nil and n or ch
            else
                res[#res + 1] = ch
            end
        end
        return res
    end
    local start = 1
    local sep_len = #sep
    while true do
        local pos = str:find(sep, start, true)
        local part = pos and str:sub(start, pos - 1) or str:sub(start)
        if convert_numbers then
            local n = tonumber(part)
            res[#res + 1] = n ~= nil and n or part
        else
            res[#res + 1] = part
        end
        if not pos then break end
        start = pos + sep_len
    end
    return res
end

M.band = bit.band
M.bor = bit.bor
M.bxor = bit.bxor
M.shl = bit.lshift
M.shr = bit.arshift
M.lshr = bit.rshift

return M
