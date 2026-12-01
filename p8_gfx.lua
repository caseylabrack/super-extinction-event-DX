-- High-resolution GPU vector renderer for Super Extinction Event
-- Renders all line-based vector artwork natively at window resolution with a bold,
-- crisp vector lineweight (~2x Zaag's light lineweight), batched polyline joins,
-- zero-length dot rendering (for vector punctuation), and full 32-color PICO-8 palette
-- support (standard 0..15 + secret extended 128..143 via display palette pal(..., 1)).

local bit        = require("bit")
local Font       = require("p8_font")
local GlowConfig = require("glow_config")

local floor = math.floor
local ceil  = math.ceil
local min   = math.min
local max   = math.max
local band  = bit.band

local G = {}

local LOGICAL_W, LOGICAL_H = 128, 128

-- Official PICO-8 32-color palette: 0..15 standard + 128..143 secret extended
local PALETTE_RGB = {
    -- Standard 0..15
    [0]   = {   0/255,   0/255,   0/255 },
    [1]   = {  29/255,  43/255,  83/255 },
    [2]   = { 126/255,  37/255,  83/255 },
    [3]   = {   0/255, 135/255,  81/255 },
    [4]   = { 171/255,  82/255,  54/255 },
    [5]   = {  95/255,  87/255,  79/255 },
    [6]   = { 194/255, 195/255, 199/255 },
    [7]   = { 255/255, 241/255, 232/255 },
    [8]   = { 255/255,   0/255,  77/255 },
    [9]   = { 255/255, 163/255,   0/255 },
    [10]  = { 255/255, 236/255,  39/255 },
    [11]  = {   0/255, 228/255,  54/255 },
    [12]  = {  41/255, 173/255, 255/255 },
    [13]  = { 131/255, 118/255, 156/255 },
    [14]  = { 255/255, 119/255, 168/255 },
    [15]  = { 255/255, 204/255, 170/255 },
    -- Secret extended 128..143
    [128] = {  41/255,  24/255,  20/255 },
    [129] = {  17/255,  29/255,  53/255 },
    [130] = {  66/255,  33/255,  54/255 },
    [131] = {  18/255,  83/255,  89/255 },
    [132] = { 116/255,  47/255,  41/255 },
    [133] = {  73/255,  51/255,  59/255 },
    [134] = { 162/255, 136/255, 121/255 },
    [135] = { 243/255, 239/255, 125/255 },
    [136] = { 190/255,  18/255,  80/255 },
    [137] = { 255/255, 108/255,  36/255 },
    [138] = { 168/255, 231/255,  46/255 },
    [139] = {   0/255, 181/255,  67/255 },
    [140] = {   6/255,  90/255, 181/255 },
    [141] = { 117/255,  70/255, 101/255 },
    [142] = { 255/255, 110/255,  89/255 },
    [143] = { 255/255, 157/255, 129/255 },
}

local canvas = nil
local canvas_size = 768
local scale_factor = canvas_size / LOGICAL_W
local in_frame = false

-- Arcade CRT vector glow / phosphor persistence buffers & shaders
local persist_a, persist_b = nil, nil
local persist_idx = 0
local tight_a, tight_b = nil, nil
local wide_a, wide_b = nil, nil
local pause_canvas = nil
local persist_shader = nil
local extract_shader = nil
local blur_shader = nil
local composite_shader = nil
local glow_ready = false
local glow_time = 0

-- Bitmap font atlas for cprint score popups & pause menu
local font_atlas = nil
local font_quads = {}

-- Draw & display palettes
local draw_pal = {}
local disp_pal = {}
local cur_col = 6
local cam_x, cam_y = 0, 0
local clip_active = false
local clip_x0, clip_y0, clip_x1, clip_y1 = 0, 0, LOGICAL_W, LOGICAL_H
local cur_cursor_x, cur_cursor_y = 0, 0

-- Polyline batching for clean continuous vector strokes & joins
local poly_pts = {}
local poly_count = 0
local poly_col = 6
local last_line_x, last_line_y = 0, 0
local has_last_line = false

-- Vector lineweight driven live by GlowConfig (~3.1px at 768x768 by default)
local function get_line_width()
    local w = GlowConfig.values.line_weight or 0.54
    local px = max(1.2, min(10.0, scale_factor * w))
    return px / scale_factor
end

local function get_point_radius()
    local w = GlowConfig.values.line_weight or 0.54
    local px = max(1.0, min(6.4, scale_factor * w * 0.63))
    return px / scale_factor
end

local function normalize_pal_val(v)
    v = floor(v or 0)
    if v >= 128 and v <= 143 then return v end
    if v < 0 and v >= -16 then return 144 + v end
    return band(v, 15)
end

local function reset_pal_draw()
    for i = 0, 15 do draw_pal[i] = i end
end

local function reset_pal_disp()
    for i = 0, 15 do disp_pal[i] = i end
end

reset_pal_draw()
reset_pal_disp()

local function resolve_rgb(c)
    local idx = draw_pal[band(floor(c or 0), 15)]
    local final_idx = disp_pal[band(idx, 15)]
    local rgb = PALETTE_RGB[final_idx] or PALETTE_RGB[0]
    return rgb[1], rgb[2], rgb[3]
end

local function set_draw_color(c)
    local r, g, b = resolve_rgb(c)
    love.graphics.setColor(r, g, b, 1)
end

local function flush_poly()
    if poly_count == 0 then return end
    if in_frame then
        set_draw_color(poly_col)
        local lw = get_line_width()
        love.graphics.setLineWidth(lw)
        if poly_count >= 4 then
            -- Deduplicate consecutive coincident/near-coincident vertices so LÖVE's
            -- polyline triangulator never divides by zero on zero-length segments
            local pts = { poly_pts[1], poly_pts[2] }
            local n = 2
            local lx, ly = poly_pts[1], poly_pts[2]
            for i = 3, poly_count, 2 do
                local x, y = poly_pts[i], poly_pts[i + 1]
                local dx, dy = x - lx, y - ly
                if dx * dx + dy * dy > 1e-6 then
                    n = n + 1
                    pts[n] = x
                    n = n + 1
                    pts[n] = y
                    lx, ly = x, y
                end
            end

            if n == 2 then
                -- Zero-length segment (e.g. vector font '.' / ':' / '!') as sharp square
                local r = lw * 0.5
                love.graphics.rectangle("fill", pts[1] - r, pts[2] - r, r * 2, r * 2)
            else
                -- Detect closed loop (last vertex coincides with first) so the closing corner
                -- gets a true sharp miter join via polygon("line", ...)
                local cdx = pts[n - 1] - pts[1]
                local cdy = pts[n] - pts[2]
                if n >= 8 and (cdx * cdx + cdy * cdy) <= 1e-6 then
                    pts[n] = nil
                    pts[n - 1] = nil
                    love.graphics.polygon("line", pts)
                else
                    love.graphics.line(pts)
                end
            end
        end
    end
    poly_count = 0
end

local function apply_transform()
    if not in_frame then return end
    love.graphics.origin()
    love.graphics.scale(scale_factor, scale_factor)
    love.graphics.translate(-cam_x, -cam_y)
end

local function apply_scissor()
    if not in_frame then return end
    if not clip_active then
        love.graphics.setScissor()
    else
        local sx = max(0, floor(clip_x0 * scale_factor))
        local sy = max(0, floor(clip_y0 * scale_factor))
        local sw = max(0, ceil((clip_x1 - clip_x0) * scale_factor))
        local sh = max(0, ceil((clip_y1 - clip_y0) * scale_factor))
        love.graphics.setScissor(sx, sy, sw, sh)
    end
end

local function new_hdr_canvas(w, h)
    local ok, c = pcall(love.graphics.newCanvas, w, h, { format = "rgba16f" })
    if not ok or not c then
        c = love.graphics.newCanvas(w, h)
    end
    c:setFilter("linear", "linear")
    c:setWrap("clamp", "clamp")
    return c
end

local function clear_canvas_black(c)
    if not c then return end
    love.graphics.push("all")
    love.graphics.setCanvas(c)
    love.graphics.clear(0, 0, 0, 1)
    love.graphics.setCanvas()
    love.graphics.pop()
end

local function build_glow_shaders()
    if glow_ready then return end

    local ok1, sh1 = pcall(love.graphics.newShader, [[
        extern Image prev_tex;
        extern number decay;
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec3 cur = Texel(tex, tc).rgb;
            vec3 prev = Texel(prev_tex, tc).rgb * decay;
            prev = max(prev - vec3(0.004), vec3(0.0));
            return vec4(max(cur, prev), 1.0);
        }
    ]])

    local ok2, sh2 = pcall(love.graphics.newShader, [[
        extern number threshold;
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec3 c = Texel(tex, tc).rgb;
            float luma = max(c.r, max(c.g, c.b));
            float knee = 0.16;
            float soft = clamp((luma - threshold + knee) / (2.0 * knee), 0.0, 1.0);
            float contrib = max(luma - threshold, 0.0) + soft * soft * knee * 0.5;
            float s = (luma > 0.0001) ? (contrib / luma) : 0.0;
            return vec4(c * s, 1.0);
        }
    ]])

    local ok3, sh3 = pcall(love.graphics.newShader, [[
        extern vec2 dir;
        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec3 sum = Texel(tex, tc).rgb * 0.19648255;
            vec2 d1 = dir * 1.4117647;
            vec2 d2 = dir * 3.2941176;
            vec2 d3 = dir * 5.1764706;
            sum += (Texel(tex, tc + d1).rgb + Texel(tex, tc - d1).rgb) * 0.29690696;
            sum += (Texel(tex, tc + d2).rgb + Texel(tex, tc - d2).rgb) * 0.09447039;
            sum += (Texel(tex, tc + d3).rgb + Texel(tex, tc - d3).rgb) * 0.01038136;
            return vec4(sum, 1.0);
        }
    ]])

    local ok4, sh4 = pcall(love.graphics.newShader, [[
        extern Image tight_tex;
        extern Image wide_tex;
        extern number core_boost;
        extern number core_white_mix;
        extern number tight_intensity;
        extern number wide_intensity;
        extern number bg_glow;
        extern number vignette;
        extern number flicker_mul;

        vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
            vec3 raw = Texel(tex, tc).rgb;
            vec3 tight = Texel(tight_tex, tc).rgb;
            vec3 wide = Texel(wide_tex, tc).rgb;

            // Hot CRT beam core: bright saturated lines get a luminous white-hot center
            float peak = max(raw.r, max(raw.g, raw.b));
            float hot = smoothstep(0.18, 0.95, peak) * core_white_mix;
            vec3 core = mix(raw, vec3(peak), hot) * core_boost;

            // Dual-scale phosphor halo + CRT glass halation + subtle ambient tube scatter
            vec3 glow = tight * tight_intensity + wide * wide_intensity;
            vec3 ambient = wide * bg_glow;

            vec3 col = (core + glow + ambient) * flicker_mul;

            // Gentle filmic roll-off keeps overlapping phosphor glows radiant without flat clipping
            col = col / (vec3(1.0) + col * 0.22);

            // Subtle radial CRT tube edge vignette
            vec2 uv = tc * 2.0 - vec2(1.0);
            float r2 = dot(uv, uv);
            float vig = 1.0 - vignette * smoothstep(0.35, 1.45, r2);
            col *= clamp(vig, 0.15, 1.0);

            return vec4(clamp(col, 0.0, 1.0), 1.0);
        }
    ]])

    if ok1 and ok2 and ok3 and ok4 then
        persist_shader = sh1
        extract_shader = sh2
        blur_shader = sh3
        composite_shader = sh4
        glow_ready = true
    end
end

local function build_canvas(size)
    size = max(384, min(2048, floor(size)))
    if canvas and canvas_size == size then return end
    if canvas then canvas:release() end
    if persist_a then persist_a:release() end
    if persist_b then persist_b:release() end
    if tight_a then tight_a:release() end
    if tight_b then tight_b:release() end
    if wide_a then wide_a:release() end
    if wide_b then wide_b:release() end
    if pause_canvas then pause_canvas:release() end

    local ok, c = pcall(love.graphics.newCanvas, size, size, { msaa = 4 })
    if not ok or not c then
        c = love.graphics.newCanvas(size, size)
    end
    c:setFilter("linear", "linear")
    c:setWrap("clamp", "clamp")
    canvas = c
    canvas_size = size
    scale_factor = canvas_size / LOGICAL_W

    local okp, pc = pcall(love.graphics.newCanvas, size, size, { msaa = 4 })
    if not okp or not pc then
        pc = love.graphics.newCanvas(size, size)
    end
    pc:setFilter("linear", "linear")
    pc:setWrap("clamp", "clamp")
    pause_canvas = pc

    local half = max(128, floor(size / 2))
    local quarter = max(64, floor(size / 4))
    persist_a = new_hdr_canvas(size, size)
    persist_b = new_hdr_canvas(size, size)
    tight_a = new_hdr_canvas(half, half)
    tight_b = new_hdr_canvas(half, half)
    wide_a = new_hdr_canvas(quarter, quarter)
    wide_b = new_hdr_canvas(quarter, quarter)
    persist_idx = 0
    clear_canvas_black(persist_a)
    clear_canvas_black(persist_b)
    clear_canvas_black(tight_a)
    clear_canvas_black(wide_a)
end

local function update_persistence()
    if not glow_ready or not persist_a or not persist_b or not canvas then return end
    local cfg = GlowConfig.values
    local prev = (persist_idx == 0) and persist_a or persist_b
    local dst  = (persist_idx == 0) and persist_b or persist_a
    local decay = (cfg.enabled and (cfg.persistence or 0) > 0.001) and cfg.persistence or 0.0

    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setScissor()
    love.graphics.setBlendMode("replace", "premultiplied")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setCanvas(dst)
    if decay > 0 then
        love.graphics.setShader(persist_shader)
        persist_shader:send("prev_tex", prev)
        persist_shader:send("decay", decay)
        love.graphics.draw(canvas, 0, 0)
        love.graphics.setShader()
    else
        love.graphics.draw(canvas, 0, 0)
    end
    love.graphics.setCanvas()
    love.graphics.pop()

    persist_idx = 1 - persist_idx
end

local function get_active_persist()
    return (persist_idx == 0) and persist_a or persist_b
end

local function run_bloom_passes(src)
    local cfg = GlowConfig.values
    local res_scale = canvas_size / 768.0
    local half = tight_a:getWidth()
    local quarter = wide_a:getWidth()

    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setScissor()
    love.graphics.setBlendMode("replace", "premultiplied")
    love.graphics.setColor(1, 1, 1, 1)

    -- 1. Extract bright phosphor energy into half-res tight buffer
    love.graphics.setCanvas(tight_a)
    love.graphics.setShader(extract_shader)
    extract_shader:send("threshold", cfg.threshold or 0.0)
    love.graphics.draw(src, 0, 0, 0, half / canvas_size, half / canvas_size)

    -- 2. Tight separable Gaussian blur (inner halo)
    local tr = max(0.25, (cfg.tight_radius or 2.75) * res_scale * 0.35)
    love.graphics.setShader(blur_shader)
    blur_shader:send("dir", { tr / half, 0 })
    love.graphics.setCanvas(tight_b)
    love.graphics.draw(tight_a, 0, 0)

    blur_shader:send("dir", { 0, tr / half })
    love.graphics.setCanvas(tight_a)
    love.graphics.draw(tight_b, 0, 0)

    -- 3. Downsample pre-filtered tight buffer into quarter-res wide buffer
    love.graphics.setShader()
    love.graphics.setCanvas(wide_a)
    love.graphics.draw(tight_a, 0, 0, 0, quarter / half, quarter / half)

    -- 4. Two-pass wide separable Gaussian blur (soft CRT glass halation)
    local wr = max(0.5, (cfg.wide_radius or 8.5) * res_scale * 0.22)
    love.graphics.setShader(blur_shader)
    for pass = 1, 2 do
        local mult = (pass == 1) and 0.75 or 1.25
        blur_shader:send("dir", { (wr * mult) / quarter, 0 })
        love.graphics.setCanvas(wide_b)
        love.graphics.draw(wide_a, 0, 0)

        blur_shader:send("dir", { 0, (wr * mult) / quarter })
        love.graphics.setCanvas(wide_a)
        love.graphics.draw(wide_b, 0, 0)
    end

    love.graphics.setShader()
    love.graphics.setCanvas()
    love.graphics.pop()
end

local function compose_overlay_source(base_src, overlay_fn)
    if not overlay_fn or not pause_canvas then
        return base_src
    end
    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setScissor()
    love.graphics.setCanvas({ pause_canvas, stencil = true })
    love.graphics.clear(0, 0, 0, 1)
    love.graphics.setBlendMode("alpha")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(base_src, 0, 0)

    love.graphics.scale(scale_factor, scale_factor)
    love.graphics.setLineStyle("smooth")
    love.graphics.setLineJoin("miter")
    love.graphics.setLineWidth(get_line_width())
    overlay_fn()

    love.graphics.setCanvas()
    love.graphics.pop()
    return pause_canvas
end

local function draw_composited(ox, oy, draw_scale, overlay_fn)
    local cfg = GlowConfig.values
    if glow_ready and cfg.enabled then
        local base_src = get_active_persist() or canvas
        local src = compose_overlay_source(base_src, overlay_fn)
        run_bloom_passes(src)

        local flk = cfg.flicker or 0.0
        local flicker_mul = 1.0
        if flk > 0.0001 then
            local wave = math.sin(glow_time * 47.0) * 0.55 + math.sin(glow_time * 113.0) * 0.45
            flicker_mul = 1.0 + wave * flk
        end

        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.setShader(composite_shader)
        composite_shader:send("tight_tex", tight_a)
        composite_shader:send("wide_tex", wide_a)
        composite_shader:send("core_boost", cfg.core_boost or 1.25)
        composite_shader:send("core_white_mix", cfg.core_white_mix or 0.28)
        composite_shader:send("tight_intensity", cfg.tight_intensity or 0.85)
        composite_shader:send("wide_intensity", cfg.wide_intensity or 0.65)
        composite_shader:send("bg_glow", cfg.bg_glow or 0.06)
        composite_shader:send("vignette", cfg.vignette or 0.22)
        composite_shader:send("flicker_mul", flicker_mul)
        love.graphics.draw(src, ox, oy, 0, draw_scale, draw_scale)
        love.graphics.setShader()
    else
        local src = compose_overlay_source(canvas, overlay_fn)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(src, ox, oy, 0, draw_scale, draw_scale)
    end
end

local function build_font_atlas()
    local aw, ah = 128, 128
    local adata = love.image.newImageData(aw, ah, "rgba8")
    for code, glyph in pairs(Font.compiled) do
        local gx = (code % 16) * 8
        local gy = floor(code / 16) * 8
        local pts = glyph.pts
        for p = 1, #pts do
            adata:setPixel(gx + pts[p][1], gy + pts[p][2], 1, 1, 1, 1)
        end
    end
    font_atlas = love.graphics.newImage(adata)
    font_atlas:setFilter("nearest", "nearest")
    adata:release()

    font_quads = {}
    for code, glyph in pairs(Font.compiled) do
        local gx = (code % 16) * 8
        local gy = floor(code / 16) * 8
        font_quads[code] = love.graphics.newQuad(gx, gy, glyph.w, 6, aw, ah)
    end
end

function G.init()
    local ww, wh = love.graphics.getDimensions()
    build_glow_shaders()
    build_canvas(min(ww, wh))
    build_font_atlas()
    G.resetState()
    G.beginFrame()
    G.cls(0)
    G.endFrame()
end

function G.clearPersistence()
    clear_canvas_black(persist_a)
    clear_canvas_black(persist_b)
    clear_canvas_black(tight_a)
    clear_canvas_black(wide_a)
end

function G.resetState()
    reset_pal_draw()
    reset_pal_disp()
    cur_col = 6
    cam_x, cam_y = 0, 0
    clip_active = false
    clip_x0, clip_y0, clip_x1, clip_y1 = 0, 0, LOGICAL_W, LOGICAL_H
    poly_count = 0
    has_last_line = false
    cur_cursor_x, cur_cursor_y = 0, 0
    G.clearPersistence()
end

function G.resize(w, h)
    local target = min(w, h)
    if target >= 256 then
        build_canvas(target)
    end
end

function G.getCanvas()
    return canvas
end

function G.getViewport()
    local ww, wh = love.graphics.getDimensions()
    local side = min(ww, wh)
    local ox = floor((ww - side) * 0.5)
    local oy = floor((wh - side) * 0.5)
    return ox, oy, side, canvas_size
end

function G.stepGlowTime(dt)
    glow_time = glow_time + (dt or (1 / 60))
end

function G.beginFrame()
    if in_frame or not canvas then return end
    in_frame = true
    poly_count = 0
    has_last_line = false
    love.graphics.push("all")
    love.graphics.setCanvas({ canvas, stencil = true })
    love.graphics.setBlendMode("alpha")
    love.graphics.setLineStyle("smooth")
    love.graphics.setLineJoin("miter")
    love.graphics.setLineWidth(get_line_width())
    apply_transform()
    apply_scissor()
end

function G.endFrame()
    if not in_frame then return end
    flush_poly()
    love.graphics.setScissor()
    love.graphics.setCanvas()
    love.graphics.pop()
    in_frame = false
    update_persistence()
end

-- Render the full CRT post-processed output into a target non-MSAA canvas (for screenshots/testing)
function G.renderPostProcessedToCanvas(dst_canvas, overlay_fn)
    if not canvas or not dst_canvas then return end
    local dw, dh = dst_canvas:getDimensions()
    local scale = min(dw, dh) / canvas_size
    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setScissor()
    love.graphics.setCanvas(dst_canvas)
    love.graphics.clear(0, 0, 0, 1)
    love.graphics.setBlendMode("alpha")
    draw_composited(0, 0, scale, overlay_fn)
    love.graphics.setCanvas()
    love.graphics.pop()
end

function G.present(overlay_fn, dev_overlay_fn)
    if not canvas then return end
    local ww, wh = love.graphics.getDimensions()
    local side = min(ww, wh)
    local ox = floor((ww - side) * 0.5)
    local oy = floor((wh - side) * 0.5)
    local draw_scale = side / canvas_size

    love.graphics.clear(0, 0, 0, 1)
    draw_composited(ox, oy, draw_scale, overlay_fn)

    if dev_overlay_fn then
        love.graphics.push("all")
        love.graphics.origin()
        love.graphics.setScissor()
        love.graphics.setBlendMode("alpha")
        dev_overlay_fn(ww, wh)
        love.graphics.pop()
    end
end

-- Draw a vector stroke string (from Shared.vstring) directly in the active LOVE transform
local function draw_vector_text_segs(segs, lw)
    love.graphics.setLineWidth(lw)
    for _, seg in ipairs(segs) do
        local sc = #seg
        if sc >= 2 then
            local pts = { seg[1].x + 0.5, seg[1].y + 0.5 }
            local n = 2
            local lx, ly = pts[1], pts[2]
            for k = 2, sc do
                local px, py = seg[k].x + 0.5, seg[k].y + 0.5
                local dx, dy = px - lx, py - ly
                if dx * dx + dy * dy > 1e-6 then
                    n = n + 1
                    pts[n] = px
                    n = n + 1
                    pts[n] = py
                    lx, ly = px, py
                end
            end
            if n == 2 then
                local r = lw * 0.5
                love.graphics.rectangle("fill", pts[1] - r, pts[2] - r, r * 2, r * 2)
            else
                local cdx = pts[n - 1] - pts[1]
                local cdy = pts[n] - pts[2]
                if n >= 8 and (cdx * cdx + cdy * cdy) <= 1e-6 then
                    pts[n] = nil
                    pts[n - 1] = nil
                    love.graphics.polygon("line", pts)
                else
                    love.graphics.line(pts)
                end
            end
        end
    end
end

local function measure_vstring_scale1(str)
    local w = 0
    for i = 1, #str do
        if str:sub(i, i) == " " then
            w = w + 2
        else
            w = w + 4
        end
    end
    return max(0, w - 2)
end

-- Vector arcade pause menu: solid black isolation box + main-title red (136) border & custom vector font
function G.drawOverlayMenu(entries, menu_idx, vstring_fn)
    local lw = get_line_width()
    local title_red = PALETTE_RGB[136]

    local cursor_gap = 6 -- 4px '>' tracking + 2px space so labels align cleanly in one column
    local max_label_w = 0
    for i = 1, #entries do
        local sw = measure_vstring_scale1(tostring(entries[i].label or ""))
        if sw > max_label_w then max_label_w = sw end
    end

    local pad_x = 6.5
    local pad_y = 6.5
    local row_h = 7.5
    local glyph_h = 3.0

    local w = max(62, cursor_gap + max_label_w + pad_x * 2)
    local h = (#entries > 0) and ((#entries - 1) * row_h + glyph_h + pad_y * 2) or (pad_y * 2)
    local x0 = (LOGICAL_W - w) * 0.5
    local y0 = (LOGICAL_H - h) * 0.5

    -- Solid opaque black background extending outside the red bounding rectangle
    -- so the menu stays cleanly isolated from the game artwork
    local bg_pad = 5.5
    love.graphics.setColor(0, 0, 0, 1)
    love.graphics.rectangle("fill", x0 - bg_pad, y0 - bg_pad, w + bg_pad * 2, h + bg_pad * 2)

    -- Red bounding rectangle using the exact same vector lineweight & sharp miter joins
    love.graphics.setColor(title_red[1], title_red[2], title_red[3], 1)
    love.graphics.setLineWidth(lw)
    love.graphics.rectangle("line", x0 + 0.5, y0 + 0.5, w, h)

    -- Menu items rendered with the custom vector stroke font in main-title red
    local cursor_x = x0 + pad_x
    local label_x = cursor_x + cursor_gap
    for i = 1, #entries do
        local gy = y0 + pad_y + (i - 1) * row_h
        -- At scale=1, vstring glyphs span [yoff + 9, yoff + 12], so pass gy - 9
        if i == menu_idx then
            draw_vector_text_segs(vstring_fn(">", cursor_x, gy - 9, 8, 1, false), lw)
        end
        local label = tostring(entries[i].label or "")
        draw_vector_text_segs(vstring_fn(label, label_x, gy - 9, 8, 1, false), lw)
    end
end

function G.cls(c)
    flush_poly()
    has_last_line = false
    local r, g, b = resolve_rgb(c or 0)
    if in_frame then
        love.graphics.setScissor()
        love.graphics.clear(r, g, b, 1, true, true)
        apply_scissor()
    end
    cur_cursor_x, cur_cursor_y = 0, 0
end

function G.color(c)
    local prev = cur_col
    local nc = (c == nil) and 6 or c
    if nc ~= cur_col then
        flush_poly()
        cur_col = nc
    end
    return prev
end

function G.camera(x, y)
    flush_poly()
    local px, py = cam_x, cam_y
    cam_x = x or 0
    cam_y = y or 0
    apply_transform()
    return px, py
end

function G.clip(x, y, w, h)
    flush_poly()
    if x == nil then
        clip_active = false
        clip_x0, clip_y0, clip_x1, clip_y1 = 0, 0, LOGICAL_W, LOGICAL_H
        apply_scissor()
        return
    end
    clip_active = true
    clip_x0 = max(0, x)
    clip_y0 = max(0, y)
    clip_x1 = min(LOGICAL_W, x + (w or 0))
    clip_y1 = min(LOGICAL_H, y + (h or 0))
    apply_scissor()
end

function G.pal(c0, c1, p)
    flush_poly()
    if c0 == nil then
        reset_pal_draw()
        reset_pal_disp()
        return
    end
    if type(c0) == "table" then
        local target = (c1 == 1) and disp_pal or draw_pal
        for i = 1, 15 do
            if c0[i] ~= nil then
                target[i] = normalize_pal_val(c0[i])
            end
        end
        if c0[16] ~= nil then
            target[0] = normalize_pal_val(c0[16])
        elseif c0[0] ~= nil then
            target[0] = normalize_pal_val(c0[0])
        end
        return
    end
    if c1 == nil then
        if c0 == 0 then reset_pal_draw()
        elseif c0 == 1 then reset_pal_disp() end
        return
    end
    local target = (p == 1) and disp_pal or draw_pal
    target[band(floor(c0), 15)] = normalize_pal_val(c1)
end

function G.palt() end
function G.fillp() end

-- Ignored raster sprite stubs per request (game artwork is vector)
function G.spr() end
function G.sspr() end

function G.pset(x, y, c)
    flush_poly()
    if c ~= nil then cur_col = c end
    if not in_frame then return end
    set_draw_color(cur_col)
    local r = get_point_radius()
    love.graphics.rectangle("fill", x + 0.5 - r, y + 0.5 - r, r * 2, r * 2)
end

-- High-resolution batched vector line()
-- Supports line(), line(x1, y1, [c]), line(x0, y0, x1, y1, [c])
function G.line(x0, y0, x1, y1, c)
    if x0 == nil then
        flush_poly()
        has_last_line = false
        return
    end

    if y1 == nil then
        -- 2 or 3 arg continuation form: line(x1, y1, [col])
        local col = x1
        x1, y1 = x0, y0
        if col ~= nil and col ~= cur_col then
            flush_poly()
            cur_col = col
        end
        if not has_last_line then
            last_line_x, last_line_y = x1, y1
            has_last_line = true
            return
        end
        -- Extend current polyline if active and matching color
        if poly_count == 0 then
            poly_col = cur_col
            poly_pts[1] = last_line_x + 0.5
            poly_pts[2] = last_line_y + 0.5
            poly_count = 2
        end
        poly_count = poly_count + 1
        poly_pts[poly_count] = x1 + 0.5
        poly_count = poly_count + 1
        poly_pts[poly_count] = y1 + 0.5
        last_line_x, last_line_y = x1, y1
        return
    end

    -- 4 or 5 arg form: line(x0, y0, x1, y1, [col])
    if c ~= nil and c ~= cur_col then
        flush_poly()
        cur_col = c
    end

    -- If this starts right where the previous polyline ended, extend seamlessly!
    if poly_count >= 2 and poly_col == cur_col and has_last_line and x0 == last_line_x and y0 == last_line_y then
        poly_count = poly_count + 1
        poly_pts[poly_count] = x1 + 0.5
        poly_count = poly_count + 1
        poly_pts[poly_count] = y1 + 0.5
    else
        flush_poly()
        poly_col = cur_col
        poly_pts[1] = x0 + 0.5
        poly_pts[2] = y0 + 0.5
        poly_pts[3] = x1 + 0.5
        poly_pts[4] = y1 + 0.5
        poly_count = 4
    end

    last_line_x, last_line_y = x1, y1
    has_last_line = true
end

function G.rect(x0, y0, x1, y1, c)
    flush_poly()
    if c ~= nil then cur_col = c end
    if not in_frame then return end
    if x0 > x1 then x0, x1 = x1, x0 end
    if y0 > y1 then y0, y1 = y1, y0 end
    set_draw_color(cur_col)
    love.graphics.setLineWidth(get_line_width())
    love.graphics.rectangle("line", x0 + 0.5, y0 + 0.5, x1 - x0, y1 - y0)
end

function G.rectfill(x0, y0, x1, y1, c)
    flush_poly()
    if c ~= nil then cur_col = c end
    if not in_frame then return end
    if x0 > x1 then x0, x1 = x1, x0 end
    if y0 > y1 then y0, y1 = y1, y0 end
    set_draw_color(cur_col)
    love.graphics.rectangle("fill", x0, y0, (x1 - x0) + 1, (y1 - y0) + 1)
end

local function circle_segments(r)
    return max(24, min(192, floor(r * 3.2)))
end

function G.polyfill(pts, c)
    flush_poly()
    if c ~= nil then cur_col = c end
    if not in_frame or not pts or #pts < 6 then return end
    set_draw_color(cur_col)
    local shifted = {}
    for i = 1, #pts do
        shifted[i] = pts[i] + 0.5
    end
    love.graphics.polygon("fill", shifted)
end

function G.circ(cx, cy, r, c)
    flush_poly()
    if c ~= nil then cur_col = c end
    if not in_frame then return end
    r = r or 4
    if r < 0 then return end
    set_draw_color(cur_col)
    local lw = get_line_width()
    if r <= 0.5 then
        love.graphics.circle("fill", cx + 0.5, cy + 0.5, lw * 0.55, 14)
        return
    end
    love.graphics.setLineWidth(lw)
    love.graphics.circle("line", cx + 0.5, cy + 0.5, r, circle_segments(r))
end

function G.circfill(cx, cy, r, c)
    flush_poly()
    if c ~= nil then cur_col = c end
    if not in_frame then return end
    r = r or 4
    if r < 0 then return end
    set_draw_color(cur_col)
    if r == 0 then
        love.graphics.circle("fill", cx + 0.5, cy + 0.5, get_point_radius(), 10)
        return
    end
    love.graphics.circle("fill", cx + 0.5, cy + 0.5, r, circle_segments(r))
end

function G.print(str, x, y, c)
    flush_poly()
    if str == nil then return 0 end
    str = tostring(str)
    if c ~= nil then cur_col = c end
    if x ~= nil then
        cur_cursor_x = x
        cur_cursor_y = y or cur_cursor_y
    end
    if not in_frame or #str == 0 then return cur_cursor_x end

    local start_x = cur_cursor_x
    local cx = start_x
    local cy = cur_cursor_y
    set_draw_color(cur_col)

    for i = 1, #str do
        local code = str:byte(i)
        if code == 10 then
            cx = start_x
            cy = cy + 6
        else
            local q = font_quads[code]
            local glyph = Font.compiled[code]
            if q and glyph then
                love.graphics.draw(font_atlas, q, cx, cy)
                cx = cx + glyph.w
            else
                cx = cx + 4
            end
        end
    end

    cur_cursor_y = cy + 6
    return cx
end

return G
