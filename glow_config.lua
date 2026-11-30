-- Configuration, presets, and parameter schema for the arcade CRT vector monitor glow effect
local GlowConfig = {}

-- Ordered parameter descriptors used by both the renderer and the live dev/testing overlay
GlowConfig.SCHEMA = {
    { key = "enabled",        label = "glow enabled",   type = "bool" },
    { key = "line_weight",    label = "beam width",     type = "num", min = 0.20, max = 1.20, step = 0.04, fmt = "%.2f" },
    { key = "core_boost",     label = "core intensity", type = "num", min = 0.60, max = 2.00, step = 0.05, fmt = "%.2f" },
    { key = "core_white_mix", label = "hot white core", type = "num", min = 0.00, max = 0.80, step = 0.04, fmt = "%.2f" },
    { key = "tight_intensity",label = "inner halo",     type = "num", min = 0.00, max = 2.50, step = 0.05, fmt = "%.2f" },
    { key = "tight_radius",   label = "inner radius",   type = "num", min = 0.50, max = 8.00, step = 0.25, fmt = "%.2f" },
    { key = "wide_intensity", label = "outer bloom",    type = "num", min = 0.00, max = 2.50, step = 0.05, fmt = "%.2f" },
    { key = "wide_radius",    label = "outer radius",   type = "num", min = 1.00, max = 18.0, step = 0.50, fmt = "%.1f" },
    { key = "threshold",      label = "bloom thresh",   type = "num", min = 0.00, max = 0.80, step = 0.04, fmt = "%.2f" },
    { key = "persistence",    label = "phosphor trail", type = "num", min = 0.00, max = 0.88, step = 0.04, fmt = "%.2f" },
    { key = "flicker",        label = "crt flicker",    type = "num", min = 0.00, max = 0.20, step = 0.01, fmt = "%.2f" },
    { key = "vignette",       label = "tube vignette",  type = "num", min = 0.00, max = 0.80, step = 0.04, fmt = "%.2f" },
    { key = "bg_glow",        label = "screen scatter", type = "num", min = 0.00, max = 0.30, step = 0.02, fmt = "%.2f" },
}

-- Named presets for rapid testing and A/B comparison
GlowConfig.PRESETS = {
    {
        name = "glowier",
        values = {
            enabled          = true,
            line_weight      = 0.44,
            core_boost       = 1.50,
            core_white_mix   = 0.24,
            tight_intensity  = 0.85,
            tight_radius     = 2.75,
            wide_intensity   = 1.90,
            wide_radius      = 8.0,
            threshold        = 0.00,
            persistence      = 0.32,
            flicker          = 0.03,
            vignette         = 0.22,
            bg_glow          = 0.06,
        }   
    },
    {
        name = "arcade crt",
        values = {
            enabled         = true,
            line_weight     = 0.52,
            core_boost      = 1.25,
            core_white_mix  = 0.28,
            tight_intensity = 0.85,
            tight_radius    = 2.75,
            wide_intensity  = 0.65,
            wide_radius     = 8.5,
            threshold       = 0.00,
            persistence     = 0.32,
            flicker         = 0.03,
            vignette        = 0.22,
            bg_glow         = 0.06,
        },
    },
    {
        name = "hot phosphor",
        values = {
            enabled         = true,
            line_weight     = 0.56,
            core_boost      = 1.45,
            core_white_mix  = 0.44,
            tight_intensity = 1.25,
            tight_radius    = 3.50,
            wide_intensity  = 1.05,
            wide_radius     = 11.5,
            threshold       = 0.00,
            persistence     = 0.48,
            flicker         = 0.05,
            vignette        = 0.30,
            bg_glow         = 0.10,
        },
    },
    {
        name = "subtle",
        values = {
            enabled         = true,
            line_weight     = 0.50,
            core_boost      = 1.12,
            core_white_mix  = 0.16,
            tight_intensity = 0.50,
            tight_radius    = 2.00,
            wide_intensity  = 0.32,
            wide_radius     = 6.0,
            threshold       = 0.08,
            persistence     = 0.16,
            flicker         = 0.01,
            vignette        = 0.12,
            bg_glow         = 0.02,
        },
    },
    {
        name = "raw vector",
        values = {
            enabled         = false,
            line_weight     = 0.54,
            core_boost      = 1.00,
            core_white_mix  = 0.00,
            tight_intensity = 0.00,
            tight_radius    = 2.50,
            wide_intensity  = 0.00,
            wide_radius     = 7.5,
            threshold       = 0.00,
            persistence     = 0.00,
            flicker         = 0.00,
            vignette        = 0.00,
            bg_glow         = 0.00,
        },
    },
}

-- Active live state table (mutated in-place by dev overlay or code)
GlowConfig.preset_idx = 1
GlowConfig.values = {}

function GlowConfig.applyPreset(idx)
    idx = ((idx - 1) % #GlowConfig.PRESETS) + 1
    GlowConfig.preset_idx = idx
    local src = GlowConfig.PRESETS[idx].values
    for k, v in pairs(src) do
        GlowConfig.values[k] = v
    end
end

function GlowConfig.nextPreset()
    GlowConfig.applyPreset(GlowConfig.preset_idx + 1)
    return GlowConfig.PRESETS[GlowConfig.preset_idx].name
end

function GlowConfig.getPresetName()
    return GlowConfig.PRESETS[GlowConfig.preset_idx].name
end

function GlowConfig.resetCurrentPreset()
    GlowConfig.applyPreset(GlowConfig.preset_idx)
end

function GlowConfig.adjust(idx, dir, fine)
    local field = GlowConfig.SCHEMA[idx]
    if not field then return end
    if field.type == "bool" then
        GlowConfig.values[field.key] = not GlowConfig.values[field.key]
    else
        local step = fine and (field.step * 0.25) or field.step
        local v = (GlowConfig.values[field.key] or 0) + step * dir
        if v < field.min then v = field.min elseif v > field.max then v = field.max end
        -- Avoid floating-point drift (e.g. 0.30000000000004)
        v = math.floor(v * 1000 + 0.5) / 1000
        GlowConfig.values[field.key] = v
    end
end

function GlowConfig.setNormalized(idx, t)
    local field = GlowConfig.SCHEMA[idx]
    if not field or field.type ~= "num" then return end
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    local raw = field.min + (field.max - field.min) * t
    local snapped = math.floor((raw - field.min) / field.step + 0.5) * field.step + field.min
    if snapped < field.min then snapped = field.min elseif snapped > field.max then snapped = field.max end
    GlowConfig.values[field.key] = math.floor(snapped * 1000 + 0.5) / 1000
end

function GlowConfig.formatValue(field)
    local v = GlowConfig.values[field.key]
    if field.type == "bool" then
        return v and "on" or "off"
    end
    return string.format(field.fmt or "%.2f", v or 0)
end

-- Serialize current settings as a clean Lua table snippet for easy copy/paste into source
function GlowConfig.serializeLua()
    local lines = { "{" }
    for _, field in ipairs(GlowConfig.SCHEMA) do
        local v = GlowConfig.values[field.key]
        local vs = (field.type == "bool") and tostring(v) or string.format(field.fmt or "%.2f", v)
        lines[#lines + 1] = string.format("    %-16s = %s,", field.key, vs)
    end
    lines[#lines + 1] = "}"
    return table.concat(lines, "\n")
end

-- Initialize to default "arcade crt" preset
GlowConfig.applyPreset(1)

return GlowConfig
