local sf2 = require("sf2")
local capture = require("capture")
local card = require("card")

local stats_label = sf2.text.get("journal.fight_stats")
local underworld = sf2.settings.toggle {
    id = "include_underworld",
    label = sf2.text.get("journal.include_underworld"),
    description = sf2.text.get("journal.include_underworld_description"),
    default = false,
}
local view, result_button, remove_old_map_buttons

local function close_result_button()
    if result_button and sf2.ui.is_open(result_button) then sf2.ui.close(result_button) end
    result_button = nil
end

local function open_last_fight(summary)
    if view and sf2.ui.is_open(view) then return end
    view = card.open(summary)
end

local function clear_old_map_buttons()
    local campaign_removed = sf2.map.hide_button("post_fight")
    local underworld_removed = sf2.map.hide_button("last_underworld")
    remove_old_map_buttons = not (campaign_removed and underworld_removed)
end

local capture_begin = capture.behavior.on_fight_begin
local capture_end = capture.behavior.on_fight_end

capture.behavior.on_fight_begin = function(...)
    close_result_button()
    capture_begin(...)
end

capture.behavior.on_fight_end = function(...)
    local summary = capture_end(...)
    -- shortcut: skip the HUD behind raid results until Eclipse exposes a result action.
    if not summary or summary.result == "surrender" or summary.mode == "raid" then return end

    -- Keep the native results and Retry controls in place.
    result_button = sf2.ui.open {
        id = "journal_result_button", mount = "hud",
        -- shortcut: the result screen does not expose its OK button's bounds to Lua.
        placement = { anchor = "bottom", y = -18 },
        root = {
            id = "fight_stats", kind = "button", width = 168, height = 44,
            text = sf2.text.read(stats_label),
            on_click = function() open_last_fight(summary) end,
        },
    }
    if sf2.ui.tween then
        -- shortcut: approximate the tally's finish until Eclipse exposes its completion event.
        sf2.ui.update(result_button, "fight_stats", { y = 64, alpha = 0 })
        sf2.ui.tween(result_button, "fight_stats", { y = 0, alpha = 1 }, 0.15,
            { delay = 4, ease = "out" })
    end
end

sf2.battles.register {
    id = "journal_rules",
    page = sf2.map.get("core:zones/zone_1"),
    type = "hidden",
    title = "Combat Journal",
    fights = { {
        opponents = { { fighter = "core:warrior-templates/default", level = 1 } },
        rules = { {
            kind = "behavior",
            every_fight = true,
            target = "player",
            behavior = capture.behavior,
        } },
    } },
}

local all_time_button = sf2.ui.dojo_button {
    id = "all_time",
    image = sf2.assets.sprite("sprites/journal_button"),
}
sf2.story.on("dojo_button", function(event)
    if event.button ~= all_time_button then return end
    if view and sf2.ui.is_open(view) then return end
    local include_underworld = sf2.settings.get(underworld)
    view = card.open_all_time(capture.all_time(include_underworld), include_underworld)
end)

sf2.story.on("scene_enter", function(event)
    if event.scene ~= "fight" then close_result_button() end
    if event.scene == "map" and remove_old_map_buttons then clear_old_map_buttons() end
end)
sf2.story.on("session", function()
    close_result_button()
    clear_old_map_buttons()
end)

sf2.log.info("Combat Journal " .. sf2.mod.version .. " loaded.")
