-- Blackthornes Pets -- Logic/PetStatus.lua
-- What the current pet is and how it is doing, read from the client, and the
-- warning when a hunter's pet needs feeding.
--
-- Built on what /bpet probe found (docs/FOREVER_API_FINDINGS.md): Forever
-- keeps the classic hunter mechanics under C_PetInfo, in their classic
-- shapes, except that the food types come back as a list. The pet's current
-- health and focus are secret values, so nothing here reads them.

local _, ns = ...
local L = ns.L

local PetStatus = ns.NewModule("PetStatus")

-- How often the feed warning looks at happiness, in seconds, in case the
-- client has no happiness event (it is registered too, where it exists).
local CHECK_EVERY = 15

-- C_PetInfo.GetPetHappiness's first value.
local HAPPINESS = {
    [1] = { name = L["Unhappy"], color = "bad" },
    [2] = { name = L["Content"], color = "warn" },
    [3] = { name = L["Happy"], color = "good" },
}

PetStatus.HAPPINESS = HAPPINESS

--------------------------------------------------------------------------------
-- Reading the client
--------------------------------------------------------------------------------

--- The value itself if it is plain, or nil if the client made it secret.
--- A secret raises when compared or passed to table.concat, and even "..",
--- which the client allows, hands back another secret, so ask the client
--- where it can say and otherwise try table.concat.
local function Plain(value)
    if value == nil then return nil end
    local isSecret = _G.issecretvalue
    if type(isSecret) == "function" then
        local ok, secret = pcall(isSecret, value)
        if not ok or secret then return nil end
        return value
    end
    local ok = pcall(table.concat, { tostring(value) })
    if not ok then return nil end
    return value
end

PetStatus.Plain = Plain

-- Each path's parts, split once: these are asked many times a fight.
local paths = {}

--- The function at a path ("C_PetInfo.GetPetLoyalty") now, or nil. The parts
--- are kept, never the function, since another addon may put its own there.
local function Resolve(path)
    local parts = paths[path]
    if not parts then
        parts = {}
        for part in path:gmatch("[^.]+") do parts[#parts + 1] = part end
        paths[path] = parts
    end
    local value = _G
    for i = 1, #parts do
        if type(value) ~= "table" then return nil end
        value = value[parts[i]]
    end
    if type(value) == "function" then return value end
    return nil
end

PetStatus.Resolve = Resolve

--- `count` values with any secret ones turned to nil, making no table.
local function AllPlain(count, value, ...)
    if count < 1 then return end
    if count == 1 then return Plain(value) end
    return Plain(value), AllPlain(count - 1, ...)
end

local function Answer(ok, ...)
    if not ok then return end
    return AllPlain(select("#", ...), ...)
end

--- Call a global or a dotted C_ function inside a pcall. Returns its values
--- with any secret ones turned to nil, or nothing if it is absent or raises.
local function Call(path, ...)
    local fn = Resolve(path)
    if not fn then return end
    return Answer(pcall(fn, ...))
end

local function Number(value)
    if type(value) == "number" then return value end
    return nil
end

local function Text(value)
    if type(value) == "string" and value ~= "" then return value end
    return nil
end

--- Everything the addon knows about the current pet, as a plain table.
--- `exists` is false when there is no pet out; every other field may be nil
--- when the client does not say.
function PetStatus:Read()
    local status = {}

    local _, class = Call("UnitClass", "player")
    status.class = Text(class)

    status.exists = Call("UnitExists", "pet") == true
    if not status.exists then return status end

    status.name = Text(Call("UnitName", "pet"))
    -- A pet that has just died is still the pet until it is brought back,
    -- and dying costs it happiness. Nil when the client won't say.
    if Call("UnitIsDead", "pet") == true then status.dead = true end
    status.family = Text(Call("UnitCreatureFamily", "pet"))
    status.level = Number(Call("UnitLevel", "pet"))
    status.healthMax = Number(Call("UnitHealthMax", "pet"))

    local xp, xpMax = Call("GetPetExperience")
    status.xp, status.xpMax = Number(xp), Number(xpMax)

    -- Only hunters' pets have these. A demon is not asked: the probe found
    -- Forever answers nothing for its happiness and loyalty, an empty food
    -- list, and 0, 0 for its training points, which read as a row of
    -- nothing in the pets window. A class the client will not name is
    -- read as before.
    if status.class and status.class ~= "HUNTER" then return status end

    local happiness, damage, loyaltyRate = Call("C_PetInfo.GetPetHappiness")
    happiness = Number(happiness)
    if happiness and HAPPINESS[happiness] then
        status.happiness = happiness
        status.damagePercent = Number(damage)
        status.loyaltyRate = Number(loyaltyRate)
    end

    status.loyalty = Text(Call("C_PetInfo.GetPetLoyalty"))

    local foods = Call("C_PetInfo.GetPetFoodTypes")
    if type(foods) == "table" then
        local list = {}
        for _, food in ipairs(foods) do
            local name = Text(Plain(food))
            if name then list[#list + 1] = name end
        end
        if #list > 0 then status.foods = list end
    end

    local total, spent = Call("C_PetInfo.GetPetTrainingPoints")
    total, spent = Number(total), Number(spent)
    if total and spent then
        status.trainingTotal, status.trainingSpent = total, spent
        status.trainingFree = total - spent
    end

    return status
end

--- The pet's fighting numbers, read only for the pets window, so the feed
--- checks and Butler's questions never pay for them. Hunters' pets and
--- demons alike. Any number the client keeps back (a secret) is left out.
--- `damageMin`/`damageMax` already carry the pet's buffs and happiness, as
--- the game's own character sheet shows them.
function PetStatus:ReadStats()
    local stats = {}
    if Call("UnitExists", "pet") ~= true then return stats end

    stats.healthMax = Number(Call("UnitHealthMax", "pet"))

    local speed = Number(Call("UnitAttackSpeed", "pet"))
    if speed and speed > 0 then stats.speed = speed end

    local low, high = Call("UnitDamage", "pet")
    low, high = Number(low), Number(high)
    if low and high and high > 0 then
        stats.damageMin = math.max(math.floor(low), 1)
        stats.damageMax = math.max(math.ceil(high), 1)
        if stats.speed then stats.dps = (low + high) / 2 / stats.speed end
    end

    local base, plus, minus = Call("UnitAttackPower", "pet")
    base = Number(base)
    if base then stats.attackPower = math.max(base + (Number(plus) or 0) + (Number(minus) or 0), 0) end

    local _, armor = Call("UnitArmor", "pet")
    stats.armor = Number(armor)

    local resist = {}
    for _, school in ipairs(PetStatus.SCHOOLS) do
        local _, total = Call("UnitResistance", "pet", school.index)
        total = Number(total)
        if total and total > 0 then resist[#resist + 1] = { name = school.name, value = total } end
    end
    stats.resistances = resist

    return stats
end

-- UnitResistance's schools, in the game's own order.
PetStatus.SCHOOLS = {
    { index = 2, name = L["Fire"] },
    { index = 3, name = L["Nature"] },
    { index = 4, name = L["Frost"] },
    { index = 5, name = L["Shadow"] },
    { index = 6, name = L["Arcane"] },
}

--------------------------------------------------------------------------------
-- Describing it
--------------------------------------------------------------------------------

local function Colored(colorKey, text)
    return ("|c%s%s|r"):format(ns.COLORS[colorKey] or ns.COLORS.text, text)
end

--- "Unhappy (75% damage)" in its colour, or nil if happiness is unknown.
function PetStatus:HappinessText(status)
    local info = status and status.happiness and HAPPINESS[status.happiness]
    if not info then return nil end
    local text = info.name
    if status.damagePercent then
        text = L.Format("%s (%d%% damage)", text, status.damagePercent)
    end
    return Colored(info.color, text)
end

--- "Rebellious, falling" or nil if loyalty is unknown.
function PetStatus:LoyaltyText(status)
    if not (status and status.loyalty) then return nil end
    local rate = status.loyaltyRate
    if rate and rate < 0 then
        return status.loyalty .. ", " .. Colored("bad", L["falling"])
    elseif rate and rate > 0 then
        return status.loyalty .. ", " .. Colored("good", L["rising"])
    end
    return status.loyalty
end

--- "92 / 1350 (7%)" or nil.
function PetStatus:ExperienceText(status)
    if not (status and status.xp and status.xpMax and status.xpMax > 0) then return nil end
    return ("%d / %d (%d%%)"):format(status.xp, status.xpMax,
        math.floor(status.xp / status.xpMax * 100))
end

--- "-5 free (0 total, 5 spent)" or nil. Newly tamed pets often start below
--- zero: the abilities they come with cost points before loyalty earns any.
function PetStatus:TrainingText(status)
    if not (status and status.trainingFree) then return nil end
    local free = status.trainingFree
    local freeText = Colored(free < 0 and "bad" or "text", tostring(free))
    return L.Format("%s free (%d total, %d spent)", freeText,
        status.trainingTotal, status.trainingSpent)
end

--- "Meat, Fish, Bread" or nil.
function PetStatus:FoodText(status)
    if not (status and status.foods) then return nil end
    return table.concat(status.foods, ", ")
end

--- 1234567 as "1,234,567".
local function Whole(number)
    local text = tostring(math.floor(number + 0.5))
    local sign, digits = text:match("^(-?)(%d+)$")
    if not digits then return text end
    digits = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    return sign .. digits
end

PetStatus.Whole = Whole

--- "1,234" or nil.
function PetStatus:HealthText(stats)
    if not (stats and stats.healthMax and stats.healthMax > 0) then return nil end
    return Whole(stats.healthMax)
end

--- "2.00 seconds" or nil.
function PetStatus:SpeedText(stats)
    if not (stats and stats.speed) then return nil end
    return L.Format("%.2f seconds", stats.speed)
end

--- "41 to 55 (24.0 a second)" or nil.
function PetStatus:DamageText(stats)
    if not (stats and stats.damageMin) then return nil end
    if stats.dps then
        return L.Format("%d to %d (%.1f a second)", stats.damageMin, stats.damageMax, stats.dps)
    end
    return L.Format("%d to %d", stats.damageMin, stats.damageMax)
end

--- "120" or nil.
function PetStatus:AttackPowerText(stats)
    if not (stats and stats.attackPower) then return nil end
    return Whole(stats.attackPower)
end

--- "1,450" or nil.
function PetStatus:ArmorText(stats)
    if not (stats and stats.armor) then return nil end
    return Whole(stats.armor)
end

--- "Fire 10, Shadow 25", or nil when the pet has none.
function PetStatus:ResistanceText(stats)
    local list = stats and stats.resistances
    if not (list and #list > 0) then return nil end
    local parts = {}
    for _, entry in ipairs(list) do
        parts[#parts + 1] = L.Format("%s %d", entry.name, entry.value)
    end
    return table.concat(parts, ", ")
end

--------------------------------------------------------------------------------
-- The feed warning
--------------------------------------------------------------------------------

--- The happiness level below which the pet needs feeding: below Happy by
--- default, or below Content when the player only wants to hear about an
--- unhappy pet.
function PetStatus:WarnBelow()
    if ns.db and ns.db.feedWarnOnlyUnhappy then return 2 end
    return 3
end

--- Put a message where it cannot be missed: the house note under the top of
--- the screen (`UI/Notice.lua`, shared by every Blackthornes addon, so two
--- notes never land on each other), with the raid warning's sound. Falls back
--- on the game's raid warning text, then the red error line, where the note
--- can't be shown.
function PetStatus:Alert(message)
    local shown = false
    if ns.Notice and ns.Notice.Show then
        local ok, card = pcall(ns.Notice.Show, ns.Notice, message,
            { key = "pets:" .. tostring(message), icon = [[Interface\Icons\Ability_Hunter_BeastTraining]] })
        shown = ok and card ~= nil
    end
    local frame = _G.RaidWarningFrame
    local add = _G.RaidNotice_AddMessage
    if not shown and type(frame) == "table" and type(add) == "function" then
        local color = type(ChatTypeInfo) == "table" and ChatTypeInfo.RAID_WARNING
            or { r = 1, g = 0.82, b = 0.35 }
        shown = pcall(add, frame, message, color)
    end
    if not shown then
        local errors = _G.UIErrorsFrame
        if type(errors) == "table" and type(errors.AddMessage) == "function" then
            shown = pcall(errors.AddMessage, errors, message, 1, 0.82, 0.35)
        end
    end
    if type(PlaySound) == "function" and not (ns.Muted and ns.Muted()) and type(SOUNDKIT) == "table" and SOUNDKIT.RAID_WARNING then
        pcall(PlaySound, SOUNDKIT.RAID_WARNING)
    end
    return shown
end

--- Is a fight on? `fightStarting` is set for the moment one starts, when the
--- client does not call it a lockdown yet.
function PetStatus:Fighting()
    return self.fightStarting == true or Call("InCombatLockdown") == true
end

--- Look at the pet and warn once when it has dropped below the line. It does
--- not repeat while the pet stays there, and warns again only after the pet
--- has been fed back above it, or has dropped a further level. A pet can't be
--- fed in a fight, so there it holds its word and looks again after.
function PetStatus:CheckFeed(status)
    if not (ns.db and ns.db.feedWarning) then return false end
    status = status or self:Read()
    local level = status.exists and not status.dead and status.happiness
    if not level then return false end

    -- Another pet called out starts afresh: a warning about the last one
    -- says nothing about this one.
    if self.warnedPet ~= status.name then self.warnedAt = nil end
    self.warnedPet = status.name

    if level >= self:WarnBelow() then
        self.warnedAt = nil
        return false
    end
    if self.warnedAt and self.warnedAt <= level then return false end
    if self:Fighting() then return false end

    self.warnedAt = level
    local name = status.name or L["Your pet"]
    local message = L.Format("%s is %s. Feed it.", name, HAPPINESS[level].name:lower())
    ns.Warn(message)
    -- The Pet Strip shows a hungry pet already: no card over it.
    if not (ns.PetStrip and ns.PetStrip:Showing()) then PetStatus:Alert(message) end
    return true
end

--------------------------------------------------------------------------------
-- Keeping up with the pet
--------------------------------------------------------------------------------

function PetStatus:Update()
    local status = self:Read()
    self:CheckFeed(status)
    if ns.Food then
        local stacks = ns.Food:Latest(status)
        ns.Food:CheckLow(status, stacks)
        if ns.FeedButton then ns.FeedButton:Update(status, stacks) end
        if ns.FeedKey then ns.FeedKey:Update(status, stacks) end
        if ns.PetStrip then ns.PetStrip:Update(status, stacks) end
    end
    if ns.UI and ns.UI.Refresh then
        pcall(ns.UI.Refresh, ns.UI)
    end
end

--- The pet is read once for a burst of events: calling a pet sends
--- UNIT_PET, PET_UI_UPDATE, UNIT_HAPPINESS and more in the same moment.
function PetStatus:UpdateSoon()
    if self.updateDue then return end
    if not (C_Timer and type(C_Timer.After) == "function") then return self:Update() end
    self.updateDue = true
    local ok = pcall(C_Timer.After, 0, function()
        PetStatus.updateDue = nil
        PetStatus:Update()
    end)
    if not ok then
        self.updateDue = nil
        self:Update()
    end
end

local function OnPetEvent(self, event, unit)
    if unit and unit ~= "pet" and unit ~= "player" then return end
    -- A fight starting is read at once, before the game locks the buttons.
    if event == "PLAYER_REGEN_DISABLED" then
        self.fightStarting = true
        self:Update()
        self.fightStarting = nil
        return
    end
    -- The fight is over: say now what it held back. Food:Update draws the
    -- windows again, so this only looks.
    if event == "PLAYER_REGEN_ENABLED" then
        -- Left on when something above raised as the fight began.
        self.fightStarting = nil
        self:CheckFeed()
        return
    end
    self:UpdateSoon()
end

function PetStatus:OnEnable()
    -- Any of these may be unknown to Forever; ns.RegisterEvent shrugs that off.
    for _, event in ipairs({
        "UNIT_PET", "UNIT_HAPPINESS", "PET_UI_UPDATE", "UNIT_PET_EXPERIENCE",
        "UNIT_LEVEL", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    }) do
        -- The UNIT_ ones only for the player and the pet: UNIT_LEVEL fires
        -- for every unit around, each one only to be dropped.
        local register = event:find("^UNIT_") and ns.RegisterPetEvent or ns.RegisterEvent
        register(self, event, OnPetEvent)
    end

    if C_Timer and C_Timer.NewTicker then
        self.ticker = C_Timer.NewTicker(CHECK_EVERY, function() PetStatus:Update() end)
    end
end
