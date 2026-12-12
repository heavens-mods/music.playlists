local sf2 = require("sf2")
local custom = require("playlists")

local CATEGORIES = { "fights", "bosses", "finale", "underworld", "underworld_bosses" }
local MAX_NUMBERED = 64
local MAX_CUSTOM_PLAYLISTS = 7

local function valid_id(value)
    return type(value) == "string"
        and #value >= 1 and #value <= 64
        and value ~= "all"
        and value:match("^[a-z0-9_%-]+$") ~= nil
end

local function sanitize_label(label, fallback)
    local text = type(label) == "string" and label:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if text == "" then text = fallback end
    if #text > 32 then text = text:sub(1, 32) end
    return text
end

local function scan_folder(folder, named_list)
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

    if type(named_list) == "table" then
        for _, name in ipairs(named_list) do
            if type(name) == "string" and name:match("^[%w_%-]+$") then
                add("audio/" .. folder .. "/" .. name)
            else
                sf2.log.warn("Music Playlists: ignored invalid track name in playlists.lua: " .. tostring(name))
            end
        end
    end
    return tracks
end

local library = {
    categories = CATEGORIES,
    pools = {},
    shared = scan_folder("all", type(custom) == "table" and custom.all or nil),
    custom_playlists = {},
    by_id = {},
    combined = {},
}

for _, category in ipairs(CATEGORIES) do
    library.pools[category] = scan_folder(category, type(custom) == "table" and custom[category] or nil)
end

-- Load user-created named playlists from playlists.lua (up to 7, matching Eclipse's 8-choice limit with "All").
local seen_ids = {}
local custom_defs = type(custom) == "table" and custom.playlists
if type(custom_defs) == "table" then
    for _, entry in ipairs(custom_defs) do
        if #library.custom_playlists >= MAX_CUSTOM_PLAYLISTS then break end
        if type(entry) == "table" and valid_id(entry.id) and not seen_ids[entry.id] then
            local tracks = scan_folder("playlists/" .. entry.id, entry.tracks)
            if #tracks > 0 then
                seen_ids[entry.id] = true
                local playlist = {
                    id = entry.id,
                    label = sanitize_label(entry.label, entry.id),
                    tracks = tracks,
                }
                library.custom_playlists[#library.custom_playlists + 1] = playlist
                library.by_id[playlist.id] = playlist
            end
        end
    end
end

-- Build the master "all" pool containing every track from every custom playlist
-- plus any legacy folder tracks (deduplicated by asset path).
local combined_seen = {}
local function append_unique(list)
    for _, track in ipairs(list) do
        if not combined_seen[track.path] then
            combined_seen[track.path] = true
            library.combined[#library.combined + 1] = track
        end
    end
end

for _, playlist in ipairs(library.custom_playlists) do
    append_unique(playlist.tracks)
end
append_unique(library.shared)
for _, category in ipairs(CATEGORIES) do
    append_unique(library.pools[category])
end

-- Resolve the active track pool:
-- - If a specific custom playlist ID is selected (e.g. "vergil"), return its tracks.
-- - If "all" is selected and custom playlists exist, return all tracks across all playlists.
-- - Otherwise fall back to legacy category folders -> shared "all" folder -> combined pool.
function library.pool(category, selected_playlist)
    if selected_playlist and selected_playlist ~= "all" then
        local chosen = library.by_id[selected_playlist]
        if chosen and #chosen.tracks > 0 then return chosen.tracks end
    end
    if #library.custom_playlists > 0 then
        return library.combined
    end
    local own = category and library.pools[category]
    if own and #own > 0 then return own end
    if #library.shared > 0 then return library.shared end
    return library.combined
end

function library.total()
    return #library.combined
end

function library.category(fight)
    if fight.underworld or fight.mode == "raid" then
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
