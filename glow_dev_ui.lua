-- Interactive live dev/testing overlay for tuning the arcade CRT vector glow effect
local GlowConfig = require("glow_config")

local UI = {}

local open = false
local sel_idx = 1
local dragging_idx = nil
local toast_text = nil
local toast_timer = 0
local font_main = nil
local font_small = nil

-- Layout constants (native window pixels)
local PANEL_X = 12
local PANEL_Y = 12
local PANEL_W = 286
local HEADER_H = 44
local ROW_H = 22
local FOOTER_H = 54
local SLIDER_X = 126
local SLIDER_W = 104
local VAL_X = 236

local function ensure_fonts()
    if not font_main then
        font_main = love.graphics.newFont(12)
        font_small = love.graphics.newFont(10)
    end
end

function UI.isOpen()
    return open
end

function UI.setOpen(v)
    open = v and true or false
    if not open then
        dragging_idx = nil
    end
end

function UI.toggle()
    UI.setOpen(not open)
    return open
end

function UI.showToast(msg, duration)
    toast_text = tostring(msg)
    toast_timer = duration or 1.8
end

function UI.hasToast()
    return toast_text ~= nil and toast_timer > 0
end

function UI.update(dt)
    if toast_timer > 0 then
        toast_timer = toast_timer - (dt or 0)
        if toast_timer <= 0 then
            toast_timer = 0
            toast_text = nil
        end
    end
end

local function copy_config_snippet()
    local snippet = GlowConfig.serializeLua()
    if love.system and love.system.setClipboardText then
        pcall(love.system.setClipboardText, snippet)
    end
    print("--- Vector Glow Config (" .. GlowConfig.getPresetName() .. ") ---")
    print(snippet)
    UI.showToast("copied lua config to clipboard", 2.0)
end

local function panel_height()
    return HEADER_H + #GlowConfig.SCHEMA * ROW_H + FOOTER_H
end

local function slider_t_from_x(mx)
    local sx = PANEL_X + SLIDER_X
    return (mx - sx) / SLIDER_W
end

function UI.keypressed(key, on_change)
    if not open then return false end
    local count = #GlowConfig.SCHEMA
    local fine = love.keyboard.isDown("lshift") or love.keyboard.isDown("rshift")

    if key == "up" or key == "w" then
        sel_idx = sel_idx - 1
        if sel_idx < 1 then sel_idx = count end
        return true
    elseif key == "down" or key == "s" then
        sel_idx = sel_idx + 1
        if sel_idx > count then sel_idx = 1 end
        return true
    elseif key == "left" or key == "a" then
        GlowConfig.adjust(sel_idx, -1, fine)
        if on_change then on_change(GlowConfig.SCHEMA[sel_idx].key) end
        return true
    elseif key == "right" or key == "d" then
        GlowConfig.adjust(sel_idx, 1, fine)
        if on_change then on_change(GlowConfig.SCHEMA[sel_idx].key) end
        return true
    elseif key == "space" or key == "return" then
        local f = GlowConfig.SCHEMA[sel_idx]
        if f and f.type == "bool" then
            GlowConfig.adjust(sel_idx, 1, false)
            if on_change then on_change(f.key) end
        end
        return true
    elseif key == "tab" then
        local name = GlowConfig.nextPreset()
        UI.showToast("preset: " .. name)
        if on_change then on_change("preset") end
        return true
    elseif key == "backspace" or key == "0" then
        GlowConfig.resetCurrentPreset()
        UI.showToast("reset: " .. GlowConfig.getPresetName())
        if on_change then on_change("preset") end
        return true
    elseif key == "c" then
        copy_config_snippet()
        return true
    end
    return false
end

function UI.mousepressed(mx, my, button, on_change)
    if not open or button ~= 1 then return false end
    local ph = panel_height()
    if mx < PANEL_X or mx > PANEL_X + PANEL_W or my < PANEL_Y or my > PANEL_Y + ph then
        return false
    end

    -- Preset bar click (top header)
    if my >= PANEL_Y + 20 and my <= PANEL_Y + HEADER_H then
        local name = GlowConfig.nextPreset()
        UI.showToast("preset: " .. name)
        if on_change then on_change("preset") end
        return true
    end

    -- Parameter rows
    local rows_top = PANEL_Y + HEADER_H
    local rows_bot = rows_top + #GlowConfig.SCHEMA * ROW_H
    if my >= rows_top and my < rows_bot then
        local idx = math.floor((my - rows_top) / ROW_H) + 1
        if idx >= 1 and idx <= #GlowConfig.SCHEMA then
            sel_idx = idx
            local field = GlowConfig.SCHEMA[idx]
            if field.type == "bool" then
                GlowConfig.adjust(idx, 1, false)
                if on_change then on_change(field.key) end
            elseif mx >= PANEL_X + SLIDER_X - 6 and mx <= PANEL_X + SLIDER_X + SLIDER_W + 6 then
                dragging_idx = idx
                GlowConfig.setNormalized(idx, slider_t_from_x(mx))
                if on_change then on_change(field.key) end
            end
        end
        return true
    end

    -- Footer action buttons: [RESET] and [COPY LUA]
    local btn_y = rows_bot + 6
    if my >= btn_y and my <= btn_y + 20 then
        local mid_x = PANEL_X + PANEL_W * 0.5
        if mx < mid_x then
            GlowConfig.resetCurrentPreset()
            UI.showToast("reset: " .. GlowConfig.getPresetName())
            if on_change then on_change("preset") end
        else
            copy_config_snippet()
        end
        return true
    end

    return true
end

function UI.mousemoved(mx, my, on_change)
    if not open or not dragging_idx then return false end
    local field = GlowConfig.SCHEMA[dragging_idx]
    if field and field.type == "num" then
        GlowConfig.setNormalized(dragging_idx, slider_t_from_x(mx))
        if on_change then on_change(field.key) end
    end
    return true
end

function UI.mousereleased(button)
    if button == 1 and dragging_idx then
        dragging_idx = nil
        return true
    end
    return false
end

function UI.drawToastOnly(ww, wh)
    if not UI.hasToast() then return end
    ensure_fonts()
    love.graphics.setFont(font_main)
    local tw = font_main:getWidth(toast_text) + 20
    local th = 24
    local tx = ww - tw - 12
    local ty = 12
    local alpha = math.min(1.0, toast_timer * 2.5)

    love.graphics.setColor(0.04, 0.05, 0.09, 0.88 * alpha)
    love.graphics.rectangle("fill", tx, ty, tw, th, 4, 4)
    love.graphics.setColor(0.95, 0.35, 0.55, 0.90 * alpha)
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", tx, ty, tw, th, 4, 4)
    love.graphics.setColor(1, 0.96, 0.92, alpha)
    love.graphics.print(toast_text, tx + 10, ty + 5)
end

function UI.draw(ww, wh)
    ensure_fonts()
    if UI.hasToast() then
        UI.drawToastOnly(ww, wh)
    end
    if not open then return end

    local ph = panel_height()
    local cfg = GlowConfig.values

    -- Backdrop panel
    love.graphics.setColor(0.03, 0.03, 0.06, 0.86)
    love.graphics.rectangle("fill", PANEL_X, PANEL_Y, PANEL_W, ph, 5, 5)
    love.graphics.setColor(0.85, 0.25, 0.48, 0.85)
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", PANEL_X, PANEL_Y, PANEL_W, ph, 5, 5)

    -- Header title + preset selector pill
    love.graphics.setFont(font_main)
    love.graphics.setColor(1.0, 0.45, 0.65, 1)
    love.graphics.print("VECTOR CRT GLOW  [F1]", PANEL_X + 10, PANEL_Y + 5)

    local pill_y = PANEL_Y + 22
    love.graphics.setColor(0.12, 0.08, 0.16, 0.95)
    love.graphics.rectangle("fill", PANEL_X + 8, pill_y, PANEL_W - 16, 18, 3, 3)
    love.graphics.setColor(0.55, 0.32, 0.52, 0.9)
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", PANEL_X + 8, pill_y, PANEL_W - 16, 18, 3, 3)
    love.graphics.setFont(font_small)
    love.graphics.setColor(0.95, 0.92, 0.72, 1)
    love.graphics.print("preset: " .. GlowConfig.getPresetName() .. "   (tab / click)", PANEL_X + 14, pill_y + 3)

    -- Parameter rows
    local rows_top = PANEL_Y + HEADER_H
    for i, field in ipairs(GlowConfig.SCHEMA) do
        local ry = rows_top + (i - 1) * ROW_H
        local selected = (i == sel_idx)

        if selected then
            love.graphics.setColor(0.45, 0.14, 0.28, 0.55)
            love.graphics.rectangle("fill", PANEL_X + 5, ry + 1, PANEL_W - 10, ROW_H - 2, 3, 3)
        end

        love.graphics.setFont(font_main)
        if selected then
            love.graphics.setColor(1.0, 0.95, 0.88, 1)
        else
            love.graphics.setColor(0.76, 0.72, 0.80, 1)
        end
        love.graphics.print((selected and ">" or " ") .. field.label, PANEL_X + 8, ry + 4)

        if field.type == "bool" then
            local on = cfg[field.key]
            local bx = PANEL_X + SLIDER_X
            love.graphics.setColor(on and 0.16 or 0.18, on and 0.55 or 0.12, on and 0.32 or 0.18, 0.95)
            love.graphics.rectangle("fill", bx, ry + 4, 42, 14, 3, 3)
            love.graphics.setColor(1, 0.96, 0.92, 1)
            love.graphics.setFont(font_small)
            love.graphics.print(on and " ON" or "OFF", bx + 11, ry + 5)
        else
            local v = cfg[field.key] or field.min
            local t = (v - field.min) / (field.max - field.min)
            if t < 0 then t = 0 elseif t > 1 then t = 1 end

            local sx = PANEL_X + SLIDER_X
            local sy = ry + 8
            -- Track
            love.graphics.setColor(0.20, 0.18, 0.26, 1)
            love.graphics.rectangle("fill", sx, sy, SLIDER_W, 6, 2, 2)
            -- Filled bar
            if selected then
                love.graphics.setColor(1.0, 0.40, 0.62, 1)
            else
                love.graphics.setColor(0.55, 0.82, 0.45, 0.9)
            end
            love.graphics.rectangle("fill", sx, sy, SLIDER_W * t, 6, 2, 2)
            -- Thumb
            love.graphics.setColor(1, 0.98, 0.92, 1)
            love.graphics.rectangle("fill", sx + SLIDER_W * t - 2, sy - 2, 4, 10, 1, 1)

            love.graphics.setFont(font_small)
            love.graphics.setColor(0.95, 0.93, 0.85, 1)
            love.graphics.print(GlowConfig.formatValue(field), PANEL_X + VAL_X, ry + 5)
        end
    end

    -- Footer buttons + quick hotkey legend
    local foot_y = rows_top + #GlowConfig.SCHEMA * ROW_H + 6
    local bw = (PANEL_W - 24) * 0.5

    love.graphics.setColor(0.18, 0.12, 0.20, 0.95)
    love.graphics.rectangle("fill", PANEL_X + 8, foot_y, bw, 20, 3, 3)
    love.graphics.rectangle("fill", PANEL_X + 16 + bw, foot_y, bw, 20, 3, 3)
    love.graphics.setColor(0.65, 0.35, 0.52, 0.9)
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", PANEL_X + 8, foot_y, bw, 20, 3, 3)
    love.graphics.rectangle("line", PANEL_X + 16 + bw, foot_y, bw, 20, 3, 3)

    love.graphics.setFont(font_small)
    love.graphics.setColor(0.95, 0.92, 0.95, 1)
    love.graphics.print("reset [bksp]", PANEL_X + 34, foot_y + 4)
    love.graphics.print("copy lua [c]", PANEL_X + 42 + bw, foot_y + 4)

    love.graphics.setColor(0.62, 0.58, 0.68, 1)
    love.graphics.print("f2: glow on/off   f3: preset   shift: fine", PANEL_X + 12, foot_y + 26)
end

return UI
