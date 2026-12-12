local sf2 = require("sf2")
local spectrum = require("spectrum")

-- The fight HUD visualizer. Everything on screen is a progress bar or an image
-- inside one stack, driven by the simulated spectrum in spectrum.lua.

local COLORS = {
    pink = "#FF4FA3", cyan = "#43D9FF", gold = "#FFCF5A",
    white = "#F2F2F2", red = "#FF5A5A", violet = "#B07CFF",
}
local COLOR_ORDER = { "pink", "cyan", "gold", "white", "red", "violet" }
local STYLE_ORDER = { "bars", "split", "dots", "segments", "wave", "radial" }
local SIZE_ORDER = { "small", "medium", "large" }
local SIZES = { small = 0.7, medium = 1, large = 1.4 }
local BANDS = spectrum.BANDS

local viz = {}
local settings = {}
local sprites = {}
local view, built, state, open_signature

local function quantize(value)
    return math.floor(value * 50 + 0.5) / 50
end

-- Smoothly read the 16 band levels at a fractional position from 1 to 16.
local function band_at(levels, position)
    local low = math.max(1, math.min(BANDS, math.floor(position)))
    local high = math.min(BANDS, low + 1)
    local t = math.max(0, math.min(1, position - low))
    t = t * t * (3 - 2 * t)
    return levels[low] + (levels[high] - levels[low]) * t
end

local function sample(levels, index, count)
    return levels[1 + math.floor((index - 1) * (BANDS - 1) / (count - 1) + 0.5)]
end

-- Lighten a "#RRGGBB" colour toward white by amount (0 to 1).
local function lighten(hex, amount)
    local channels = {}
    for index = 1, 3 do
        local value = tonumber(hex:sub(2 * index, 2 * index + 1), 16)
        channels[index] = math.floor(value + (255 - value) * amount + 0.5)
    end
    return string.format("#%02X%02X%02X", channels[1], channels[2], channels[3])
end

local STYLES = {}

function STYLES.bars(color)
    local count, length, thick, gap = BANDS, 96, 8, 4
    local pitch = thick + gap
    local children, last = {}, {}
    for index = 1, count do
        children[index] = {
            id = "b" .. index, kind = "progress", value = 0,
            width = length, height = thick,
            rotation = -90, x = (index - (count + 1) / 2) * pitch, y = 0,
            style = { fill_color = color, background_color = "#FFFFFF1A" },
        }
    end
    return {
        width = count * pitch - gap, height = length, children = children,
        update = function(target, levels)
            for index = 1, count do
                local value = quantize(levels[index])
                if last[index] ~= value then
                    last[index] = value
                    sf2.ui.update(target, "b" .. index, { value = value })
                end
            end
        end,
    }
end

function STYLES.split(color)
    local count, length, thick, gap = BANDS, 96, 8, 4
    local pitch = thick + gap
    local half = length / 2
    local children, last = {}, {}
    for index = 1, count do
        local x = (index - (count + 1) / 2) * pitch
        local style = { fill_color = color, background_color = "#FFFFFF1A" }
        children[#children + 1] = {
            id = "u" .. index, kind = "progress", value = 0, width = half, height = thick,
            rotation = -90, x = x, y = -half / 2, style = style,
        }
        children[#children + 1] = {
            id = "d" .. index, kind = "progress", value = 0, width = half, height = thick,
            rotation = 90, x = x, y = half / 2, style = style,
        }
    end
    return {
        width = count * pitch - gap, height = length, children = children,
        update = function(target, levels)
            for index = 1, count do
                local value = quantize(levels[index])
                if last[index] ~= value then
                    last[index] = value
                    sf2.ui.update(target, "u" .. index, { value = value })
                    sf2.ui.update(target, "d" .. index, { value = value })
                end
            end
        end,
    }
end

function STYLES.dots(color)
    local count, size, pitch, height = BANDS, 12, 14, 100
    local travel = height - size
    local children, last = {}, {}
    for index = 1, count do
        children[index] = {
            id = "p" .. index, kind = "image", sprite = sprites.dot, color = color,
            width = size, height = size,
            x = (index - (count + 1) / 2) * pitch, y = travel / 2, scale = 0.75,
        }
    end
    return {
        width = count * pitch, height = height, children = children,
        update = function(target, levels)
            for index = 1, count do
                local value = quantize(levels[index])
                if last[index] ~= value then
                    last[index] = value
                    sf2.ui.update(target, "p" .. index, {
                        y = travel / 2 - value * travel, scale = 0.75 + 0.5 * value,
                    })
                end
            end
        end,
    }
end

function STYLES.wave(color)
    local count, size, pitch, height = 40, 6, 5, 80
    local travel = height - size
    local children, last = {}, {}
    for index = 1, count do
        children[index] = {
            id = "w" .. index, kind = "image", sprite = sprites.dot, color = color,
            width = size, height = size,
            x = (index - (count + 1) / 2) * pitch, y = travel / 2,
        }
    end
    return {
        width = count * pitch, height = height, children = children,
        update = function(target, levels)
            for index = 1, count do
                local position = 1 + (index - 1) * (BANDS - 1) / (count - 1)
                local value = quantize(band_at(levels, position))
                if last[index] ~= value then
                    last[index] = value
                    sf2.ui.update(target, "w" .. index, { y = travel / 2 - value * travel })
                end
            end
        end,
    }
end

function STYLES.segments(color)
    local columns, rows = 12, 8
    local block_w, block_h, gap = 14, 6, 3
    local pitch_x, pitch_y = block_w + gap, block_h + gap
    local children, lit = {}, {}
    for column = 1, columns do
        lit[column] = 0
        for row = 1, rows do
            children[#children + 1] = {
                id = "s" .. column .. "_" .. row, kind = "image", sprite = sprites.block,
                color = lighten(color, (row - 1) / (rows - 1) * 0.55),
                width = block_w, height = block_h, alpha = 0.14,
                x = (column - (columns + 1) / 2) * pitch_x,
                y = (rows / 2 - row + 0.5) * pitch_y,
            }
        end
    end
    return {
        width = columns * pitch_x - gap, height = rows * pitch_y - gap, children = children,
        update = function(target, levels)
            for column = 1, columns do
                local now = math.floor(sample(levels, column, columns) * rows + 0.5)
                local before = lit[column]
                if now ~= before then
                    for row = math.min(now, before) + 1, math.max(now, before) do
                        sf2.ui.update(target, "s" .. column .. "_" .. row, { alpha = now > before and 1 or 0.14 })
                    end
                    lit[column] = now
                end
            end
        end,
    }
end

function STYLES.radial(color)
    local count, inner, reach, thick, tall = 32, 34, 30, 4, 10
    local extent = (inner + reach + tall) * 2
    local children, last = {}, {}
    local function place(index, value)
        local angle = (index - 1) / count * 2 * math.pi
        local radius = inner + tall / 2 + value * reach
        return math.floor(math.sin(angle) * radius * 2 + 0.5) / 2,
            -math.floor(math.cos(angle) * radius * 2 + 0.5) / 2
    end
    for index = 1, count do
        local x, y = place(index, 0)
        children[index] = {
            id = "r" .. index, kind = "image", sprite = sprites.block, color = color,
            width = thick, height = tall,
            rotation = (index - 1) / count * 360, x = x, y = y,
        }
    end
    return {
        width = extent, height = extent, children = children,
        update = function(target, levels)
            for index = 1, count do
                -- Mirror the 16 bands so the ring is symmetrical.
                local band = index <= BANDS and index or (count + 1 - index)
                local value = quantize(levels[band])
                if last[index] ~= value then
                    last[index] = value
                    local x, y = place(index, value)
                    sf2.ui.update(target, "r" .. index, { x = x, y = y })
                end
            end
        end,
    }
end

local function option_list(order, prefix)
    local list = {}
    for _, id in ipairs(order) do
        list[#list + 1] = { id = id, label = sf2.text.get(prefix .. id) }
    end
    return list
end

-- Register the visualizer's settings and pictures. Called while the mod loads.
function viz.init(group)
    sprites.dot = sf2.assets.sprite("sprites/viz_dot")
    sprites.block = sf2.assets.sprite("sprites/viz_block")

    settings.enabled = sf2.settings.toggle {
        id = "viz_enabled",
        label = sf2.text.get("setting.viz"),
        description = sf2.text.get("setting.viz_description"),
        group = group,
        default = false,
    }
    settings.style = sf2.settings.choice {
        id = "viz_style",
        label = sf2.text.get("setting.viz_style"),
        group = group,
        choices = option_list(STYLE_ORDER, "setting.style_"),
        default = "bars",
    }
    settings.color = sf2.settings.choice {
        id = "viz_color",
        label = sf2.text.get("setting.viz_color"),
        group = group,
        choices = option_list(COLOR_ORDER, "setting.color_"),
        default = "pink",
    }
    settings.position = sf2.settings.choice {
        id = "viz_position",
        label = sf2.text.get("setting.viz_position"),
        group = group,
        choices = option_list({ "bottom", "top" }, "setting.pos_"),
        default = "bottom",
    }
    settings.size = sf2.settings.choice {
        id = "viz_size",
        label = sf2.text.get("setting.viz_size"),
        group = group,
        choices = option_list(SIZE_ORDER, "setting.size_"),
        default = "medium",
    }
    settings.opacity = sf2.settings.slider {
        id = "viz_opacity",
        label = sf2.text.get("setting.viz_opacity"),
        group = group,
        min = 0.2, max = 1, step = 0.1, default = 0.8,
    }
end

local function current_signature()
    return table.concat({
        sf2.settings.get(settings.style), sf2.settings.get(settings.color),
        sf2.settings.get(settings.position), sf2.settings.get(settings.size),
        tostring(sf2.settings.get(settings.opacity)),
    }, "|")
end

local function open_view()
    local style = sf2.settings.get(settings.style)
    local scale = SIZES[sf2.settings.get(settings.size)] or 1
    local layout = (STYLES[style] or STYLES.bars)(COLORS[sf2.settings.get(settings.color)] or COLORS.pink)
    -- Scaling grows the picture around its centre, so move it in from the edge.
    local margin = layout.height * (scale - 1) / 2
    local placement
    if sf2.settings.get(settings.position) == "top" then
        placement = { anchor = "top", y = 92 + margin }
    else
        placement = { anchor = "bottom", y = -(20 + margin) }
    end
    view = sf2.ui.open {
        mount = "hud",
        placement = placement,
        root = {
            id = "viz_root", kind = "stack",
            width = layout.width, height = layout.height,
            scale = scale, alpha = sf2.settings.get(settings.opacity),
            children = layout.children,
        },
    }
    built = layout
    state = spectrum.new()
    open_signature = current_signature()
end

function viz.close()
    if view then sf2.ui.close(view) end
    view, built, state, open_signature = nil, nil, nil, nil
end

function viz.is_open()
    return view ~= nil
end

-- Called every frame while a fight is on. active is true while one of our
-- tracks is playing; energy (0 to 1) follows its volume.
function viz.step(dt, energy, active)
    if not settings.enabled then return end
    local wanted = active and sf2.settings.get(settings.enabled)
    if view and not sf2.ui.is_open(view) then
        view, built, state, open_signature = nil, nil, nil, nil
    end
    if view and (not wanted or open_signature ~= current_signature()) then
        viz.close()
    end
    if not wanted then return end
    if not view then open_view() end
    spectrum.step(state, dt, energy)
    built.update(view, state.levels)
end

viz.STYLE_ORDER = STYLE_ORDER
viz.COLOR_ORDER = COLOR_ORDER
viz.SIZE_ORDER = SIZE_ORDER

return viz
