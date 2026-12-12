-- A simulated spectrum. Eclipse gives mods no access to the audio signal, so
-- these levels are not read from the music: they are a believable equaliser
-- that kicks on a beat, flickers in the highs and settles when the music stops.

local BANDS = 16

local function clamp01(value)
    if value < 0 then return 0 end
    if value > 1 then return 1 end
    return value
end

local function new(rand)
    rand = rand or math.random
    local state = {
        bands = BANDS,
        levels = {},
        targets = {},
        phase = 0,
        time = 0,
        bpm = 96 + math.floor(rand() * 48),
        rand = rand,
    }
    for band = 1, BANDS do
        state.levels[band] = 0
        state.targets[band] = 0
    end
    return state
end

-- Advance by dt seconds. energy (0..1) scales the whole picture: 1 while the
-- track plays at full volume, falling to 0 as it fades out.
local function step(state, dt, energy)
    energy = clamp01(energy or 0)
    local rand = state.rand
    local old_phase = state.phase
    state.phase = old_phase + dt * state.bpm / 60
    state.time = state.time + dt

    local kick, hat = 0, 0
    if math.floor(state.phase) > math.floor(old_phase) then
        -- Every fourth beat lands a little harder.
        kick = (math.floor(state.phase) % 4 == 0) and 1 or 0.8
    elseif math.floor(state.phase * 2) > math.floor(old_phase * 2) then
        hat = 1
    end

    for band = 1, BANDS do
        local position = (band - 1) / (BANDS - 1)
        local tilt = 1 - 0.45 * position
        local target = state.targets[band] * math.exp(-dt * (2.5 + 5 * position))

        if kick > 0 then
            local weight = math.max(0, 1 - position * 2.6)
            target = math.max(target, kick * weight * (0.75 + 0.25 * rand()) * tilt)
        end
        if hat > 0 then
            local weight = math.max(0, position * 1.7 - 0.55)
            target = math.max(target, weight * (0.5 + 0.4 * rand()))
        end
        if rand() < dt * (1.5 + 5 * position) then
            target = math.max(target, (0.2 + 0.55 * rand()) * tilt)
        end
        local floor = (0.08 + 0.07 * math.sin(state.time * (0.8 + 0.37 * band) + band * 1.7)) * tilt
        target = math.max(target, floor)
        state.targets[band] = target

        local level = state.levels[band]
        local goal = target * energy
        local speed = goal > level and 32 or 9
        level = level + (goal - level) * math.min(1, dt * speed)
        if energy <= 0 and level < 0.01 then level = 0 end
        state.levels[band] = clamp01(level)
    end
end

return { new = new, step = step, BANDS = BANDS }
