-- Standalone performance monitor overlay (toggled with F4)
-- Docked top-right so it can be viewed side-by-side with the F1 Vector Glow panel
local GlowConfig = require("glow_config")

local Perf = {}

local open = false
local font_main = nil
local font_small = nil

local PANEL_W = 248
local MARGIN = 12
local HIST_LEN = 90

-- Ring buffer of recent frame times (ms) for sparkline
local hist = {}
local hist_idx = 0
for i = 1, HIST_LEN do hist[i] = 0 end

-- Smoothed phase timings (ms)
local smooth_alpha = 0.12
local t_update = 0
local t_render = 0
local t_audio = 0
local t_present = 0
local frame_ms_smooth = 0
local frame_ms_peak = 0
local peak_timer = 0

-- Per-frame accumulators (reset after each draw)
local acc_update = 0
local acc_render = 0
local acc_audio = 0
local last_present_ms = 0

-- Snapshot of render stats captured BEFORE the HUD draws itself
local snap_stats = {
    drawcalls = 0,
    canvasswitches = 0,
    shaderswitches = 0,
    texturememory = 0,
}

-- Memory & allocation rate tracking
local mem_kb = 0
local prev_mem_kb = nil
local alloc_accum_kb = 0
local alloc_timer = 0
local alloc_rate_kbs = 0

local active_cart_name = "main"
local canvas_res = 768

local function ensure_fonts()
    if not font_main then
        font_main = love.graphics.newFont(12)
        font_small = love.graphics.newFont(10)
    end
end

function Perf.isOpen()
    return open
end

function Perf.setOpen(v)
    open = v and true or false
    if open then
        prev_mem_kb = collectgarbage("count")
        alloc_accum_kb = 0
        alloc_timer = 0
        frame_ms_peak = 0
        peak_timer = 0
    end
end

function Perf.toggle()
    Perf.setOpen(not open)
    return open
end

function Perf.setContext(cart_name, res)
    active_cart_name = cart_name or "main"
    canvas_res = res or 768
end

function Perf.recordUpdate(sec)
    if not open then return end
    acc_update = acc_update + sec * 1000.0
end

function Perf.recordRender(sec)
    if not open then return end
    acc_render = acc_render + sec * 1000.0
end

function Perf.recordAudio(sec)
    if not open then return end
    acc_audio = acc_audio + sec * 1000.0
end

function Perf.recordPresent(sec)
    if not open then return end
    last_present_ms = sec * 1000.0
end

function Perf.captureStats()
    if not open then return end
    love.graphics.getStats(snap_stats)
end

function Perf.step(dt)
    if not open then return end

    local fms = (dt or 0) * 1000.0
    hist_idx = (hist_idx % HIST_LEN) + 1
    hist[hist_idx] = fms

    if frame_ms_smooth == 0 then
        frame_ms_smooth = fms
    else
        frame_ms_smooth = frame_ms_smooth + (fms - frame_ms_smooth) * smooth_alpha
    end

    if fms > frame_ms_peak then
        frame_ms_peak = fms
    end
    peak_timer = peak_timer + (dt or 0)
    if peak_timer >= 1.0 then
        frame_ms_peak = fms
        peak_timer = 0
    end

    -- Smooth phase timings
    t_update  = t_update  + (acc_update      - t_update)  * smooth_alpha
    t_render  = t_render  + (acc_render      - t_render)  * smooth_alpha
    t_audio   = t_audio   + (acc_audio       - t_audio)   * smooth_alpha
    t_present = t_present + (last_present_ms - t_present) * smooth_alpha
    acc_update = 0
    acc_render = 0
    acc_audio = 0

    -- Lua heap & allocation rate (only positive deltas count allocations, ignoring GC drops)
    mem_kb = collectgarbage("count")
    if prev_mem_kb ~= nil then
        local diff = mem_kb - prev_mem_kb
        if diff > 0 then
            alloc_accum_kb = alloc_accum_kb + diff
        end
    end
    prev_mem_kb = mem_kb

    alloc_timer = alloc_timer + (dt or 0)
    if alloc_timer >= 0.5 then
        alloc_rate_kbs = alloc_accum_kb / alloc_timer
        alloc_accum_kb = 0
        alloc_timer = 0
    end
end

local function draw_row(x, y, label, val, val_r, val_g, val_b)
    love.graphics.setFont(font_small)
    love.graphics.setColor(0.72, 0.70, 0.78, 1)
    love.graphics.print(label, x, y)
    love.graphics.setColor(val_r or 0.95, val_g or 0.94, val_b or 0.86, 1)
    local vw = font_small:getWidth(val)
    love.graphics.print(val, x + PANEL_W - 20 - vw, y)
end

function Perf.draw(ww, wh, toast_active)
    if not open then return end
    ensure_fonts()

    local px = ww - PANEL_W - MARGIN
    local py = toast_active and (MARGIN + 30) or MARGIN
    local ph = 290

    -- Semi-transparent dark backdrop matching dev UI
    love.graphics.setColor(0.03, 0.03, 0.06, 0.86)
    love.graphics.rectangle("fill", px, py, PANEL_W, ph, 5, 5)
    love.graphics.setColor(0.35, 0.82, 0.58, 0.85)
    love.graphics.setLineWidth(1.5)
    love.graphics.rectangle("line", px, py, PANEL_W, ph, 5, 5)

    local x = px + 10
    local y = py + 7

    -- Header
    love.graphics.setFont(font_main)
    love.graphics.setColor(0.45, 0.95, 0.68, 1)
    love.graphics.print("PERF MONITOR  [F4]", x, y)
    y = y + 18

    local fps = love.timer.getFPS()
    local vsync = love.window.getVSync() ~= 0
    local glow_on = GlowConfig.values.enabled
    local glow_str = glow_on and ("on (" .. GlowConfig.getPresetName() .. ")") or "off"

    -- Overview rows
    draw_row(x, y, "cart / canvas", string.format("%s  %dx%d", active_cart_name, canvas_res, canvas_res), 0.85, 0.88, 0.96)
    y = y + 14
    draw_row(x, y, "fps / avg ms", string.format("%d fps  (%.2f ms)", fps, frame_ms_smooth),
        fps >= 55 and 0.55 or 1.0, fps >= 55 and 0.95 or 0.45, fps >= 55 and 0.55 or 0.40)
    y = y + 14
    draw_row(x, y, "1s peak frame", string.format("%.2f ms", frame_ms_peak))
    y = y + 14
    draw_row(x, y, "vsync [f5]", vsync and "on" or "off (uncapped)", vsync and 0.85 or 1.0, vsync and 0.85 or 0.88, vsync and 0.90 or 0.45)
    y = y + 14
    draw_row(x, y, "crt glow [f2]", glow_str, glow_on and 1.0 or 0.65, glow_on and 0.55 or 0.65, glow_on and 0.72 or 0.72)
    y = y + 18

    -- Frame time sparkline graph (0..33.3 ms scale, with 16.7ms 60fps guide line)
    local gx, gy, gw, gh = x, y, PANEL_W - 20, 34
    love.graphics.setColor(0.08, 0.09, 0.14, 0.95)
    love.graphics.rectangle("fill", gx, gy, gw, gh, 2, 2)
    -- 16.67ms reference line (60 FPS)
    local ref_y = gy + gh - (16.67 / 33.33) * gh
    love.graphics.setColor(0.35, 0.42, 0.52, 0.7)
    love.graphics.setLineWidth(1)
    love.graphics.line(gx, ref_y, gx + gw, ref_y)

    local bar_w = gw / HIST_LEN
    for i = 1, HIST_LEN do
        local idx = ((hist_idx + i - 1) % HIST_LEN) + 1
        local v = hist[idx]
        local norm = math.min(1.0, v / 33.33)
        local bh = norm * gh
        if v > 20.0 then
            love.graphics.setColor(1.0, 0.35, 0.42, 0.95)
        elseif v > 16.8 then
            love.graphics.setColor(1.0, 0.78, 0.30, 0.95)
        else
            love.graphics.setColor(0.38, 0.90, 0.58, 0.90)
        end
        love.graphics.rectangle("fill", gx + (i - 1) * bar_w, gy + gh - bh, math.max(1, bar_w - 0.5), bh)
    end
    love.graphics.setColor(0.32, 0.52, 0.42, 0.8)
    love.graphics.rectangle("line", gx, gy, gw, gh, 2, 2)
    y = y + gh + 8

    -- CPU Phase breakdown
    love.graphics.setFont(font_small)
    love.graphics.setColor(0.55, 0.88, 0.72, 1)
    love.graphics.print("CPU PHASES (smoothed)", x, y)
    y = y + 13
    draw_row(x, y, "  game update", string.format("%.3f ms", t_update))
    y = y + 13
    draw_row(x, y, "  vector draw", string.format("%.3f ms", t_render))
    y = y + 13
    draw_row(x, y, "  audio synth", string.format("%.3f ms", t_audio))
    y = y + 13
    draw_row(x, y, "  present+glow", string.format("%.3f ms", t_present))
    y = y + 17

    -- GPU & Memory stats
    love.graphics.setColor(0.55, 0.88, 0.72, 1)
    love.graphics.print("GPU & MEMORY", x, y)
    y = y + 13
    draw_row(x, y, "  draw calls", tostring(snap_stats.drawcalls or 0))
    y = y + 13
    draw_row(x, y, "  canvas / shader", string.format("%d / %d", snap_stats.canvasswitches or 0, snap_stats.shaderswitches or 0))
    y = y + 13
    draw_row(x, y, "  vram (textures)", string.format("%.2f MB", (snap_stats.texturememory or 0) / (1024 * 1024)))
    y = y + 13
    draw_row(x, y, "  lua heap / rate", string.format("%.0f KB (+%.0f/s)", mem_kb, alloc_rate_kbs))
end

return Perf
