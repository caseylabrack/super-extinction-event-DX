-- LÖVE2D multicart host for Super Extinction Event
local Gfx   = require("p8_gfx")
local Audio = require("p8_audio")
local Input = require("p8_input")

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

-- PICO-8 style pause menu state
local paused = false
local menu_idx = 1

local function render_game_frame()
    if not active_cart then return end
    Gfx.beginFrame()
    active_cart.draw()
    Gfx.endFrame()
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

    Gfx.resetState()
    Input.resetRepeat()
    Input.clear()
    Audio.loadBank(key)

    active_cart.init(host_api)
    render_game_frame()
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
    if paused then
        menu_idx = 1
    else
        Input.clear()
    end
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
            love.window.setFullscreen(not love.window.getFullscreen())
        end,
    }
    entries[#entries + 1] = {
        label = "reset cart",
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

local function draw_pause_overlay()
    local entries = build_menu_entries()
    if menu_idx > #entries then menu_idx = #entries end
    if menu_idx < 1 then menu_idx = 1 end
    Gfx.drawOverlayMenu(entries, menu_idx)
end

function love.load()
    love.graphics.setDefaultFilter("nearest", "nearest")
    Gfx.init()
    Audio.init()
    load_cart("main", "")
end

function love.resize(w, h)
    Gfx.resize(w, h)
    render_game_frame()
end

function love.keypressed(key)
    -- Global shortcuts
    if key == "f11" or (key == "return" and (love.keyboard.isDown("lalt") or love.keyboard.isDown("ralt"))) then
        love.window.setFullscreen(not love.window.getFullscreen())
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

    -- Pause menu toggle (Esc, P, or Enter like PICO-8)
    if key == "escape" or key == "p" or (not paused and key == "return") then
        set_paused(not paused)
        return
    end

    if paused then
        local entries = build_menu_entries()
        if key == "up" or key == "w" then
            menu_idx = menu_idx - 1
            if menu_idx < 1 then menu_idx = #entries end
        elseif key == "down" or key == "s" then
            menu_idx = menu_idx + 1
            if menu_idx > #entries then menu_idx = 1 end
        elseif key == "return" or key == "space" or key == "z" or key == "x" or key == "c" or key == "v" or key == "left" or key == "right" then
            if entries[menu_idx] and entries[menu_idx].action then
                entries[menu_idx].action()
            end
        end
    end
end

function love.gamepadpressed(_, button)
    if button == "start" then
        set_paused(not paused)
        return
    end
    if paused then
        local entries = build_menu_entries()
        if button == "dpup" then
            menu_idx = menu_idx - 1
            if menu_idx < 1 then menu_idx = #entries end
        elseif button == "dpdown" then
            menu_idx = menu_idx + 1
            if menu_idx > #entries then menu_idx = 1 end
        elseif button == "a" or button == "b" or button == "x" or button == "y" then
            if entries[menu_idx] and entries[menu_idx].action then
                entries[menu_idx].action()
            end
        end
    end
end

function love.update(dt)
    if dt > 0.1 then dt = 0.1 end

    if paused then
        return
    end

    Audio.update(dt)

    accum = accum + dt
    local steps = 0
    while accum >= FIXED_DT and steps < 4 do
        Input.update()
        if active_cart then
            active_cart.update()
        end
        render_game_frame()
        accum = accum - FIXED_DT
        steps = steps + 1
    end
end

function love.draw()
    Gfx.present(paused and draw_pause_overlay or nil)
end
