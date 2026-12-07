local sf2 = require("sf2")
local history = {}

local pages, raid_pages, page_size = 32, 14, 2048
local numbers = { "number", "rounds", "frames", "contacts", "clean_hits", "first_frame",
    "best_combo", "crits", "damage_dealt", "damage_received", "critical_kos", "combo_rounds",
    "near_misses", "blocks", "style_rank" }
local labels = { "result", "mode", "first_side", "weapon", "best_style" }
local escaped = "[%%,;<>%c&\"']"
local marker = "!"

local function escape(char)
    return string.format("%%%02X", char:byte())
end

local legacy_escapes = { ["\t"] = ",", ["\n"] = ";" }
for char in ("%,;<>\"'&"):gmatch(".") do legacy_escapes[char] = escape(char) end

local function unescape(hex)
    return string.char(tonumber(hex, 16))
end

function history.register(fields)
    fields.history_page = 1
    for page = 1, pages do fields["history_" .. page] = "" end
    fields.raid_history_page = 1
    for page = 1, raid_pages do fields["raid_history_" .. page] = "" end
end

function history.migrate(old)
    for page = 1, pages do
        local key = "history_" .. page
        local data = old[key]
        if data and data:find("\t", 1, true) and data:sub(1, 1) ~= marker then
            local encoded = marker .. data:gsub(escaped, legacy_escapes)
            if #encoded <= page_size then old[key] = encoded end
        end
    end
end

function history.append(write, summary, read, number)
    local columns = { number or write.total_fights }
    for index = 2, #numbers do columns[index] = summary[numbers[index]] or "" end
    for _, key in ipairs(labels) do
        local value = summary[key] or ""
        columns[#columns + 1] = #value <= 96 and value:gsub(escaped, escape) or ""
    end
    columns[#columns + 1] = summary.attempts or ""
    columns[#columns + 1] = summary.landed or ""
    local line = table.concat(columns, ",") .. ";"
    local prefix = summary.mode == "raid" and "raid_history_" or "history_"
    local page_key = prefix .. "page"
    local page = read(page_key) or 1
    local key = prefix .. page
    local data = read(key) or marker
    if data == "" then data = marker end
    -- shortcut: reuse the oldest page at Eclipse's save limit, external storage needs an engine API.
    if data:sub(1, 1) ~= marker or #data + #line > page_size then
        local limit = summary.mode == "raid" and raid_pages or pages
        page = page % limit + 1
        key, data = prefix .. page, marker
    end
    write[page_key], write[key] = page, data .. line
end

local function read_archive(entries, prefix, limit)
    local newest = sf2.state.get(prefix .. "page") or 1
    for offset = 0, limit - 1 do
        local page = (newest + offset) % limit + 1
        local data = sf2.state.get(prefix .. page) or ""
        local encoded = data:sub(1, 1) == marker
        local separator, terminator = "\t", "\n"
        if encoded then
            data, separator, terminator = data:sub(2), ",", ";"
        end
        for line in data:gmatch("[^" .. terminator .. "]+") do
            local columns = (line .. separator):gmatch("([^" .. separator .. "]*)" .. separator)
            local entry = {}
            for _, key in ipairs(numbers) do entry[key] = tonumber((columns())) end
            for _, key in ipairs(labels) do
                local value = columns() or ""
                entry[key] = encoded and value:gsub("%%(%x%x)", unescape) or value
            end
            entry.attempts, entry.landed = tonumber((columns())), tonumber((columns()))
            if entry.number and entry.result ~= "" and entry.mode ~= "" then
                entries[#entries + 1] = entry
            end
        end
    end
end

function history.read(scope)
    local entries = {}
    if scope == nil or scope == "campaign" or scope == "all" then
        read_archive(entries, "history_", pages)
    end
    if scope == "all" or scope == "raid" then
        read_archive(entries, "raid_history_", raid_pages)
    end
    if scope == "all" then
        table.sort(entries, function(a, b) return a.number < b.number end)
    end
    return entries
end

return history
