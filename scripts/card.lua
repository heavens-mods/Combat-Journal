local sf2 = require("sf2")
local history = require("history")
local card = {}

local textures = {}
for _, id in ipairs({ "contact", "first", "combo", "crit", "clock", "trophy" }) do
    textures[id] = sf2.assets.sprite("sprites/" .. id)
end
textures.pixel = sf2.assets.sprite("core:ui/atlases/miscsprites.pixel")

local text = {}
for _, key in ipairs({
    "title", "last_fight", "close", "contacts", "contacts_value",
    "first", "player", "opponent", "none", "combo", "crits", "time", "rounds",
    "weapon", "damage_dealt", "damage_received", "hp_percent", "damage_trends", "hit_trends",
    "result.win", "result.loss", "result.surrender", "result.timeout",
    "all_time", "all_time_empty", "fights", "critical_kos", "combo_rounds",
    "near_misses", "history", "history_range", "hit_rate", "history_scope",
    "older", "newer", "chart_average", "win_rate", "fight_number", "recent_hit_rate",
    "accuracy", "accuracy_rate", "recent_accuracy", "best_style",
    "filter.all", "filter.campaign", "filter.online", "online_unavailable",
    "mode.story", "mode.tournament", "mode.survival", "mode.challenge", "mode.boss",
    "mode.final", "mode.ascension", "mode.replayable", "mode.periodic", "mode.raid",
}) do
    text[key] = sf2.text.get("journal." .. key)
end

local function wording(key, ...)
    local value = sf2.text.read(text[key])
    if select("#", ...) == 0 then return value end
    return string.format(value, ...)
end

local width = 556
local column_gap = 24
local column_width = (width - column_gap) / 2
local ink, muted, stamp, brass = "#35271D", "#644A31", "#8B372C", "#94734D"

local function label(value, width, height, size, color, align)
    return {
        kind = "text", width = width, height = height, text = value,
        style = { font_size = size, text_color = color, text_align = align or "left" },
    }
end

local function image(id, width, height)
    return { kind = "image", width = width, height = height, sprite = textures[id], color = ink }
end

local function time(frames)
    local seconds = math.floor(frames / 60)
    return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function metric(icon, title, value, metric_width)
    metric_width = metric_width or column_width
    local icon_size, gap = 34, 10
    local text_width = metric_width - icon_size - gap
    return {
        kind = "row", width = metric_width, height = 56, gap = gap,
        children = {
            image(icon, icon_size, icon_size),
            { kind = "column", width = text_width, height = 48, gap = 1,
                children = {
                    label(title, text_width, 20, 14, muted),
                    label(tostring(value), text_width, 27, 21, ink),
                },
            },
        },
    }
end

local function header(summary, all_time, totals)
    local eyebrow, title, context, tint = wording("title"), wording("last_fight"), "", ink
    if all_time then
        title = wording("all_time")
        if totals and totals.fights > 0 then
            context = wording("fights", totals.fights) .. "  ·  " .. wording("rounds", totals.rounds)
        end
    elseif summary then
        eyebrow = summary.number and wording("fight_number", summary.number) or wording("last_fight")
        title = wording("result." .. summary.result)
        tint = summary.result == "win" and ink or stamp
        context = wording("mode." .. summary.mode)
        if summary.rounds then context = context .. "  ·  " .. wording("rounds", summary.rounds) end
        if summary.weapon ~= "" then
            local weapon = summary.weapon:gsub("(%l)(%u)", "%1 %2")
            context = context .. "  ·  " .. wording("weapon", weapon)
        end
    end
    return {
        kind = "column", width = width, height = 94, gap = 2,
        children = {
            label(eyebrow, width, 20, 14, muted, "center"),
            label(title, width, 37, 31, tint, "center"),
            label(context, width, 23, 15, muted, "center"),
            { kind = "stack", width = width, height = 2, style = { background_color = brass } },
        },
    }
end

local function contacts(summary)
    if not summary.contacts or not summary.clean_hits or summary.contacts == 0 then return wording("none") end
    return wording("contacts_value", summary.clean_hits, summary.contacts)
end

local function hit_metric(summary, accuracy)
    if accuracy then
        local value = summary.attempts and wording("contacts_value", summary.landed or 0, summary.attempts)
        return metric("contact", wording("accuracy"), value or wording("none"))
    end
    return metric("contact", wording("contacts"), contacts(summary))
end

local function metric_row(left, right)
    return { kind = "row", width = width, height = left.height, gap = column_gap, children = { left, right } }
end

local function damage_per_round(report, key)
    if report[key] and report.rounds and report.rounds > 0 then
        return math.floor(report[key] / report.rounds + 0.5)
    end
end

local function damage_row(report)
    local dealt = damage_per_round(report, "damage_dealt")
    local taken = damage_per_round(report, "damage_received")
    return metric_row(
        metric("first", wording("damage_dealt"), dealt and wording("hp_percent", dealt) or wording("none")),
        metric("crit", wording("damage_received"), taken and wording("hp_percent", taken) or wording("none")))
end

local function button(id, title, size, on_click)
    return { id = id, kind = "button", width = size, height = 37, text = title, on_click = on_click }
end

local function close_button()
    return {
        kind = "stack", width = width, height = 49,
        children = { button("close", wording("close"), 180, function(view) sf2.ui.close(view) end) },
    }
end

local function open_card(id, content, animate)
    content[#content + 1] = close_button()
    local height = 4 * (#content - 1)
    for _, node in ipairs(content) do height = height + node.height end
    local view = sf2.ui.open {
        id = id, mount = "modal",
        root = {
            id = "parchment", kind = "stack", width = 600, height = height + 24,
            style = { frame = "scroll" },
            children = { {
                id = "report", kind = "column", width = width, height = height, gap = 4, children = content,
            } },
        },
    }
    if animate ~= false and sf2.ui.tween then
        -- shortcut: expand the whole frame until the game exposes separate scroll rollers.
        sf2.ui.update(view, "parchment", { scale = 0.42 })
        sf2.ui.update(view, "report", { alpha = 0 })
        sf2.ui.tween(view, "parchment", { scale = 1 }, 0.4, { ease = "out" })
        sf2.ui.tween(view, "report", { alpha = 1 }, 0.19, { delay = 0.17, ease = "out" })
    end
    return view
end

function card.open(summary)
    if not summary then return end
    local first_hit = wording("none")
    if summary.first_side ~= "" then
        first_hit = wording(summary.first_side)
        if summary.first_frame then first_hit = first_hit .. "  ·  " .. time(summary.first_frame) end
    end
    local near_misses = summary.near_misses or -1
    local content = {
        header(summary),
        metric_row(hit_metric(summary, summary.attempts ~= nil),
            metric("first", wording("first"), first_hit)),
        metric_row(metric("combo", wording("combo"), summary.best_combo or 0),
            metric("crit", wording("crits"), summary.crits or wording("none"))),
        metric_row(metric("combo", wording("combo_rounds"), summary.combo_rounds or wording("none")),
            metric("crit", wording("critical_kos"), summary.critical_kos or wording("none"))),
        metric_row(metric("clock", wording("time"), summary.frames and time(summary.frames) or wording("none")),
            metric("contact", wording("near_misses"), near_misses >= 0 and near_misses or wording("none"))),
        damage_row(summary),
    }
    content[#content + 1] = {
        kind = "stack", width = width, height = 56,
        children = { metric("trophy", wording("best_style"),
            summary.best_style and summary.best_style ~= "" and summary.best_style or wording("none"), 158) },
    }
    return open_card("journal_last_fight", content)
end

local fights_per_page, chart_gap, bar_steps = 10, 8, 8

local function chart(id, slots, slot_width)
    local columns = {}
    for slot = 1, slots do
        local column_id = id .. "_" .. slot
        local amount = label("", slot_width, 21, 14, ink, "center")
        amount.id = column_id .. "_value"
        local children = { amount }
        for step = bar_steps, 1, -1 do
            local strip = image("pixel", math.min(slot_width, 47), 7)
            strip.id = column_id .. "_" .. step
            children[#children + 1] = strip
        end
        columns[slot] = { id = column_id, kind = "column", width = slot_width,
            height = 77, children = children }
    end
    local title = label("", width, 22, 16, muted)
    title.id = id .. "_title"
    return {
        kind = "column", width = width, height = 106, gap = 3,
        children = {
            title,
            { kind = "row", width = width, height = 77, gap = chart_gap, children = columns },
            { kind = "stack", width = width, height = 1, style = { background_color = brass } },
        },
    }
end

local function update_chart(view, id, key, page, slots, ceiling, value, suffix)
    local sum, count = 0, 0
    for slot = 1, slots do
        local entry = page[slot]
        local column_id = id .. "_" .. slot
        sf2.ui.update(view, column_id, { visible = entry ~= nil })
        if entry then
            local amount = value(entry)
            local steps = 0
            if amount then
                sum, count = sum + amount, count + 1
                if amount > 0 then
                    steps = math.max(1, math.floor(bar_steps * math.min(1, amount / ceiling) + 0.5))
                end
            end
            sf2.ui.update(view, column_id .. "_value", { text = amount and (amount .. suffix) or wording("none") })
            local color = entry.result == "win" and "#89693B" or stamp
            for step = 1, bar_steps do
                sf2.ui.update(view, column_id .. "_" .. step, { alpha = step <= steps and 1 or 0, color = color })
            end
        end
    end
    local average = count > 0 and (math.floor(sum / count + 0.5) .. suffix) or wording("none")
    sf2.ui.update(view, id .. "_title", { text = wording("chart_average", wording(key), average) })
end

local function hit_rate(hits, attempts)
    if not hits or not attempts or attempts <= 0 then return nil end
    return math.floor(100 * hits / attempts + 0.5)
end

local function hit_rate_over(entries, first, last, hits_key, attempts_key)
    local hits, attempts = 0, 0
    for index = first, last do
        local entry = entries[index]
        if entry[hits_key] and entry[attempts_key] then
            hits = hits + entry[hits_key]
            attempts = attempts + entry[attempts_key]
        end
    end
    return hit_rate(hits, attempts)
end

local function open_history(entries, tallest_combo, accuracy)
    local slots = math.min(#entries, fights_per_page)
    local slot_width = math.floor((width - chart_gap * (slots - 1)) / slots)
    local damage_ceiling = 100
    for _, entry in ipairs(entries) do
        damage_ceiling = math.max(damage_ceiling, damage_per_round(entry, "damage_dealt") or 0,
            damage_per_round(entry, "damage_received") or 0)
    end

    local last, damage_mode = #entries, false
    local page = {}
    local function refresh(view, animate)
        local first = math.max(1, last - slots + 1)
        local size = last - first + 1
        page = {}
        for index = 0, size - 1 do
            local slot = size == 1 and math.ceil(slots / 2)
                or 1 + math.floor(index * (slots - 1) / (size - 1) + 0.5)
            page[slot] = entries[first + index]
        end
        for slot = 1, slots do
            local entry = page[slot]
            -- Collapse the whole slot so this row lays out like both chart rows.
            sf2.ui.update(view, "fight_slot_" .. slot, { visible = entry ~= nil })
            if entry then sf2.ui.update(view, "fight_" .. slot, { text = "#" .. entry.number }) end
        end
        sf2.ui.update(view, "range", { text = wording("history_range", entries[first].number, entries[last].number) })
        sf2.ui.update(view, "older", { visible = first > 1 })
        sf2.ui.update(view, "newer", { visible = last < #entries })
        sf2.ui.update(view, "trend_mode", { text = wording(damage_mode and "hit_trends" or "damage_trends") })
        if damage_mode then
            update_chart(view, "upper", "damage_dealt", page, slots, damage_ceiling,
                function(entry) return damage_per_round(entry, "damage_dealt") end, "%")
            update_chart(view, "lower", "damage_received", page, slots, damage_ceiling,
                function(entry) return damage_per_round(entry, "damage_received") end, "%")
        else
            update_chart(view, "upper", accuracy and "accuracy_rate" or "hit_rate", page, slots, 100,
                function(entry)
                    if accuracy then return hit_rate(entry.landed, entry.attempts) end
                    return hit_rate(entry.clean_hits, entry.contacts)
                end, "%")
            update_chart(view, "lower", "combo", page, slots, tallest_combo,
                function(entry) return entry.best_combo end, "")
        end
        if animate and sf2.ui.tween then
            sf2.ui.update(view, "history_charts", { alpha = 0.3 })
            sf2.ui.tween(view, "history_charts", { alpha = 1 }, 0.22, { ease = "out" })
        end
    end

    local numbers = {}
    for slot = 1, slots do
        local entry_button = button("fight_" .. slot, "", math.min(slot_width, 72), function()
            if page[slot] then card.open(page[slot]) end
        end)
        entry_button.style = { font_size = 12 }
        numbers[slot] = { id = "fight_slot_" .. slot, kind = "stack", width = slot_width,
            height = 37, children = { entry_button } }
    end
    local controls = {
        button("older", wording("older"), 44, function(view)
            if last <= slots then return end
            last = last - slots
            refresh(view, true)
        end),
        button("trend_mode", wording("damage_trends"), 176, function(view)
            damage_mode = not damage_mode
            refresh(view, true)
        end),
        button("newer", wording("newer"), 44, function(view)
            if last >= #entries then return end
            last = last + slots
            refresh(view, true)
        end),
    }

    local range = label("", width, 24, 16, muted, "center")
    range.id = "range"
    local view = open_card("journal_history", {
        label(wording("history"), width, 43, 31, ink, "center"),
        range,
        { id = "history_charts", kind = "column", width = width, height = 216, gap = 4,
            children = { chart("upper", slots, slot_width), chart("lower", slots, slot_width) } },
        { kind = "row", width = width, height = 37, gap = chart_gap, children = numbers },
        label(wording("history_scope", #entries), width, 23, 14, muted, "center"),
        { kind = "row", width = width, height = 37, gap = chart_gap, children = controls },
    })
    refresh(view, false)
end

local function scope_tabs(scope, switch_scope)
    local tabs = { kind = "row", width = width, height = 43, gap = 8, children = {} }
    local tab_width = (width - 3 * tabs.gap) / 4
    for _, key in ipairs({ "all", "raid", "campaign", "online" }) do
        local title = wording(key == "raid" and "mode.raid" or "filter." .. key)
        local tab = button("scope_" .. key, title, tab_width, function(view)
            if key ~= scope then switch_scope(view, key) end
        end)
        tab.style = { font_size = 15 }
        local children = { tab }
        if key == scope then
            children[2] = { kind = "stack", width = tab_width, height = 2,
                style = { background_color = brass } }
        end
        tabs.children[#tabs.children + 1] = {
            kind = "column", width = tab_width, height = 43, gap = 3, children = children,
        }
    end
    return tabs
end

function card.open_all_time(totals, scope, switch_scope, animate)
    local content = { header(nil, true, totals), scope_tabs(scope, switch_scope) }
    if scope == "online" then
        content[#content + 1] = label(wording("online_unavailable"), width, 64, 17, ink, "center")
    elseif totals.fights == 0 then
        content[#content + 1] = label(wording("all_time_empty"), width, 64, 17, ink, "center")
    else
        local entries = history.read(scope)
        local latest = entries[#entries]
        local accuracy = not totals.includes_underworld and latest and latest.attempts ~= nil
        local win_rate = string.format("%d%% · %d/%d",
            math.floor(100 * totals.wins / totals.fights + 0.5), totals.wins, totals.fights)
        content[#content + 1] = metric_row(metric("trophy", wording("win_rate"), win_rate),
            hit_metric(totals, accuracy))
        content[#content + 1] = metric_row(metric("combo", wording("combo"), totals.best_combo),
            metric("crit", wording("crits"), totals.crits))
        content[#content + 1] = metric_row(metric("combo", wording("combo_rounds"), totals.combo_rounds),
            metric("crit", wording("critical_kos"), totals.critical_kos))
        content[#content + 1] = metric_row(metric("clock", wording("time"), time(totals.frames)),
            metric("contact", wording("near_misses"), totals.near_misses))
        content[#content + 1] = damage_row(totals)
        if #entries > 0 then
            if #entries >= 20 then
                local hits = accuracy and "landed" or "clean_hits"
                local attempts = accuracy and "attempts" or "contacts"
                local recent = hit_rate_over(entries, #entries - 9, #entries, hits, attempts)
                local previous = hit_rate_over(entries, #entries - 19, #entries - 10, hits, attempts)
                if recent and previous then
                    content[#content + 1] = label(wording(accuracy and "recent_accuracy" or "recent_hit_rate",
                        recent, previous, recent - previous),
                        width, 24, 15, muted, "center")
                end
            end
            content[#content + 1] = {
                kind = "stack", width = width, height = 43,
                children = { button("history", wording("history"), 220, function()
                    open_history(entries, math.max(1, totals.best_combo), accuracy)
                end) },
            }
        end
    end
    return open_card("journal_all_time", content, animate)
end

return card
