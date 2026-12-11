-- Reading the pet, and the warning when a hunter's pet needs feeding.
--
-- The client values are the ones the fourth /bpet probe found on Forever:
-- C_PetInfo in the classic shapes, food types as a list, and the pet's
-- current health secret.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("petstatus")

local ns = env.Load()
local PetStatus = ns.PetStatus

local happiness = 3
local function Hunter()
    _G.UnitClass = function() return "Hunter", "HUNTER" end
    _G.UnitExists = function() return true end
    _G.UnitName = function() return "Boar" end
    _G.UnitCreatureFamily = function() return "Boar", 5 end
    _G.UnitLevel = function() return 8 end
    _G.GetPetExperience = function() return 92, 1350 end
    _G.C_PetInfo = {
        GetPetHappiness = function()
            return happiness, ({ 75, 100, 125 })[happiness], happiness == 1 and -10 or 5
        end,
        GetPetLoyalty = function() return "Rebellious" end,
        GetPetFoodTypes = function() return { "Meat", "Fish" } end,
        GetPetTrainingPoints = function() return 0, 5 end,
    }
end
Hunter()

-- Reading.
local status = PetStatus:Read()
suite.check("sees the pet", status.exists and status.name == "Boar" and status.level == 8)
suite.check("reads happiness", status.happiness == 3 and status.damagePercent == 125)
suite.check("reads the food list", status.foods and #status.foods == 2 and status.foods[2] == "Fish")
suite.check("works out free training points", status.trainingFree == -5)

-- The pet's current health is secret on Forever; Read never touches it, and
-- a secret max health is dropped rather than raising.
local secret = newproxy(true)
getmetatable(secret).__tostring = function(self) return self end
getmetatable(secret).__concat = function() return secret end
_G.UnitHealthMax = function() return secret end
status = PetStatus:Read()
suite.check("a secret value is left out", status.healthMax == nil and status.name == "Boar")
_G.UnitHealthMax = nil

-- A warlock's demon: Forever answers 0, 0 for its training points, which
-- would read as a row of nothing, so a demon is not asked the hunter-only
-- questions at all.
_G.UnitClass = function() return "Warlock", "WARLOCK" end
_G.UnitName = function() return "Grel'zok" end
_G.C_PetInfo.GetPetTrainingPoints = function() return 0, 0 end
status = PetStatus:Read()
suite.check("a demon has no training points", status.exists and status.trainingFree == nil
    and status.happiness == nil and status.foods == nil, status.trainingFree)
Hunter()

_G.UnitExists = function() return false end
suite.check("no pet out", PetStatus:Read().exists == false)
_G.UnitExists = function() error("secret") end
suite.check("an unreadable pet counts as none", PetStatus:Read().exists == false)
Hunter()

-- The warning.
local shown = {}
_G.UIErrorsFrame = { AddMessage = function(_, text) shown[#shown + 1] = text end }
-- The house note stands in for the screen here.
ns.Notice.Show = function(_, text) shown[#shown + 1] = text return {} end

happiness = 3
suite.check("a happy pet is left alone", PetStatus:CheckFeed() == false and #env.chat == 0)

happiness = 2
suite.check("content warns by default", PetStatus:CheckFeed() == true)
suite.check("in chat", env.ChatText():find("Boar is content. Feed it.", 1, true), env.ChatText())
suite.check("and on screen", shown[1] == "Boar is content. Feed it.", shown[1])
suite.check("only once while it stays content", PetStatus:CheckFeed() == false)

happiness = 1
suite.check("again when it drops to unhappy", PetStatus:CheckFeed() == true)
suite.check("not again after that", PetStatus:CheckFeed() == false)

happiness = 3
PetStatus:CheckFeed()
happiness = 2
suite.check("fed and let slip, it warns again", PetStatus:CheckFeed() == true)

-- A pet that dies loses happiness, and the game still names it as the pet
-- while it lies dead. A player saw "Boar is content. Feed it." the moment
-- the pet died, and feeding it failed. A dead pet is never warned about,
-- and the feed button and strip don't call it hungry; once it is brought
-- back alive and still hungry, it is warned about then.
happiness = 3
PetStatus:CheckFeed()
local dead = true
_G.UnitIsDead = function(unit) return unit == "pet" and dead end
happiness = 2
local before = #shown
status = PetStatus:Read()
suite.check("reads a dead pet as dead", status.exists and status.dead == true)
suite.check("a dead pet gets no feed warning", PetStatus:CheckFeed() == false and #shown == before)
suite.check("a dead pet is not hungry to the feed button", ns.FeedButton:Hungry(status) == false)
happiness = 1
suite.check("nor when it drops further while dead", PetStatus:CheckFeed() == false and #shown == before)
dead = false
suite.check("brought back alive and still hungry, it warns", PetStatus:CheckFeed() == true
    and shown[#shown] == "Boar is unhappy. Feed it.", shown[#shown])
_G.UnitIsDead = function() error("secret") end
suite.check("an unreadable death reads as alive", PetStatus:Read().dead == nil)
_G.UnitIsDead = nil
happiness = 3
PetStatus:CheckFeed()
happiness = 2
PetStatus:CheckFeed()

-- Another pet called out while the last one was being warned about gets its
-- own warning, even at the same happiness.
_G.UnitName = function() return "Wolf" end
suite.check("a different hungry pet is warned about too", PetStatus:CheckFeed() == true)
suite.check("by its own name", env.ChatText():find("Wolf is content. Feed it.", 1, true), env.ChatText())
suite.check("and only once", PetStatus:CheckFeed() == false)
_G.UnitName = function() return "Boar" end
PetStatus:CheckFeed()

-- The warning is the house note under the top of the screen, with the raid
-- warning's sound, rather than the red error line that fades too fast.
local raid, sounds, notes = {}, {}, {}
local realShow = ns.Notice.Show
ns.Notice.Show = function(_, text) notes[#notes + 1] = text return {} end
_G.RaidWarningFrame = {}
_G.RaidNotice_AddMessage = function(_, text) raid[#raid + 1] = text end
_G.SOUNDKIT = { RAID_WARNING = 8959 }
_G.PlaySound = function(id) sounds[#sounds + 1] = id end
local before = #shown
happiness = 3
PetStatus:CheckFeed()
happiness = 1
PetStatus:CheckFeed()
suite.check("the warning is a house note", notes[1] == "Boar is unhappy. Feed it.", notes[1])
suite.check("not the raid warning text", #raid == 0)
suite.check("not the error line", #shown == before)
suite.check("with the raid warning sound", sounds[1] == 8959)
ns.Notice.Show = function() return nil end
happiness = 3
PetStatus:CheckFeed()
happiness = 1
PetStatus:CheckFeed()
suite.check("with no note it falls back on the raid warning", raid[1] == "Boar is unhappy. Feed it.", raid[1])
ns.Notice.Show = realShow
_G.RaidWarningFrame, _G.RaidNotice_AddMessage, _G.SOUNDKIT, _G.PlaySound = nil, nil, nil, nil

-- Only when unhappy.
happiness = 3
PetStatus:CheckFeed()
ns.db.feedWarnOnlyUnhappy = true
happiness = 2
suite.check("the switch keeps a content pet quiet", PetStatus:CheckFeed() == false)
happiness = 1
suite.check("but not an unhappy one", PetStatus:CheckFeed() == true)

-- Off.
happiness = 3
PetStatus:CheckFeed()
ns.db.feedWarning = false
happiness = 1
suite.check("turned off it says nothing", PetStatus:CheckFeed() == false)
ns.db.feedWarning = true

-- A demon has no happiness to warn about.
_G.C_PetInfo = {}
suite.check("a pet without happiness is left alone", PetStatus:CheckFeed() == false)

-- The settings page switches are the same saved values.
ns.db.feedWarnOnlyUnhappy = false
local feedWarning = env.SettingsControl(ns, "pets", "pet", "Feed Warning:")
suite.check("the settings page shows the warning on", feedWarning:GetValue() == "on")
feedWarning.choose("off")
suite.check("Off turns the warning off", ns.db.feedWarning == false)
feedWarning.choose("unhappy")
suite.check("Only When Unhappy sets its switch", ns.db.feedWarnOnlyUnhappy == true and ns.db.feedWarning == true)

-- The pet's fighting numbers for the window.
_G.UnitExists = function() return true end
_G.UnitHealthMax = function() return 1234 end
_G.UnitAttackSpeed = function() return 2 end
_G.UnitDamage = function() return 40.6, 54.2, 0, 0, 0, 0, 1 end
_G.UnitAttackPower = function() return 100, 25, -5 end
_G.UnitArmor = function() return 900, 1450 end
_G.UnitResistance = function(_, school)
    if school == 2 then return 10, 10 end
    if school == 5 then return 20, 25 end
    return 0, 0
end
local stats = PetStatus:ReadStats()
suite.check("reads the speed", PetStatus:SpeedText(stats) == "2.00 seconds", PetStatus:SpeedText(stats))
suite.check("reads the damage", PetStatus:DamageText(stats) == "40 to 55 (23.7 a second)", PetStatus:DamageText(stats))
suite.check("adds up attack power", PetStatus:AttackPowerText(stats) == "120")
suite.check("reads armor with buffs", PetStatus:ArmorText(stats) == "1,450")
suite.check("reads health", PetStatus:HealthText(stats) == "1,234")
suite.check("lists only resistances it has", PetStatus:ResistanceText(stats) == "Fire 10, Shadow 25",
    PetStatus:ResistanceText(stats))

-- A secret or missing number only leaves its row out.
_G.UnitAttackSpeed = function() return secret end
_G.UnitResistance = nil
stats = PetStatus:ReadStats()
suite.check("a secret speed is left out", PetStatus:SpeedText(stats) == nil
    and PetStatus:DamageText(stats) == "40 to 55" and PetStatus:ResistanceText(stats) == nil)
_G.UnitExists = function() return false end
suite.check("no pet, no numbers", next(PetStatus:ReadStats()) == nil)
_G.UnitHealthMax, _G.UnitAttackSpeed, _G.UnitDamage, _G.UnitAttackPower, _G.UnitArmor = nil, nil, nil, nil, nil

_G.UIErrorsFrame, _G.C_PetInfo = nil, nil
_G.UnitExists, _G.UnitName, _G.UnitCreatureFamily, _G.UnitLevel, _G.GetPetExperience = nil, nil, nil, nil, nil

suite.done()
