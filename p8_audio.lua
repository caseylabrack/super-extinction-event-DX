-- Authentic PICO-8 4-channel real-time audio synthesizer & music sequencer for LÖVE2D
-- Supports multi-cart banks, custom SFX instruments (8..15), dynamic pitch shifting, and soft filters
local audio_banks = require("audio_banks")
local bit = require("bit")

local Audio = {}

local SAMPLE_RATE = 22050
local SAMPLES_PER_TICK = 183 -- PICO-8 native tick duration (~120.49 Hz)
local BUFFER_SAMPLES = 512
local MAX_BUFFERS = 4
local MASTER_GAIN = 0.24

local floor = math.floor
local abs = math.abs
local sin = math.sin
local min = math.min
local max = math.max
local band = bit.band
local PI2 = math.pi * 2

-- Precompute PICO-8 pitch (0..63) -> Hz table (C0..D#5, A2=33 -> 440 Hz)
local PITCH_FREQ = {}
for p = 0, 63 do
    PITCH_FREQ[p] = 440 * (2 ^ ((p - 33) / 12))
end

local function pitch_to_freq(pitch)
    if pitch <= 0 then
        return PITCH_FREQ[0] * (2 ^ (pitch / 12))
    elseif pitch >= 63 then
        return PITCH_FREQ[63] * (2 ^ ((pitch - 63) / 12))
    else
        local pi = floor(pitch)
        local pf = pitch - pi
        return PITCH_FREQ[pi] * (2 ^ (pf / 12))
    end
end

-- Parse a bank table ({ sfx = {...}, music = {...} })
local function parse_bank(raw)
    local sfx = {}
    if raw and raw.sfx then
        for id = 0, 63 do
            local line = raw.sfx[id]
            if line and #line >= 168 then
                local flags = tonumber(line:sub(1, 2), 16) or 0
                local speed = tonumber(line:sub(3, 4), 16) or 1
                if speed == 0 then speed = 1 end
                local loop_start = tonumber(line:sub(5, 6), 16) or 0
                local loop_end = tonumber(line:sub(7, 8), 16) or 0
                local notes = {}
                local last_active = -1
                for n = 0, 31 do
                    local off = 9 + n * 5
                    local pitch = tonumber(line:sub(off, off + 1), 16) or 0
                    local inst = tonumber(line:sub(off + 2, off + 2), 16) or 0
                    local vol = tonumber(line:sub(off + 3, off + 3), 16) or 0
                    local eff = tonumber(line:sub(off + 4, off + 4), 16) or 0
                    notes[n] = {
                        pitch = pitch,
                        inst = inst, -- preserve 0..15 (8..15 = custom SFX instrument 0..7)
                        vol = vol,
                        eff = eff,
                    }
                    if vol > 0 then
                        last_active = n
                    end
                end
                sfx[id] = {
                    flags = flags,
                    speed = speed,
                    loop_start = loop_start,
                    loop_end = loop_end,
                    notes = notes,
                    last_active = last_active,
                }
            end
        end
    end

    local mus = {}
    if raw and raw.music then
        for id = 0, 63 do
            local line = raw.music[id]
            if line then
                local flg_str, ch_str = line:match("^(%x%x)%s+(%x%x%x%x%x%x%x%x)$")
                if flg_str and ch_str then
                    local flags = tonumber(flg_str, 16) or 0
                    local chs = {}
                    for c = 0, 3 do
                        local b = tonumber(ch_str:sub(c * 2 + 1, c * 2 + 2), 16) or 0x40
                        if band(b, 0x40) ~= 0 or b >= 64 then
                            chs[c] = -1
                        else
                            chs[c] = band(b, 0x3F)
                        end
                    end
                    mus[id] = {
                        loop_start = band(flags, 1) ~= 0,
                        loop_end   = band(flags, 2) ~= 0,
                        stop       = band(flags, 4) ~= 0,
                        channels   = chs,
                    }
                end
            end
        end
    end

    return sfx, mus
end

local function clone_sfx_bank(src)
    local dst = {}
    for id = 0, 63 do
        local s = src[id]
        if s then
            local notes = {}
            for n = 0, 31 do
                local sn = s.notes[n]
                notes[n] = {
                    pitch = sn.pitch,
                    inst = sn.inst,
                    vol = sn.vol,
                    eff = sn.eff,
                }
            end
            dst[id] = {
                flags = s.flags,
                speed = s.speed,
                loop_start = s.loop_start,
                loop_end = s.loop_end,
                notes = notes,
                last_active = s.last_active,
            }
        end
    end
    return dst
end

-- Pre-parsed immutable ROM banks per cart
local parsed_banks = {}
for name, raw in pairs(audio_banks) do
    local s, m = parse_bank(raw)
    parsed_banks[name] = { sfx = s, music = m }
end

-- Active cart RAM bank
local active_bank_name = nil
local orig_sfx_bank = {}
local sfx_bank = {}
local music_bank = {}

-- 4 audio channels (0..3)
local REVERB_LEN = 1280 -- ~58ms soft reverb delay tap
local channels = {}
for c = 0, 3 do
    local rbuf = {}
    for i = 0, REVERB_LEN - 1 do rbuf[i] = 0 end
    channels[c] = {
        sfx_id = -1,
        note_idx = 0,
        note_end = 32,
        sample_in_note = 0,
        phase = 0,
        phase2 = 0,
        detune_phase = 0,
        noise_val = 0,
        noise_acc = 0,
        prev_pitch = 24,
        prev_vol = 0,
        prev_inst = -1,
        looping = true,
        is_music = false,
        play_order = 0,
        -- Custom SFX instrument sub-state
        sub_id = -1,
        sub_note = 0,
        sub_sample = 0,
        sub_prev_pitch = 24,
        sub_prev_vol = 0,
        sub_phase = 0,
        sub_phase2 = 0,
        sub_noise_val = 0,
        sub_noise_acc = 0,
        -- Filter states
        lp_state = 0,
        reverb_buf = rbuf,
        reverb_idx = 0,
    }
end

local play_counter = 0

-- Music player state
local music_pat = -1
local music_master_ch = -1
local music_patterns_played = 0
local music_ticks_in_pat = 0
local music_sample_acc = 0
local music_channel_mask = 0

local qsource = nil
local muted = false
local initialized = false
local noise_seed = 123456789

local function fast_rand()
    noise_seed = bit.bxor(noise_seed, bit.lshift(noise_seed, 13))
    noise_seed = bit.bxor(noise_seed, bit.rshift(noise_seed, 17))
    noise_seed = bit.bxor(noise_seed, bit.lshift(noise_seed, 5))
    return (bit.band(noise_seed, 0xFFFF) / 32768.0) - 1.0
end

-- PICO-8 8 built-in waveforms
local function sample_wave(inst, phase, phase2, noise_state, freq, white_noise)
    local t = phase % 1
    if inst == 0 then
        -- Triangle
        return (1 - 4 * abs(t - 0.5)) * 0.7
    elseif inst == 1 then
        -- Tilted sawtooth
        if t < 0.875 then
            return (t / 0.875 * 2 - 1) * 0.65
        else
            return ((1 - t) / 0.125 * 2 - 1) * 0.65
        end
    elseif inst == 2 then
        -- Sawtooth
        return (2 * t - 1) * 0.55
    elseif inst == 3 then
        -- Square (50% duty)
        return (t < 0.5 and 0.48 or -0.48)
    elseif inst == 4 then
        -- Pulse (~31.25% duty)
        return (t < 0.3125 and 0.48 or -0.48)
    elseif inst == 5 then
        -- Organ (double triangle)
        if t < 0.5 then
            return (3 - abs(24 * t - 6)) * 0.22
        else
            return (1 - abs(16 * t - 12)) * 0.22
        end
    elseif inst == 6 then
        if white_noise then
            -- Retro 1-bit LFSR-style white noise: hard +/-1 steps clocked directly at note frequency
            local step = min(1.0, freq / SAMPLE_RATE)
            noise_state.acc = noise_state.acc + step
            if noise_state.acc >= 1.0 then
                noise_state.acc = noise_state.acc - 1.0
                noise_state.val = (fast_rand() >= 0) and 1.0 or -1.0
            end
            return noise_state.val * 0.85
        end
        -- Noise (frequency-scaled filtered noise)
        local scale = min(1.0, freq / 880.0)
        noise_state.acc = noise_state.acc + scale
        if noise_state.acc >= 1.0 then
            noise_state.acc = noise_state.acc - 1.0
            local raw = fast_rand()
            local alpha = 0.25 + 0.65 * scale
            noise_state.val = noise_state.val + (raw - noise_state.val) * alpha
        end
        return noise_state.val * 0.85
    elseif inst == 7 then
        -- Phaser (two slightly detuned triangles)
        local t2 = phase2 % 1
        local w1 = 1 - 4 * abs(t - 0.5)
        local w2 = 1 - 4 * abs(t2 - 0.5)
        return (w1 + 0.5 * w2) * 0.45
    end
    return 0
end

local function trigger_sub_instrument(ch, sub_id)
    local sub_s = sfx_bank[sub_id]
    if not sub_s then
        ch.sub_id = -1
        return
    end
    ch.sub_id = sub_id
    ch.sub_note = 0
    ch.sub_sample = 0
    ch.sub_phase = 0
    ch.sub_phase2 = 0
    ch.sub_prev_pitch = sub_s.notes[0].pitch
    ch.sub_prev_vol = sub_s.notes[0].vol
end

local function start_channel(c, id, offset, length, is_music)
    local ch = channels[c]
    local s = sfx_bank[id]
    if not s then
        ch.sfx_id = -1
        ch.sub_id = -1
        return
    end

    offset = max(0, min(31, floor(offset or 0)))
    local end_n = 32
    if length and length > 0 then
        end_n = min(32, offset + floor(length))
    elseif not is_music then
        if s.loop_start < s.loop_end then
            end_n = max(s.loop_end, s.last_active + 1)
        elseif s.loop_start > 0 and s.loop_end == 0 then
            end_n = s.loop_start
        else
            end_n = s.last_active + 1
        end
    else
        if s.loop_start > 0 and s.loop_end == 0 then
            end_n = s.loop_start
        else
            end_n = 32
        end
    end

    if end_n <= offset then
        ch.sfx_id = -1
        ch.sub_id = -1
        return
    end

    play_counter = play_counter + 1
    ch.sfx_id = id
    ch.note_idx = offset
    ch.note_end = end_n
    ch.sample_in_note = 0
    ch.phase = 0
    ch.phase2 = 0
    ch.detune_phase = 0
    ch.noise_acc = 1.0
    local first_note = s.notes[offset]
    ch.prev_pitch = first_note.pitch
    ch.prev_vol = first_note.vol
    ch.prev_inst = first_note.inst
    ch.looping = (s.loop_start < s.loop_end)
    ch.is_music = is_music and true or false
    ch.play_order = play_counter

    if first_note.vol > 0 and first_note.inst >= 8 then
        trigger_sub_instrument(ch, first_note.inst - 8)
    else
        ch.sub_id = -1
    end
end

local function stop_music_channels()
    for c = 0, 3 do
        if channels[c].is_music then
            channels[c].sfx_id = -1
            channels[c].sub_id = -1
            channels[c].is_music = false
        end
    end
end

local function load_music_pattern(pat_id)
    local pat = music_bank[pat_id]
    if not pat then
        stop_music_channels()
        music_pat = -1
        music_master_ch = -1
        return
    end

    local any_active = false
    for c = 0, 3 do
        if pat.channels[c] >= 0 then
            any_active = true
            break
        end
    end
    if not any_active then
        stop_music_channels()
        music_pat = -1
        music_master_ch = -1
        return
    end

    music_pat = pat_id
    music_ticks_in_pat = 0
    music_sample_acc = 0
    music_master_ch = -1

    for c = 0, 3 do
        local sid = pat.channels[c]
        if sid >= 0 then
            start_channel(c, sid, 0, nil, true)
            local s = sfx_bank[sid]
            local is_loop = s and (s.loop_start < s.loop_end)
            if music_master_ch == -1 and not is_loop then
                music_master_ch = c
            end
        elseif channels[c].is_music then
            channels[c].sfx_id = -1
            channels[c].sub_id = -1
            channels[c].is_music = false
        end
    end
    if music_master_ch == -1 then
        for c = 0, 3 do
            if pat.channels[c] >= 0 then
                music_master_ch = c
                break
            end
        end
    end
end

local function advance_music_pattern()
    if music_pat < 0 then return end
    local pat = music_bank[music_pat]
    music_patterns_played = music_patterns_played + 1
    if not pat or pat.stop then
        stop_music_channels()
        music_pat = -1
        music_master_ch = -1
        return
    end
    if pat.loop_end then
        local target = 0
        for p = music_pat, 0, -1 do
            if music_bank[p] and music_bank[p].loop_start then
                target = p
                break
            end
        end
        load_music_pattern(target)
    else
        load_music_pattern(music_pat + 1)
    end
end

local function apply_note_effects(pitch, vol, eff, prev_pitch, prev_vol, prog, note_idx, note_samples, sample_in_note, s, inv_sr)
    if eff == 1 then
        pitch = prev_pitch + (pitch - prev_pitch) * prog
        vol = (prev_vol / 7.0) + (vol - prev_vol / 7.0) * prog
    elseif eff == 2 then
        local vib_t = (note_idx * note_samples + sample_in_note) * inv_sr
        pitch = pitch + sin(vib_t * PI2 * 7.5) * 0.5
    elseif eff == 3 then
        pitch = pitch * (1.0 - prog)
    elseif eff == 4 then
        vol = vol * prog
    elseif eff == 5 then
        vol = vol * (1.0 - prog)
    elseif eff == 6 or eff == 7 then
        local arp_spd = (eff == 6) and 4 or 8
        if s.speed <= 8 then arp_spd = arp_spd * 0.5 end
        local step = floor(sample_in_note / (arp_spd * SAMPLES_PER_TICK)) % 4
        local base = floor(note_idx / 4) * 4
        local an = s.notes[base + step]
        if an then pitch = an.pitch end
    end
    return pitch, vol
end

-- Reusable scratch tables for noise state (avoid per-sample allocation)
local main_noise = { val = 0, acc = 0 }
local sub_noise = { val = 0, acc = 0 }

-- Generate one mono audio buffer and advance channel/music state
local function render_buffer()
    local sd = love.sound.newSoundData(BUFFER_SAMPLES, SAMPLE_RATE, 16, 1)
    local inv_sr = 1.0 / SAMPLE_RATE

    for i = 0, BUFFER_SAMPLES - 1 do
        local mix = 0.0

        if music_pat >= 0 then
            music_sample_acc = music_sample_acc + 1
            if music_sample_acc >= SAMPLES_PER_TICK then
                music_sample_acc = music_sample_acc - SAMPLES_PER_TICK
                music_ticks_in_pat = music_ticks_in_pat + 1
            end
        end

        local pattern_finished = false

        for c = 0, 3 do
            local ch = channels[c]
            local sid = ch.sfx_id
            if sid >= 0 then
                local s = sfx_bank[sid]
                if not s then
                    ch.sfx_id = -1
                else
                    local note_samples = s.speed * SAMPLES_PER_TICK
                    local note = s.notes[ch.note_idx]
                    local ch_sample = 0.0
                    local active_flags = s.flags

                    if note and note.vol > 0 then
                        local prog = ch.sample_in_note / note_samples
                        local pitch, vol = apply_note_effects(
                            note.pitch, note.vol / 7.0, note.eff,
                            ch.prev_pitch, ch.prev_vol, prog,
                            ch.note_idx, note_samples, ch.sample_in_note, s, inv_sr
                        )

                        if note.inst >= 8 then
                            -- Custom SFX instrument (sub-SFX 0..7)
                            local sub_id = ch.sub_id
                            local sub_s = sub_id >= 0 and sfx_bank[sub_id] or nil
                            if sub_s then
                                active_flags = bit.bor(active_flags, sub_s.flags)
                                local sub_note_samples = sub_s.speed * SAMPLES_PER_TICK
                                local sn = sub_s.notes[ch.sub_note]
                                if sn and sn.vol > 0 then
                                    local sub_prog = ch.sub_sample / sub_note_samples
                                    local spitch, svol = apply_note_effects(
                                        sn.pitch, sn.vol / 7.0, sn.eff,
                                        ch.sub_prev_pitch, ch.sub_prev_vol, sub_prog,
                                        ch.sub_note, sub_note_samples, ch.sub_sample, sub_s, inv_sr
                                    )
                                    local final_pitch = spitch + (pitch - 24)
                                    local final_vol = vol * svol
                                    local freq = pitch_to_freq(final_pitch)
                                    local s_inst = sn.inst % 8
                                    local sub_noiz = band(active_flags, 0x02) ~= 0

                                    sub_noise.val = ch.sub_noise_val
                                    sub_noise.acc = ch.sub_noise_acc
                                    local smp = sample_wave(s_inst, ch.sub_phase, ch.sub_phase2, sub_noise, freq, sub_noiz)
                                    ch.sub_noise_val = sub_noise.val
                                    ch.sub_noise_acc = sub_noise.acc

                                    -- Optional detune layer from sub-SFX flags (0x08 / 0x10)
                                    if band(active_flags, 0x18) ~= 0 then
                                        local dsmp = sample_wave(s_inst, ch.detune_phase, ch.sub_phase2, sub_noise, freq, sub_noiz)
                                        smp = (smp + 0.55 * dsmp) * 0.72
                                    end

                                    ch_sample = smp * final_vol

                                    local dp = freq * inv_sr
                                    ch.sub_phase = (ch.sub_phase + dp) % 1.0
                                    if s_inst == 7 then
                                        ch.sub_phase2 = (ch.sub_phase2 + dp * (127.0 / 128.0)) % 1.0
                                    end
                                    if band(active_flags, 0x18) ~= 0 then
                                        local det_mul = (band(active_flags, 0x10) ~= 0) and 1.006 or 1.003
                                        ch.detune_phase = (ch.detune_phase + dp * det_mul) % 1.0
                                    end
                                end

                                ch.sub_sample = ch.sub_sample + 1
                                if ch.sub_sample >= sub_note_samples then
                                    ch.sub_sample = 0
                                    if sn then
                                        ch.sub_prev_pitch = sn.pitch
                                        ch.sub_prev_vol = sn.vol
                                    end
                                    ch.sub_note = ch.sub_note + 1
                                    if sub_s.loop_start < sub_s.loop_end and ch.sub_note >= sub_s.loop_end then
                                        ch.sub_note = sub_s.loop_start
                                    elseif ch.sub_note >= 32 then
                                        ch.sub_id = -1
                                    end
                                end
                            end
                        else
                            -- Built-in waveform (0..7)
                            local freq = pitch_to_freq(pitch)
                            local white_noise = band(active_flags, 0x02) ~= 0
                            main_noise.val = ch.noise_val
                            main_noise.acc = ch.noise_acc
                            local smp = sample_wave(note.inst, ch.phase, ch.phase2, main_noise, freq, white_noise)
                            ch.noise_val = main_noise.val
                            ch.noise_acc = main_noise.acc

                            if band(active_flags, 0x18) ~= 0 then
                                local dsmp = sample_wave(note.inst, ch.detune_phase, ch.phase2, main_noise, freq, white_noise)
                                smp = (smp + 0.5 * dsmp) * 0.74
                            end

                            ch_sample = smp * vol

                            local dp = freq * inv_sr
                            ch.phase = (ch.phase + dp) % 1.0
                            if note.inst == 7 then
                                ch.phase2 = (ch.phase2 + dp * (127.0 / 128.0)) % 1.0
                            end
                            if band(active_flags, 0x18) ~= 0 then
                                local det_mul = (band(active_flags, 0x10) ~= 0) and 1.006 or 1.003
                                ch.detune_phase = (ch.detune_phase + dp * det_mul) % 1.0
                            end
                        end
                    end

                    -- Soft dampen filter (bit 0x80)
                    if band(active_flags, 0x80) ~= 0 then
                        ch.lp_state = ch.lp_state + (ch_sample - ch.lp_state) * 0.35
                        ch_sample = ch.lp_state
                    else
                        ch.lp_state = ch_sample
                    end

                    -- Soft reverb tap (bits 0x20 / 0x40)
                    if band(active_flags, 0x60) ~= 0 then
                        local ridx = ch.reverb_idx
                        local delayed = ch.reverb_buf[ridx]
                        local fb = (band(active_flags, 0x40) ~= 0) and 0.32 or 0.20
                        local wet = ch_sample + delayed * fb
                        ch.reverb_buf[ridx] = wet
                        ch.reverb_idx = (ridx + 1) % REVERB_LEN
                        ch_sample = wet
                    end

                    mix = mix + ch_sample

                    ch.sample_in_note = ch.sample_in_note + 1
                    if ch.sample_in_note >= note_samples then
                        ch.sample_in_note = 0
                        local old_pitch = note and note.pitch or ch.prev_pitch
                        local old_vol = note and note.vol or ch.prev_vol
                        local old_inst = note and note.inst or ch.prev_inst
                        ch.prev_pitch = old_pitch
                        ch.prev_vol = old_vol
                        ch.prev_inst = old_inst
                        ch.note_idx = ch.note_idx + 1

                        if ch.looping and s.loop_start < s.loop_end and ch.note_idx >= s.loop_end then
                            ch.note_idx = s.loop_start
                        elseif ch.note_idx >= ch.note_end then
                            if ch.is_music and c == music_master_ch then
                                pattern_finished = true
                            else
                                ch.sfx_id = -1
                                ch.sub_id = -1
                                ch.is_music = false
                            end
                        end

                        -- Retrigger custom instrument on note change (pitch/inst changed, after rest, or eff==3)
                        if ch.sfx_id >= 0 then
                            local next_note = s.notes[ch.note_idx]
                            if next_note and next_note.vol > 0 and next_note.inst >= 8 then
                                if old_vol == 0 or next_note.pitch ~= old_pitch or next_note.inst ~= old_inst or next_note.eff == 3 or ch.sub_id == -1 then
                                    trigger_sub_instrument(ch, next_note.inst - 8)
                                end
                            elseif not next_note or next_note.vol == 0 or next_note.inst < 8 then
                                ch.sub_id = -1
                            end
                        end
                    end
                end
            end
        end

        if pattern_finished then
            advance_music_pattern()
        end

        if muted then
            sd:setSample(i, 0)
        else
            local out = mix * MASTER_GAIN
            if out > 0.98 then out = 0.98 elseif out < -0.98 then out = -0.98 end
            sd:setSample(i, out)
        end
    end

    return sd
end

function Audio.stopAll()
    for c = 0, 3 do
        local ch = channels[c]
        ch.sfx_id = -1
        ch.sub_id = -1
        ch.is_music = false
        ch.lp_state = 0
        for i = 0, REVERB_LEN - 1 do ch.reverb_buf[i] = 0 end
    end
    music_pat = -1
    music_master_ch = -1
    music_patterns_played = 0
    music_ticks_in_pat = 0
    music_sample_acc = 0
    music_channel_mask = 0
end

function Audio.loadBank(bank_name)
    Audio.stopAll()
    local pb = parsed_banks[bank_name]
    if not pb then
        active_bank_name = nil
        orig_sfx_bank = {}
        sfx_bank = {}
        music_bank = {}
        return
    end
    active_bank_name = bank_name
    orig_sfx_bank = pb.sfx
    sfx_bank = clone_sfx_bank(pb.sfx)
    music_bank = pb.music
end

-- Restore active cart's SFX bank from ROM (PICO-8 reload(0x3200, 0x3200, 0x1180))
function Audio.resetBank()
    if not active_bank_name then return end
    for id = 0, 63 do
        local src = orig_sfx_bank[id]
        local dst = sfx_bank[id]
        if src and dst then
            for n = 0, 31 do
                dst.notes[n].pitch = src.notes[n].pitch
                dst.notes[n].inst = src.notes[n].inst
                dst.notes[n].vol = src.notes[n].vol
                dst.notes[n].eff = src.notes[n].eff
            end
        end
    end
end

-- Shift pitch of non-silent notes in SFX sfx_id by delta semitones (clamped 0..63)
function Audio.shiftSfxPitch(sfx_id, delta)
    local s = sfx_bank[sfx_id]
    if not s or delta == 0 then return end
    for n = 0, 31 do
        local note = s.notes[n]
        if note.vol > 0 then
            local np = note.pitch + delta
            if np < 0 then np = 0 elseif np > 63 then np = 63 end
            note.pitch = np
        end
    end
end

function Audio.init()
    if initialized or not love.audio then return end
    local ok, src = pcall(love.audio.newQueueableSource, SAMPLE_RATE, 16, 1, MAX_BUFFERS)
    if ok and src then
        qsource = src
        initialized = true
    end
end

local headless_sample_acc = 0

function Audio.update(dt)
    if initialized and qsource then
        while qsource:getFreeBufferCount() > 0 do
            local sd = render_buffer()
            qsource:queue(sd)
            sd:release()
        end
        if not qsource:isPlaying() then
            qsource:play()
        end
    else
        headless_sample_acc = headless_sample_acc + (dt or (1 / 30)) * SAMPLE_RATE
        while headless_sample_acc >= BUFFER_SAMPLES do
            headless_sample_acc = headless_sample_acc - BUFFER_SAMPLES
            local sd = render_buffer()
            sd:release()
        end
    end
end

function Audio.setMuted(m)
    muted = m and true or false
end

function Audio.isMuted()
    return muted
end

function Audio.toggleMute()
    muted = not muted
    return muted
end

function Audio.setPaused(p)
    if not initialized or not qsource then return end
    if p then
        qsource:pause()
    else
        qsource:play()
    end
end

-- PICO-8 sfx(n, [channel], [offset], [length])
function Audio.sfx(n, channel, offset, length)
    if n == nil then return -1 end
    n = floor(n)
    channel = channel ~= nil and floor(channel) or -1

    if n == -1 then
        if channel < 0 then
            for c = 0, 3 do
                channels[c].sfx_id = -1
                channels[c].sub_id = -1
                channels[c].is_music = false
            end
        elseif channel <= 3 then
            channels[channel].sfx_id = -1
            channels[channel].sub_id = -1
            channels[channel].is_music = false
        end
        return -1
    end

    if n == -2 then
        if channel < 0 then
            for c = 0, 3 do channels[c].looping = false end
        elseif channel <= 3 then
            channels[channel].looping = false
        end
        return -1
    end

    if channel == -2 then
        for c = 0, 3 do
            if channels[c].sfx_id == n then
                channels[c].sfx_id = -1
                channels[c].sub_id = -1
                channels[c].is_music = false
            end
        end
        return -1
    end

    if n < 0 or n > 63 then return -1 end

    local chosen = channel
    if chosen == -1 then
        for c = 0, 3 do
            if channels[c].sfx_id == -1 and band(music_channel_mask, bit.lshift(1, c)) == 0 then
                chosen = c
                break
            end
        end
        if chosen == -1 then
            for c = 0, 3 do
                if channels[c].sfx_id == -1 then
                    chosen = c
                    break
                end
            end
        end
        if chosen == -1 then
            local oldest = 1e18
            for c = 0, 3 do
                if not channels[c].is_music then
                    if channels[c].sfx_id == n then
                        chosen = c
                        break
                    end
                    if channels[c].play_order < oldest then
                        oldest = channels[c].play_order
                        chosen = c
                    end
                end
            end
        end
        if chosen == -1 then chosen = 0 end
    end

    if chosen < 0 or chosen > 3 then return -1 end
    start_channel(chosen, n, offset, length, false)
    return chosen
end

-- PICO-8 music([n], [fade_len], [channel_mask])
-- Note: PICO-8 music() with no args defaults n to 0!
function Audio.music(n, fade_len, channel_mask)
    if n == nil then
        n = 0
    else
        n = floor(n)
    end
    if n == -1 then
        stop_music_channels()
        music_pat = -1
        music_master_ch = -1
        music_channel_mask = 0
        return
    end
    music_patterns_played = 0
    music_channel_mask = channel_mask or 0
    load_music_pattern(n)
end

-- PICO-8 stat(46..57)
function Audio.stat(idx)
    if idx >= 46 and idx <= 49 then
        local c = idx - 46
        return channels[c].sfx_id
    elseif idx >= 50 and idx <= 53 then
        local c = idx - 50
        if channels[c].sfx_id == -1 then
            return -1
        end
        return channels[c].note_idx
    elseif idx == 54 then
        return music_pat
    elseif idx == 55 then
        return music_patterns_played
    elseif idx == 56 then
        return music_ticks_in_pat
    elseif idx == 57 then
        return music_pat >= 0
    end
    return 0
end

return Audio
