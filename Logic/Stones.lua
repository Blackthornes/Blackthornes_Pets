-- Blackthornes Pets -- Logic/Stones.lua
-- A warlock's Healthstone and Soulstone (the owner said yes, 2026-10-24):
-- once a fight ends, a note when the bags hold no Healthstone, or when the
-- Soulstone is on nobody. Each says so once, and again only after it was
-- put right. Only for a stone the warlock can make. Off unless ticked
-- (stoneReminder, account wide, never rename it). Everything is read inside
-- a pcall; nothing is saved.

local _, ns = ...
local L = ns.L

local Stones = ns.NewModule("Stones")

-- Classic's Healthstones, every rank with and without the talent.
Stones.HEALTHSTONES = {
    5512, 19004, 19005, 5511, 19006, 19007, 5509, 19008, 19009,
    5510, 19010, 19011, 9421, 19012, 19013,
}
-- Classic's Soulstones, every rank (Minor to Major), counted by the Shard
-- Tracker.
Stones.SOULSTONES = { 5232, 16892, 16893, 16895, 16896 }
-- Create Healthstone, every rank.
Stones.HEALTH_SPELLS = { 6201, 6202, 5699, 11729, 11730 }
-- Create Soulstone, every rank.
Stones.SOUL_SPELLS = { 693, 20752, 20755, 20756, 20757 }
-- Classic's Firestones, every rank (Lesser to Major), counted by the Shard
-- Tracker. Not yet checked against Forever's item table.
Stones.FIRESTONES = { 1254, 13699, 13700, 13701 }
-- Create Firestone, every rank (in the Forever client's tables).
Stones.FIRE_SPELLS = { 6366, 17951, 17952, 17953 }
-- Spellstones, every rank (Spellstone to Major). Forever's 5522 is seen in
-- the owner's saved item table (level 36, used from the bags: it puts
-- Shadow on your weapon); the higher ranks keep Classic's IDs.
Stones.SPELLSTONES = { 5522, 13602, 13603 }
-- Create Spellstone, every rank (in the Forever client's tables).
Stones.SPELL_SPELLS = { 2362, 17727, 17728 }
-- The off hand, where a Firestone is held.
Stones.OFF_HAND = 17
-- Soulstone Resurrection, the buff, every rank.
Stones.SOUL_BUFFS = {
    [20707] = true, [20762] = true, [20763] = true, [20764] = true, [20765] = true,
}
-- How long after a fight ends before looking, so the bags and buffs settle.
Stones.AFTER = 2
-- Buffs read on one unit at most.
Stones.MOST_AURAS = 40

local function Plain(value) return ns.PetStatus.Plain(value) end

--- Is it turned on?
function Stones:IsOn()
    return ns.db ~= nil and ns.db.stoneReminder == true
end

--- Does the warlock know one of these spells?
function Stones.Knows(spells)
    local fns = { _G.IsPlayerSpell, _G.IsSpellKnown }
    for _, fn in ipairs(fns) do
        if type(fn) == "function" then
            for _, id in ipairs(spells) do
                local ok, known = pcall(fn, id)
                if ok and Plain(known) == true then return true end
            end
        end
    end
    return false
end

--- Is there a Healthstone in the bags? nil when the client won't say.
function Stones:HasHealthstone()
    local fn = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
    if type(fn) ~= "function" then return nil end
    local read = false
    for _, id in ipairs(self.HEALTHSTONES) do
        local ok, count = pcall(fn, id)
        count = ok and Plain(count) or nil
        if type(count) == "number" then
            read = true
            if count > 0 then return true end
        end
    end
    if read then return false end
    return nil
end

--- How many of these items the bags hold in all, or nil when the client
--- won't say.
function Stones.CountOf(items)
    local fn = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
    if type(fn) ~= "function" then return nil end
    local total, read = 0, false
    for _, id in ipairs(items) do
        local ok, count = pcall(fn, id)
        count = ok and Plain(count) or nil
        if type(count) == "number" then
            read = true
            total = total + count
        end
    end
    return read and total or nil
end

--- Healthstones in the bags, every rank together.
function Stones:HealthstoneCount() return self.CountOf(self.HEALTHSTONES) end

--- Soulstones in the bags, every rank together.
function Stones:SoulstoneCount() return self.CountOf(self.SOULSTONES) end

--- Firestones in the bags and the one held, every rank together.
function Stones:FirestoneCount() return self.CountOf(self.FIRESTONES) end

--- Spellstones in the bags, every rank together.
function Stones:SpellstoneCount() return self.CountOf(self.SPELLSTONES) end

--- Can this stone be held in the off hand? Classic's Firestone and
--- Spellstone are; Forever's are used from the bags instead (seen
--- 2026-11-19: both are INVTYPE_NON_EQUIP_IGNORE there). True when the
--- client won't say, as before.
function Stones.CanHold(id)
    local fn = C_Item and C_Item.GetItemInfoInstant or _G.GetItemInfoInstant
    if type(fn) ~= "function" then return true end
    local ok, _, _, _, equipLoc = pcall(fn, id)
    equipLoc = ok and Plain(equipLoc) or nil
    if type(equipLoc) ~= "string" or equipLoc == "" then return true end
    return equipLoc == "INVTYPE_HOLDABLE"
end

--- The Firestone held in the off hand, its item ID, or nil.
function Stones:HeldFirestone()
    if type(_G.GetInventoryItemID) ~= "function" then return nil end
    local ok, id = pcall(_G.GetInventoryItemID, "player", self.OFF_HAND)
    id = ok and Plain(id) or nil
    for _, stone in ipairs(self.FIRESTONES) do
        if id == stone then return id end
    end
    return nil
end

--- The best of these items carried, its item ID, or nil. Lists run from
--- the lowest rank up, so the last one carried is the best. `except` is
--- left out (a Firestone already held).
function Stones.BestOf(items, except)
    local fn = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
    if type(fn) ~= "function" then return nil end
    for i = #items, 1, -1 do
        local id = items[i]
        local ok, count = pcall(fn, id)
        count = ok and Plain(count) or nil
        if type(count) == "number" then
            if id == except then count = count - 1 end
            if count > 0 then return id end
        end
    end
    return nil
end

--- The highest rank of these spells the warlock knows, its ID, or nil.
function Stones.BestKnown(spells)
    for i = #spells, 1, -1 do
        if Stones.Knows({ spells[i] }) then return spells[i] end
    end
    return nil
end

--- A spell's name from the client, or nil.
function Stones.SpellName(id)
    if C_Spell and type(C_Spell.GetSpellName) == "function" then
        local ok, name = pcall(C_Spell.GetSpellName, id)
        name = ok and Plain(name) or nil
        if type(name) == "string" and name ~= "" then return name end
    end
    if type(_G.GetSpellInfo) == "function" then
        local ok, name = pcall(_G.GetSpellInfo, id)
        name = ok and Plain(name) or nil
        if type(name) == "string" and name ~= "" then return name end
    end
    return nil
end

-- One field of a buff, or nil when the game made it secret.
local function Field(aura, key) return Plain(aura[key]) end

-- One buff on a unit: true and its spell, caster and end time, or false past
-- the last one. The second return is true when the game would not let the
-- buffs be read (a call that raised, as in a dungeon): then false is not
-- "no more buffs". No table or function is made per buff: a raid check
-- reads some 1,600 of them.
local function AuraAt(unit, index)
    if C_UnitAuras and type(C_UnitAuras.GetAuraDataByIndex) == "function" then
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, "HELPFUL")
        if not ok then return false, true end
        if type(aura) ~= "table" then return false end
        local okId, id = pcall(Field, aura, "spellId")
        local okFrom, from = pcall(Field, aura, "sourceUnit")
        local okEnds, ends = pcall(Field, aura, "expirationTime")
        return true, false, okId and id or nil, okFrom and from or nil, okEnds and ends or nil
    end
    if type(_G.UnitBuff) == "function" then
        local ok, name, _, _, _, _, ends, source, _, _, id = pcall(_G.UnitBuff, unit, index)
        if not ok then return false, true end
        if Plain(name) == nil then return false end
        return true, false, Plain(id), Plain(source), Plain(ends)
    end
    return false
end

-- Does this unit carry the warlock's own Soulstone? True, false, or nil
-- when a buff could not be read and none seen was the Soulstone: not sure,
-- which is not "no". With true comes the buff's end time (GetTime's clock)
-- when the game shows it.
function Stones:HasSoulstone(unit)
    local unsure = false
    for index = 1, self.MOST_AURAS do
        local found, hidden, spellId, source, ends = AuraAt(unit, index)
        if not found then
            if hidden then return nil end
            break
        end
        if spellId == nil then
            unsure = true
        elseif self.SOUL_BUFFS[spellId] and (source == nil or source == "player") then
            return true, ends
        end
    end
    if unsure then return nil end
    return false
end

-- The units to look at: the warlock and the group.
function Stones.Units()
    local units = { "player" }
    local inRaid = type(IsInRaid) == "function" and select(2, pcall(IsInRaid)) == true
    local okCount, count = pcall(GetNumGroupMembers or function() return 0 end)
    count = okCount and Plain(count) or 0
    if type(count) ~= "number" then count = 0 end
    if inRaid then
        for i = 1, count do units[#units + 1] = "raid" .. i end
    else
        for i = 1, count - 1 do units[#units + 1] = "party" .. i end
    end
    return units
end

--- The unit that carries the warlock's Soulstone, or nil. Its buff's end
--- time comes second when the game shows it.
function Stones:SoulstoneHolder()
    for _, unit in ipairs(self.Units()) do
        local has, ends = self:HasSoulstone(unit)
        if has then return unit, ends end
    end
    return nil
end

--- Seconds left on the Soulstone, or nil when it is on nobody or the game
--- hides its time (a dungeon hides buffs).
function Stones:SoulstoneLeft()
    local unit, ends = self:SoulstoneHolder()
    if not unit then return nil end
    return Stones.LeftOf(ends)
end

--- Seconds left until `ends` (GetTime's clock), or nil when the game gave
--- no end or it has passed.
function Stones.LeftOf(ends)
    if type(ends) ~= "number" or ends <= 0 then return nil end
    if type(GetTime) ~= "function" then return nil end
    local ok, now = pcall(GetTime)
    now = ok and Plain(now) or nil
    if type(now) ~= "number" then return nil end
    local left = ends - now
    if left <= 0 then return nil end
    return left
end

--- Is the Soulstone on anyone? True, false, or nil when it was seen on
--- nobody and someone's buffs could not be read.
function Stones:SoulstoneOnSomeone()
    return (self:SoulstoneLook())
end

--- One walk over the group for the Soulstone: true with the unit that has
--- it and its end time, false when it is on nobody, or nil when it was seen
--- on nobody and someone's buffs could not be read. In a raid every walk
--- reads each member's buffs, so the Shard Tracker takes all three from one.
function Stones:SoulstoneLook()
    local unsure = false
    for _, unit in ipairs(self.Units()) do
        local has, ends = self:HasSoulstone(unit)
        if has then return true, unit, ends end
        if has == nil then unsure = true end
    end
    if unsure then return nil end
    return false
end

--- The whole name of whoever carries the Soulstone, or nil.
function Stones:SoulstoneHolderName()
    return Stones.NameOf(self:SoulstoneHolder())
end

--- The whole name of `unit`, or nil.
function Stones.NameOf(unit)
    if not unit then return nil end
    local fn = _G.GetUnitName
    if type(fn) == "function" then
        local ok, name = pcall(fn, unit, true)
        name = ok and Plain(name) or nil
        if type(name) == "string" and name ~= "" then return name end
    end
    if type(UnitName) == "function" then
        local ok, name, realm = pcall(UnitName, unit)
        name, realm = ok and Plain(name) or nil, ok and Plain(realm) or nil
        if type(name) == "string" and name ~= "" then
            if type(realm) == "string" and realm ~= "" then return name .. "-" .. realm end
            return name
        end
    end
    return nil
end

-- Say it on screen and in chat.
local function Tell(message)
    ns.Warn(message)
    ns.PetStatus:Alert(message)
end

--- Look now. Returns how many notes it gave.
function Stones:Check()
    if not (self:IsOn() and ns.SoulShards.IsWarlock()) then return 0 end
    if type(UnitIsDeadOrGhost) == "function" then
        local ok, dead = pcall(UnitIsDeadOrGhost, "player")
        if ok and Plain(dead) == true then return 0 end
    end
    local told = 0
    if self.Knows(self.HEALTH_SPELLS) then
        local has = self:HasHealthstone()
        if has == true then
            self.healthTold = nil
        elseif has == false and not self.healthTold then
            self.healthTold = true
            Tell(L["You have no Healthstone."])
            told = told + 1
        end
    end
    if self.Knows(self.SOUL_SPELLS) then
        local onSomeone = self:SoulstoneOnSomeone()
        if onSomeone then
            self.soulTold = nil
        elseif onSomeone == nil then
            -- The buffs can't be read here. Say nothing until they can.
        elseif not self.soulTold then
            self.soulTold = true
            Tell(L["Your Soulstone isn't on anyone."])
            told = told + 1
        end
    end
    return told
end

--- A fight ended: look a moment later.
function Stones:FightOver()
    if not self:IsOn() then return end
    if not (C_Timer and C_Timer.After) then
        self:Check()
        return
    end
    self.token = (self.token or 0) + 1
    local token = self.token
    C_Timer.After(self.AFTER, function()
        if Stones.token ~= token then return end
        if type(InCombatLockdown) == "function" and InCombatLockdown() then return end
        Stones:Check()
    end)
end

--- Turn it on or off, from Settings or /bpet stones.
function Stones:Set(on)
    ns.db.stoneReminder = on and true or false
    self.healthTold, self.soulTold = nil, nil
end

function Stones:OnEnable()
    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function() Stones:FightOver() end)
end

ns.RegisterCommand("stones", L["remind you after a fight when your Healthstone or Soulstone is missing (on, off)"], function(rest)
    local word = (rest or ""):lower():match("^%s*(%S*)")
    local on
    if word == "on" then
        on = true
    elseif word == "off" then
        on = false
    else
        on = not Stones:IsOn()
    end
    Stones:Set(on)
    ns.Print(on and L["Stone reminder: on."] or L["Stone reminder: off."])
end)
