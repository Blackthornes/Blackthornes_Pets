-- My Pets, Show Them on the pet that is with the hunter but put away. The
-- card counts its skills to find from what was saved, so Show Them lists
-- them too and never asks the hunter to call it. Once the pet is out,
-- Skills to Find reads it live again.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("showthemaway")

local ns = env.Load()
local MyPets, Window, Tabs = ns.MyPets, ns.MyPetsUI, ns.PetsTabs

local GUID = "Player-1-0000ABCD"
_G.UnitGUID = function(unit) return unit == "player" and GUID or nil end
_G.UnitClass = function() return "Hunter", "HUNTER" end

local cat = { creatureID = 2384, familyName = "Cat", happinessLevel = 3, icon = 132185, level = 26,
    loyaltyLevel = 5, loyaltyName = "Faithful", name = "Cat", petNumber = 2493004, slotID = 1, type = "Beast" }
_G.C_StableInfo = {
    IsAtStableMaster = function() return true end,
    GetActivePetList = function() return { cat } end,
    GetStabledPetList = function() return {} end,
    GetNumStableSlots = function() return 1 end,
    GetStablePetFoodTypes = function() return { "Meat", "Fish" } end,
}
MyPets:ReadStable()

-- The cat is out once: its skills are saved.
local out = true
_G.UnitExists = function(unit) return unit ~= "pet" or out end
_G.UnitName = function() return "Cat" end
_G.UnitLevel = function(unit) return unit == "pet" and 27 or 28 end
_G.UnitCreatureFamily = function() return "Cat", 2 end
_G.UnitAttackSpeed = function() return 1.5 end
local liveAsked = 0
local CurrentToFind = ns.PetSkills.CurrentToFind
ns.PetSkills.CurrentToFind = function(...)
    liveAsked = liveAsked + 1
    return CurrentToFind(...)
end
ns.PetSkills.Known = function() return out and { Bite = 3, Claw = 3 } or nil end
suite.check("the pet out is read", MyPets:ReadOut() == true)

-- The hunter puts it away (Dismiss Pet).
out = false
MyPets:ReadOut()
suite.check("no pet out: nothing live", ns.PetSkills:CurrentToFind() == nil)

Tabs:Open("mypets")
local card = Window.cards[1]
suite.check("the card says Put Away", card:IsShown() and card.tag.label:GetText() == "Put Away",
    card.tag.label:GetText())
local words = card.find:GetText()
suite.check("the card counts skills to find from what was saved", words and words:find("to find") ~= nil
    and card.show:IsShown(), words)

-- Show Them, as its click does.
Window:ShowThem(card.pet)
local find = ns.SkillsToFindUI
suite.check("Show Them opens Skills to Find", ns.CompendiumUI.frame:IsShown() and ns.CompendiumUI.view == "find")
-- The fake game starts every text hidden; the summary is never hidden, so
-- its words are what the player reads.
local summary = find.summary and find.summary:GetText() or nil
local empty = find.empty and find.empty:IsShown() and find.empty:GetText() or nil
suite.check("it lists the put away pet's ranks", summary and summary:find("^Skill Ranks: ") ~= nil,
    "summary: " .. tostring(summary) .. " | empty line: " .. tostring(empty))
suite.check("it never asks to call the pet the card just counted for",
    empty ~= "Call your pet to see what it still has to learn.", tostring(empty))
suite.check("and the lines come from the saved pet", find.pet == card.pet)

-- The hunter calls it out: the list is the pet out, read live.
out = true
liveAsked = 0
find:Refresh()
suite.check("called out, it is read live", find.pet == nil and liveAsked > 0)

-- Show Them while it is out: read live from the start.
ns.CompendiumUI.frame:Hide()
liveAsked = 0
Window:ShowThem(card.pet)
suite.check("Show Them on the pet out reads it live", find.pet == nil and liveAsked > 0)

-- Suites share one Lua state: the client's pet calls go again.
_G.C_StableInfo, _G.UnitGUID, _G.UnitCreatureFamily, _G.UnitAttackSpeed = nil, nil, nil, nil

suite.done()
