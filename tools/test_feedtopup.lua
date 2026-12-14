-- The Pet Strip's "About N hours" for the food in the bags: how long one
-- piece lasts is learned from the player's own feeding.
--
-- A pet that is Unhappy eats a few pieces in a row to be happy again: each
-- lasts 20 s, Feed glows again, and the player presses it. Those pieces
-- are one sitting. Each one was once taken as a whole feed's length, so
-- 47 pieces said "About 24 minutes" where they last many hours.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("feedtopup")

local ns = env.Load()
local Strip = ns.PetStrip
-- Suites share one Lua state: these are put back at the end.
local KEPT_NAMES = { "GetTime", "C_PetInfo", "C_Container", "C_Item", "C_UnitAuras", "GetPetExperience" }
local kept = {}
for _, key in ipairs(KEPT_NAMES) do kept[key] = rawget(_G, key) end
Strip:OnEnable()

local clock = 1000
local happiness = 1
local eatingUntil = nil
_G.GetTime = function() return clock end
_G.UnitClass = function() return "Hunter", "HUNTER" end
_G.UnitExists = function(unit) return unit == "pet" end
_G.UnitName = function(unit) return unit == "pet" and "Shadowpaw" or "Me" end
_G.UnitLevel = function(unit) return unit == "pet" and 23 or 25 end
_G.GetPetExperience = function() return 100, 8400 end
_G.C_PetInfo = {
    GetPetHappiness = function() return happiness, 100, 5 end,
    GetPetFoodTypes = function() return { "Meat" } end,
}
_G.C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
    GetContainerItemInfo = function(bag, slot)
        if bag == 0 and slot == 3 then return { itemID = 3173, stackCount = 47 } end
    end,
}
_G.C_Item = {
    GetItemInfo = function() return "Haunch of Meat", nil, 1, 25 end,
    GetItemIconByID = function() return 133970 end,
}
-- The pet's auras, as the game hands them: Feed Pet Effect while it eats.
_G.C_UnitAuras = {
    GetAuraDataByIndex = function(unit, i)
        if unit == "pet" and i == 1 and eatingUntil and clock < eatingUntil then
            return { spellId = ns.Food.FEED_EFFECT, name = "Feed Pet Effect", expirationTime = eatingUntil }
        end
    end,
}

ns.db.petStrip = true
ns.charDB.petFeedGap = nil
ns.Food:Update()
local frame = Strip.frame
frame.GetLeft = function() return 100 end
frame.GetBottom = function() return 500 end

-- One sitting: four pieces, each pressed 10 s after the last one ends.
local function Sitting(pieces)
    for _ = 1, pieces do
        eatingUntil = clock + 20
        ns.Food:EatingChanged()
        clock = clock + 20
        ns.Food:EatingChanged()
        happiness = math.min(3, happiness + 1)
        Strip:Refresh()
        clock = clock + 10
    end
end

Sitting(4)
suite.check("pieces 30 s apart teach nothing", Strip:FeedLasts() == nil
    and ns.charDB.petFeedGap == nil, tostring(Strip:FeedLasts()))
Strip:Refresh()
suite.check("so the strip says nothing yet", not frame.lasts:IsShown() or frame.lasts:GetText() == "",
    frame.lasts:GetText())

-- The pet is hungry again an hour after the sitting began; three more
-- sittings, each an hour apart and four pieces long: 15 minutes a piece.
local function Hungry(began)
    clock = began + 60 * 60
    happiness = 1
end
local began = clock - 4 * 30
for _ = 1, 3 do
    Hungry(began)
    began = clock
    Sitting(4)
end
local lasts = Strip:FeedLasts()
suite.check("a sitting's hour is shared by its four pieces", lasts and math.abs(lasts - 15 * 60) < 1,
    tostring(lasts))
Strip:Refresh()
-- 47 pieces of 15 minutes is about 12 hours.
suite.check("47 pieces last about 12 hours", frame.lasts:IsShown() and frame.lasts:GetText() == "About 12 hours",
    frame.lasts:GetText())

-- A piece eaten alone, an hour after the last sitting began, is a sitting too.
Hungry(began)
began = clock
Sitting(1)
lasts = Strip:FeedLasts()
suite.check("the next sitting counts the four pieces before it", lasts and math.abs(lasts - 15 * 60) < 1,
    tostring(lasts))

-- An average kept before sittings were told apart was learned from top
-- ups: it is not shown, and the next sitting starts it over.
ns.charDB.petFeedGap = { avg = 30, n = 40 }
suite.check("an old average is not shown", Strip:FeedLasts() == nil)
Hungry(began)
Sitting(1)
local saved = ns.charDB.petFeedGap
suite.check("the next sitting starts it over", saved.by == "sitting" and saved.n == 1
    and math.abs(saved.avg - 60 * 60) < 1, ("%s %s %s"):format(tostring(saved.avg), tostring(saved.n), tostring(saved.by)))

for _, key in ipairs(KEPT_NAMES) do _G[key] = kept[key] end

suite.done()
