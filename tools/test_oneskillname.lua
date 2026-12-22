-- One name for one skill. Classic's taming list (Data/BeastSkills.lua) and
-- the client's training list (Data/PetTraining.lua) must name a spell the
-- same way, or the skill shows twice on a beast and Skills to Find never
-- finds a beast for it ("Screech" in the one was "Demoralizing Screech" in
-- the other). Names saved before the two agreed stay readable.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("oneskillname")

local ns = env.Load()
local Taming, PetSkills, Compendium = ns.Taming, ns.PetSkills, ns.Compendium
local Beasts, Training = ns.BeastSkills, ns.PetTrainingData

-- The two lists agree on every spell both hold.
local differs
for spell, skill in pairs(Beasts.SKILLS) do
    local row = Training.SPELLS[spell]
    if row and (row[1] ~= skill.name or row[2] ~= skill.rank) then
        differs = ("%d: %s %d, %s %d"):format(spell, skill.name, skill.rank, tostring(row[1]), row[2] or 0)
    end
end
suite.check("a spell has one name and rank in both lists", differs == nil, differs)

-- A client that names its spells, as the game does.
local byTeach = {}
for name, skill in pairs(Training.SKILLS) do
    for _, row in pairs(skill) do
        if type(row) == "table" and row.teach then byTeach[row.teach] = name end
    end
end
local savedSpell = rawget(_G, "C_Spell")
_G.C_Spell = {
    GetSpellName = function(id)
        local row = Training.SPELLS[id]
        return row and row[1] or byTeach[id]
    end,
}
Taming.skillNames, Taming.skillNameTries, Taming.shownNames = nil, nil, nil
Compendium:Invalidate()

-- The Compendium names it once on a beast both lists know.
local function Shown(id)
    local out = {}
    for _, skill in ipairs(Compendium:Skills(Compendium:Get(id))) do
        out[#out + 1] = ("%s %d"):format(Taming:ShownName(skill.name), skill.rank)
    end
    return table.concat(out, ", ")
end
suite.check("a Greater Fleshripper teaches Demoralizing Screech 1, said once",
    Shown(154) == "Demoralizing Screech 1", Shown(154))
suite.check("a Salt Flats Vulture teaches rank 2, said once", Shown(4158) == "Demoralizing Screech 2", Shown(4158))

-- Skills to Find, for a carrion bird (family 7) with nothing learned. `rank`
-- picks one line when a lower rank to tame now is listed beside the best.
local function Line(level, rank)
    local found = PetSkills:ToFind({}, level, 7, level, "Tanaris")
    for _, list in ipairs({ found.now, found.later }) do
        for _, line in ipairs(list) do
            if line.name == "Demoralizing Screech" and (not rank or line.rank == rank) then return line end
        end
    end
    return nil
end
local line = Line(10)
suite.check("a level 10 carrion bird is shown a beast for Demoralizing Screech 1",
    line and line.rank == 1 and line.beast ~= nil, line and line.rank)
line = Line(30, 2)
suite.check("at 30, a beast for rank 2", line and line.rank == 2 and line.beast ~= nil, line and line.rank)
line = Line(60)
suite.check("at 60, a beast for rank 4", line and line.rank == 4 and line.beast ~= nil, line and line.rank)

-- Classic's list also gives the skill to a few owls and bats, families the
-- client says can't learn it now. A beast of a family that can comes first.
line = Line(50)
suite.check("at 50, rank 3 is found on a carrion bird, not an owl",
    line and line.rank == 3 and line.beast and line.beast.family == "Carrion Bird",
    line and line.beast and (line.beast.name .. ", " .. tostring(line.beast.family)))
local snapper = Compendium:Get(4343)
local claw = PetSkills:ClosestBeast("Claw", 5, snapper.zone, 60)
suite.check("a crocolisk is not the first pick for Claw, which crocolisks can't learn",
    claw and claw ~= snapper and claw.family ~= "Crocolisk", claw and claw.name)
suite.check("a beast whose family can't learn it still counts when it is the only one",
    Line(60).beast.family ~= nil)

-- What was saved under Classic's name still counts.
suite.check("the old name reads as the new one", Taming:EnglishName("Screech") == "Demoralizing Screech",
    Taming:EnglishName("Screech"))
ns.charDB.beastTraining = { known = { ["Screech#2"] = true }, readAt = 1 }
suite.check("a rank noted under the old name is known",
    Taming:Knows({ name = "Demoralizing Screech", rank = 2 }) == true)
suite.check("and the rank below it", Taming:Knows({ name = "Demoralizing Screech", rank = 1 }) == true)
suite.check("but not the rank above", Taming:Knows({ name = "Demoralizing Screech", rank = 3 }) == false)
ns.charDB.beastTraining = nil

ns.db.tamedBeasts = ns.db.tamedBeasts or {}
local savedTame = ns.db.tamedBeasts[154]
ns.db.tamedBeasts[154] = { name = "Greater Fleshripper", level = 16,
    skills = { { spell = 24423, name = "Screech", rank = 1 } } }
local tamed = Taming:SkillsFor(154)
suite.check("a tame written down under the old name shows the new one",
    #tamed == 1 and tamed[1].name == "Demoralizing Screech" and tamed[1].teach == 24424,
    tamed[1] and tamed[1].name)
Compendium:Invalidate()
suite.check("and the Compendium still says it once", Shown(154) == "Demoralizing Screech 1", Shown(154))
ns.db.tamedBeasts[154] = savedTame

_G.C_Spell = savedSpell
Taming.skillNames, Taming.skillNameTries, Taming.shownNames = nil, nil, nil
Compendium:Invalidate()
suite.done()
