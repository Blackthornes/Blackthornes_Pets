-- Skill names in the player's language: on a German client the Skills card,
-- the Skills Grid, the taming hover and the grimoire lines show the game's
-- own name for each pet and demon skill ("Beißen"), not the data's English
-- ("Bite"). The English name stays the key for icons and lookups.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("skillnames")

local ns = env.Load()
local UI, Taming = ns.UI, ns.Taming

-- The German client's names for one spell of each skill used below.
local bite = ns.PetTrainingData.SKILLS["Bite"][1].spell
local firebolt = ns.DemonBooksData.DEMONS.Imp.skills["Firebolt"][1].spell
local bloodPact = ns.DemonBooksData.DEMONS.Imp.skills["Blood Pact"][1].spell
local GERMAN = { [bite] = "Beißen", [firebolt] = "Feuerblitz", [bloodPact] = "Blutpakt" }
_G.C_Spell = _G.C_Spell or {}
local oldGetSpellName = _G.C_Spell.GetSpellName
_G.C_Spell.GetSpellName = function(id) return GERMAN[id] end
Taming.shownNames = nil

-- The one helper.
suite.check("Bite shows as the game names it", Taming:ShownName("Bite") == "Beißen",
    tostring(Taming:ShownName("Bite")))
suite.check("a demon skill too", Taming:ShownName("Firebolt") == "Feuerblitz",
    tostring(Taming:ShownName("Firebolt")))
suite.check("a skill the game doesn't name stays English", Taming:ShownName("Claw") == "Claw",
    tostring(Taming:ShownName("Claw")))
suite.check("a name the data doesn't know is left as it is", Taming:ShownName("Krallenhieb") == "Krallenhieb")

-- The taming hover and the tamed beast's record.
local hover = Taming.Label({ name = "Bite", rank = 2 })
suite.check("the taming hover's line is in German", hover:find("Beißen", 1, true) ~= nil, hover)

-- A hunter's Skills card lines.
local hunter = { kind = "hunter",
    known = { { name = "Bite", rank = 1 } },
    learn = { { name = "Bite", rank = 2, from = "trainer", cost = 4 } },
    later = { { name = "Bite", rank = 3, level = 16 } } }
local known = UI.SkillLines(hunter, "known")[1]
suite.check("a known skill's line is in German", known and known.label == "Beißen",
    known and known.label)
suite.check("its icon still finds the skill by its English name", known and known.icon
    == (ns.PetSkills and ns.PetSkills.Icon("Bite", 1)))
local learn = UI.SkillLines(hunter, "learn")[1]
suite.check("a skill to learn is in German", learn and learn.label:find("Beißen", 1, true) ~= nil,
    learn and learn.label)
local later = UI.SkillLines(hunter, "later")[1]
suite.check("a skill for later is in German", later and later.label:find("Beißen", 1, true) ~= nil,
    later and later.label)

-- A warlock's Skills card lines, and a grimoire the game hasn't loaded yet.
local asked = {}
_G.C_Item = _G.C_Item or {}
local oldItemName, oldRequest = _G.C_Item.GetItemNameByID, _G.C_Item.RequestLoadItemDataByID
_G.C_Item.GetItemNameByID = function() return nil end
_G.C_Item.RequestLoadItemDataByID = function(id) asked[#asked + 1] = id end
local book = ns.DemonBooksData.DEMONS.Imp.skills["Blood Pact"][2]
local warlock = { kind = "demon",
    known = { { name = "Firebolt", rank = 1 } },
    learn = { { name = "Blood Pact", rank = 2, book = book.book, cost = book.cost, level = book.level } },
    later = { { name = "Blood Pact", rank = 3, level = 26 } } }
local dKnown = UI.SkillLines(warlock, "known")[1]
suite.check("a demon's known skill is in German", dKnown and dKnown.label == "Feuerblitz",
    dKnown and dKnown.label)
local dLearn = UI.SkillLines(warlock, "learn")[1]
suite.check("a grimoire not loaded yet names the skill in German", dLearn
    and dLearn.label:find("Blutpakt", 1, true) ~= nil and not dLearn.label:find("Grimoire", 1, true),
    dLearn and dLearn.label)
suite.check("and the game is asked to load the grimoire", asked[1] == book.book, tostring(asked[1]))
local dLater = UI.SkillLines(warlock, "later")[1]
suite.check("a demon skill for later is in German", dLater and dLater.label:find("Blutpakt", 1, true) ~= nil,
    dLater and dLater.label)

-- The Skills Grid: a tile's name and its hover.
local tileLines = UI.TileLines({ name = "Bite", have = 1, ranks = { {}, {}, {} } })
suite.check("a grid tile's hover starts with the German name", tileLines and tileLines[1] == "Beißen",
    tileLines and tostring(tileLines[1]))
local boxLines = UI.GridBoxLines({ name = "Bite" }, { rank = 2, state = "known" })
suite.check("a grid box's hover is in German", boxLines and boxLines[1]:find("Beißen", 1, true) ~= nil,
    boxLines and boxLines[1])

-- The My Pets tab: a skill icon's hover under a stall.
local MyPetsUI = ns.MyPetsUI
MyPetsUI:Build()
local stall = MyPetsUI:Card(1)
MyPetsUI:FillCard(stall, { name = "Cat", family = "Cat", level = 20, known = { Bite = 2 } }, 260)
local chipText = stall.chips[1] and stall.chips[1].text
suite.check("a My Pets skill icon's hover is in German", chipText and chipText:find("Beißen", 1, true) ~= nil,
    tostring(chipText))

-- The Next Step line under the pet.
local NextStep = ns.NextStep
local pet = { exists = true, name = "Shadowpaw", level = 23, happiness = 3, foods = { "Meat" }, trainingFree = 23 }
local food = { { name = "Haunch of Meat", itemID = 2287, count = 30, effect = "full", bag = 0, slot = 1 } }
local step = NextStep.Pick({ status = pet, stacks = food,
    plan = { known = {}, learn = { { name = "Bite", rank = 2, cost = 4, from = "hunter" } }, later = {} } })
suite.check("a rank to train on the Next Step line is in German", step and step.text:find("Beißen", 1, true) ~= nil,
    step and step.text)
local beast = { name = "Coyote Packleader", zone = "Westfall", min = 11, max = 12, x = 40, y = 50 }
step = NextStep.Pick({ status = pet, stacks = food, plan = { known = {}, learn = {}, later = {} },
    find = { now = { { name = "Bite", rank = 4, beast = beast } }, later = {}, done = {} } })
suite.check("a rank to find by taming is in German", step and step.text:find("Beißen", 1, true) ~= nil,
    step and step.text)
local imp = { exists = true, name = "Imp", level = 20 }
step = NextStep.Pick({ status = imp, stacks = {}, money = 100000,
    plan = { kind = "demon", known = {}, learn = { { name = "Firebolt", rank = 2, cost = 100 } }, later = {} } })
suite.check("a demon's rank to buy is in German", step and step.text:find("Feuerblitz", 1, true) ~= nil,
    step and step.text)

-- The Compendium's search finds a skill by the name its tags show.
local Compendium = ns.Compendium
local found
for _, entry in ipairs(Compendium:All()) do
    for _, skill in ipairs(Compendium:Skills(entry)) do
        if skill.name == "Bite" then found = entry break end
    end
    if found then break end
end
suite.check("a beast that teaches Bite", found ~= nil)
suite.check("searching the English name still finds it", found and Compendium:Matches(found, "bite"))
suite.check("searching the German name finds it too", found and Compendium:Matches(found, "beißen"))
-- A click on a skill tile searches by the name the player sees.
local realShowSearch = ns.CompendiumUI.ShowSearch
local searched
ns.CompendiumUI.ShowSearch = function(_, text) searched = text end
UI:ShowBeastsFor("Bite")
ns.CompendiumUI.ShowSearch = realShowSearch
suite.check("a skill tile's click searches the German name", searched == "Beißen", tostring(searched))

_G.C_Spell.GetSpellName = oldGetSpellName
_G.C_Item.GetItemNameByID, _G.C_Item.RequestLoadItemDataByID = oldItemName, oldRequest
Taming.shownNames = nil

suite.done()
