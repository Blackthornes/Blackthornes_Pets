-- Guards from the deep bug pass of 2026-12-21.
--
-- 1. Loyalty gems in any language: the stable gives a loyalty level's
--    number beside its name, so the name is learned there.
-- 2. My Pets never lists a pet that has no stable number and is not out.
-- 3. A greyed-out Settings row does nothing when clicked.
-- 4. An Open button in Settings never closes an open window.
-- 5. The Compendium's filters are chips, not check boxes.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("deeppass")

local ns = env.Load()
local MyPets, UI = ns.MyPets, ns.UI

local keep = {}
for _, name in ipairs({ "UnitGUID", "UnitClass", "UnitExists", "UnitName", "UnitLevel", "UnitCreatureFamily",
    "C_StableInfo" }) do
    keep[name] = _G[name]
end
local realKnown = ns.PetSkills.Known

local GUID = "Player-1-0000ABCD"
local class = "HUNTER"
_G.UnitGUID = function(unit) return unit == "player" and GUID or nil end
_G.UnitClass = function() return class, class end

--------------------------------------------------------------------------------
-- 1. Loyalty gems
--------------------------------------------------------------------------------

suite.check("an English name is known from the start", UI.LoyaltyLevel("Faithful") == 5)
suite.check("a name in another language is not, before the stable", UI.LoyaltyLevel("Fidèle") == nil)

local atStable = true
local activeList = {
    { name = "Griffe", familyName = "Cat", level = 26, loyaltyLevel = 5, loyaltyName = "Fidèle", petNumber = 11,
      slotID = 1 },
}
local stabledList = {
    { name = "Pince", familyName = "Scorpid", level = 12, loyaltyLevel = 3, loyaltyName = "Soumis", petNumber = 12,
      slotID = 2 },
    -- A level the game should never give teaches nothing.
    { name = "Dard", familyName = "Wasp", level = 12, loyaltyLevel = 9, loyaltyName = "Étrange", petNumber = 13,
      slotID = 3 },
}
_G.C_StableInfo = {
    IsAtStableMaster = function() return atStable end,
    GetActivePetList = function() return activeList end,
    GetStabledPetList = function() return stabledList end,
    GetNumStableSlots = function() return 2 end,
    GetStablePetFoodTypes = function() return { "Meat" } end,
}
MyPets:ReadStable()
suite.check("the stable teaches the pet out's loyalty name", UI.LoyaltyLevel("Fidèle") == 5,
    tostring(UI.LoyaltyLevel("Fidèle")))
suite.check("and a stabled pet's", UI.LoyaltyLevel("Soumis") == 3)
suite.check("a level out of range teaches nothing", UI.LoyaltyLevel("Étrange") == nil)
suite.check("a name never seen still has no gems", UI.LoyaltyLevel("Meilleur ami") == nil)
suite.check("the built-in names stay", UI.LoyaltyLevel("Rebellious") == 1 and UI.LoyaltyLevel("treu") == 5)
suite.check("the pet keeps its level's number", ns.db.myPets[GUID].pets.n11.loyaltyLevel == 5)

-- A name the game moved to another level is learned again.
activeList[1].loyaltyLevel, activeList[1].loyaltyName = 6, "Fidèle"
MyPets:ReadStable()
suite.check("the newest stable read wins", UI.LoyaltyLevel("Fidèle") == 6)

--------------------------------------------------------------------------------
-- 2. My Pets: a pet with no stable number that is not out
--------------------------------------------------------------------------------

local function Names()
    local names = {}
    for _, pet in ipairs(MyPets:List()) do
        names[#names + 1] = pet.name .. (pet.active and " (out)" or "")
    end
    return table.concat(names, ", ")
end

-- Away from the stable the lists answer nothing.
atStable = false
activeList, stabledList = nil, nil

local out = { name = "Biggun", family = "Bear", id = 4 }
_G.UnitExists = function() return out ~= nil end
_G.UnitName = function() return out and out.name end
_G.UnitLevel = function() return 32 end
_G.UnitCreatureFamily = function() return out and out.family, out and out.id end
ns.PetSkills.Known = function() return { Bite = 3 } end

-- The shape an older version left in a save: two pets long gone, with no
-- stable number, beside the two the hunter has.
ns.db.myPets = { [GUID] = { pets = {
    n2611993 = { name = "Biggun", family = "Bear", level = 32, slot = 1, active = true },
    n1570543 = { name = "Scorpid", family = "Scorpid", level = 12, slot = 2, active = false },
    ["p:Cat:Cat"] = { name = "Cat", family = "Cat", level = 28, active = false, known = { Bite = 3 } },
    ["p:Bigun:Bear"] = { name = "Bigun", family = "Bear", level = 31, active = false, known = { Bite = 3 } },
} } }
MyPets:ReadOut()
suite.check("pets long gone leave the tab", Names() == "Biggun (out), Scorpid", Names())
local pets = ns.db.myPets[GUID].pets
suite.check("hidden, not deleted", pets["p:Cat:Cat"] ~= nil and pets["p:Cat:Cat"].gone == true
    and pets["p:Bigun:Bear"] ~= nil and pets["p:Bigun:Bear"].gone == true)
suite.check("a stabled pet with a number stays", pets.n1570543.gone == nil)

-- A stabled pet whose number the stable would not give has a `p:` key
-- and its stable slot: it stays.
pets["p:Shell:Turtle"] = { name = "Shell", family = "Turtle", level = 20, slot = 3, active = false }
MyPets:ReadOut()
suite.check("a stabled pet with no number but a slot stays", pets["p:Shell:Turtle"].gone == nil, Names())

-- A loyalty name the stable would not give teaches nothing from an old one.
atStable = true
activeList = { { name = "Biggun", familyName = "Bear", level = 32, loyaltyLevel = 2, petNumber = 2611993, slotID = 1 } }
pets.n2611993.loyalty = "Best Friend"
MyPets:ReadStable()
suite.check("an old name is not kept with a new number", UI.LoyaltyLevel("Best Friend") == 6,
    tostring(UI.LoyaltyLevel("Best Friend")))
suite.check("and no name is learned from it", ns.db.loyaltyNames["best friend"] == nil)
atStable, activeList = false, nil

-- A pet with no number that is the one out stays, out or put away.
ns.db.myPets = { [GUID] = { pets = {} } }
out = { name = "Wolf", family = "Wolf", id = 1 }
MyPets:ReadOut()
suite.check("a new pet out shows", Names() == "Wolf (out)", Names())
local wolf = ns.db.myPets[GUID].pets["p:Wolf:Wolf"]
out = nil
MyPets:ReadOut()
suite.check("put away, it stays on the tab", wolf.gone == nil and #MyPets:List() == 1, Names())
out = { name = "Wolf", family = "Wolf", id = 1 }
MyPets:ReadOut()
suite.check("and called again it is the same pet", Names() == "Wolf (out)" and wolf.gone == nil, Names())

--------------------------------------------------------------------------------
-- 3. Greyed-out Settings rows
--------------------------------------------------------------------------------

-- Neither a hunter nor a warlock: the Pet page shows every row.
class = "MAGE"
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then pcall(module.OnEnable, module) end
end
ns.db.petXPBar, ns.db.shardTracker, ns.db.keepFood = false, false, false
ns.db.shardTrackerClicks = false
local rows = env.SettingsRows(ns, "pets", "pet")

local function ClickRow(label)
    local row = rows[label]
    row:GetScript("OnMouseUp")(row, "LeftButton")
end
local function ClickControl(label)
    local control = rows[label].control
    control:GetScript("OnClick")(control, "LeftButton")
end
-- Every choice of a pick row, clicked in turn.
local function ClickChoices(label)
    local clicked = 0
    for _, choice in ipairs(env.Descendants(rows[label].control)) do
        local ok, click = pcall(choice.GetScript, choice, "OnClick")
        if ok and click then
            clicked = clicked + 1
            click(choice, "LeftButton")
        end
    end
    return clicked
end

suite.check("the rows are there", rows["Words on the Bar:"] and rows["Level-Up Cheer:"] and rows["Width:"]
    and rows["Click to Make Stones:"] and rows["Food to Keep:"])

local words, cheer = ns.PetXPBar:ShowsWords(), ns.PetXPBar:Cheers()
ClickRow("Words on the Bar:")
suite.check("Pet XP Bar off: a click on the Words on the Bar row does nothing", ns.PetXPBar:ShowsWords() == words)
ClickControl("Words on the Bar:")
suite.check("nor one on its switch", ns.PetXPBar:ShowsWords() == words)
ClickRow("Level-Up Cheer:")
suite.check("nor on the Level-Up Cheer row", ns.PetXPBar:Cheers() == cheer)
ClickControl("Level-Up Cheer:")
suite.check("nor on its switch", ns.PetXPBar:Cheers() == cheer)
local width, height = ns.PetXPBar:Width(), ns.PetXPBar:Height()
for _, label in ipairs({ "Width:", "Height:" }) do
    local stepper = rows[label].control
    stepper.plus:GetScript("OnClick")(stepper.plus)
    stepper.minus:GetScript("OnClick")(stepper.minus)
    stepper.minus:GetScript("OnClick")(stepper.minus)
end
suite.check("nor Width and Height", ns.PetXPBar:Width() == width and ns.PetXPBar:Height() == height)

-- A pick bar's choices are buttons of their own.
local size = ns.ShardTracker:Size()
local picked = 0
for _, choice in ipairs(env.Descendants(rows["Size:"].control)) do
    local ok, click = pcall(choice.GetScript, choice, "OnClick")
    if ok and click then
        picked = picked + 1
        click(choice, "LeftButton")
    end
end
suite.check("Shard Tracker off: Size's choices do nothing", picked >= 3 and ns.ShardTracker:Size() == size,
    picked .. " " .. tostring(ns.ShardTracker:Size()))

ClickRow("Click to Make Stones:")
suite.check("Shard Tracker off: a click on the Click to Make Stones row does nothing",
    ns.db.shardTrackerClicks == false)
ClickControl("Click to Make Stones:")
suite.check("nor one on its switch", ns.db.shardTrackerClicks == false)

-- Food to Keep off: its count waits too.
local count
for _, frame in ipairs(env.Descendants(rows["Food to Keep:"])) do
    if rawget(frame, "minus") and rawget(frame, "plus") then count = frame end
end
suite.check("Food to Keep has its count", count ~= nil)
local kept = ns.db.keepFoodCount
count.plus:GetScript("OnClick")(count.plus)
count.minus:GetScript("OnClick")(count.minus)
count.minus:GetScript("OnClick")(count.minus)
suite.check("Food to Keep off: the count does nothing", ns.db.keepFoodCount == kept, tostring(ns.db.keepFoodCount))

-- Turned on, they all work again.
ClickRow("Pet XP Bar:")
suite.check("Pet XP Bar turns on from its row", ns.db.petXPBar == true)
ClickRow("Words on the Bar:")
suite.check("and now Words on the Bar flips", ns.PetXPBar:ShowsWords() ~= words)
local stepper = rows["Width:"].control
stepper.plus:GetScript("OnClick")(stepper.plus)
stepper.minus:GetScript("OnClick")(stepper.minus)
stepper.minus:GetScript("OnClick")(stepper.minus)
suite.check("and Width steps", ns.PetXPBar:Width() ~= width, tostring(ns.PetXPBar:Width()))
ClickRow("Shard Tracker:")
ClickChoices("Size:")
suite.check("Shard Tracker on: Size's choices pick", ns.ShardTracker:Size() == 125, tostring(ns.ShardTracker:Size()))
ClickRow("Click to Make Stones:")
suite.check("Shard Tracker on: Click to Make Stones flips", ns.db.shardTrackerClicks == true)
ns.Food:SetKeep(true)
ns.OneSettings:Refresh()
count.plus:GetScript("OnClick")(count.plus)
count.minus:GetScript("OnClick")(count.minus)
count.minus:GetScript("OnClick")(count.minus)
suite.check("Food to Keep on: the count steps", ns.db.keepFoodCount ~= kept, tostring(ns.db.keepFoodCount))

-- The Feed Warning's choices say it all: no hover.
suite.check("Feed Warning has no hover", rawget(rows["Feed Warning:"], "hover") == nil)

--------------------------------------------------------------------------------
-- 4. Open never closes
--------------------------------------------------------------------------------

local panels = env.SettingsRows(ns, "pets", "panels")
local function Open(label)
    local button = panels[label].control
    button:GetScript("OnClick")(button, "LeftButton")
end
UI:Show()
suite.check("the Pets window is open", UI.frame:IsShown())
Open("Pets:")
suite.check("Open leaves an open Pets window open", UI.frame:IsShown())
ns.CompendiumUI:Show()
Open("Pet Compendium:")
suite.check("and an open Compendium", ns.CompendiumUI.frame:IsShown())
ns.CompendiumUI:Hide()
Open("Pet Compendium:")
suite.check("and opens a closed one", ns.CompendiumUI.frame:IsShown())

--------------------------------------------------------------------------------
-- 5. The Compendium's filters
--------------------------------------------------------------------------------

local ticks = ns.CompendiumUI.ticks
local chips = 0
for _, key in ipairs({ "tameNow", "raresOnly", "newSkills", "foreverOnly" }) do
    if ticks[key] and rawget(ticks[key], "isSwitch") then chips = chips + 1 end
end
suite.check("all four filters are chips", chips == 4, chips)
ns.db.compendium.raresOnly = false
ns.CompendiumUI:Refresh()
ticks.raresOnly:GetScript("OnClick")(ticks.raresOnly)
suite.check("a chip saves its filter", ns.db.compendium.raresOnly == true)
ticks.raresOnly:GetScript("OnClick")(ticks.raresOnly)

local allFamilies
for _, option in ipairs(ns.CompendiumUI:FamilyOptions()) do
    if option.value == false then allFamilies = option.text end
end
suite.check("the family choice reads All Families", allFamilies == "All Families", tostring(allFamilies))

-- Put back what later suites read.
for name, value in pairs(keep) do _G[name] = value end
ns.PetSkills.Known = realKnown

suite.done()
