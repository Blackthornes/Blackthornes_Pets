-- The ten faults a review of the whole addon found (2026-12-21), each as the
-- player met it, and the two savings made with them: the skill plan and its
-- tiles kept between redraws, without going stale.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("reviewfixes")

local GLOBALS = { "UnitClass", "UnitExists", "UnitName", "UnitLevel", "HasPetUI", "InCombatLockdown",
    "GetPetExperience", "C_PetInfo", "C_Map", "GetRealZoneText", "IsPlayerSpell", "GetTime" }
local saved = {}
for _, key in ipairs(GLOBALS) do saved[key] = rawget(_G, key) end

local pet = { exists = true, name = "Ashpaw", level = 40, happiness = 3 }
local hunterLevel = 40
local fight = false
local knows = {}
local function Client()
    _G.UnitClass = function() return "Hunter", "HUNTER" end
    _G.UnitExists = function(unit) return unit ~= "pet" or pet.exists end
    _G.UnitName = function(unit) return unit == "pet" and pet.name or "Me" end
    _G.UnitLevel = function(unit) return unit == "pet" and pet.level or hunterLevel end
    _G.HasPetUI = function() return true end
    _G.InCombatLockdown = function() return fight end
    _G.GetPetExperience = function() return 500, 1000 end
    _G.IsPlayerSpell = function(id) return knows[id] == true end
    _G.C_PetInfo = {
        GetPetHappiness = function() return pet.happiness, 100, 5 end,
        GetPetFoodTypes = function() return { "Meat" } end,
    }
end
local function Load(locale)
    local ns = env.Load(locale)
    Client()
    return ns
end

local ns = Load()
local function Fire(event, ...)
    ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event, ...)
end
local PetSkills, NextStep, Compendium = ns.PetSkills, ns.NextStep, ns.Compendium

--------------------------------------------------------------------------------
-- 1. A note has a dark back in every look, so its words can be read
--------------------------------------------------------------------------------

local fills = {}
local realUnpack = ns.Theme.Unpack
ns.Theme.Unpack = function(key, alpha)
    fills[#fills + 1] = { key = key, alpha = alpha }
    return realUnpack(key, alpha)
end
ns.Notice:Show("Ashpaw is content. Feed it.", { key = "reviewfixes" })
ns.Theme.Unpack = realUnpack
local solid, thin = false, nil
for _, fill in ipairs(fills) do
    if fill.key == "window" and (fill.alpha or 1) >= 0.9 then solid = true end
    if fill.key == "glass" then thin = fill.key end
end
suite.check("a note is filled with the window's dark color", solid)
suite.check("and never with the see-through row color", thin == nil, thin)

--------------------------------------------------------------------------------
-- 2. The next skill points at an ordinary beast before a rare or an elite
--------------------------------------------------------------------------------

local realIndex = PetSkills.BeastIndex
local function Teaching(list)
    PetSkills.BeastIndex = function() return { ["Bite#2"] = list } end
end
local function Beast(name, zone, rank)
    return { name = name, zone = zone, rank = rank, family = "Wolf", min = 10, max = 11, x = 50, y = 50 }
end
Teaching({ Beast("Lone Rare", "Elwynn Forest", "rare"), Beast("Plain Wolf", "Westfall") })
local pick = PetSkills:ClosestBeast("Bite", 2, "Elwynn Forest", 40)
suite.check("an ordinary beast one zone over beats a rare here", pick.name == "Plain Wolf", pick.name)
Teaching({ Beast("Big Elite", "Elwynn Forest", "elite"), Beast("Plain Wolf", "Elwynn Forest") })
pick = PetSkills:ClosestBeast("Bite", 2, "Elwynn Forest", 40)
suite.check("and an elite in the same zone", pick.name == "Plain Wolf", pick.name)
Teaching({ Beast("Lone Rare", "Elwynn Forest", "rare"), Beast("Far Wolf", "Tanaris") })
pick = PetSkills:ClosestBeast("Bite", 2, "Elwynn Forest", 40)
suite.check("a rare here still beats an ordinary beast across the sea", pick.name == "Lone Rare", pick.name)

--------------------------------------------------------------------------------
-- 3. Skill Ranks: only what can be found counts, and My Pets says what waits
--------------------------------------------------------------------------------

-- A skill with three ranks to tame, the second taught by no known beast.
local realSkills = ns.PetTrainingData.SKILLS
ns.PetTrainingData.SKILLS = { Bite = { all = true,
    { level = 1, cost = 1 }, { level = 10, cost = 2 }, { level = 20, cost = 3 }, { level = 50, cost = 4 },
} }
local function Row(name, min) return { name = name, zone = "Westfall", family = "Wolf", min = min, max = min, x = 1, y = 1 } end
PetSkills.BeastIndex = function()
    return { ["Bite#1"] = { Row("Pup", 1) }, ["Bite#3"] = { Row("Old Wolf", 45) }, ["Bite#4"] = { Row("Elder", 50) } }
end
local found = PetSkills:ToFind({}, 40, 1, 40, "Westfall")
suite.check("a rank no beast teaches is not counted", found.of == 2 and found.have == 0,
    found.have .. "/" .. found.of)
suite.check("with the best rank's beast out of reach, a lower one is offered now",
    #found.now == 1 and found.now[1].rank == 1, #found.now)
suite.check("and the best one waits for the hunter's level", found.later[1] and found.later[1].rank == 3
    and found.later[1].level == 45, found.later[1] and found.later[1].level)
local text = ns.MyPetsUI.FindText({ now = {}, later = { { name = "Bite", rank = 3, level = 41 } }, done = {},
    teach = 0, have = 1, of = 2 })
suite.check("My Pets names the level the next skill comes at", text and text:find("Next skill at level 41", 1, true), text)
found = PetSkills:ToFind({ Bite = 3 }, 40, 1, 40, "Westfall")
suite.check("a pet with every rank there is has them all", found.have == found.of and #found.now == 0,
    found.have .. "/" .. found.of)
PetSkills.BeastIndex = function() return {} end
found = PetSkills:ToFind({ Bite = 2 }, 40, 1, 40, "Westfall")
suite.check("a skill the pet has stays under Done even with no beast known for it",
    #found.done == 1 and found.done[1].rank == 2, #found.done)
ns.PetTrainingData.SKILLS = realSkills
PetSkills.BeastIndex = realIndex

--------------------------------------------------------------------------------
-- 4. A skill's rank marks stay under its own icon
--------------------------------------------------------------------------------

local UI = ns.UI
UI:Show()
local ranks = {}
for i = 1, 11 do ranks[i] = { rank = i, state = "later" } end
UI:ShowTiles({ { name = "Bite", have = 0, ranks = ranks }, { name = "Claw", have = 0, ranks = ranks } }, -30)
local tile = UI.tiles[1]
local first, last = tile.gems[1]._point[4], tile.gems[11]._point[4] + tile.gems[11]:GetWidth()
suite.check("eleven marks fit inside their tile", first >= 0 and last <= tile:GetWidth(),
    first .. " to " .. last .. " of " .. tile:GetWidth())
suite.check("with room before the next tile's", (tile:GetWidth() - last) + first >= tile.gems[2]._point[4] - first,
    (tile:GetWidth() - last) + first)

--------------------------------------------------------------------------------
-- 5. The feed warning waits for the fight to end, and is said once
--------------------------------------------------------------------------------

local PetStatus = ns.PetStatus
PetStatus:OnEnable()
PetSkills:OnEnable()
local alerts = {}
local realAlert = PetStatus.Alert
PetStatus.Alert = function(_, message) alerts[#alerts + 1] = message end
ns.db.feedWarning = true
PetStatus.warnedAt = nil
pet.happiness = 2
fight = true
PetStatus:Update()
suite.check("nothing is said in a fight", #alerts == 0, #alerts)
fight = false
Fire("PLAYER_REGEN_ENABLED")
suite.check("it is said when the fight ends", #alerts == 1, #alerts)
PetStatus:Update()
suite.check("and only once", #alerts == 1, #alerts)
pet.happiness = 3
PetStatus:Update()
pet.happiness = 2
Fire("PLAYER_REGEN_DISABLED")
suite.check("a fight just starting counts as one", #alerts == 1, #alerts)
suite.check("and does not stick", PetStatus:CheckFeed() == true and #alerts == 2, #alerts)
pet.happiness = 3
PetStatus:Update()
pet.happiness = 2
local realUpdate = PetStatus.Update
PetStatus.Update = function() error("as the fight begins") end
pcall(Fire, "PLAYER_REGEN_DISABLED")
PetStatus.Update = realUpdate
Fire("PLAYER_REGEN_ENABLED")
suite.check("an error as the fight begins does not keep it quiet after", #alerts == 3, #alerts)
pet.happiness = 3
PetStatus:Update()
PetStatus.Alert = realAlert

--------------------------------------------------------------------------------
-- 7. A skill click shows its beasts, whatever filter was left on
--------------------------------------------------------------------------------

local Book = ns.CompendiumUI
Book:Show()
local options = Book:Options()
options.raresOnly = true
options.family = "Crab"
UI:ShowBeastsFor("Prowl")
suite.check("a skill click finds beasts with an old filter on", #Book.lines > 0, #Book.lines)
suite.check("because the old filters went off", options.raresOnly ~= true and options.family == nil)
options.raresOnly = true
Book:ShowSearch("Prowl")
suite.check("a typed search leaves the filters alone", options.raresOnly == true)
options.raresOnly = nil
Book:ShowAll()

--------------------------------------------------------------------------------
-- 8. The Pet XP bar's hover opens where there is room
--------------------------------------------------------------------------------

ns.db.petXPBar = true
local Bar = ns.PetXPBar
Bar:Set(true)
local barFrame = Bar.frame
barFrame.GetEffectiveScale = function() return 1 end
barFrame.GetBottom = function() return 12 end
Bar:ShowCard()
Bar.card.GetEffectiveScale = function() return 1 end
Bar:ShowCard()
suite.check("low on the screen it opens above the bar", Bar.card._point[1] == "BOTTOM" and Bar.card._point[3] == "TOP",
    Bar.card._point[1])
barFrame.GetBottom = function() return 700 end
Bar:ShowCard()
suite.check("higher up it opens below, as before", Bar.card._point[1] == "TOP" and Bar.card._point[3] == "BOTTOM",
    Bar.card._point[1])
Bar:Set(false)

--------------------------------------------------------------------------------
-- 9. The Pet Strip goes see-through again after it was away
--------------------------------------------------------------------------------

local Strip = ns.PetStrip
local realOn = ns.GlassLook.On
ns.GlassLook.On = function() return true end
Strip.frame = nil
Strip:OnEnable()
Strip:Set(true)
Strip:Refresh()
local glass = Strip.frame.glass
Strip:SetHot(true)
suite.check("whole under the mouse", glass:GetAlpha() == Strip.GLASS_HOT, glass:GetAlpha())
pet.exists = false
Strip:Refresh()
pet.exists = true
Strip:Refresh()
suite.check("back with the mouse elsewhere, the strip is see-through", glass:GetAlpha() == Strip.GLASS_REST,
    glass:GetAlpha())
Strip:Set(false)
ns.GlassLook.On = realOn

--------------------------------------------------------------------------------
-- 10. "A" only where there is more than one
--------------------------------------------------------------------------------

local function Line(fields)
    local beast = { zone = "Mulgore" }
    for key, value in pairs(fields) do beast[key] = value end
    return NextStep.BeastLine(beast)
end
suite.check("a rare goes by its name", Line({ name = "Mazzranache", rank = "rare", spawns = 14 })
    == "Mazzranache in Mulgore teaches it.")
suite.check("so does a beast with one spawn", Line({ name = "Princess", spawns = 1 }) == "Princess in Mulgore teaches it.")
suite.check("one of many has an A", Line({ name = "Prairie Wolf", spawns = 40 }) == "A Prairie Wolf in Mulgore teaches it.")
suite.check("or an An", Line({ name = "Elder Plainstrider", spawns = 40 })
    == "An Elder Plainstrider in Mulgore teaches it.")

--------------------------------------------------------------------------------
-- The plan and its tiles are kept until something in them changes
--------------------------------------------------------------------------------

PetSkills:Forget()
local realKnown = PetSkills.Known
local known = { Bite = 1 }
PetSkills.Known = function()
    local copy = {}
    for name, rank in pairs(known) do copy[name] = rank end
    return copy
end
local plan = PetSkills:Current()
suite.check("the same plan while nothing changed", plan ~= nil and PetSkills:Current() == plan)
known.Bite = 2
local next = PetSkills:Current()
suite.check("a skill taught gives a new one", next ~= plan)
pet.level = 41
suite.check("so does a level", PetSkills:Current() ~= next)
next = PetSkills:Current()
Fire("SPELLS_CHANGED")
suite.check("and a spell the hunter learned", PetSkills:Current() ~= next)
PetSkills.Known = realKnown

local list = { { name = "Bite", have = 1, ranks = { { rank = 1, state = "known" } } } }
local ends = UI:ShowTiles(list, -30)
local draws = 0
local realPaint = UI.PaintTile
UI.PaintTile = function(...) draws = draws + 1 return realPaint(...) end
suite.check("tiles already laid out are left alone", UI:ShowTiles(list, -30) == ends and draws == 0, draws)
local realName = UI.SkillName
UI.SkillName = function(name) return name == "Bite" and "Biss" or realName(name) end
UI:ShowTiles(list, -30)
suite.check("a name the game gives late is drawn", draws == 1 and UI.tiles[1].name:GetText() == "Biss",
    UI.tiles[1].name:GetText())
UI.SkillName = realName
UI:ShowTiles(nil, -30)
UI:ShowTiles(list, -30)
suite.check("tiles put away come back", UI.tiles[1]:IsShown())
UI.PaintTile = realPaint
UI:Hide()

--------------------------------------------------------------------------------
-- 6. Zone names in the player's language
--------------------------------------------------------------------------------

ns = Load("deDE")
local MAPS = { [1441] = "Tausend Nadeln", [1429] = "Wald von Elwynn" }
_G.C_Map = {
    GetMapInfo = function(id) return { name = MAPS[id] or ("Karte" .. id), mapType = 3, parentMapID = 0, mapID = id } end,
    GetBestMapForUnit = function() return 1441 end,
    GetPlayerMapPosition = function() return nil end,
}
_G.GetRealZoneText = function(id) return id == 47 and "Kral der Klingenhauer" or "Tausend Nadeln" end
local C = ns.Compendium
suite.check("a zone reads as the game names it", ns.Waypoints.ShowZone("Thousand Needles") == "Tausend Nadeln")
suite.check("and a dungeon", ns.Waypoints.ShowZone("Razorfen Kraul") == "Kral der Klingenhauer")
suite.check("a zone the game can't name stays as it is", ns.Waypoints.ShowZone("Nowhere") == "Nowhere")
local cat
for _, entry in ipairs(C:All()) do
    if entry.zone == "Thousand Needles" and entry.x then cat = entry break end
end
suite.check("the Compendium says it", C.PlaceText(cat):find("Tausend Nadeln", 1, true), C.PlaceText(cat))
suite.check("Next Step says it", ns.NextStep.BeastLine(cat):find("Tausend Nadeln", 1, true), ns.NextStep.BeastLine(cat))
suite.check("a search in German finds it", C:Matches(cat, "tausend nad"))
suite.check("and one in English still does", C:Matches(cat, "thousand need"))
suite.check("the entry keeps the English name other code looks up", cat.zone == "Thousand Needles")

for _, key in ipairs(GLOBALS) do _G[key] = saved[key] end
env.Load()
suite.done()
