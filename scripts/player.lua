local sf2 = require("sf2")
local library = require("library")
local visualizer = require("visualizer")

local group = sf2.text.get("setting.group")

local enabled = sf2.settings.toggle {
    id = "playlists_enabled",
    label = sf2.text.get("setting.enabled"),
    description = sf2.text.get("setting.enabled_description"),
    group = group,
    default = true,
}

local active_playlist
if #library.custom_playlists > 0 then
    local playlist_choices = {
        { id = "all", label = sf2.text.get("setting.playlist_all") },
    }
    for _, playlist in ipairs(library.custom_playlists) do
        playlist_choices[#playlist_choices + 1] = { id = playlist.id, label = playlist.label }
    end
    active_playlist = sf2.settings.choice {
        id = "active_playlist",
        label = sf2.text.get("setting.active_playlist"),
        description = sf2.text.get("setting.active_playlist_description"),
        group = group,
        choices = playlist_choices,
        default = "all",
    }
end

local mode = sf2.settings.choice {
    id = "playlist_mode",
    label = sf2.text.get("setting.mode"),
    description = sf2.text.get("setting.mode_description"),
    group = group,
    choices = {
        { id = "shuffle", label = sf2.text.get("setting.mode_shuffle") },
        { id = "order", label = sf2.text.get("setting.mode_order") },
        { id = "repeat", label = sf2.text.get("setting.mode_repeat") },
    },
    default = "shuffle",
}

local volume = sf2.settings.slider {
    id = "playlist_volume",
    label = sf2.text.get("setting.volume"),
    description = sf2.text.get("setting.volume_description"),
    group = group,
    min = 0, max = 100, step = 5, default = 60,
}

local fade = sf2.settings.slider {
    id = "playlist_fade",
    label = sf2.text.get("setting.fade"),
    description = sf2.text.get("setting.fade_description"),
    group = group,
    min = 0, max = 6, step = 0.5, default = 2,
}

local toggles = {}
for _, category in ipairs(library.categories) do
    toggles[category] = sf2.settings.toggle {
        id = "playlist_" .. category,
        label = sf2.text.get("setting.cat_" .. category),
        group = group,
        default = true,
    }
end

visualizer.init(sf2.text.get("setting.viz_group"))

local FADE_RATE = 20
local FADE_DT = 1 / FADE_RATE
local RESULTS_HOLD_SECONDS = 1.5
local has_frame_hook = sf2.fx and type(sf2.fx.on_frame) == "function"

local slot -- playlist category of the fight being played, nil = game music
local prepared = false
local playing, playing_volume, current
local attempts = 0
local native_volume = 1
local phase, phase_elapsed
local cursor, bags, last_played = {}, {}, {}

local function wanted_volume()
    local value = tonumber(sf2.settings.get(volume)) or 60
    return math.max(0, math.min(1, value / 100))
end

local function set_native(value)
    local clamped = math.max(0, math.min(1, value))
    if native_volume == clamped then return end
    sf2.audio.set_game_volume { music = clamped }
    native_volume = clamped
end

local function stop_track()
    if playing then sf2.audio.stop(playing) end
    playing, playing_volume = nil, nil
end

local function reset_phase()
    phase, phase_elapsed = nil, 0
end

local function active_pool()
    if not slot then return nil, nil end
    if not sf2.settings.get(enabled) or not sf2.settings.get(toggles[slot]) then return nil, nil end
    local selected = active_playlist and sf2.settings.get(active_playlist) or "all"
    local pool = library.pool(slot, selected)
    if #pool == 0 then return nil, nil end
    local key = (#library.custom_playlists > 0) and selected or slot
    return pool, key
end

local function shuffled_pick(pool, key)
    local bag = bags[key]
    if not bag or #bag == 0 then
        bag = {}
        for index = 1, #pool do bag[index] = index end
        for index = #bag, 2, -1 do
            local other = math.random(index)
            bag[index], bag[other] = bag[other], bag[index]
        end
        -- Never start a new shuffle with the track that just played.
        if #bag > 1 and bag[#bag] == last_played[key] then
            bag[1], bag[#bag] = bag[#bag], bag[1]
        end
        bags[key] = bag
    end
    return table.remove(bag)
end

local function pick(pool, key, play_mode)
    if play_mode == "order" then
        cursor[key] = ((cursor[key] or 0) % #pool) + 1
        return cursor[key]
    end
    if play_mode == "repeat" and current and current.key == key and pool[current.index] then
        return current.index
    end
    return shuffled_pick(pool, key)
end

local function try_start(pool, key)
    local play_mode = sf2.settings.get(mode)
    local index = pick(pool, key, play_mode)
    local track = pool[index]
    local reason
    playing, reason = sf2.audio.try_play(track.clip, {
        clock = "game",
        loop = play_mode == "repeat",
        volume = wanted_volume(),
    })
    if playing then
        playing_volume = wanted_volume()
        current = { key = key, index = index }
        last_played[key] = index
        attempts = 0
        set_native(0)
    else
        attempts = attempts + 1
        if attempts == 2 then
            sf2.log.warn("Music Playlists could not play " .. track.path .. ": " .. tostring(reason))
        end
    end
end

-- Runs while a fight is on: starts the next track the moment one ends,
-- and switches immediately if the player picks another playlist in settings.
local function tick()
    if phase or not slot then return end
    local pool, key = active_pool()
    if not pool then
        stop_track()
        current = nil
        set_native(1)
        return
    end

    if playing and current and current.key ~= key then
        stop_track()
        current = nil
        attempts = 0
    end

    if playing and not sf2.audio.is_playing(playing) then
        playing, playing_volume = nil, nil
    end

    if playing then
        local wanted = wanted_volume()
        if playing_volume ~= wanted then
            sf2.audio.set_volume(playing, wanted)
            playing_volume = wanted
        end
    elseif attempts < 2 then
        try_start(pool, key)
    end
end

local function stop()
    reset_phase()
    stop_track()
    visualizer.close()
    set_native(1)
    slot, prepared, current, attempts = nil, false, nil, 0
end

local function prepare(category)
    stop()
    prepared = true
    slot = category
    -- Eclipse can start its own music before the fight scene callback.
    if active_pool() then set_native(0) end
end

local function begin_fade_out()
    if not slot then return end
    if not has_frame_hook then
        stop()
        return
    end
    if playing and sf2.audio.is_playing(playing) then
        phase, phase_elapsed = "hold", 0
    elseif native_volume < 1 then
        stop_track()
        phase, phase_elapsed = "fade_in", 0
    else
        stop()
    end
end

local function step_fade()
    phase_elapsed = phase_elapsed + FADE_DT
    local seconds = math.max(0.1, tonumber(sf2.settings.get(fade)) or 2)
    local cut = (tonumber(sf2.settings.get(fade)) or 2) <= 0

    if phase == "hold" then
        if not playing or not sf2.audio.is_playing(playing) then
            stop_track()
            phase, phase_elapsed = "fade_in", 0
        elseif phase_elapsed >= RESULTS_HOLD_SECONDS then
            phase, phase_elapsed = "fade_out", 0
        end
    elseif phase == "fade_out" then
        if cut or not playing or not sf2.audio.is_playing(playing) then
            stop_track()
            phase, phase_elapsed = "fade_in", 0
            return
        end
        local progress = math.min(1, phase_elapsed / seconds)
        local level = wanted_volume() * (1 - progress)
        sf2.audio.set_volume(playing, level)
        playing_volume = level
        if progress >= 1 then
            stop_track()
            phase, phase_elapsed = "fade_in", 0
        end
    elseif phase == "fade_in" then
        if cut then
            stop()
            return
        end
        local progress = math.min(1, phase_elapsed / seconds)
        set_native(progress)
        if progress >= 1 then stop() end
    end
end

local function step(dt)
    dt = dt or FADE_DT
    if phase then step_fade() else tick() end
    local active, energy = false, 0
    if playing ~= nil then
        active = true
        local wanted = wanted_volume()
        if wanted > 0 then
            energy = math.min(1, (playing_volume or 0) / wanted)
        end
    elseif slot ~= nil and not phase then
        active = true
        energy = native_volume
    end
    visualizer.step(dt, energy, active)
end

if has_frame_hook then
    sf2.fx.on_frame(function() step(FADE_DT) end, { rate = FADE_RATE })
end

sf2.battles.on_prepare(function(fight)
    if fight.preview then return end
    prepare((not fight.tutorial) and library.category(fight) or nil)
end)

sf2.battles.register {
    id = "playlist_rules",
    page = sf2.map.get("core:zones/zone_1"),
    type = "hidden",
    title = "Music Playlists",
    fights = {{
        opponents = {{ fighter = "core:warrior-templates/default", level = 1 }},
        rules = {{
            kind = "behavior",
            every_fight = true,
            target = "player",
            behavior = {
                on_fight_begin = function()
                    -- Duels and some offline fights do not fire battles.on_prepare.
                    if not prepared then prepare("fights") end
                    tick()
                end,
                on_round_begin = function() tick() end,
                on_tick = function(_, _, event)
                    -- Fallback for builds without sf2.fx.on_frame.
                    if not has_frame_hook and event and event.frame and event.frame % 6 == 0 then step(0.1) end
                end,
                on_fight_end = function() begin_fade_out() end,
            },
        }},
    }},
}

sf2.story.on("scene_enter", function(event)
    if event.scene == "fight" then tick() else stop() end
end)
sf2.story.on("raid_map_enter", stop)
sf2.story.on("session", stop)

sf2.log.info(string.format("Music Playlists %s loaded: %d tracks", sf2.mod.version, library.total()))

return { prepare = prepare, tick = tick, stop = stop, begin_fade_out = begin_fade_out, step = step }
