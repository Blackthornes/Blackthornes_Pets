-- My Pets and values the game hides. In a dungeon the client can hand back
-- a secret value in place of a name or a number; touching one raises. My
-- Pets must save nothing made from one and never trip on it.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("mypetssecret")

local ns = env.Load()
local MyPets = ns.MyPets

-- The hidden values: one text, one number. `issecretvalue` knows them, as
-- the game's does.
local HIDDEN_TEXT, HIDDEN_NUMBER = "\1hidden", 987654321
_G.issecretvalue = function(value) return value == HIDDEN_TEXT or value == HIDDEN_NUMBER end

local GUID = "Player-1-0000ABCD"
_G.UnitGUID = function(unit) return unit == "player" and GUID or nil end
_G.UnitClass = function() return "Hunter", "HUNTER" end
_G.UnitExists = function() return true end
_G.UnitLevel = function() return 20 end

local name, family, familyID = "Cat", "Cat", 2
_G.UnitName = function() return name end
_G.UnitCreatureFamily = function() return family, familyID end

--- Does anything saved hold a hidden value, as a key or a field?
local function Leaked()
    local function Holds(value, depth)
        if value == HIDDEN_TEXT or value == HIDDEN_NUMBER then return true end
        if type(value) == "string" and value:find(HIDDEN_TEXT, 1, true) then return true end
        if type(value) ~= "table" or depth > 6 then return false end
        for key, inner in pairs(value) do
            if Holds(key, depth + 1) or Holds(inner, depth + 1) then return true end
        end
        return false
    end
    return Holds(ns.db.myPets or {}, 0)
end

local function Pets()
    local record = ns.db.myPets and ns.db.myPets[GUID]
    local count = 0
    for _ in pairs(record and record.pets or {}) do count = count + 1 end
    return count
end

-- The pet out, its name hidden.
name = HIDDEN_TEXT
local ok, read = pcall(MyPets.ReadOut, MyPets)
suite.check("a hidden name does not trip the read", ok, tostring(read))
suite.check("and nothing is read", read == false, tostring(read))
suite.check("and nothing is saved", Pets() == 0 and not Leaked())

-- Its family hidden.
name, family = "Cat", HIDDEN_TEXT
ok, read = pcall(MyPets.ReadOut, MyPets)
suite.check("a hidden family does not trip the read", ok, tostring(read))
suite.check("and nothing is saved for it", read == false and Pets() == 0 and not Leaked())

-- Only the family's number hidden: the pet is kept, the number is not.
family, familyID = "Cat", HIDDEN_NUMBER
ok, read = pcall(MyPets.ReadOut, MyPets)
suite.check("a hidden family number does not trip the read", ok and read == true, tostring(read))
suite.check("the pet is kept", Pets() == 1)
suite.check("without the hidden number", not Leaked())

-- The stable, with one pet's name and another's numbers hidden.
familyID = 2
_G.C_StableInfo = {
    IsAtStableMaster = function() return true end,
    GetActivePetList = function()
        return { { name = "Cat", familyName = "Cat", level = HIDDEN_NUMBER, petNumber = HIDDEN_NUMBER,
            icon = HIDDEN_NUMBER, slotID = HIDDEN_NUMBER, loyaltyName = HIDDEN_TEXT } }
    end,
    GetStabledPetList = function()
        return { { name = HIDDEN_TEXT, familyName = "Boar", level = 12, petNumber = 77, slotID = 2 } }
    end,
    GetNumStableSlots = function() return HIDDEN_NUMBER end,
    GetStablePetFoodTypes = function() return { HIDDEN_TEXT, "Meat" } end,
}
ok, read = pcall(MyPets.ReadStable, MyPets)
suite.check("hidden values in the stable do not trip the read", ok and read == true, tostring(read))
suite.check("the pet with a hidden name is left out", Pets() == 1, Pets())
suite.check("and nothing hidden is saved", not Leaked())
local record = ns.db.myPets[GUID]
suite.check("the stable's hidden size is not kept", record.slots == nil, tostring(record.slots))

-- A stable that hides whether it is open marks nobody gone.
_G.C_StableInfo.IsAtStableMaster = function() return HIDDEN_TEXT end
_G.C_StableInfo.GetActivePetList = function() return {} end
_G.C_StableInfo.GetStabledPetList = function() return {} end
ok = pcall(MyPets.ReadStable, MyPets)
local gone = false
for _, pet in pairs(record.pets) do gone = gone or pet.gone == true end
suite.check("a hidden answer marks no pet gone", ok and not gone)

_G.issecretvalue, _G.C_StableInfo, _G.UnitGUID, _G.UnitCreatureFamily = nil, nil, nil, nil
suite.done()
