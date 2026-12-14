-- LÖVE2D multicart host for Super Extinction Event
local ok_cfg, build_cfg = pcall(require, "build_config")
local IS_RELEASE = ok_cfg and type(build_cfg) == "table" and build_cfg.release == true

local Gfx        = require("p8_gfx")
local Audio      = require("p8_audio")
local Input      = require("p8_input")
local Shared     = require("shared")
local GlowConfig = require("glow_config")
local GlowUI     = (not IS_RELEASE) and require("glow_dev_ui") or nil
local PerfHUD    = (not IS_RELEASE) and require("perf_hud") or nil

local CARTS = {
    ["main"]                   = require("cart_main"),
    ["super-extinction-event"] = require("cart_game"),
    ["crown"]                  = require("cart_crown"),
    ["diamond"]                = require("cart_diamond"),
}

-- All 4 carts use PICO-8's 30 Hz _update() loop
local FIXED_DT = 1 / 30
local accum = 0

local active_cart_name = "main"
local active_cart = nil
local current_param = ""
local menuitems = {}
local load_gen = 0

-- PICO-8 style pause menu state
local paused = false
local menu_idx = 1
local joy_menu_dir = 0
local joy_menu_timer = 0
local JOY_REPEAT_DELAY = 0.35
local JOY_REPEAT_RATE  = 0.12

local function render_game_frame()
    if not active_cart then return end
    local t0 = (PerfHUD and PerfHUD.isOpen()) and love.timer.getTime() or nil
    Gfx.beginFrame()
    active_cart.draw()
    Gfx.endFrame()
    if t0 then
        PerfHUD.recordRender(love.timer.getTime() - t0)
    end
end

local host_api

local function normalize_cart_name(name)
    name = tostring(name or "main")
    name = name:gsub("%.p8$", "")
    return name
end

local function load_cart(name, param)
    local key = normalize_cart_name(name)
    local cart = CARTS[key]
    if not cart then
        error("Unknown cart: " .. tostring(name))
    end
    active_cart_name = key
    active_cart = cart
    current_param = (param ~= nil) and tostring(param) or ""
    menuitems = {}
    accum = 0
    load_gen = load_gen + 1
    local my_gen = load_gen

    Gfx.resetState()
    Input.resetRepeat()
    Input.clear()
    Audio.loadBank(key)

    active_cart.init(host_api)
    if PerfHUD then
        PerfHUD.setContext(active_cart_name, select(4, Gfx.getViewport()))
    end
    -- Match PICO-8 lifecycle (_init -> _update -> _draw) so first frame is always updated
    if load_gen == my_gen and active_cart then
        active_cart.update()
    end
    if load_gen == my_gen then
        render_game_frame()
    end
end

host_api = {
    load = function(name, param)
        load_cart(name, param)
    end,
    stat6 = function()
        return current_param
    end,
    menuitem = function(idx, label, cb)
        if idx < 1 or idx > 5 then return end
        if label == nil then
            menuitems[idx] = nil
        else
            menuitems[idx] = { label = label, callback = cb }
        end
    end,
}

local function set_paused(p)
    if paused == p then return end
    paused = p
    Audio.setPaused(paused)
    joy_menu_dir = 0
    joy_menu_timer = 0
    if paused then
        menu_idx = 1
    else
        Input.clear()
    end
end

local function on_glow_change(changed_key)
    if (changed_key == "persistence" or changed_key == "preset" or changed_key == "enabled")
        and (not GlowConfig.values.enabled or (GlowConfig.values.persistence or 0) <= 0.001) then
        Gfx.clearPersistence()
    end
    if changed_key == "line_weight" or changed_key == "preset" then
        render_game_frame()
    end
end

local SETTINGS_FILE = "settings.cfg"

local function save_fullscreen_pref(fs)
    pcall(love.filesystem.write, SETTINGS_FILE, "fullscreen=" .. (fs and "true" or "false") .. "\n")
end

local function sync_mouse_visibility()
    if not love.mouse then return end
    local show = (not love.window.getFullscreen()) or (GlowUI and GlowUI.isOpen()) or false
    love.mouse.setVisible(show)
end

local function toggle_fullscreen()
    love.window.setFullscreen(not love.window.getFullscreen())
    local fs = love.window.getFullscreen()
    save_fullscreen_pref(fs)
    sync_mouse_visibility()
end

local function build_menu_entries()
    local entries = {}
    entries[#entries + 1] = {
        label = "continue",
        action = function()
            set_paused(false)
        end,
    }
    for i = 1, 5 do
        local item = menuitems[i]
        if item then
            entries[#entries + 1] = {
                label = item.label,
                action = function()
                    local keep_open = item.callback and item.callback()
                    if not keep_open then
                        set_paused(false)
                    end
                end,
            }
        end
    end
    entries[#entries + 1] = {
        label = Audio.isMuted() and "sound: off" or "sound: on",
        action = function()
            Audio.toggleMute()
        end,
    }
    entries[#entries + 1] = {
        label = love.window.getFullscreen() and "windowed" or "fullscreen",
        action = function()
            toggle_fullscreen()
        end,
    }
    entries[#entries + 1] = {
        label = "reset",
        action = function()
            set_paused(false)
            load_cart(active_cart_name, current_param)
        end,
    }
    entries[#entries + 1] = {
        label = "quit",
        action = function()
            love.event.quit()
        end,
    }
    return entries
end

local function move_pause_menu(delta)
    local entries = build_menu_entries()
    menu_idx = menu_idx + delta
    if menu_idx < 1 then
        menu_idx = #entries
    elseif menu_idx > #entries then
        menu_idx = 1
    end
end

local function poll_pause_joystick_dir()
    if not love.joystick then return 0 end
    local joysticks = love.joystick.getJoysticks()
    for i = 1, #joysticks do
        local js = joysticks[i]
        if js and js:isConnected() then
            local ay = js:isGamepad() and (js:getGamepadAxis("lefty") or 0) or (js:getAxis(2) or 0)
            if ay < -0.5 then return -1 end
            if ay > 0.5 then return 1 end
        end
    end
    return 0
end

local function draw_pause_overlay()
    local entries = build_menu_entries()
    if menu_idx > #entries then menu_idx = #entries end
    if menu_idx < 1 then menu_idx = 1 end
    Gfx.drawOverlayMenu(entries, menu_idx, Shared.vstring)
end

function love.load()
    love.graphics.setDefaultFilter("nearest", "nearest")
    love.keyboard.setKeyRepeat(true)
    sync_mouse_visibility()
    Gfx.init()
    Audio.init()
    load_cart("main", "")
end

function love.resize(w, h)
    sync_mouse_visibility()
    Gfx.resize(w, h)
    if PerfHUD then
        PerfHUD.setContext(active_cart_name, select(4, Gfx.getViewport()))
    end
    render_game_frame()
end

function love.keypressed(key, scancode, isrepeat)
    -- Global shortcuts (non-repeating toggles)
    if not isrepeat then
        if not IS_RELEASE then
            if key == "f1" or key == "`" then
                local now_open = GlowUI.toggle()
                if not now_open then Input.clear() end
                sync_mouse_visibility()
                return
            end
            if key == "f2" then
                GlowConfig.values.enabled = not GlowConfig.values.enabled
                on_glow_change("enabled")
                GlowUI.showToast(GlowConfig.values.enabled and "vector glow: on" or "vector glow: off")
                return
            end
            if key == "f3" then
                local name = GlowConfig.nextPreset()
                on_glow_change("preset")
                GlowUI.showToast("preset: " .. name)
                return
            end
            if key == "f4" then
                PerfHUD.toggle()
                return
            end
            if key == "f5" then
                local next_vsync = (love.window.getVSync() == 0) and 1 or 0
                love.window.setVSync(next_vsync)
                GlowUI.showToast(next_vsync ~= 0 and "vsync: on" or "vsync: off (uncapped)")
                return
            end
        end
        if key == "f11" or (key == "return" and (love.keyboard.isDown("lalt") or love.keyboard.isDown("ralt"))) then
            toggle_fullscreen()
            return
        end
        if key == "m" and (love.keyboard.isDown("lctrl") or love.keyboard.isDown("rctrl")) then
            Audio.toggleMute()
            return
        end
        if key == "r" and (love.keyboard.isDown("lctrl") or love.keyboard.isDown("rctrl")) then
            set_paused(false)
            load_cart(active_cart_name, current_param)
            return
        end
    end

    -- Dev overlay takes priority over game/pause navigation when open
    if GlowUI and GlowUI.isOpen() then
        if key == "escape" and not isrepeat then
            GlowUI.setOpen(false)
            Input.clear()
            sync_mouse_visibility()
            return
        end
        if GlowUI.keypressed(key, on_glow_change) then
            return
        end
    end

    -- Pause menu toggle (Esc, P, or Enter like PICO-8)
    if not isrepeat and (key == "escape" or key == "p" or (not paused and key == "return")) then
        set_paused(not paused)
        return
    end

    if paused then
        if key == "up" or key == "w" then
            move_pause_menu(-1)
        elseif key == "down" or key == "s" then
            move_pause_menu(1)
        elseif not isrepeat and (key == "return" or key == "space" or key == "z" or key == "x" or key == "c" or key == "v" or key == "left" or key == "right") then
            local entries = build_menu_entries()
            if entries[menu_idx] and entries[menu_idx].action then
                entries[menu_idx].action()
            end
        end
    end
end

function love.mousepressed(x, y, button)
    if GlowUI then GlowUI.mousepressed(x, y, button, on_glow_change) end
end

function love.mousemoved(x, y)
    if GlowUI then GlowUI.mousemoved(x, y, on_glow_change) end
end

function love.mousereleased(_, _, button)
    if GlowUI then GlowUI.mousereleased(button) end
end

function love.gamepadpressed(_, button)
    if button == "start" then
        set_paused(not paused)
        return
    end
    if paused then
        if button == "dpup" then
            move_pause_menu(-1)
        elseif button == "dpdown" then
            move_pause_menu(1)
        elseif button == "a" or button == "b" or button == "x" or button == "y" then
            local entries = build_menu_entries()
            if entries[menu_idx] and entries[menu_idx].action then
                entries[menu_idx].action()
            end
        end
    end
end

function love.joystickpressed(js, button)
    if js:isGamepad() then return end
    if paused and (button == 1 or button == 2) then
        local entries = build_menu_entries()
        if entries[menu_idx] and entries[menu_idx].action then
            entries[menu_idx].action()
        end
    end
end

function love.update(dt)
    if PerfHUD then PerfHUD.step(dt) end
    if dt > 0.1 then dt = 0.1 end

    Gfx.stepGlowTime(dt)
    if GlowUI then GlowUI.update(dt) end

    if paused then
        local dir = poll_pause_joystick_dir()
        if dir == 0 then
            joy_menu_dir = 0
            joy_menu_timer = 0
        elseif dir ~= joy_menu_dir then
            joy_menu_dir = dir
            joy_menu_timer = JOY_REPEAT_DELAY
            move_pause_menu(dir)
        else
            joy_menu_timer = joy_menu_timer - dt
            if joy_menu_timer <= 0 then
                joy_menu_timer = JOY_REPEAT_RATE
                move_pause_menu(dir)
            end
        end
        return
    end

    local ta = (PerfHUD and PerfHUD.isOpen()) and love.timer.getTime() or nil
    Audio.update(dt)
    if ta then
        PerfHUD.recordAudio(love.timer.getTime() - ta)
    end

    accum = accum + dt
    local steps = 0
    while accum >= FIXED_DT and steps < 4 do
        if not (GlowUI and GlowUI.isOpen()) then
            Input.update()
        else
            Input.clear()
        end
        local gen = load_gen
        if active_cart then
            local tu = (PerfHUD and PerfHUD.isOpen()) and love.timer.getTime() or nil
            active_cart.update()
            if tu then
                PerfHUD.recordUpdate(love.timer.getTime() - tu)
            end
        end
        if load_gen ~= gen then
            -- Cart switched during update(); its first update+draw already ran cleanly
            break
        end
        render_game_frame()
        accum = accum - FIXED_DT
        steps = steps + 1
    end
end

function love.draw()
    local dev_fn = nil
    if not IS_RELEASE then
        local perf_open = PerfHUD.isOpen()
        local t0 = perf_open and love.timer.getTime() or nil
        local need_dev = GlowUI.isOpen() or GlowUI.hasToast() or perf_open
        if need_dev then
            dev_fn = function(ww, wh)
                if perf_open then
                    PerfHUD.captureStats()
                    if t0 then
                        PerfHUD.recordPresent(love.timer.getTime() - t0)
                    end
                end
                if GlowUI.isOpen() then
                    GlowUI.draw(ww, wh)
                elseif GlowUI.hasToast() then
                    GlowUI.drawToastOnly(ww, wh)
                end
                if perf_open then
                    PerfHUD.draw(ww, wh, GlowUI.hasToast())
                end
            end
        end
    end
    Gfx.present(paused and draw_pause_overlay or nil, dev_fn)
end
