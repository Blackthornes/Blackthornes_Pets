-- My Pets: a fresh tame out in the world takes its family's name, so it can
-- share a name and family with a pet in the stable. It must get its own
-- record, and the stabled one must keep its skills. Found by the bug hunt
-- on 2026-12-15.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("mypetstwins")

local ns = env.Load()
local MyPets = ns.MyPets

local GUID = "Player-1-0000ABCD"
_G.UnitGUID = function(unit) return unit == "player" and GUID or nil end
_G.UnitClass = function() return "Hunter", "HUNTER" end
local out, level, skills = false, 40, { Bite = 6, Claw = 6, Prowl = 2 }
_G.UnitExists = function(unit) return unit == "pet" and out end
_G.UnitName = function(unit) return unit == "pet" and "Cat" or "Me" end
_G.UnitLevel = function(unit) return unit == "pet" and level or 40 end
_G.UnitCreatureFamily = function() return "Cat", 2 end
local realKnown = ns.PetSkills.Known
ns.PetSkills.Known = function()
    local copy = {}
    for k, v in pairs(skills) do copy[k] = v end
    return copy
end
local atStable, active, stabled = false, {}, {}
_G.C_StableInfo = {
    GetActivePetList = function() return active end,
    GetStabledPetList = function() return stabled end,
    IsAtStableMaster = function() return atStable end,
    GetNumStableSlots = function() return 2 end,
}

local function Pets()
    return ns.db.myPets[GUID].pets
end

-- The level 40 cat is out, then put in the stable.
out = true
MyPets:ReadOut()
atStable, active, stabled = true, { { name = "Cat", familyName = "Cat", level = 40, petNumber = 3, slotID = 1 } }, {}
MyPets:ReadStable()
out, active, stabled = false, {}, { { name = "Cat", familyName = "Cat", level = 40, petNumber = 3, slotID = 2 } }
MyPets:ReadStable()
MyPets:ReadOut()
atStable = false
suite.check("the level 40 cat is in the stable", Pets().n3 and Pets().n3.active == false
    and Pets().n3.known and Pets().n3.known.Bite == 6)

-- Away from the stable a level 12 cat is tamed. The game names it "Cat" too.
out, level, skills = true, 12, { Bite = 2 }
MyPets:ReadOut()
suite.check("the stabled cat keeps its level and skills",
    Pets().n3.level == 40 and Pets().n3.known.Bite == 6 and Pets().n3.active == false,
    tostring(Pets().n3.level) .. " " .. tostring(Pets().n3.known.Bite))
suite.check("the new cat has its own record", Pets()["p:Cat:Cat"] ~= nil
    and Pets()["p:Cat:Cat"].level == 12 and Pets()["p:Cat:Cat"].active == true)
suite.check("My Pets lists both cats", #MyPets:List() == 2, #MyPets:List())

-- Back at the stable the game lists both, and the new cat gets its number.
atStable = true
active = { { name = "Cat", familyName = "Cat", level = 12, petNumber = 7, slotID = 1 } }
stabled = { { name = "Cat", familyName = "Cat", level = 40, petNumber = 3, slotID = 2 } }
MyPets:ReadStable()
MyPets:ReadOut()
suite.check("the new cat keeps its skills under its number",
    Pets().n7 and Pets().n7.known and Pets().n7.known.Bite == 2 and Pets().n7.active == true)
suite.check("the stabled cat still knows its own skills",
    Pets().n3.known.Bite == 6 and Pets().n3.known.Claw == 6 and Pets().n3.active == false)
suite.check("no record is left over", Pets()["p:Cat:Cat"] == nil)
suite.check("My Pets lists two cats", #MyPets:List() == 2, #MyPets:List())

-- At the stable master a stabled pet can be called out: it is found by name.
active = { { name = "Cat", familyName = "Cat", level = 40, petNumber = 3, slotID = 1 } }
stabled = { { name = "Cat", familyName = "Cat", level = 12, petNumber = 7, slotID = 2 } }
MyPets:ReadStable()
level, skills = 40, { Bite = 6, Claw = 6, Prowl = 2, Dash = 1 }
MyPets:ReadOut()
suite.check("a swap at the stable reads the right cat",
    Pets().n3.known.Dash == 1 and Pets().n7.known.Bite == 2 and Pets().n7.known.Dash == nil)

ns.PetSkills.Known = realKnown
_G.C_StableInfo, _G.UnitGUID, _G.UnitCreatureFamily = nil, nil, nil
suite.done()
