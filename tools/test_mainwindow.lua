-- The pets window: it opens and closes, knows whose pets it is for, remembers
-- where it was put, and shows the pet that is out.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("mainwindow")

local ns = env.Load()
local UI = ns.UI

_G.UnitClass = function() return "Hunter", "HUNTER" end
UI:Show()
suite.check("it opens", UI.frame:IsShown())
suite.check("the header says hunter", UI.subtitle:GetText() == "Hunter", UI.subtitle:GetText())
suite.check("with no pet out it says so",
    UI.emptyLabel:GetText() == "No pet out." and UI.emptyLabel:IsShown())
suite.check("and shows no pet card", not UI.body:IsShown())
suite.check("a faint paw sits over the words", UI.emptyPaw:IsShown()
    and UI.emptyLabel._point[2] == UI.emptyPaw and UI.emptyLabel._point[3] == "BOTTOM")

_G.UnitClass = function() return "Warlock", "WARLOCK" end
UI:Refresh()
suite.check("a warlock is a warlock", UI.subtitle:GetText() == "Warlock", UI.subtitle:GetText())

_G.UnitClass = function() return "Mage", "MAGE" end
UI:Refresh()
suite.check("another class is told who it is for",
    UI.footer:GetText() == "Pets is for hunters and warlocks.", UI.footer:GetText())

_G.UnitClass = function() error("secret value") end
UI:Refresh()
suite.check("an unreadable class is not an error", UI.subtitle:GetText() == "")

-- The house frame: the name on the plate, the paw in the portrait, and a
-- close gem in place of the old X.
local trim = UI.frame.titan
suite.check("the window wears the house frame", trim ~= nil)
suite.check("its name is on the plate", trim and trim.plate.label:GetText() == "Blackthornes Pets")
suite.check("with the portrait", trim and type(trim.portrait) == "table")
trim.closeButton:GetScript("OnClick")(trim.closeButton)
suite.check("the close gem closes it", not UI.frame:IsShown())

-- /bpet window.
UI:Hide()
ns.HandleSlash("window")
suite.check("/bpet window opens it", UI.frame:IsShown())

-- Its place is remembered.
UI.frame._point = { "TOPLEFT", nil, "TOPLEFT", 120, -80 }
UI:SavePosition()
suite.check("where it was dragged is saved", ns.db.point == "TOPLEFT" and ns.db.x == 120)

-- A hunter with an unhappy boar out, as the fourth probe found one.
_G.UnitClass = function() return "Hunter", "HUNTER" end
_G.UnitExists = function() return true end
_G.UnitName = function() return "Boar" end
_G.UnitCreatureFamily = function() return "Boar", 5 end
_G.UnitLevel = function(unit) return unit == "pet" and 8 or 10 end
_G.GetPetExperience = function() return 92, 1350 end
_G.C_PetInfo = {
    GetPetHappiness = function() return 1, 75, -10 end,
    GetPetLoyalty = function() return "Rebellious" end,
    GetPetFoodTypes = function() return { "Meat", "Fish", "Cheese", "Bread", "Fungus", "Fruit" } end,
    GetPetTrainingPoints = function() return 0, 5 end,
}
UI:Refresh()
local rows = UI.rows
suite.check("the empty line goes", not UI.emptyLabel:IsShown())
suite.check("and the paw with it", not UI.emptyPaw:IsShown())
suite.check("the stall names the pet", UI.nameLabel:GetText() == "Boar", UI.nameLabel:GetText())
suite.check("and its level under the name, the family being its name",
    rows.pet.value:GetText() == "Level 8", rows.pet.value:GetText())
suite.check("the stall is the left part of the tab, the whole height",
    UI.stall._width == 300 and UI.stall._point[1] == "BOTTOMLEFT" and UI.stall._point[2] == UI.body,
    UI.stall._width)
suite.check("the words sit on its floor", UI.info._point[1] == "BOTTOMRIGHT" or UI.info._point[1] == "BOTTOMLEFT")
suite.check("mood says unhappy and the damage, with no box",
    rows.happiness.value:GetText():find("Unhappy", 1, true)
        and rows.happiness.value:GetText():find("75% damage", 1, true)
        and not rows.happiness.value:GetText():find("(", 1, true), rows.happiness.value:GetText())
suite.check("loyalty says it is falling",
    rows.loyalty.value:GetText():find("Rebellious, ", 1, true)
        and rows.loyalty.value:GetText():find("falling", 1, true), rows.loyalty.value:GetText())
suite.check("rebellious is the first of six", UI.LoyaltyLevel("Rebellious") == 1
    and UI.LoyaltyLevel("Best Friend") == 6 and UI.LoyaltyLevel("Wobbly") == nil)
suite.check("experience has the percent",
    rows.experience.value:GetText() == "92 / 1350 (6%)", rows.experience.value:GetText())
local bar = UI.meters.experience.bar
suite.check("and its bar is that far along", math.abs(bar:Fraction() - 92 / 1350) < 1e-9, bar:Fraction())
suite.check("the bar is as wide as the stall's words", bar._width == 300 - 44, bar._width)
suite.check("training points below zero are over",
    rows.training.value:GetText() == "5 training points over", rows.training.value:GetText())
suite.check("with the whole count under the mouse",
    UI.trainingChip.detail:find("free (0 total, 5 spent)", 1, true), UI.trainingChip.detail)
suite.check("what the pet eats is under the food's hover", UI.foodDiet == "Meat, Fish, Cheese, Bread, Fungus, Fruit",
    UI.foodDiet)
suite.check("a hunter's pet has the food line", UI.foodCard:IsShown() and UI.foodCard._point[2] == UI.side)
suite.check("how it fights comes under it", UI.fightCard._point[5] < UI.foodCard._point[5], UI.fightCard._point[5])
-- The name, level line and mood stack upward from the bottom.
suite.check("the level line is over the mood", rows.pet.value._point[5] > rows.happiness._point[5],
    rows.pet.value._point[5])
suite.check("and the name over the level line", UI.nameLabel._point[5] > rows.pet.value._point[5])
-- Long loyalty words go under the mood rather than run into it.
local wasLoyal = ns.PetStatus.LoyaltyText
ns.PetStatus.LoyaltyText = function() return ("Very loyal indeed "):rep(4) end
UI:Refresh()
suite.check("long loyalty words take their own line", UI.loyaltyBeside == false
    and rows.loyalty._point[5] < rows.happiness._point[5], rows.loyalty._point[5])
ns.PetStatus.LoyaltyText = wasLoyal
UI:Refresh()

-- How it fights: one small line of the rest, which wraps.
_G.UnitHealthMax = function() return 300 end
_G.UnitAttackSpeed = function() return 2 end
_G.UnitArmor = function() return 0, 450 end
UI:Refresh()
local stats = rows.stats.value:GetText()
suite.check("health, speed and armor on one line", stats:find("Health", 1, true) and stats:find("300", 1, true)
    and stats:find("Attack Speed:", 1, true) and stats:find("Armor", 1, true), stats)
suite.check("the fight lines are Label: Value", stats:find("Health:", 1, true) ~= nil
    and UI.dpsCaption:GetText() == "Damage a Second:" and UI.hitCaption:GetText() == "Hit:", stats)
suite.check("the find line names the skills after its label",
    UI.FindLineText({ now = { { name = "Dash" }, { name = "Prowl" }, { name = "Dash" } } }):find("Skills to Find:|r Dash, Prowl$") ~= nil,
    UI.FindLineText({ now = { { name = "Dash" }, { name = "Prowl" } } }))
local before = UI.fightCard._height
rows.stats.value.GetStringHeight = function() return 30 end
UI:Refresh()
suite.check("a wrapped line makes it taller", UI.fightCard._height == before - 14 + 30, UI.fightCard._height)
rows.stats.value.GetStringHeight = nil
_G.UnitHealthMax, _G.UnitAttackSpeed, _G.UnitArmor = nil, nil, nil

-- A warlock's demon has none of the hunter rows: they hide and close up.
_G.UnitClass = function() return "Warlock", "WARLOCK" end
_G.UnitName = function() return "Grel'zok" end
_G.UnitCreatureFamily = function() return "Imp" end
_G.GetPetExperience = function() return 0, 0 end
-- Forever answers 0, 0 for a demon's training points (the probe, 2026-09-30).
_G.C_PetInfo = { GetPetHappiness = function() return nil end,
    GetPetTrainingPoints = function() return 0, 0 end }
UI:Refresh()
suite.check("a demon is named", UI.nameLabel:GetText() == "Grel'zok", UI.nameLabel:GetText())
suite.check("with its level and family under",
    rows.pet.value:GetText() == "Level 8 Imp", rows.pet.value:GetText())
suite.check("a demon stands in the stall too", UI.body:IsShown() and UI.nameLabel:GetText() ~= "")
suite.check("a demon has no food line", not UI.foodCard:IsShown())
suite.check("so how it fights moves up", UI.fightCard._point[5] == -(UI.nextExtra or 0), UI.fightCard._point[5])
suite.check("and has no mood", not rows.happiness.value:IsShown())
suite.check("or loyalty, experience or training",
    not rows.loyalty.value:IsShown() and not rows.experience.value:IsShown()
        and not rows.training.value:IsShown())

-- A secret name is left out rather than breaking the window.
_G.UnitName = function() return newproxy(true) end
local secret = UnitName()
getmetatable(secret).__tostring = function(self) return self end
_G.UnitName = function() return secret end
UI:Refresh()
suite.check("a secret name reads as your pet",
    UI.nameLabel:GetText() == "Your pet" and rows.pet.value:GetText() == "Level 8 Imp",
    UI.nameLabel:GetText())

_G.UnitExists, _G.UnitName, _G.UnitCreatureFamily, _G.UnitLevel = nil, nil, nil, nil
_G.GetPetExperience, _G.C_PetInfo = nil, nil

-- The pet in the stall: the game's model, touched only while the tab shows,
-- drawn again only when the pet or its look changes, and the pet's picture
-- in a round frame when the game gives no model.
_G.UnitClass = function() return "Hunter", "HUNTER" end
_G.UnitExists = function() return true end
_G.UnitName = function() return "Cat" end
_G.UnitCreatureFamily = function() return "Cat", 2 end
_G.UnitLevel = function() return 27 end
local sets, made = 0, 0
local realCreate = _G.CreateFrame
_G.CreateFrame = function(kind, name, parent)
    local frame = realCreate(kind, name, parent)
    if kind == "PlayerModel" then
        made = made + 1
        frame.SetUnit = function(self, unit) sets = sets + 1; self.unit = unit end
        frame.ClearModel = function(self) self.cleared = true end
    end
    return frame
end
UI.model, UI.modelDrawn = nil, nil
UI:Hide()
UI:ModelChanged()
suite.check("no model is made or set while the tab is hidden", made == 0 and sets == 0, sets)
UI:Show()
suite.check("shown, the pet is set on the model", made == 1 and sets == 1 and UI.model.unit == "pet", sets)
suite.check("and the model shows, not the round picture", UI.model:IsShown() and not UI.fallback:IsShown())
UI:Refresh()
UI:Refresh()
suite.check("a redraw of the tab leaves the model alone", sets == 1, sets)
UI:ModelChanged()
suite.check("a new pet or look sets it again", sets == 2, sets)
local onHide = UI.frame:GetScript("OnHide")
UI.frame:Hide()
if onHide then onHide(UI.frame) end
suite.check("hidden, the model is let go", UI.model.cleared == true and not UI.model:IsShown()
    and UI.modelDrawn == nil)
UI:ModelChanged()
suite.check("and not touched again while hidden", sets == 2, sets)
-- A drag turns it; nothing runs on OnUpdate once the button is let go.
UI:Show()
UI:StartTurn()
suite.check("a drag turns the pet", UI.model:GetScript("OnUpdate") ~= nil)
UI:StopTurn()
suite.check("and stops when let go", UI.model:GetScript("OnUpdate") == nil)
-- SetUnit raises (no model for this pet): the picture in its round frame.
UI.model.SetUnit = function() error("no model") end
local pictured
_G.SetPortraitTexture = function(texture, unit) pictured = unit end
UI:ModelChanged()
suite.check("a model that can't be set falls back to the picture",
    UI.fallback:IsShown() and not UI.model:IsShown() and pictured == "pet")
-- A client that can't make a model frame at all: the picture too.
_G.CreateFrame = function(kind, name, parent)
    if kind == "PlayerModel" then error("no such frame") end
    return realCreate(kind, name, parent)
end
UI.model, UI.modelDrawn = nil, nil
UI:Refresh()
suite.check("no model frame, still the picture", UI.model == false and UI.fallback:IsShown())
_G.CreateFrame, _G.SetPortraitTexture = realCreate, nil
_G.UnitExists, _G.UnitName, _G.UnitCreatureFamily, _G.UnitLevel, _G.UnitClass = nil, nil, nil, nil, nil
UI.model, UI.modelDrawn = nil, nil

suite.done()
