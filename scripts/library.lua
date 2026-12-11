local sf2 = require("sf2")
local custom = require("playlists")

local CATEGORIES = { "fights", "bosses", "finale", "underworld", "underworld_bosses" }
local MAX_NUMBERED = 64

local function scan(folder)
    local tracks, seen = {}, {}

    local function add(path)
        if seen[path] then return end
        seen[path] = true
        if sf2.assets.exists(path) then
            tracks[#tracks + 1] = { path = path, clip = sf2.assets.audio(path) }
        else
            sf2.log.warn("Music Playlists: missing track " .. path)
        end
    end

    for index = 1, MAX_NUMBERED do
        local path = "audio/" .. folder .. "/" .. index
        if sf2.assets.exists(path) then add(path) end
    end

    local named = type(custom) == "table" and custom[folder]
    if type(named) == "table" then
        for _, name in ipairs(named) do
            if type(name) == "string" and name:match("^[%w_%-]+$") then
                add("audio/" .. folder .. "/" .. name)
            else
                sf2.log.warn("Music Playlists: ignored invalid track name in playlists.lua: " .. tostring(name))
            end
        end
    end
    return tracks
end

local library = { categories = CATEGORIES, pools = {}, shared = scan("all") }
for _, category in ipairs(CATEGORIES) do
    library.pools[category] = scan(category)
end

-- A category without tracks of its own plays the shared "all" playlist.
function library.pool(category)
    local own = library.pools[category]
    if own and #own > 0 then return own end
    return library.shared
end

function library.total()
    local count = #library.shared
    for _, category in ipairs(CATEGORIES) do count = count + #library.pools[category] end
    return count
end

-- Which playlist a fight uses. Returns nil for fights that keep the game's music.
function library.category(fight)
    if fight.underworld or fight.mode == "raid" then
        -- DE128's late raid bosses, including their Hard Mode entries.
        if type(fight.id) == "string" and fight.id:match("^de128:fights/uw_boss_1[0-4]_") then
            return "underworld_bosses"
        end
        return "underworld"
    end
    if type(fight.id) == "string" and fight.id:match("^core:fights/zone_7/[^/]*boss_titan[^/]*/6$") then
        return "finale"
    end
    if fight.mode == "boss" or fight.mode == "final" then return "bosses" end
    if fight.mode ~= "dojo" then return "fights" end
    return nil
end

return library
