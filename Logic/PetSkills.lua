-- Blackthornes Pets -- Logic/PetSkills.lua
-- The hunter's pet skills, for the Skills card in the pets window (a player
-- asked, the owner said build it from a mockup, 2026-10-22): what the pet
-- knows, what it can learn now and what comes later, and the nearest pet
-- trainer.
--
-- What every rank needs comes from Data/PetTraining.lua. What the pet knows
-- is read from its own spell book, else its action bar, by spell ID and,
-- for a spell Forever renumbered, by name and rank. Everything the client
-- is asked is read only and inside a pcall.
--
-- A rank can be learned now when the pet is old enough, its family can
-- learn the skill, and either the hunter knows that rank (Beast Training)
-- or a pet trainer teaches it. The ranks every pet gets for free are never
-- offered. Later lists the next rank of each skill the pet has or could
-- learn: a pet level away, or a beast to tame for a rank no trainer teaches.

local _, ns = ...

local PetSkills = ns.NewModule("PetSkills")

-- How many "later" lines the card shows at most, the nearest first.
PetSkills.LATER_MOST = 4

local function Plain(value) return ns.PetStatus.Plain(value) end

local function Read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if not ok then return nil end
    return Plain(a), Plain(b), Plain(c), Plain(d)
end

local function Data() return ns.PetTrainingData end

--------------------------------------------------------------------------------
-- The pet
--------------------------------------------------------------------------------

--- Is the player a hunter? Only hunters' pets learn skills this way.
function PetSkills.IsHunter()
    local _, token = Read(_G.UnitClass, "player")
    return token == "HUNTER"
end

--- The pet's level, or nil.
function PetSkills.PetLevel()
    local level = Read(_G.UnitLevel, "pet")
    return type(level) == "number" and level > 0 and level or nil
end

local familyByName

--- The pet's family as the data numbers it (Boar is 5), or nil. The client
--- gives a name in its own language and, on newer clients, the ID beside
--- it; the name is matched against the client's own names for the IDs the
--- data uses.
function PetSkills.FamilyID()
    local name, id = Read(_G.UnitCreatureFamily, "pet")
    if type(id) == "number" then return id end
    return PetSkills.FamilyByName(name)
end

--- A family's number from its name in the client's language (the stable
--- gives only the name), or nil.
function PetSkills.FamilyByName(name)
    if type(name) ~= "string" or name == "" then return nil end
    if not familyByName then
        familyByName = {}
        local info = _G.C_CreatureInfo and _G.C_CreatureInfo.GetCreatureFamilyInfo
        local ids = {}
        for _, skill in pairs(Data().SKILLS) do
            for _, family in ipairs(skill.families or {}) do ids[family] = true end
        end
        for family in pairs(ids) do
            local ok, found = pcall(function()
                local row = info and info(family)
                return row and Plain(row.name)
            end)
            if ok and type(found) == "string" then familyByName[found] = family end
        end
    end
    return familyByName[name]
end

--- Can a pet of this family learn the skill? Unknown families only learn
--- what every pet can.
function PetSkills.FamilyCan(skill, family)
    if skill.all then return true end
    if not family then return false end
    for _, id in ipairs(skill.families or {}) do
        if id == family then return true end
    end
    return false
end

--------------------------------------------------------------------------------
-- A skill's icon
--
-- The game's own icon for a pet or demon skill, read from the client as it
-- runs (nothing of the game's art ships with the addon). The spell comes
-- from our data by the skill's English name and rank: the pet trainer's
-- table, what taming teaches, then the demons' books. Every rank of a skill
-- wears one icon, so a rank the data lacks takes another rank's.
--------------------------------------------------------------------------------

local skillSpells
local iconOf = {}

local function SkillSpells()
    if skillSpells then return skillSpells end
    skillSpells = {}
    local function Note(name, rank, spell)
        if type(name) ~= "string" or type(spell) ~= "number" then return end
        local ranks = skillSpells[name]
        if not ranks then
            ranks = {}
            skillSpells[name] = ranks
        end
        if type(rank) == "number" and not ranks[rank] then ranks[rank] = spell end
        ranks.any = ranks.any or spell
    end
    for name, skill in pairs(ns.PetTrainingData and ns.PetTrainingData.SKILLS or {}) do
        for rank, row in pairs(skill) do
            if type(rank) == "number" and type(row) == "table" then Note(name, rank, row.spell) end
        end
    end
    for spell, skill in pairs(ns.BeastSkills and ns.BeastSkills.SKILLS or {}) do
        Note(skill.name, skill.rank, spell)
    end
    for _, demon in pairs(ns.DemonBooksData and ns.DemonBooksData.DEMONS or {}) do
        for name, ranks in pairs(demon.skills or {}) do
            for rank, row in pairs(ranks) do
                if type(row) == "table" then Note(name, rank, row.spell) end
            end
        end
    end
    return skillSpells
end

--- The client's icon for a spell (a file number or a path), or nil when it
--- will not say. Asked once a spell: an answer is kept for the session.
function PetSkills.SpellIcon(spell)
    if type(spell) ~= "number" then return nil end
    local kept = iconOf[spell]
    if kept ~= nil then return kept or nil end
    local function Ask(get)
        if type(get) ~= "function" then return nil end
        local ok, value = pcall(get, spell)
        value = ok and Plain(value) or nil
        if type(value) == "number" or (type(value) == "string" and value ~= "") then return value end
        return nil
    end
    local icon = Ask(type(_G.C_Spell) == "table" and _G.C_Spell.GetSpellTexture or nil)
        or Ask(_G.GetSpellTexture)
    iconOf[spell] = icon or false
    return icon
end

--- The icon for a skill by its English name and rank, or nil.
function PetSkills.Icon(name, rank)
    local ranks = type(name) == "string" and SkillSpells()[name]
    if not ranks then return nil end
    return PetSkills.SpellIcon(ranks[rank] or ranks.any)
end

--- A spell as { name, rank } in the data's English, or nil.
local function SkillOf(spellID, name, subtext)
    local data = Data()
    local known = type(spellID) == "number" and data.SPELLS[spellID]
    if known then return known[1], known[2] end
    if type(name) ~= "string" then return nil end
    local english = ns.Taming:EnglishName(name)
    if not data.SKILLS[english] then return nil end
    local rank = type(subtext) == "string" and tonumber(subtext:match("(%d+)")) or 1
    return english, rank
end

--- The spells in the pet's spell book: { { spell, name, subtext } }. Both
--- ways the client may have it are tried.
local function SpellBook()
    local out = {}
    local book = _G.C_SpellBook
    if type(book) == "table" and type(book.HasPetSpells) == "function" then
        local count = Read(book.HasPetSpells)
        local bank = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Pet or 1
        for i = 1, (type(count) == "number" and count or 0) do
            local ok, spell, name, sub = pcall(function()
                local info = book.GetSpellBookItemInfo(i, bank)
                if type(info) ~= "table" then return nil end
                return info.spellID or info.actionID, info.name, info.subName
            end)
            if ok then out[#out + 1] = { Plain(spell), Plain(name), Plain(sub) } end
        end
        if #out > 0 then return out end
    end
    local count = Read(_G.HasPetSpells)
    local bookType = _G.BOOKTYPE_PET or "pet"
    for i = 1, (type(count) == "number" and count or 0) do
        local name, sub, spell = Read(_G.GetSpellBookItemName, i, bookType)
        if type(spell) ~= "number" then
            local _, id = Read(_G.GetSpellBookItemInfo, i, bookType)
            spell = id
        end
        out[#out + 1] = { spell, name, sub }
    end
    return out
end
-- Logic/DemonSkills.lua reads the demon's book the same way.
PetSkills.SpellBook = SpellBook

--- What the pet knows: { [English name] = best rank }.
function PetSkills:Known()
    local known = {}
    local function Note(name, rank)
        if name and rank and rank > (known[name] or 0) then known[name] = rank end
    end
    for _, spell in ipairs(SpellBook()) do
        Note(SkillOf(spell[1], spell[2], spell[3]))
    end
    if ns.TameRecord and ns.TameRecord.PetSkills then
        local ok, bar = pcall(ns.TameRecord.PetSkills, ns.TameRecord)
        for _, skill in ipairs(ok and bar or {}) do
            local name, rank = SkillOf(skill.spell, skill.name, nil)
            Note(name, rank and math.max(rank, skill.rank or 1))
        end
    end
    return known
end

--------------------------------------------------------------------------------
-- The plan
--------------------------------------------------------------------------------

local function Ranks(skill)
    local ranks = {}
    for rank in pairs(skill) do
        if type(rank) == "number" then ranks[#ranks + 1] = rank end
    end
    table.sort(ranks)
    return ranks
end

local function HunterKnows(name, rank)
    local ok, knows = pcall(ns.Taming.Knows, ns.Taming, { name = name, rank = rank })
    return ok and knows == true
end

--- Work out the three lists from what the pet knows, its level and family:
---   { known = { { name, rank } },
---     learn = { { name, rank, cost, from = "hunter" | "trainer" } },
---     later = { { name, rank, level } or { name, rank, tame = true } } }
--- Each list in name order, later by when it comes.
function PetSkills:Plan(known, level, family)
    local plan = { known = {}, learn = {}, later = {}, grid = {} }
    level = level or 0
    for name, skill in pairs(Data().SKILLS) do
        local have = known[name] or 0
        if have > 0 then plan.known[#plan.known + 1] = { name = name, rank = have } end
        if have > 0 or PetSkills.FamilyCan(skill, family) then
            local ranks, best = Ranks(skill), nil
            for _, rank in ipairs(ranks) do
                local row = skill[rank]
                if rank > have and row.level <= level and not row.free then
                    local hunter = HunterKnows(name, rank)
                    if hunter or row.trainer then
                        best = { name = name, rank = rank, cost = row.cost,
                            from = hunter and "hunter" or "trainer" }
                    end
                end
            end
            if best then plan.learn[#plan.learn + 1] = best end
            plan.grid[#plan.grid + 1] = PetSkills.GridRow(name, skill, ranks, have, best, level)

            local after = best and best.rank or have
            for _, rank in ipairs(ranks) do
                local row = skill[rank]
                if rank > after and not row.free then
                    local reachable = row.trainer or HunterKnows(name, rank)
                    if row.level > level and (reachable or after > 0) then
                        plan.later[#plan.later + 1] = { name = name, rank = rank, level = row.level }
                    elseif row.level <= level and not reachable and after > 0 then
                        plan.later[#plan.later + 1] = { name = name, rank = rank, tame = true }
                    end
                    break
                end
            end
        end
    end
    local byName = function(a, b) return a.name < b.name end
    table.sort(plan.known, byName)
    table.sort(plan.learn, byName)
    table.sort(plan.later, function(a, b)
        local la, lb = a.level or 0, b.level or 0
        if la ~= lb then return la < lb end
        return a.name < b.name
    end)
    while #plan.later > PetSkills.LATER_MOST do table.remove(plan.later) end
    -- The grid: skills for this family first, then those every pet can
    -- learn, each group in name order.
    table.sort(plan.grid, function(a, b)
        if a.all ~= b.all then return not a.all end
        return a.name < b.name
    end)
    return plan
end

--- One skill's line on the Skills Grid (a player asked, the owner said
--- build it from a mockup, 2026-11-26): every rank as a box, each
--- { rank, state, level, cost, from, high }, state "known" (the pet has it),
--- "now" (it can get it now) or "later" (a higher level, or a beast to
--- tame), and the next step: { rank, cost, from } to learn now,
--- { rank, level } to wait for, or { rank, tame = true }. Same facts as the
--- list, so the two never disagree.
function PetSkills.GridRow(name, skill, ranks, have, best, level)
    local row = { name = name, all = skill.all == true, have = have, ranks = {} }
    local top = best and best.rank or have
    for _, rank in ipairs(ranks) do
        local data = skill[rank]
        local state = rank <= have and "known" or (rank <= top and "now" or "later")
        local from
        if data.free then
            from = "free"
        elseif HunterKnows(name, rank) then
            from = "hunter"
        elseif data.trainer then
            from = "trainer"
        else
            from = "tame"
        end
        row.ranks[#row.ranks + 1] = { rank = rank, state = state, level = data.level, cost = data.cost, from = from,
            high = data.level > level }
    end
    if best then
        row.next = { rank = best.rank, cost = best.cost, from = best.from }
    else
        for _, box in ipairs(row.ranks) do
            if box.state == "later" and box.from ~= "free" then
                if box.level > level then
                    row.next = { rank = box.rank, level = box.level }
                else
                    row.next = { rank = box.rank, tame = true }
                end
                break
            end
        end
    end
    return row
end

--- What the pet is, in one string, to tell when a kept list is out of date.
local function PetKey(known, level, family)
    local parts = {}
    for name, rank in pairs(known) do parts[#parts + 1] = name .. rank end
    table.sort(parts)
    return table.concat(parts, ",") .. "|" .. tostring(level) .. "|" .. tostring(family)
end

--- The plan for the pet out now, or nil for a pet that is not a hunter's.
--- Kept until the pet, its skills or its level change, or the hunter learns a
--- spell (Forget): the Pet tab asks on every redraw, and in a fight that is
--- several times a second. The same table comes back while nothing changed,
--- so read it, never write to it.
function PetSkills:Current()
    if not (PetSkills.IsHunter() and Read(_G.UnitExists, "pet")) then return nil end
    local known, level, family = self:Known(), PetSkills.PetLevel(), PetSkills.FamilyID()
    local key = PetKey(known, level, family)
    local kept = self.planKept
    if kept and kept.key == key then return kept.plan end
    local plan = self:Plan(known, level, family)
    self.planKept = { key = key, plan = plan }
    return plan
end

--------------------------------------------------------------------------------
-- The pet trainer
--------------------------------------------------------------------------------

--- The nearest of `trainers` ({ { name, side, zone, x, y } }, x and y 0 to
--- 100) of the player's side: one in the zone you are in, else the nearest
--- the arrow can measure, else the first in a city. Logic/DemonSkills.lua
--- asks it for demon trainers.
function PetSkills.Nearest(trainers)
    local side = ns.Travel and ns.Travel.Side()
    local here = ns.BeastArrow and ns.BeastArrow:Here()
    local best, bestYards
    for _, trainer in ipairs(trainers) do
        if not side or trainer.side == side then
            if here and here.zone == trainer.zone then return trainer end
            local mapID = here and ns.Waypoints and ns.Waypoints:MapFor(trainer.zone)
            -- Offset gives two values; "mapID and Offset()" would keep only the first.
            local north, west
            if mapID and trainer.x and trainer.y and ns.BeastArrow.Offset then
                north, west = ns.BeastArrow.Offset(here, mapID, trainer.x / 100, trainer.y / 100)
            end
            if north and west then
                local yards = math.sqrt(north * north + west * west)
                if not bestYards or yards < bestYards then best, bestYards = trainer, yards end
            end
        end
    end
    if best then return best end
    for _, city in ipairs({ "Orgrimmar", "Stormwind City", "Ironforge", "Undercity", "Darnassus", "Teldrassil" }) do
        for _, trainer in ipairs(trainers) do
            if trainer.zone == city and (not side or trainer.side == side) then return trainer end
        end
    end
    for _, trainer in ipairs(trainers) do
        if not side or trainer.side == side then return trainer end
    end
    return nil
end

--- The nearest pet trainer of the player's side.
function PetSkills:Trainer()
    return PetSkills.Nearest(Data().TRAINERS)
end

--------------------------------------------------------------------------------
-- Skills to find
--
-- A rank no pet trainer teaches is learned by taming a beast that knows it,
-- using the skill until the hunter learns it, then teaching it to the pet.
-- The Pet tab's Next Step line and the Compendium's Skills to Find view
-- (the owner said build both from mockups, 2026-11-26) ask what such ranks
-- the pet lacks and the closest beast that teaches each one. Worked out when
-- asked; the beast list is laid out once and kept until the Compendium's
-- own list is built again (a new tame).
--------------------------------------------------------------------------------

-- How many zones away a beast on another continent counts as, or one whose
-- zone the routes do not know.
PetSkills.FAR = 50

-- How many zones nearer a rare or an elite has to be to win over an ordinary
-- beast: a rare may not be up, and an elite is hard to tame alone.
PetSkills.RANK_ZONES = 3

local beastIndex, beastIndexOf

--- Every beast that teaches each rank: { ["Bite#4"] = { entry, ... } }.
function PetSkills.BeastIndex()
    local Compendium = ns.Compendium
    local entries = Compendium and Compendium:All()
    if beastIndex and beastIndexOf == entries then return beastIndex end
    beastIndex = {}
    for _, entry in ipairs(entries or {}) do
        local ok, skills = pcall(Compendium.Skills, Compendium, entry)
        for _, skill in ipairs(ok and skills or {}) do
            local name = ns.Taming:EnglishName(skill.name)
            local key = tostring(name) .. "#" .. tostring(skill.rank)
            local list = beastIndex[key]
            if not list then
                list = {}
                beastIndex[key] = list
            end
            list[#list + 1] = entry
        end
    end
    beastIndexOf = entries
    return beastIndex
end

--- Let go of what was laid out from the Compendium's list, when that goes.
function PetSkills.DropBeasts()
    beastIndex, beastIndexOf = nil, nil
    PetSkills.toFindKept = nil
end

--- The zone you are in, by the data's English name, or nil.
function PetSkills.ZoneHere()
    local zone = Read(_G.GetRealZoneText)
    if type(zone) ~= "string" or zone == "" then return nil end
    if ns.Waypoints and ns.Waypoints.DataZone then
        local ok, english = pcall(ns.Waypoints.DataZone, ns.Waypoints, zone)
        if ok and type(english) == "string" then zone = english end
    end
    return zone
end

--- How many zones lie between two, walking the zone borders Guide Me uses
--- (Logic/Travel.lua). FAR for another continent or a zone it does not know.
---
--- The answers from the last zone asked about are kept: one list asks the way
--- to the same few zones many times over, and the borders never change.
local awayFrom, awayTo
function PetSkills.ZonesAway(from, to)
    if not (from and to) then return PetSkills.FAR end
    local Travel = ns.Travel
    local zoneOf = Travel and Travel.Defaults and Travel.Defaults.ZoneOf
    local a = zoneOf and zoneOf(from) or from
    local b = zoneOf and zoneOf(to) or to
    if a == b then return 0 end
    if awayFrom ~= a then awayFrom, awayTo = a, {} end
    local away = awayTo[b]
    if not away then
        local path = Travel and Travel.ZonePath and Travel.ZonePath(a, b)
        away = path and #path - 1 or PetSkills.FAR
        awayTo[b] = away
    end
    return away
end

local familyOfName

--- Can a beast's own family learn the skill, by the client's list? Classic's
--- taming list gives a few beasts a skill their family can't learn now (an
--- owl with a carrion bird's). True when it can or nothing says.
function PetSkills.BeastCan(skill, entry)
    if type(skill) ~= "table" or skill.all then return true end
    if not familyOfName then
        familyOfName = {}
        for id, family in pairs(ns.CompendiumData and ns.CompendiumData.FAMILIES or {}) do
            if type(family) == "table" and family[1] then familyOfName[family[1]] = id end
        end
    end
    local id = entry and entry.family and familyOfName[entry.family]
    if not id then return true end
    return PetSkills.FamilyCan(skill, id)
end

--- The closest beast that teaches a rank, or nil. One whose own family can
--- learn the skill comes first, then one the hunter can tame now, then one
--- on the map (not only inside a dungeon), then the fewest zones away (a
--- rare or an elite counts as RANK_ZONES further), then the lowest level.
--- `here` is the zone you are in, `hunterLevel` your level.
function PetSkills:ClosestBeast(name, rank, here, hunterLevel)
    local list = PetSkills.BeastIndex()[name .. "#" .. tostring(rank)]
    if not list then return nil end
    local skill = Data().SKILLS[name]
    local best
    -- Two tables, the best so far and the one looked at, used in turn.
    local bestKey, key = {}, {}
    for _, entry in ipairs(list) do
        local odd = PetSkills.BeastCan(skill, entry) and 0 or 1
        local tame = (hunterLevel and entry.min and entry.min > hunterLevel) and 1 or 0
        local inside = (entry.x and entry.y) and 0 or 1
        local away = PetSkills.ZonesAway(here, entry.zone) + (entry.rank and PetSkills.RANK_ZONES or 0)
        key[1], key[2], key[3], key[4], key[5], key[6] = odd, tame, inside, away, entry.min or 999, entry.name or ""
        local better = not best
        if best then
            for i = 1, #key do
                if key[i] ~= bestKey[i] then
                    better = key[i] < bestKey[i]
                    break
                end
            end
        end
        if better then best, bestKey, key = entry, key, bestKey end
    end
    return best
end

--- The ranks taming teaches that the pet lacks, for the Skills to Find view
--- and the Next Step line:
---   { now = { { name, rank, beast } },          -- a beast you can tame now
---     later = { { name, rank, level, beast } }, -- a pet or hunter level away
---     done = { { name, rank } },                -- what the pet has of them
---     teach = N,                                -- skills you can teach it now
---     have = N, of = M }                        -- ranks for its level
--- `have` of `of` counts every rank up to the best for the pet's level: a pet
--- with Bite 3 where Bite 4 is ready has 3 of 4. A rank no known beast
--- teaches is not counted, since it could never be found. A rank the hunter
--- has already learned is taught from Beast Training (the Skills card), so it
--- is not one to find. When the best rank's beast is above the hunter's
--- level, the best lower rank with a beast to tame now is listed too.
function PetSkills:ToFind(known, level, family, hunterLevel, here)
    local out = { now = {}, later = {}, done = {}, teach = 0, have = 0, of = 0 }
    level = level or 0
    hunterLevel = hunterLevel or level
    local taught = PetSkills.BeastIndex()
    for name, skill in pairs(Data().SKILLS) do
        local have = known[name] or 0
        if have > 0 or PetSkills.FamilyCan(skill, family) then
            local best, nextRank, learned
            for _, rank in ipairs(Ranks(skill)) do
                local row = skill[rank]
                local wild = not row.trainer and not row.free
                if wild and row.level <= level then learned = have > 0 end
                if wild and taught[name .. "#" .. rank] then
                    if row.level <= level then
                        best = rank
                        out.of = out.of + 1
                        if have >= rank then out.have = out.have + 1 end
                    elseif not nextRank then
                        nextRank = rank
                    end
                end
            end
            if learned then out.done[#out.done + 1] = { name = name, rank = have } end
            if best or nextRank then
                -- From the best rank for its level down to the first one the
                -- hunter can teach or tame a beast for now.
                for rank = best or 0, have + 1, -1 do
                    if HunterKnows(name, rank) then
                        out.teach = out.teach + 1
                        break
                    end
                    local beast = self:ClosestBeast(name, rank, here, hunterLevel)
                    if beast and not (beast.min and beast.min > hunterLevel) then
                        out.now[#out.now + 1] = { name = name, rank = rank, beast = beast }
                        break
                    elseif beast and rank == best then
                        out.later[#out.later + 1] = { name = name, rank = rank, level = beast.min, beast = beast }
                    end
                end
                if nextRank and (have > 0 or best) and not HunterKnows(name, nextRank) then
                    local beast = self:ClosestBeast(name, nextRank, here, nil)
                    if beast then
                        local at = math.max(skill[nextRank].level, beast.min or 0)
                        out.later[#out.later + 1] = { name = name, rank = nextRank, level = at, beast = beast }
                    end
                end
            end
        end
    end
    local function Near(a, b)
        local za = PetSkills.ZonesAway(here, a.beast.zone)
        local zb = PetSkills.ZonesAway(here, b.beast.zone)
        if za ~= zb then return za < zb end
        if a.name ~= b.name then return a.name < b.name end
        return a.rank < b.rank
    end
    table.sort(out.now, Near)
    table.sort(out.later, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        if a.name ~= b.name then return a.name < b.name end
        return a.rank < b.rank
    end)
    table.sort(out.done, function(a, b) return a.name < b.name end)
    return out
end

--- Skills to find for the pet out now, or nil for a pet that is not a
--- hunter's. Kept until the pet, its skills, a level, the zone or the beast
--- list change, since the Pet tab asks on every redraw.
function PetSkills:CurrentToFind()
    if not (PetSkills.IsHunter() and Read(_G.UnitExists, "pet")) then return nil end
    local hunterLevel = Read(_G.UnitLevel, "player")
    hunterLevel = type(hunterLevel) == "number" and hunterLevel or nil
    local known, level, family, here = self:Known(), PetSkills.PetLevel(), PetSkills.FamilyID(), PetSkills.ZoneHere()
    local key = PetKey(known, level, family) .. "|" .. tostring(hunterLevel) .. "|" .. tostring(here)
    local kept = self.toFindKept
    local entries = ns.Compendium and ns.Compendium.entries
    if kept and kept.key == key and kept.entries == entries and entries then return kept.found end
    local found = self:ToFind(known, level, family, hunterLevel, here)
    self.toFindKept = { key = key, entries = ns.Compendium and ns.Compendium.entries, found = found }
    return found
end

--- A spell learned (a skill from taming, or Beast Training read again):
--- the kept lists are worked out afresh next time.
function PetSkills:Forget()
    self.toFindKept = nil
    self.planKept = nil
end

function PetSkills:OnEnable()
    -- Either may be unknown to Forever; ns.RegisterEvent shrugs that off.
    for _, event in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "CRAFT_UPDATE" }) do
        ns.RegisterEvent(self, event, self.Forget)
    end
end
