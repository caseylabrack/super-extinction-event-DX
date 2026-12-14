-- PICO-8 2-player input system (btn, btnp) with keyboard + gamepad + repeat delay control
local bit = require("bit")

local Input = {}

Input.LEFT  = 0
Input.RIGHT = 1
Input.UP    = 2
Input.DOWN  = 3
Input.O     = 4 -- 🅾️ (Z / C / N)
Input.X     = 5 -- ❎ (X / V / M / Space)

local key_map = {
    [0] = { -- Player 1
        [0] = { "left" },
        [1] = { "right" },
        [2] = { "up" },
        [3] = { "down" },
        [4] = { "z", "c", "n" },
        [5] = { "x", "v", "m", "space" },
    },
    [1] = { -- Player 2 (PICO-8 ESDF + A/Q/LShift/Tab)
        [0] = { "s" },
        [1] = { "f" },
        [2] = { "e" },
        [3] = { "d" },
        [4] = { "lshift", "tab" },
        [5] = { "a", "q" },
    },
}

local held = { [0] = { [0]=0, 0, 0, 0, 0, 0 }, [1] = { [0]=0, 0, 0, 0, 0, 0 } }
local down = { [0] = { [0]=false, false, false, false, false, false }, [1] = { [0]=false, false, false, false, false, false } }
local suppressed = { [0] = { [0]=false, false, false, false, false, false }, [1] = { [0]=false, false, false, false, false, false } }

-- PICO-8 30fps default btnp repeat: delay 15 frames, interval 4 frames. 255 disables repeat.
local repeat_delay = 15
local repeat_interval = 4

function Input.setRepeat(delay, interval)
    repeat_delay = delay or 15
    if interval ~= nil then repeat_interval = interval end
end

function Input.resetRepeat()
    repeat_delay = 15
    repeat_interval = 4
end

local function poll_button(p, b)
    local keys = key_map[p][b]
    for i = 1, #keys do
        if love.keyboard.isDown(keys[i]) then
            return true
        end
    end

    local joysticks = love.joystick.getJoysticks()
    local js = joysticks[p + 1]
    if js and js:isConnected() then
        if js:isGamepad() then
            local ax = js:getGamepadAxis("leftx") or 0
            local ay = js:getGamepadAxis("lefty") or 0
            if b == 0 and (js:isGamepadDown("dpleft") or ax < -0.4) then return true end
            if b == 1 and (js:isGamepadDown("dpright") or ax > 0.4) then return true end
            if b == 2 and (js:isGamepadDown("dpup") or ay < -0.4) then return true end
            if b == 3 and (js:isGamepadDown("dpdown") or ay > 0.4) then return true end
            if b == 4 and (js:isGamepadDown("a") or js:isGamepadDown("y")) then return true end
            if b == 5 and (js:isGamepadDown("b") or js:isGamepadDown("x")) then return true end
        else
            local ax = js:getAxis(1) or 0
            local ay = js:getAxis(2) or 0
            if b == 0 and ax < -0.4 then return true end
            if b == 1 and ax > 0.4 then return true end
            if b == 2 and ay < -0.4 then return true end
            if b == 3 and ay > 0.4 then return true end
            if b == 4 and js:isDown(1) then return true end
            if b == 5 and js:isDown(2) then return true end
        end
    end

    return false
end

function Input.update()
    for p = 0, 1 do
        for b = 0, 5 do
            local is_down = poll_button(p, b)
            if suppressed[p][b] then
                if not is_down then
                    suppressed[p][b] = false
                end
                down[p][b] = false
                held[p][b] = 0
            else
                down[p][b] = is_down
                if is_down then
                    held[p][b] = held[p][b] + 1
                else
                    held[p][b] = 0
                end
            end
        end
    end
end

function Input.clear()
    for p = 0, 1 do
        for b = 0, 5 do
            down[p][b] = false
            held[p][b] = 0
            suppressed[p][b] = poll_button(p, b)
        end
    end
end

function Input.btn(i, p)
    if i == nil then
        local mask = 0
        for b = 0, 5 do
            if down[0][b] then mask = bit.bor(mask, bit.lshift(1, b)) end
            if down[1][b] then mask = bit.bor(mask, bit.lshift(1, b + 8)) end
        end
        return mask
    end
    p = p or 0
    if p < 0 or p > 1 or i < 0 or i > 5 then return false end
    return down[p][i]
end

local function is_btnp(p, b)
    local h = held[p][b]
    if h == 1 then return true end
    if repeat_delay >= 255 then return false end
    local d = (repeat_delay == 0) and 15 or repeat_delay
    local iv = (repeat_interval == 0) and 4 or repeat_interval
    if h > d and ((h - d) % iv == 0) then
        return true
    end
    return false
end

function Input.btnp(i, p)
    if i == nil then
        local mask = 0
        for b = 0, 5 do
            if is_btnp(0, b) then mask = bit.bor(mask, bit.lshift(1, b)) end
            if is_btnp(1, b) then mask = bit.bor(mask, bit.lshift(1, b + 8)) end
        end
        return mask
    end
    p = p or 0
    if p < 0 or p > 1 or i < 0 or i > 5 then return false end
    return is_btnp(p, i)
end

return Input
