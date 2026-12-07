-- The Shard Tracker in a raid. It looks for the warlock's Soulstone on
-- everyone in the group, and in a 40-player raid the group's buffs change
-- all the time. It once walked every member's buffs three times a look
-- (on someone, how long, whose name) and looked again 0.3 s after any
-- member's buff changed, about three times a second in a fight.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("shardtrackerraid")

local ns = env.Load()
local Tracker = ns.ShardTracker

_G.UnitClass = function() return "Warlock", "WARLOCK" end
_G.IsPlayerSpell = function() return true end
_G.IsSpellKnown = nil
_G.C_Item = _G.C_Item or {}
_G.C_Item.GetItemCount = function() return 3 end
_G.IsInRaid = function() return true end
_G.GetNumGroupMembers = function() return 40 end
_G.GetUnitName = function(unit) return unit == "raid30" and "Ana Brightwood" or "Someone" end
_G.GetTime = function() return 100 end

-- Every member wears 15 buffs; the Soulstone sits on the 30th, last.
local reads = 0
_G.C_UnitAuras = _G.C_UnitAuras or {}
_G.C_UnitAuras.GetAuraDataByIndex = function(unit, index)
    reads = reads + 1
    if unit == "raid30" and index == 16 then
        return { spellId = 20707, sourceUnit = "player", expirationTime = 1000 }
    end
    if index <= 15 then return { spellId = 1000 + index, sourceUnit = "raid3", expirationTime = 500 } end
    return nil
end

ns.db.shardTracker = true
reads = 0
local slots = Tracker:Slots()
local soul
for _, data in ipairs(slots or {}) do
    if data.key == "soul" then soul = data end
end
suite.check("the Soulstone is found on the 30th", soul and soul.onSomeone == true
    and soul.holder == "Ana Brightwood", soul and tostring(soul.holder))
suite.check("with its time", soul and soul.left == 900, soul and tostring(soul.left))
-- One walk: the player and raid1 to raid30, 16 reads each at most.
suite.check("one walk over the group a look", reads <= 31 * 16, reads)

-- Nobody has it: one walk over all 40.
_G.GetUnitName = function() return "Someone" end
local real = _G.C_UnitAuras.GetAuraDataByIndex
_G.C_UnitAuras.GetAuraDataByIndex = function(unit, index)
    if unit == "raid30" and index == 16 then return nil end
    return real(unit, index)
end
reads = 0
slots = Tracker:Slots()
soul = nil
for _, data in ipairs(slots or {}) do
    if data.key == "soul" then soul = data end
end
suite.check("on nobody", soul and soul.onSomeone == false)
suite.check("still one walk", reads <= 41 * 16, reads)

-- A burst of the group's buff changes asks for one look, a moment later;
-- the warlock's own buffs still answer quickly.
local timers = {}
_G.C_Timer.After = function(seconds, fn) timers[#timers + 1] = { seconds = seconds, fn = fn } end
Tracker:Set(true)
Tracker:Refresh()
suite.check("the tracker is on screen", Tracker.frame and Tracker.frame:IsShown())
timers = {}
Tracker.pending, Tracker.groupPending = nil, nil
local fire = ns.eventFrame:GetScript("OnEvent")
for i = 1, 50 do fire(ns.eventFrame, "UNIT_AURA", "raid" .. (i % 40 + 1)) end
suite.check("50 changes in the group wait as one", #timers == 1, #timers)
suite.check("for a moment, not 0.3 s", timers[1] and timers[1].seconds >= 2, timers[1] and timers[1].seconds)
reads = 0
local first = timers[1]
timers = {}
if first then first.fn() end
for _, timer in ipairs(timers) do timer.fn() end
suite.check("then one look", reads > 0 and reads <= 41 * 16, reads)

timers = {}
Tracker.pending, Tracker.groupPending = nil, nil
fire(ns.eventFrame, "UNIT_AURA", "player")
suite.check("the warlock's own buffs look soon", #timers == 1 and timers[1].seconds < 1,
    timers[1] and timers[1].seconds)

suite.done()
