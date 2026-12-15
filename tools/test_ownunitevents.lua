-- UNIT_ events stay asked for the player and the pet only whenever every
-- handler of the event wants just those two, whatever order they came in;
-- the Soulstone check makes no garbage per buff; and a burst of pet events
-- reads the pet once.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("ownunitevents")

local ns = env.Load()
local frame = ns.eventFrame

-- The last word for each event decides what the client sends.
local final = {}
local plainRegister, unitRegister, plainUnregister =
    frame.RegisterEvent, frame.RegisterUnitEvent, frame.UnregisterEvent
frame.RegisterEvent = function(_, event) final[event] = "all" end
frame.RegisterUnitEvent = function(_, event) final[event] = "unit" end
frame.UnregisterEvent = function(_, event) final[event] = nil end

-- Every module switched on, as the game does at login.
for _, m in ipairs(ns.moduleOrder) do
    if m.OnEnable then pcall(m.OnEnable, m) end
end
suite.check("spell casts are asked for the player and the pet only",
    final.UNIT_SPELLCAST_SUCCEEDED == "unit", final.UNIT_SPELLCAST_SUCCEEDED)
suite.check("a player event helper is there for the shared files",
    type(ns.RegisterPlayerEvent) == "function")

-- A handler for every unit, then gone: the filter comes back.
local a, b = {}, {}
ns.RegisterPetEvent(a, "UNIT_OWN_TEST", function() end)
ns.RegisterEvent(b, "UNIT_OWN_TEST", function() end)
suite.check("a handler for every unit lifts the filter", final.UNIT_OWN_TEST == "all")
ns.UnregisterEvent(b, "UNIT_OWN_TEST")
suite.check("once it is gone the filter is back", final.UNIT_OWN_TEST == "unit", final.UNIT_OWN_TEST)
ns.UnregisterEvent(a, "UNIT_OWN_TEST")
suite.check("with no handler left the event is let go", final.UNIT_OWN_TEST == nil)

-- The Shard Tracker turned on, then off.
local tracker = ns.ShardTracker
suite.check("the buff event starts filtered", final.UNIT_AURA == "unit", final.UNIT_AURA)
tracker:Listen(true)
suite.check("the Shard Tracker wants every unit's buffs", final.UNIT_AURA == "all")
tracker:Listen(false)
suite.check("turned off, buffs are filtered again", final.UNIT_AURA == "unit", final.UNIT_AURA)

frame.RegisterEvent, frame.RegisterUnitEvent, frame.UnregisterEvent =
    plainRegister, unitRegister, plainUnregister

-- The Soulstone check reads 40 buffs on each of 40 units without making
-- new tables or functions for each one.
local Stones = ns.Stones
local aura = { spellId = 1, sourceUnit = "player", expirationTime = 50 }
local realAuras, realSecret = _G.C_UnitAuras, _G.issecretvalue
_G.issecretvalue = function() return false end
_G.C_UnitAuras = { GetAuraDataByIndex = function() return aura end }
Stones:HasSoulstone("raid1") -- warm up
collectgarbage("collect")
collectgarbage("stop")
local before = collectgarbage("count")
for _ = 1, 40 do Stones:HasSoulstone("raid1") end
local made = collectgarbage("count") - before
collectgarbage("restart")
suite.check("a raid's Soulstone check makes almost no garbage", made < 16, string.format("%.1f KB", made))
aura.spellId = next(Stones.SOUL_BUFFS)
local has, ends = Stones:HasSoulstone("raid1")
suite.check("the Soulstone is still found, with its end time", has == true and ends == 50)
aura.sourceUnit = "raid2"
suite.check("one cast by another warlock is not ours", Stones:HasSoulstone("raid1") == false)
_G.C_UnitAuras = { GetAuraDataByIndex = function() error("secret") end }
suite.check("buffs the game won't show mean not sure", Stones:HasSoulstone("raid1") == nil)
_G.C_UnitAuras, _G.issecretvalue = realAuras, realSecret

-- A burst of pet events reads the pet once.
local waiting = {}
local realTimer = _G.C_Timer
_G.C_Timer = { After = function(_, fn) waiting[#waiting + 1] = fn end,
    NewTicker = realTimer.NewTicker }
local PetStatus = ns.PetStatus
local realRead, reads = PetStatus.Read, 0
PetStatus.Read = function(self, ...) reads = reads + 1; return realRead(self, ...) end
local onEvent = frame:GetScript("OnEvent")
onEvent(frame, "UNIT_PET", "player")
onEvent(frame, "UNIT_HAPPINESS", "pet")
onEvent(frame, "PET_UI_UPDATE")
onEvent(frame, "UNIT_PET_EXPERIENCE", "pet")
local now = reads
for _, fn in ipairs(waiting) do fn() end
suite.check("a burst of pet events waits a moment", now == 0, now)
suite.check("and then reads the pet once", reads == 1, reads)
reads, waiting = 0, {}
onEvent(frame, "PLAYER_REGEN_DISABLED")
suite.check("a fight starting reads the pet at once", reads == 1, reads)
for _, fn in ipairs(waiting) do fn() end
PetStatus.Read = realRead
_G.C_Timer = realTimer

suite.done()
