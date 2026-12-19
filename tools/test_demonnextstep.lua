-- The Pet tab's Next Step line is about the demon that is out, even when
-- a warlock has picked another demon's chip on the Skills card. It said
-- "<the Imp> has everything for level 16" for the Voidwalker's books
-- while the Imp still had books to buy.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("demonnextstep")

local ns = env.Load()
_G.UnitClass = function() return "Warlock", "WARLOCK" end
_G.UnitExists = function(unit) return unit == "pet" end
_G.UnitName = function(unit) return unit == "pet" and "Zigkol" or "Me" end
_G.UnitLevel = function() return 16 end
_G.UnitCreatureFamily = function(unit) if unit == "pet" then return "Imp", 23 end end
_G.GetMoney = function() return 1000000 end
-- The Voidwalker was seen before and has all its books for level 16.
ns.charDB.demonSkills = { Voidwalker = { Sacrifice = 1 } }

local status = ns.PetStatus:Read()
local impPlan = ns.DemonSkills:Current(nil)
suite.check("the Imp has books to buy", #impPlan.learn > 0, #impPlan.learn)

local UI = ns.UI
UI.demonPick = "Voidwalker"
local plan = UI:SkillPlan()
suite.check("the Skills card shows the picked demon", plan.demon == "Voidwalker", plan.demon)
local step = UI:NextStepFor(status, UI:StepPlan(plan), nil)
suite.check("Next Step is not 'done' for the Imp", step ~= nil and step.kind ~= "done",
    step and (step.kind .. " " .. tostring(step.text)))

UI.demonPick = nil
plan = UI:SkillPlan()
suite.check("with no pick the step plan is the card's plan", UI:StepPlan(plan) == plan)

_G.UnitClass, _G.UnitExists, _G.UnitName, _G.UnitLevel, _G.UnitCreatureFamily, _G.GetMoney = nil, nil, nil, nil, nil, nil
suite.done()
