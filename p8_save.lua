-- PICO-8 cartridge persistent data (cartdata / dget / dset) backed by love.filesystem
local Save = {}

local slots = {}
for i = 0, 63 do
    slots[i] = 0
end

local save_filename = nil

local function persist()
    if not save_filename then return end
    local lines = {}
    for i = 0, 63 do
        lines[i + 1] = tostring(slots[i] or 0)
    end
    love.filesystem.write(save_filename, table.concat(lines, "\n"))
end

function Save.cartdata(id)
    local fname = tostring(id or "cartdata") .. ".dat"
    if save_filename == fname then return true end
    save_filename = fname
    local contents = love.filesystem.read(save_filename)
    if contents then
        local i = 0
        for line in contents:gmatch("[^\r\n]+") do
            if i <= 63 then
                slots[i] = tonumber(line) or 0
            end
            i = i + 1
        end
    end
    return true
end

function Save.dget(idx)
    idx = math.floor(idx or 0)
    if idx < 0 or idx > 63 then return 0 end
    return slots[idx] or 0
end

function Save.dset(idx, val)
    idx = math.floor(idx or 0)
    if idx < 0 or idx > 63 then return end
    slots[idx] = tonumber(val) or 0
    persist()
end

return Save
