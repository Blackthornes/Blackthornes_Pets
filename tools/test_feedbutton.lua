-- The small Feed button above the quest tracker: shown only while the pet
-- needs feeding and there is food it will eat, and never changed in combat.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("feedbutton")

local ns = env.Load()
local FeedButton = ns.FeedButton
local button = FeedButton:Build()

local pet = env.Hunter({ name = "Scorpid", level = 12, diet = { "Meat" },
    bags = { [0] = { [3] = { itemID = 117, stackCount = 30 } } },
    items = { [117] = { "Tough Jerky", 5 } } })
local bags = pet.bags

-- The quest tracker, with its top left corner at 950, 700.
_G.ObjectiveTrackerFrame = env.Stub({ _shown = true })
function ObjectiveTrackerFrame:IsVisible() return self._shown end
function ObjectiveTrackerFrame:GetLeft() return 950 end
function ObjectiveTrackerFrame:GetTop() return 700 end

local function Refresh() ns.Food:Update() end

Refresh()
suite.check("a happy pet gets no button", not button:IsShown())

pet.happiness = 2
Refresh()
suite.check("a content pet does, by default", button:IsShown())
suite.check("it feeds the food", (button:GetAttribute("macrotext") or ""):find("/use 0 3", 1, true),
    button:GetAttribute("macrotext"))
local point, relativeTo, relativePoint, x, y = unpack(button._point)
suite.check("just above the tracker's top left",
    point == "BOTTOMLEFT" and relativeTo == UIParent and relativePoint == "BOTTOMLEFT"
        and x == 950 and y == 704, table.concat({ tostring(point), tostring(relativePoint), tostring(x), tostring(y) }, " "))

-- The gold plaque's words: the pet by name, then the food and how many.
local first, second = button.first:GetText(), button.second:GetText()
suite.check("the plaque names the pet", first == "Feed Scorpid", first)
suite.check("and the food with how many are carried",
    type(second) == "string" and second:find("Tough Jerky", 1, true) and second:find("x30", 1, true), second)

ns.db.feedWarnOnlyUnhappy = true
Refresh()
suite.check("only when unhappy follows the warning's setting", not button:IsShown())
pet.happiness = 1
Refresh()
suite.check("and an unhappy pet gets it", button:IsShown())
ns.db.feedWarnOnlyUnhappy = false

bags[0] = {}
Refresh()
suite.check("no food, no button", not button:IsShown())
bags[0] = { [3] = { itemID = 117, stackCount = 30 } }

ObjectiveTrackerFrame._shown = false
Refresh()
suite.check("with no tracker it still shows, at the top right",
    button:IsShown() and button._point[1] == "TOPRIGHT", button._point[1])
ObjectiveTrackerFrame._shown = true

-- Combat: left alone, but put away as combat starts.
_G.InCombatLockdown = function() return true end
pet.happiness = 3
Refresh()
suite.check("in combat nothing is changed", button:IsShown())
_G.InCombatLockdown = nil
pet.happiness = 1
FeedButton:Update(nil, nil, true)
suite.check("combat starting puts it away", not button:IsShown())
Refresh()
suite.check("and it comes back after", button:IsShown())

ns.db.quickFeed = false
Refresh()
suite.check("the setting turns it off", not button:IsShown())
ns.db.quickFeed = true

-- The settings page has the switch.
local box = env.SettingsControl(ns, "pets", "pet", "Feed Button:")
suite.check("the settings page shows it on", box:GetChecked())
box:GetScript("OnClick")(box)
suite.check("and unticking turns it off", ns.db.quickFeed == false and not button:IsShown())

-- Dragged: the spot is kept for this character and used from then on.
ns.db.quickFeed = true
Refresh()
button._left, button._bottom = 300, 400
function button:GetBottom() return self._bottom end
button:GetScript("OnDragStop")(button)
local spot = ns.charDB.feedButtonSpot
suite.check("a drag keeps the spot for this character",
    type(spot) == "table" and spot[1] == 300 and spot[2] == 400, spot and table.concat(spot, ","))
Refresh()
point, relativeTo, relativePoint, x, y = unpack(button._point)
suite.check("and it stays there",
    point == "BOTTOMLEFT" and relativePoint == "BOTTOMLEFT" and x == 300 and y == 400,
    table.concat({ tostring(point), tostring(x), tostring(y) }, " "))

-- A right-click puts it back and must not feed: only the left button is a
-- click (the bug pass, 2026-11-28: it used one food).
local clicks = table.concat(button._clicks or {}, " ")
suite.check("only a left click feeds", clicks:find("Left") ~= nil and not clicks:find("Any")
    and not clicks:find("Right"), clicks)

_G.InCombatLockdown = function() return true end
button:GetScript("OnMouseUp")(button, "RightButton")
suite.check("a right-click in combat changes nothing", ns.charDB.feedButtonSpot ~= nil)
_G.InCombatLockdown = nil
button:GetScript("OnMouseUp")(button, "RightButton")
suite.check("a right-click puts it back", ns.charDB.feedButtonSpot == nil)
point, relativeTo, relativePoint, x, y = unpack(button._point)
suite.check("above the tracker again", x == 950 and y == 704,
    table.concat({ tostring(x), tostring(y) }, " "))

-- Window Locations: Set Default puts it back too, one pressed in a fight as
-- the fight ends (it kept its dragged spot, 2026-12-25).
ns.charDB.feedButtonSpot = { 300, 400 }
Refresh()
_G.InCombatLockdown = function() return true end
ns.SettingsUI:ResetAllWindows()
suite.check("Set Default forgets its spot", ns.charDB.feedButtonSpot == nil)
suite.check("but moves no secure button in a fight", button._point[4] == 300, button._point[4])
_G.InCombatLockdown = nil
Refresh()
suite.check("it goes back as the fight ends", button._point[4] == 950 and button._point[5] == 704, button._point[4])
ns.charDB.feedButtonSpot = { 300, 400 }
Refresh()
ns.SettingsUI:ResetAllWindows()
suite.check("and at once out of one", button._point[4] == 950 and button._point[5] == 704, button._point[4])

-- On Pet Frame.
do
    local petFrame = { shown = true }
    function petFrame:IsVisible() return self.shown end
    function petFrame:GetEffectiveScale() return 1 end
    function petFrame:GetRect() return 40, 600, 120, 50 end
    _G.PetFrame = petFrame

    suite.check("Free unless picked", not ns.FeedButton:OnPetFrame())
    ns.FeedButton:SetPlace(true)
    point, relativeTo, relativePoint, x, y = unpack(button._point)
    suite.check("On Pet Frame is kept for this character", ns.charDB.feedButtonPlace == "frame")
    suite.check("it sits just right of the pet frame", point == "BOTTOMLEFT" and x > 160 and x < 170 and y == 600,
        table.concat({ tostring(x), tostring(y) }, " "))
    local moved = false
    button.StartMoving = function() moved = true end
    button:GetScript("OnDragStart")(button)
    suite.check("and can't be dragged off it", not moved)
    -- A drag or right-click there keeps the spot Free remembers (2026-12-25).
    ns.charDB.feedButtonSpot = { 300, 400 }
    button._left, button._bottom = 77, 88
    button:GetScript("OnDragStop")(button)
    local free = ns.charDB.feedButtonSpot
    suite.check("a drag tried on the pet frame keeps the Free spot", free[1] == 300 and free[2] == 400, free[1])
    button:GetScript("OnMouseUp")(button, "RightButton")
    suite.check("and so does a right-click there", ns.charDB.feedButtonSpot == free)
    local tip = env.Tooltip()
    local realTip = rawget(_G, "GameTooltip")
    _G.GameTooltip = tip
    button:GetScript("OnEnter")(button)
    local said = table.concat(tip._lines, "\n")
    suite.check("the hover names the food", said:find("Tough Jerky", 1, true) ~= nil, said)
    suite.check("and offers no drag there", not said:find("Drag", 1, true), said)
    ns.FeedButton:SetPlace(false)
    tip._lines = {}
    button:GetScript("OnEnter")(button)
    suite.check("Free still does", table.concat(tip._lines, "\n"):find("Drag to move it", 1, true) ~= nil)
    _G.GameTooltip = realTip
    ns.FeedButton:SetPlace(true)
    ns.charDB.feedButtonSpot = nil
    petFrame.shown = false
    Refresh()
    point, relativeTo, relativePoint, x, y = unpack(button._point)
    suite.check("with no pet frame it goes where Free puts it", x == 950 and y == 704,
        table.concat({ tostring(x), tostring(y) }, " "))
    petFrame.shown = true
    ns.FeedButton:SetPlace(false)
    point, relativeTo, relativePoint, x, y = unpack(button._point)
    suite.check("Free puts it back", ns.charDB.feedButtonPlace == nil and x == 950 and y == 704)
    _G.PetFrame = nil
end

_G.C_Container, _G.C_Item, _G.C_PetInfo, _G.ObjectiveTrackerFrame = nil, nil, nil, nil
_G.UnitExists, _G.UnitName, _G.UnitLevel = nil, nil, nil

suite.done()
