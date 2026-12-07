local sf2 = require("sf2")
local history = require("history")
local capture = {}

local last_fields = {
    result = "", mode = "", weapon = "", rounds = 0, frames = 0,
    contacts = 0, clean_hits = 0, first_side = "", first_frame = 0,
    best_combo = 0, crits = 0, damage_dealt = 0, damage_received = 0,
    near_misses = -1, style_rank = -1, best_style = "",
}
local summed_totals = {
    "rounds", "frames", "contacts", "clean_hits", "crits",
    "damage_dealt", "damage_received", "critical_kos", "combo_rounds", "near_misses",
}
-- This order is part of the persisted Underworld totals.
local total_keys = { "fights", "wins", "best_combo", "attempts", "landed" }
for _, key in ipairs(summed_totals) do total_keys[#total_keys + 1] = key end

local fields = { raid_totals = "" }
local retired = { "blocks", "total_blocks" }
for key in pairs(last_fields) do retired[#retired + 1] = key end
for _, key in ipairs(total_keys) do fields["total_" .. key] = 0 end
history.register(fields)

local campaign_modes = {
    story = true, tournament = true, survival = true, challenge = true,
    boss = true, final = true, ascension = true, replayable = true, periodic = true,
}
local valid_results = { win = true, loss = true, timeout = true, surrender = true }
local next_mode, current, round_active
local round_combo, round_critical_ko
local move, attempted, landed
local guard_signal = "KpyrCombatJournalGuard"

local function add_totals(write, summary, read)
    for _, key in ipairs(summed_totals) do
        local field = "total_" .. key
        write[field] = (read(field) or 0) + math.max(0, summary[key] or 0)
    end
    write.total_fights = (read("total_fights") or 0) + 1
    write.total_wins = (read("total_wins") or 0) + (summary.result == "win" and 1 or 0)
    write.total_best_combo = math.max(read("total_best_combo") or 0, summary.best_combo or 0)
end

local function read_raid_totals()
    local values = (sf2.state.get("raid_totals") or ""):gmatch("%d+")
    local totals = {}
    for _, key in ipairs(total_keys) do totals["total_" .. key] = tonumber((values())) or 0 end
    return totals
end

sf2.state.register {
    version = 6,
    fields = fields,
    tombstones = retired,
    migrations = {
        [1] = function(old)
            if valid_results[old.result] then
                -- Version 1 recorded just the last fight.
                add_totals(old, old, function(key) return old[key] end)
            end
        end,
        [2] = function(old)
            if valid_results[old.result] and old.total_fights and old.total_fights > 0 then
                history.append(old, old, function(key) return old[key] end)
            end
        end,
        [3] = function(old)
            old.total_attempts, old.total_landed = 0, 0
        end,
        [4] = history.migrate,
        [5] = function() end, -- The tombstones retire the unused last-fight fields.
    },
}

sf2.battles.on_prepare(function(fight)
    if fight.preview then return end
    next_mode = nil
    if fight.tutorial or fight.id:sub(1, #"practice.helper:") == "practice.helper:" then return end
    if fight.underworld or fight.mode == "raid" then
        next_mode = "raid"
    elseif campaign_modes[fight.mode] then
        next_mode = fight.mode
    end
end)

sf2.story.on("session", function()
    next_mode, current, round_active = nil, nil, false
end)

local function weapon_subtype()
    for _, item in ipairs(sf2.profile.equipment()) do
        if type(item.type) == "string" and item.type:lower() == "weapon" then
            return item.subtype or ""
        end
    end
    return ""
end

local function record_damage(field, event)
    if not round_active then return false end
    local before, after = event.health_before, event.health_after
    if type(before) == "number" and type(after) == "number" and before > after then
        current[field] = current[field] + math.max(0, before - math.max(0, after))
        return true
    end
    return false
end

local function finish_round()
    if not round_active then return end
    if round_combo >= 6 then current.combo_rounds = current.combo_rounds + 1 end
    if round_critical_ko then current.critical_kos = current.critical_kos + 1 end
    round_active = false
end

local function count_attempt()
    if not attempted then
        current.attempts = current.attempts + 1
        attempted = true
    end
end

capture.behavior = {
    on_fight_begin = function()
        current, round_active = nil, false
        if next_mode then
            current = {}
            for key, default in pairs(last_fields) do current[key] = default end
            current.critical_kos, current.combo_rounds = 0, 0
            current.attempts, current.landed = 0, 0
            -- Request a fresh signal so disabling No Idle Guard cannot leave a stale active marker.
            if next_mode ~= "raid" then
                current.guard_probe = sf2.story.set_variable { name = guard_signal, value = "pending" }
            end
            current.mode = next_mode
            current.weapon = weapon_subtype()
        end
        next_mode = nil
    end,

    on_round_begin = function()
        if current then
            current.rounds = current.rounds + 1
            round_combo, round_critical_ko = 0, false
            move, attempted, landed = nil, false, false
            round_active = true
        end
    end,

    on_tick = function(_, fighter, event)
        if not round_active then return end
        current.frames = event.frame
        if not move or attempted then return end
        local snapshot = fighter:snapshot()
        local animation = snapshot and snapshot.self and snapshot.self.animation
        if not animation or animation.name ~= move then return end
        for _, window in ipairs(animation.intervals or {}) do
            if window.type == "attack" then
                count_attempt()
                return
            end
        end
    end,

    on_animation_start = function(_, fighter, event)
        if not round_active or event.target ~= "self" then return end
        move, attempted, landed = nil, false, false
        local snapshot = fighter:snapshot()
        local animation = snapshot and snapshot.self and snapshot.self.animation
        if animation and animation.type == "attack" and animation.name == event.animation_name then
            move = animation.name
        end
    end,

    on_post_hit = function(_, _, event)
        if not round_active or type(event.blocked) ~= "boolean" then return end
        local outgoing = event.target == "opponent"
        if not outgoing and event.target ~= "self" then return end
        if outgoing then current.contacts = current.contacts + 1 end
        local source = event.attack
        if outgoing and move and not landed and not event.ranged and not event.magic
            and ((source and source.kind == "fighter" and source.animation_name == move)
                or (not source and (event.weapon or event.unarmed))) then
            count_attempt()
            current.landed = current.landed + 1
            landed = true
        end
        if event.blocked then return end

        if current.first_side == "" then
            current.first_side = outgoing and "player" or "opponent"
            current.first_frame = current.frames
        end
        if outgoing then
            current.clean_hits = current.clean_hits + 1
            if event.critical then current.crits = current.crits + 1 end
        end
    end,

    on_combo_changed = function(_, _, event)
        if round_active then
            round_combo = math.max(round_combo, event.combo, event.last_combo or 0)
            current.best_combo = math.max(current.best_combo, round_combo)
        end
    end,

    on_style_changed = function(_, _, event)
        if round_active and event.style_rank > current.style_rank then
            current.style_rank, current.best_style = event.style_rank, event.style_name or ""
        end
    end,

    on_damage_dealt = function(_, fighter, event)
        if not record_damage("damage_dealt", event) then return end
        if event.health_after > 0 or event.blocked ~= false or not event.critical then return end
        local snapshot = fighter and fighter:snapshot()
        local opponent = snapshot and snapshot.opponent
        if opponent and not opponent.actor and opponent.health == 0 then
            round_critical_ko = true
        end
    end,
    on_damage_received = function(_, _, event) record_damage("damage_received", event) end,
    on_round_end = finish_round,

    on_fight_end = function(_, fighter, event)
        finish_round()
        local summary = current
        current, round_active = nil, false
        if not summary or summary.rounds == 0 or not valid_results[event.player_result] then return end
        local snapshot = fighter and fighter:snapshot()
        if snapshot and snapshot.self and type(snapshot.self.near_misses) == "number" then
            summary.near_misses = snapshot.self.near_misses
        end
        summary.result = event.player_result
        summary.damage_dealt = math.floor(summary.damage_dealt * 100 + 0.5)
        summary.damage_received = math.floor(summary.damage_received * 100 + 0.5)
        local write, raid_totals = {}, read_raid_totals()
        if not summary.guard_probe or sf2.story.variable(guard_signal) ~= "active" then
            summary.attempts, summary.landed = nil, nil
        end
        if summary.mode == "raid" then
            add_totals(raid_totals, summary, function(key) return raid_totals[key] end)
            local values = {}
            for index, key in ipairs(total_keys) do values[index] = raid_totals["total_" .. key] end
            write.raid_totals = table.concat(values, ",")
        else
            add_totals(write, summary, sf2.state.get)
            if summary.attempts then
                write.total_attempts = (sf2.state.get("total_attempts") or 0) + summary.attempts
                write.total_landed = (sf2.state.get("total_landed") or 0) + summary.landed
            end
        end
        local number = (write.total_fights or sf2.state.get("total_fights") or 0) + raid_totals.total_fights
        history.append(write, summary, sf2.state.get, number)
        sf2.state.set(write)
        return summary
    end,
}

function capture.all_time(scope)
    if scope == "online" then return nil end
    local raid_totals = (scope == "all" or scope == "raid") and read_raid_totals()
    local totals = {}
    for _, key in ipairs(total_keys) do
        local field = "total_" .. key
        local campaign = scope == "raid" and 0 or sf2.state.get(field) or 0
        local raid = raid_totals and raid_totals[field] or 0
        totals[key] = key == "best_combo" and math.max(campaign, raid) or campaign + raid
    end
    totals.includes_underworld = raid_totals and raid_totals.total_fights > 0
    return totals
end

return capture
