-- Blackthornes Pets -- Logic/Butler.lua
-- The one call Blackthornes Butler makes here, to tell the player what to
-- do with a bag item: keep it for the pet, or not.
--
--   _G.BlackthornesPets.Butler:Advise(itemID)
--
-- Reads only and never raises. Butler asks once per bag item when it judges
-- the bags, so a burst of a hundred calls in one frame reads the pet and the
-- bags once: the answers are kept until the bags change (Food:BagsChanged)
-- or the clock moves on, and the bags themselves come from Food:Latest,
-- which keeps its own scan between bag events. Butler's Logic/Sisters.lua
-- makes the call; if it changes, change that file too.
--
-- With no pet out, the answer is for the pet last seen out (My Pets), so
-- its food is held while it is dead or put away (2026-12-07).
--
-- With Food to Keep ticked, `keepAll` is the number kept, `keep` how many
-- of this item stay and `extra` how many Butler may mail to its bank alt.

local _, ns = ...

local Butler = ns.NewModule("Butler")

-- How happy a food makes the pet, by how much good it does, and how fast
-- the pet grows unhappy: the classic rule, which the Forever client's Feed
-- Pet still carries. A food gives 35,000 points a tick for food within 10
-- levels (17,000 and 8,000 below that), and Feed Pet Effect ticks every 2
-- seconds for 20 seconds, so ten ticks a food. 670 points are lost every
-- 7.5 seconds, and a full bar is 1,050,000. A fighting pet grows hungry
-- faster, so `hours` is only "about".
local TICKS_PER_FOOD = 10
local HAPPINESS_PER_FOOD = {
    full = 35000 * TICKS_PER_FOOD, half = 17000 * TICKS_PER_FOOD, low = 8000 * TICKS_PER_FOOD,
}
local HAPPINESS_PER_SECOND = 670 / 7.5

-- A kept reading lasts at most this long with no bag event, so a pet
-- dismissed, levelled or swapped is read again on Butler's next burst.
local KEEP = 1

local Plain = function(value) return ns.PetStatus.Plain(value) end

local function Now()
    local ok, now = pcall(GetTime)
    return ok and tonumber(now) or nil
end

--- About how many hours the stacks feed the pet, to a tenth: 0 with none,
--- nil when the bags are not all read yet.
function Butler.Hours(stacks)
    if stacks.incomplete then return nil end
    local seconds = 0
    for _, stack in ipairs(stacks) do
        seconds = seconds + (stack.count or 0) * (HAPPINESS_PER_FOOD[stack.effect] or 0) / HAPPINESS_PER_SECOND
    end
    return math.floor(seconds / 360 + 0.5) / 10
end

--- The pet and its food, read once: nil when there is no hunter pet that
--- eats. With none out, the pet last seen out stands in. Kept while the bags are unchanged and the clock has not moved on.
function Butler:Reading()
    local now, bags = Now(), ns.Food.bagsSeen or 0
    local kept = self.kept
    if kept and now and kept.at and kept.bags == bags and now >= kept.at and now - kept.at < KEEP then
        return kept.reading
    end

    local reading
    local status = ns.PetStatus:Read()
    -- No pet out (dead, put away, not called yet): its food is still its
    -- food, so answer for the pet My Pets last saw out. Without this
    -- Butler heard nothing and offered the food to sell or mail.
    if not status.exists and (status.class == nil or status.class == "HUNTER") then
        local last = ns.MyPets and ns.MyPets:LastOut()
        if last and type(last.foods) == "table" and last.foods[1] then
            status = { class = status.class, exists = true, name = last.name,
                level = last.level, foods = last.foods }
        end
    end
    if status.exists and status.foods and (status.class == nil or status.class == "HUNTER") then
        local stacks = ns.Food:Latest(status)
        local eats, carried = ns.PetFood.Eats(status.foods), {}
        for _, stack in ipairs(stacks) do
            if stack.itemID then
                carried[stack.itemID] = (carried[stack.itemID] or 0) + stack.count
            end
        end
        -- Food to Keep: how many of each item stay, from a complete read only.
        local keep = ns.Food:KeepCount()
        local plan = (keep and not stacks.incomplete) and ns.Food.KeepPlan(stacks, keep) or nil
        reading = {
            status = status, eats = eats, carried = carried, keep = keep, plan = plan,
            -- Counts are known only from a complete read of the bags.
            complete = not stacks.incomplete,
            hours = Butler.Hours(stacks),
            answers = {},
        }
    end
    self.kept = { at = now, bags = bags, reading = reading }
    return reading
end

local function NameAndLevel(itemID)
    local getInfo = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    if type(getInfo) ~= "function" then return nil end
    local ok, name, _, _, level = pcall(getInfo, itemID)
    if not ok then return nil end
    name, level = Plain(name), Plain(level)
    if type(name) ~= "string" or name == "" then return nil end
    return name, type(level) == "number" and level or nil
end

local function Answer(reading, itemID)
    local name, level = NameAndLevel(itemID)
    -- By ID first, so food is known on a client in any language.
    local diet = ns.PetFood.DietOf(itemID, name)
    if not diet then return false end
    local eats = reading.eats[diet] == true
        and ns.Food:Effect(level, reading.status.level) ~= "refused"
    local buff = ns.Food:IsBuffFood(itemID) == true
    -- Only food the pet is fed is counted. Food it eats that the scan did
    -- not find is none at all, unless it is buff food the player chose never
    -- to feed (the scan leaves that out) or the bags are not all read yet.
    local count = reading.carried[itemID]
    if count == nil and eats and reading.complete
        and not (buff and ns.db and ns.db.neverFeedBuffFood == true) then
        count = 0
    end
    -- Food to Keep: how many of this item stay (`keep`), and the rest
    -- (`extra`), only for carried food the pet is fed and only when ticked.
    local kept, extra
    if eats and reading.plan and count and count > 0 then
        kept = reading.plan[itemID] or 0
        extra = math.max(count - kept, 0)
    end
    return {
        eats = eats,
        buff = buff,
        hours = reading.hours,
        count = count,
        keep = kept,
        extra = extra,
        keepAll = reading.keep,
    }
end

--- What Butler should know about an item for the character's pet: a table
--- { eats, buff, hours, count, keep, extra, keepAll }, or nil when there is no hunter pet that
--- eats, or the item is not pet food. Never raises.
function Butler:Advise(itemID)
    local ok, advice = pcall(function()
        if type(itemID) ~= "number" then return nil end
        local reading = self:Reading()
        if not reading then return nil end
        local answer = reading.answers[itemID]
        if answer == nil then
            answer = Answer(reading, itemID)
            reading.answers[itemID] = answer
        end
        if not answer then return nil end
        -- A copy, so Butler cannot change what is kept.
        return { eats = answer.eats, buff = answer.buff, hours = answer.hours, count = answer.count,
            keep = answer.keep, extra = answer.extra, keepAll = answer.keepAll }
    end)
    if ok then return advice end
    return nil
end
