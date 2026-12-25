-- Blackthornes Pets -- Logic/Compendium.lua
-- Every beast a hunter can tame: what it is, where it lives, what taming it
-- teaches, and what WoW: Forever has shown that Classic did not.
--
-- Three layers, the later winning, because what the Forever client showed
-- beats what 1.12 said:
--
--   1. Classic (Data/Compendium.lua): every tameable beast of patch 1.12.
--   2. Forever, shipped (Data/ForeverBeasts.lua): where beasts were seen on
--      Forever (SEEN, by name), beasts tamed there (TAMED, by creature id)
--      and new beasts a Forever source names (Found).
--   3. This account's own tames (Logic/TameRecord.lua, `tamedBeasts`).
--
-- A field nothing knows stays empty; nothing here guesses.

local _, ns = ...
local L = ns.L

local Compendium = ns.NewModule("Compendium")

local function Plain(value) return ns.PetStatus.Plain(value) end

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok then return nil end
    return Plain(a), Plain(b)
end

-- Forever's (and later clients') names for a Classic family.
local FAMILY_NAMES = { ["Bird of Prey"] = "Owl" }

--- A family id or name as { name, diet }; diet is nil for a family Classic
--- did not have.
local function Family(family)
    local data = ns.CompendiumData
    if type(family) == "number" then
        local known = data and data.FAMILIES[family]
        if known then return known[1], known[2] end
        return nil
    end
    if type(family) == "string" and family ~= "" then
        family = FAMILY_NAMES[family] or family
        for _, known in pairs(data and data.FAMILIES or {}) do
            if known[1] == family then return known[1], known[2] end
        end
        return family
    end
    return nil
end

--- A zone as the player's game names it (Logic/Waypoints.lua).
local function ShownZone(zone)
    return ns.Waypoints and ns.Waypoints.ShowZone and ns.Waypoints.ShowZone(zone) or zone
end
Compendium.ShownZone = ShownZone

--- A zone name to compare by: lower case, without a leading "The", since
--- Forever's map says "The Wailing Caverns" where Classic's data says
--- "Wailing Caverns".
local function ZoneKey(zone)
    if type(zone) ~= "string" then return nil end
    return (zone:lower():gsub("^the ", ""))
end

-- The dungeons and raids Classic places beasts in, by ZoneKey, filled as
-- the list is built. A spot inside one is on that instance's own map,
-- which the map pin and the arrow cannot use.
local instanceZones = {}

-- Which reason to show when a beast has more than one.
local WHY_RANK = { seen = 1, found = 2, tamed = 3, mine = 4 }

--- Lay a Forever spot over an entry, keeping what Classic said beside it.
--- A spot inside a dungeon or raid keeps Classic's place: beasts seen in
--- The Wailing Caverns also live in the cave outside it, in The Barrens,
--- where they can be pinned. Its levels and speed still count.
local function Overlay(entry, spot, why)
    if type(spot) ~= "table" then return end
    if spot.zone and instanceZones[ZoneKey(spot.zone)] then
        local levels = {}
        for key, value in pairs(spot) do
            if key ~= "zone" and key ~= "x" and key ~= "y" then levels[key] = value end
        end
        spot = levels
    end
    if spot.zone and spot.zone ~= entry.zone or spot.x then
        entry.classic = entry.classic or {
            zone = entry.zone, x = entry.x, y = entry.y, min = entry.min, max = entry.max,
        }
    end
    if spot.zone then
        entry.zone, entry.x, entry.y = spot.zone, spot.x, spot.y
        entry.instance = nil
    end
    if spot.min then entry.min = spot.min end
    if spot.max then entry.max = spot.max end
    if spot.level and not spot.min then
        entry.min = math.min(entry.min or spot.level, spot.level)
        entry.max = math.max(entry.max or spot.level, spot.level)
    end
    -- A speed read off a real tamed pet beats Classic's number.
    if type(spot.speed) == "number" and spot.speed > 0 then
        if entry.classicSpeed == nil and not entry.speedSeen then entry.classicSpeed = entry.speed end
        entry.speed, entry.speedSeen = spot.speed, true
    end
    -- The strongest reason wins: your own tame, then a shipped tame, then a
    -- find, then a sighting.
    if (WHY_RANK[why] or 0) > (WHY_RANK[entry.forever] or 0) then entry.forever = why end
end

--- A tamed beast's family: by its ID when Classic has that family, since
--- the name is in the language of the client that tamed it.
local function RecordFamily(record)
    local id = record.familyID
    local data = ns.CompendiumData
    if type(id) == "number" and data and data.FAMILIES[id] then return Family(id) end
    return Family(record.family)
end

--- A beast tamed on Forever, as an entry of its own: one Classic never had.
local function TamedEntry(id, record, why)
    local family, diet = RecordFamily(record)
    return {
        id = id, name = record.name or L.Format("Beast %d", id), family = family, diet = diet,
        min = record.level, max = record.level,
        zone = record.zone, x = record.x, y = record.y,
        speed = type(record.speed) == "number" and record.speed or nil,
        speedSeen = type(record.speed) == "number" or nil,
        forever = why,
    }
end

--- Every beast, built once (and again when the player tames something).
function Compendium:All()
    if self.entries then return self.entries end

    local data = ns.CompendiumData
    local forever = ns.ForeverBeasts or {}
    local entries, byID, byName = {}, {}, {}

    -- The rows are read from text for this list alone, so each one becomes
    -- its entry rather than being copied into a second table.
    for _, entry in ipairs(data and data.Beasts() or {}) do
        if entry.instance and entry.zone then instanceZones[ZoneKey(entry.zone)] = true end
        entry.family, entry.diet = Family(entry.family)
        entries[#entries + 1] = entry
        byID[entry.id] = entry
        byName[entry.name] = byName[entry.name] or entry
    end

    -- Seen on Forever: by name, since the harvest that saw them keeps no ids.
    for _, spot in ipairs(forever.Seen and forever.Seen() or {}) do
        local entry = byName[spot.name]
        if entry then Overlay(entry, spot, "seen") end
    end

    -- New beasts a Forever source names.
    for _, found in ipairs(forever.Found and forever.Found() or {}) do
        -- By id when the source gives one: Forever reuses Classic names for
        -- new creatures (a second Galestrider, a Greater Tarantula of its own).
        local entry
        if found.id then entry = byID[found.id] else entry = byName[found.name] end
        if entry then
            Overlay(entry, found, "found")
            entry.rank = entry.rank or found.rank
            entry.respawn = entry.respawn or found.respawn
        else
            local family, diet = Family(found.family)
            entry = {
                id = found.id, name = found.name, family = family, diet = diet,
                min = found.min, max = found.max, rank = found.rank,
                zone = found.zone, x = found.x, y = found.y, respawn = found.respawn,
                forever = "found",
            }
            entries[#entries + 1] = entry
            if found.id then byID[found.id] = entry end
            byName[found.name] = byName[found.name] or entry
        end
        -- Skills a Forever source says it teaches, beside Classic's.
        if found.skills then entry.foreverSkills = found.skills end
    end

    -- Tamed on Forever: shipped first, then this account's own.
    local function AddTamed(store, why)
        for id, record in pairs(store or {}) do
            if type(id) == "number" and type(record) == "table" then
                local entry = byID[id]
                if entry then
                    Overlay(entry, record, why)
                    if (record.family or record.familyID) and not entry.family then
                        entry.family, entry.diet = RecordFamily(record)
                    end
                else
                    entry = TamedEntry(id, record, why)
                    entries[#entries + 1] = entry
                    byID[id] = entry
                end
            end
        end
    end
    AddTamed(forever.TAMED, "tamed")
    AddTamed(ns.db and ns.db.tamedBeasts, "mine")

    self.entries, self.byID = entries, byID
    return entries
end

--- Forget the built list, so the next look takes in a new tame.
function Compendium:Invalidate()
    self.entries, self.byID = nil, nil
end

-- How long the list is kept once every Pets window has closed, in seconds.
Compendium.KEEP = 60

--- Is a Pets window open, or the Beast Sheet left on a beast? The windows
--- hold beasts from the list, so it stays for them.
local function InUse()
    for _, window in ipairs({ ns.UI or false, ns.CompendiumUI or false, ns.MyPetsUI or false }) do
        local frame = window and window.frame
        if frame and frame:IsShown() then return true end
    end
    return ns.CompendiumUI ~= nil and ns.CompendiumUI.picked ~= nil
end

--- A Pets window closed: let the beast list go a little later, unless one is
--- open again by then. The next look builds it again.
function Compendium:LetGoSoon()
    if self.letGoDue or not self.entries then return end
    if not (C_Timer and type(C_Timer.After) == "function") then return end
    self.letGoDue = true
    C_Timer.After(Compendium.KEEP, function()
        Compendium.letGoDue = nil
        if InUse() then return end
        Compendium:Invalidate()
        if ns.PetSkills then ns.PetSkills.DropBeasts() end
        if ns.CompendiumUI then ns.CompendiumUI.lines = nil end
    end)
end

function Compendium:Get(id)
    self:All()
    return self.byID[id]
end

--- What taming the beast teaches: { name, rank, teach } each.
function Compendium:Skills(entry)
    local skills = entry.id and ns.Taming:SkillsFor(entry.id) or {}
    local out, have = {}, {}
    for _, skill in ipairs(skills) do
        out[#out + 1] = skill
        have[skill.name .. "#" .. skill.rank] = true
    end
    -- A tame seen on Forever is the whole answer; a source's word adds to
    -- Classic's list.
    local tamed = skills[1] and skills[1].seen
    for _, skill in ipairs(not tamed and entry.foreverSkills or {}) do
        if not have[skill.name .. "#" .. skill.rank] then
            have[skill.name .. "#" .. skill.rank] = true
            out[#out + 1] = { name = skill.name, rank = skill.rank, forever = true }
        end
    end
    return out
end

--- The family names there are, sorted, for the family chooser.
function Compendium:Families()
    local seen, out = {}, {}
    for _, entry in ipairs(self:All()) do
        if entry.family and not seen[entry.family] then
            seen[entry.family] = true
            out[#out + 1] = entry.family
        end
    end
    table.sort(out)
    return out
end

--- The hunter's level, or nil when it cannot be read.
function Compendium:PlayerLevel()
    local level = Call(_G.UnitLevel, "player")
    if type(level) == "number" and level > 0 then return level end
    return nil
end

--- Can a hunter of this level tame it? A hunter tames beasts up to their own
--- level. nil when either level is unknown.
function Compendium:CanTame(entry, level)
    level = level or self:PlayerLevel()
    if not (level and entry.min) then return nil end
    return entry.min <= level
end

--- Does taming it teach a skill this hunter has not got?
function Compendium:TeachesNew(entry)
    for _, skill in ipairs(self:Skills(entry)) do
        if ns.Taming:Knows(skill) == false then return true end
    end
    return false
end

local function Lower(text) return type(text) == "string" and text:lower() or "" end

--- Does the search text match the beast's name, family, zone or a skill?
function Compendium:Matches(entry, text)
    text = Lower(text)
    if text == "" then return true end
    local plain = function(value) return Lower(value):find(text, 1, true) ~= nil end
    -- A zone by the data's English name, or by the player's own.
    local zoned = function(zone)
        if plain(zone) then return true end
        local shown = ShownZone(zone)
        return shown ~= zone and plain(shown)
    end
    if plain(entry.name) or plain(entry.family) or zoned(entry.zone) then return true end
    if entry.family == "Owl" and plain("Bird of Prey") then return true end
    for _, zone in ipairs(entry.also or {}) do
        if zoned(zone) then return true end
    end
    -- A skill by the data's English name, or by the name its tags show on
    -- the player's client.
    for _, skill in ipairs(self:Skills(entry)) do
        if plain(skill.name) or plain(ns.Taming:ShownName(skill.name)) then return true end
    end
    return false
end

local RANK_ORDER = { rareelite = 1, rare = 2, elite = 3 }

local SORTS = {
    name = function(a, b) return a.name < b.name end,
    family = function(a, b)
        if (a.family or "") ~= (b.family or "") then return (a.family or "~") < (b.family or "~") end
        return nil
    end,
    level = function(a, b)
        if (a.min or 999) ~= (b.min or 999) then return (a.min or 999) < (b.min or 999) end
        return nil
    end,
    zone = function(a, b)
        -- A to Z by the name shown.
        if (a.zone or "") ~= (b.zone or "") then
            return (ShownZone(a.zone) or "~") < (ShownZone(b.zone) or "~")
        end
        return nil
    end,
    -- Fastest first across every family (a player wanted the quickest pets
    -- at the top); beasts as fast as each other stay together by family.
    speed = function(a, b)
        if a.speed ~= b.speed then return a.speed < b.speed end
        if (a.family or "~") ~= (b.family or "~") then return (a.family or "~") < (b.family or "~") end
        return nil
    end,
    rank = function(a, b)
        local ra, rb = RANK_ORDER[a.rank] or 9, RANK_ORDER[b.rank] or 9
        if ra ~= rb then return ra < rb end
        return nil
    end,
}
Compendium.SORT_KEYS = { "name", "family", "level", "zone", "rank", "speed" }

--- The beasts that pass `filter`, sorted.
-- filter: family (a name or nil), text, tameNow, raresOnly, newSkills,
-- foreverOnly, sort (a key of SORTS), descending.
function Compendium:List(filter)
    filter = filter or {}
    local level = self:PlayerLevel()
    local out = {}
    for _, entry in ipairs(self:All()) do
        local keep = (not filter.family or entry.family == filter.family)
            and (not filter.tameNow or self:CanTame(entry, level) ~= false)
            and (not filter.raresOnly or entry.rank == "rare" or entry.rank == "rareelite")
            and (not filter.foreverOnly or entry.forever ~= nil)
            and self:Matches(entry, filter.text)
            and (not filter.newSkills or self:TeachesNew(entry))
        if keep then out[#out + 1] = entry end
    end

    local first = SORTS[filter.sort] or SORTS.name
    local descending = filter.descending
    -- What a beast lacks for the sort, it goes last for, either way round.
    local field = ({ level = "min", family = "family", zone = "zone", rank = "rank",
        speed = "speed" })[filter.sort]
    table.sort(out, function(a, b)
        if field and (a[field] == nil) ~= (b[field] == nil) then
            return b[field] == nil
        end
        local x, y = a, b
        if descending then x, y = b, a end
        local result = first(x, y)
        if result ~= nil then return result end
        if (a.min or 999) ~= (b.min or 999) then return (a.min or 999) < (b.min or 999) end
        if a.name ~= b.name then return a.name < b.name end
        return (a.id or 0) < (b.id or 0)
    end)
    return out
end

--------------------------------------------------------------------------------
-- Words
--------------------------------------------------------------------------------

function Compendium.LevelText(entry)
    if not entry.min then return "" end
    if entry.max and entry.max ~= entry.min then return ("%d-%d"):format(entry.min, entry.max) end
    return tostring(entry.min)
end

local RANK_WORDS = { rare = L["Rare"], rareelite = L["Rare elite"], elite = L["Elite"] }
function Compendium.RankText(entry) return RANK_WORDS[entry.rank] end

--- "2 hours", "45 minutes", "2-4 hours".
local function Span(seconds)
    if seconds >= 5400 then return math.floor(seconds / 3600 + 0.5), L["hours"] end
    return math.max(1, math.floor(seconds / 60 + 0.5)), L["minutes"]
end

function Compendium.RespawnText(entry)
    local respawn = entry.respawn
    if type(respawn) ~= "table" or not respawn[1] then return nil end
    local low, unitLow = Span(respawn[1])
    local high, unitHigh = Span(respawn[2] or respawn[1])
    if low == high and unitLow == unitHigh then return ("%d %s"):format(low, unitLow) end
    if unitLow == unitHigh then return ("%d-%d %s"):format(low, high, unitHigh) end
    return L.Format("%d %s to %d %s", low, unitLow, high, unitHigh)
end

--- "1.2", "1.25", "2.0": seconds between swings, as players write them.
function Compendium.SpeedText(entry)
    if type(entry.speed) ~= "number" then return nil end
    local text = ("%.2f"):format(entry.speed):gsub("0$", "")
    return text
end

-- "dungeon" and "raid", the data's words, as players read them.
local INSTANCE_WORDS = { dungeon = L["dungeon"], raid = L["raid"] }
function Compendium.InstanceText(kind) return INSTANCE_WORDS[kind] or kind end

--- "Duskwood 32.6, 25.8", "Wailing Caverns (dungeon)" or just the zone.
function Compendium.PlaceText(entry)
    if not entry.zone then return "" end
    local zone = ShownZone(entry.zone)
    if entry.x and entry.y then return ("%s %.1f, %.1f"):format(zone, entry.x, entry.y) end
    if entry.instance then return ("%s (%s)"):format(zone, Compendium.InstanceText(entry.instance)) end
    return zone
end

local WHY = {
    seen = L["Seen by players"],
    tamed = L["Tamed by players"],
    found = L["Found by players"],
    mine = L["You tamed it"],
}
function Compendium.ForeverText(entry) return entry.forever and WHY[entry.forever] end

--------------------------------------------------------------------------------
-- Map
--------------------------------------------------------------------------------

--- Put the game's map pin on where the beast lives.
--- Show a beast on the map: our own marker always (Forever turns the
--- game's pin down), and the beast arrow when the game took no pin.
function Compendium:Pin(entry)
    if not ns.Waypoints then return false end
    local shown, gamePin = ns.Waypoints:Show({ zone = entry.zone, x = entry.x, y = entry.y }, entry.name,
        { icon = [[Interface\Icons\Ability_Hunter_BeastTaming]], arrow = ns.BeastArrow })
    if shown and not gamePin and ns.BeastArrow and ns.BeastArrow.Follow then
        pcall(ns.BeastArrow.Follow, ns.BeastArrow, entry)
    end
    return shown
end
