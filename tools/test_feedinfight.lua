-- The Pet tab's two Feed buttons are secure, and the game lets nothing
-- size, place or point a secure button in a fight. A window opened for the
-- first time in a fight used to build them there: the game refused each
-- call, and the buttons were left with no size until a reload. Now they are
-- made once the fight is over.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("feedinfight")

local ns = env.Load()
env.GuardSecure()

local fighting = false
_G.InCombatLockdown = function() return fighting end
--- A hunter with a hungry pet and food for it. env.Load clears the client,
--- so each load sets it again.
local function Client()
    _G.UnitClass = function() return "Hunter", "HUNTER" end
    _G.UnitExists = function(unit) return unit == "pet" end
    _G.UnitName = function(unit) return unit == "pet" and "Shadowpaw" or "Me" end
    _G.UnitLevel = function() return 23 end
    _G.C_PetInfo = {
        GetPetHappiness = function() return 2, 100, 5 end,
        GetPetFoodTypes = function() return { "Meat" } end,
        GetPetTrainingPoints = function() return 0, 0 end,
    }
    local bags = { [0] = { [3] = { itemID = 3173, stackCount = 47 } } }
    _G.C_Container = {
        GetContainerNumSlots = function(bag) return bags[bag] and 16 or 0 end,
        GetContainerItemInfo = function(bag, slot) return bags[bag] and bags[bag][slot] end,
    }
    _G.C_Item = {
        GetItemInfo = function() return "Haunch of Meat", nil, 1, 25 end,
        GetItemIconByID = function() return 133970 end,
    }
end
Client()
ns.Food:Update()

local function Fire(event, ...)
    ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event, ...)
end
local function Blocked() return table.concat(env.blocked, ", ") end

-- The fight starts, then the window is opened for the first time.
local UI = ns.UI
Fire("PLAYER_REGEN_DISABLED")
fighting = true
local ok, err = pcall(UI.Show, UI)
suite.check("the window opens in a fight", ok and UI.frame and UI.frame:IsShown(), tostring(err))
suite.check("and touches no secure button", #env.blocked == 0, Blocked())
suite.check("the line still says the pet is hungry", UI.nextText:GetText() == "Shadowpaw is hungry.",
    UI.nextText:GetText())

-- The tab keeps drawing in the fight.
ok, err = pcall(function()
    UI:Refresh()
    ns.PetStatus:Update()
    Fire("UNIT_HAPPINESS", "pet")
    UI:ShowEatingLeft(12)
end)
suite.check("it draws again in the fight", ok, tostring(err))
suite.check("still touching no secure button", #env.blocked == 0, Blocked())
suite.check("/bpet food can still say where the button is", type(UI:FeedButtonState()) == "string")

-- The fight ends with the window open: both buttons are there, whole.
fighting = false
Fire("PLAYER_REGEN_ENABLED")
local feed, nextFeed = UI.feedButton, UI.nextFeedButton
suite.check("after the fight the food line's Feed button is made", feed ~= nil)
suite.check("and the Next Step line's", nextFeed ~= nil)
suite.check("both at their size", feed and nextFeed and rawget(feed, "_width") == 90 and rawget(feed, "_height") == 22
    and rawget(nextFeed, "_width") == 90 and rawget(nextFeed, "_height") == 22)
suite.check("both shown, on the layer above the window", feed:IsShown() and nextFeed:IsShown()
    and feed:GetFrameStrata() == "FULLSCREEN_DIALOG" and nextFeed:GetFrameStrata() == "FULLSCREEN_DIALOG")
suite.check("both feed the food", (feed:GetAttribute("macrotext") or ""):find("/use 0 3", 1, true) ~= nil
    and (nextFeed:GetAttribute("macrotext") or ""):find("/use 0 3", 1, true) ~= nil)
suite.check("nothing was refused on the way", #env.blocked == 0, Blocked())

-- The next fight: put away just before it, left alone during it.
Fire("PLAYER_REGEN_DISABLED")
suite.check("a fight starting puts both away", not feed:IsShown() and not nextFeed:IsShown())
fighting = true
ok, err = pcall(function()
    UI:Refresh()
    UI:Hide()
    UI:Show()
end)
suite.check("closed and opened in the fight", ok, tostring(err))
suite.check("with no secure button touched", #env.blocked == 0, Blocked())
fighting = false
Fire("PLAYER_REGEN_ENABLED")
UI:Refresh()
suite.check("and Feed is back after it", feed:IsShown() and nextFeed:IsShown())
suite.check("the same two buttons, not new ones", UI.feedButton == feed and UI.nextFeedButton == nextFeed)

-- Closed during a fight before the buttons were ever made: nothing is made
-- for a window that is not up.
do
    local ns2 = env.Load()
    env.GuardSecure()
    Client()
    ns2.Food:Update()
    fighting = true
    ns2.UI:Show()
    ns2.UI:Hide()
    fighting = false
    ns2.eventFrame:GetScript("OnEvent")(ns2.eventFrame, "PLAYER_REGEN_ENABLED")
    suite.check("closed in the fight, nothing is made after it", ns2.UI.feedButton == nil and #env.blocked == 0,
        Blocked())
    ns2.UI:Show()
    suite.check("opened again out of a fight, Feed is there", ns2.UI.feedButton ~= nil and ns2.UI.feedButton:IsShown()
        and ns2.UI.nextFeedButton:IsShown())
    ns2.UI:Hide()
end

_G.InCombatLockdown = nil
suite.done()
