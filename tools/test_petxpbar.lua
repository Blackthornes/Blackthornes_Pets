-- The Pet XP bar: off unless ticked, only a hunter's pet, the session's
-- gain and pace, the words, the card, the cheer, width and height, the
-- words moving to the hover on a thin bar, place, and /bpet xpbar.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("petxpbar")

local ns = env.Load()
local Bar, PetXP = ns.PetXPBar, ns.PetXP

local clock = 1000
local class = "HUNTER"
local pet = { exists = true, name = "Ashpaw", level = 18, xp = 539, max = 1350 }
local playerLevel = 20
local saved = {}
for _, k in ipairs({ "GetTime", "UnitClass", "UnitExists", "UnitName", "UnitLevel", "GetPetExperience" }) do
    saved[k] = rawget(_G, k)
end
_G.GetTime = function() return clock end
_G.UnitClass = function() return "Hunter", class end
_G.UnitExists = function(unit) return unit == "pet" and pet.exists end
_G.UnitName = function(unit) return unit == "pet" and pet.name or "Me" end
_G.UnitLevel = function(unit) return unit == "pet" and pet.level or playerLevel end
_G.GetPetExperience = function()
    if class ~= "HUNTER" then return 0, 0 end
    return pet.xp, pet.max
end

suite.check("off unless ticked", ns.db.petXPBar == false and not Bar:IsOn())
suite.check("off, nothing shows", Bar:Refresh() == false)
suite.check("defaults", Bar:Width() == 360 and Bar:Height() == 16 and Bar:ShowsWords() and Bar:Cheers())

-- A demon, or no pet: nothing.
class = "WARLOCK"
suite.check("a demon reads nothing", PetXP:Read() == nil)
class = "HUNTER"
pet.exists = false
suite.check("no pet reads nothing", PetXP:Read() == nil)
pet.exists = true

local read = PetXP:Read()
suite.check("a hunter's pet reads", read and read.name == "Ashpaw" and read.level == 18
    and read.xp == 539 and read.max == 1350 and read.capped == false)

Bar:Set(true)
suite.check("it shows", Bar.frame and Bar.frame:IsShown())
suite.check("the XP on the bar", Bar.frame.bar.text:GetText() == "539 / 1,350 (39%)",
    Bar.frame.bar.text:GetText())
suite.check("level above", Bar.frame.left:GetText() == "Level 18", Bar.frame.left:GetText())
suite.check("no pace yet", Bar.frame.right:GetText() == "")

-- Two kills over five minutes: 298 XP.
clock = clock + 150
pet.xp = 688
Bar:Refresh()
clock = clock + 150
pet.xp = 837
Bar:Refresh()
local s = PetXP:Session(PetXP:Read())
suite.check("the session counts the gains", s.gained == 298, s.gained)
-- 513 to go at 3,576 an hour: 9 min.
suite.check("time to level", Bar.frame.right:GetText() == "Level 19 in about 9 min",
    Bar.frame.right:GetText())
suite.check("62%", Bar.frame.bar.text:GetText() == "837 / 1,350 (62%)", Bar.frame.bar.text:GetText())
suite.check("the white mark where the session started", Bar.frame.bar.mark:IsShown())

-- The card.
local lines = Bar:CardLines(PetXP:Read())
suite.check("card header", lines.header == "Ashpaw, Level 18", lines.header)
suite.check("XP to level", lines.rows[1].left == "XP to Level 19:" and lines.rows[1].right == "513",
    lines.rows[1].right)
suite.check("kills to go", lines.rows[2].left == "Kills Left:" and lines.rows[2].right == "about 4",
    lines.rows[2].right)
suite.check("this session", lines.rows[3].left == "This Session:" and lines.rows[3].right == "+298 XP in 5 min",
    lines.rows[3].right)
suite.check("XP an hour", lines.rows[4].left == "An Hour:" and lines.rows[4].right == "3,576 XP",
    lines.rows[4].right)
suite.check("your level", lines.rows[5].left == "Your Level:" and lines.rows[5].right == "2 levels to go",
    lines.rows[5].right)
local subs = false
for _, row in ipairs(lines.rows) do if row.sub then subs = true end end
suite.check("no grey second lines", not subs)
suite.check("card foot", lines.foot == "Drag it anywhere. Right-click puts it back.")
Bar:ShowCard()
suite.check("the card shows", Bar.card and Bar.card:IsShown())
Bar:HideCard()

-- A level up: the gain carries across it, and the cheer.
clock = clock + 120
pet.level, pet.xp, pet.max = 19, 100, 1500
local cheered
local oldCheer = Bar.Cheer
Bar.Cheer = function(self, r, took) cheered = { r = r, took = took } end
Bar:Refresh()
Bar.Cheer = oldCheer
s = PetXP:Session(PetXP:Read())
suite.check("gain across a level", s.gained == 298 + 513 + 100, s.gained)
suite.check("the cheer fires", cheered and cheered.r.level == 19)
local title, took = Bar:CheerText(PetXP:Read(), nil)
suite.check("cheer title", title == "Ashpaw is level 19", title)
suite.check("no time for a level not started here", took == nil)
title, took = Bar:CheerText(PetXP:Read(), 41 * 60)
suite.check("took", took == "Took 41 min", took)
Bar:Cheer(PetXP:Read(), 60)
suite.check("the cheer shows its words", Bar.cheer and Bar.cheer.title:GetText() == "Ashpaw is level 19")
ns.db.petXPBarCheer = false
Bar.cheer.title:SetText("")
Bar:Cheer(PetXP:Read(), 60)
suite.check("no cheer when unticked", Bar.cheer.title:GetText() == "")
ns.db.petXPBarCheer = nil

-- Same level as you.
pet.level = 20
Bar:Refresh()
suite.check("same level", Bar.frame.left:GetText() == "Level 20",
    Bar.frame.left:GetText())
lines = Bar:CardLines(PetXP:Read())
suite.check("card at your level", lines.rows[#lines.rows].right == "Same level as you")

-- Width and height.
Bar:SetWidth(500)
suite.check("width kept", ns.db.petXPBarWidth == 500 and Bar:Width() == 500)
Bar:SetWidth(9999)
suite.check("width capped", Bar:Width() == 600)
Bar:SetWidth(360)
suite.check("default width saves nothing", ns.db.petXPBarWidth == nil)
Bar:SetHeight(8)
suite.check("thin bar: words to the hover", not Bar.frame.bar.text:IsShown()
    and not Bar.frame.left:IsShown())
Bar:SetHeight(2)
suite.check("height floor", Bar:Height() == 6)
Bar:SetHeight(16)
suite.check("height back", ns.db.petXPBarHeight == nil and Bar.frame.bar.text:IsShown())

-- Show Words off: the name and level go on the bar.
Bar:SetWords(false)
suite.check("words off hides the lines", not Bar.frame.left:IsShown())
suite.check("words off: all on the bar", Bar.frame.bar.text:GetText():find("Ashpaw · Level 20 · ", 1, true) == 1,
    Bar.frame.bar.text:GetText())
Bar:SetWords(true)

-- Words too long for a narrow bar: the bar itself grows, since the words
-- are pinned to its corners, and goes back once they fit again.
Bar:SetWidth(Bar.MIN_WIDTH)
pet.name = "Ashpaw the Very Long Named Wolf of the Northern Hills"
Bar:Refresh()
local barWide = Bar.frame.bar:GetWidth()
suite.check("long words grow the bar", barWide > Bar.MIN_WIDTH, barWide)
suite.check("the frame follows the bar", Bar.frame:GetWidth() == barWide + 8, Bar.frame:GetWidth())
suite.check("the width picked is kept", ns.db.petXPBarWidth == Bar.MIN_WIDTH)
pet.name = "Ashpaw"
Bar:SetWidth(Bar.WIDTH)
Bar:Refresh()
suite.check("short words, back to the width picked", Bar.frame.bar:GetWidth() == Bar.WIDTH
    and Bar.wordsWidth == nil, Bar.frame.bar:GetWidth())

-- No pet: it hides.
pet.exists = false
Bar:Refresh()
suite.check("no pet hides it", not Bar.frame:IsShown())
pet.exists = true
Bar:Refresh()

-- Place.
Bar.frame.GetLeft = function() return 300 end
Bar.frame.GetBottom = function() return 700 end
Bar:SaveSpot()
suite.check("a drop is kept", ns.db.petXPBarX == 300 and ns.db.petXPBarY == 700)
env.chat = {}
Bar:Reset()
suite.check("reset forgets the spot", ns.db.petXPBarX == nil and ns.db.petXPBarY == nil)
suite.check("reset says so", env.ChatText():find("back in its first spot", 1, true) ~= nil)
local point = Bar.frame._point
suite.check("back at the top", point and point[1] == "TOP", point and point[1])

-- On Pet Frame.
do
    local petFrame = { shown = true, rect = { 40, 600, 120, 50 } }
    function petFrame:IsVisible() return self.shown end
    function petFrame:GetEffectiveScale() return 1 end
    function petFrame:GetRect() return self.rect[1], self.rect[2], self.rect[3], self.rect[4] end
    local scaled = rawget(UIParent, "GetEffectiveScale")
    UIParent.GetEffectiveScale = function() return 1 end
    _G.PetFrame = petFrame

    suite.check("Free unless picked", not Bar:OnPetFrame())
    Bar:SetPlace(true)
    point = Bar.frame._point
    suite.check("On Pet Frame is kept", ns.db.petXPBarPlace == "frame")
    suite.check("it sits just under the pet frame, left edges in line",
        point[1] == "TOPLEFT" and point[4] == 40 and point[5] == 600 - Bar.FRAME_GAP, point[4])
    local moved = false
    Bar.frame.StartMoving = function() moved = true end
    Bar.frame:GetScript("OnDragStart")(Bar.frame)
    suite.check("and can't be dragged off it", not moved)
    -- A drag tried there keeps the spot Free remembers (it was saved over
    -- with the pet frame's, 2026-12-01).
    ns.db.petXPBarX, ns.db.petXPBarY = 300, 200
    Bar.frame._left = 40
    Bar.frame.GetBottom = function() return 560 end
    Bar.frame:GetScript("OnDragStop")(Bar.frame)
    suite.check("a drag tried on the pet frame keeps the Free spot",
        ns.db.petXPBarX == 300 and ns.db.petXPBarY == 200, ns.db.petXPBarX)
    Bar.frame:GetScript("OnMouseUp")(Bar.frame, "RightButton")
    suite.check("and so does a right-click there (2026-12-25)",
        ns.db.petXPBarX == 300 and ns.db.petXPBarY == 200, ns.db.petXPBarX)
    Bar:ShowCard()
    local tall = Bar.card:GetHeight()
    suite.check("and its card offers neither", Bar.card.foot:GetText() == "", Bar.card.foot:GetText())
    Bar:SetPlace(false)
    Bar:ShowCard()
    suite.check("Free's card does, and is taller for it",
        Bar.card.foot:GetText():find("Drag", 1, true) ~= nil and Bar.card:GetHeight() > tall)
    Bar:HideCard()
    Bar:SetPlace(true)
    ns.db.petXPBarX, ns.db.petXPBarY = nil, nil
    Bar.frame._left, Bar.frame.GetBottom = nil, nil
    petFrame.rect = { 80, 500, 120, 50 }
    Bar:Refresh()
    point = Bar.frame._point
    suite.check("it follows a pet frame that moved", point[4] == 80 and point[5] == 500 - Bar.FRAME_GAP)
    petFrame.shown = false
    Bar:Place()
    suite.check("with no pet frame it goes where Free puts it", Bar.frame._point[1] == "TOP")
    petFrame.shown = true
    Bar:SetPlace(false)
    suite.check("Free puts it back", ns.db.petXPBarPlace == nil and Bar.frame._point[1] == "TOP")
    Bar.frame:GetScript("OnDragStart")(Bar.frame)
    suite.check("and it drags again", moved)
    _G.PetFrame = nil
    UIParent.GetEffectiveScale = scaled
end

-- /bpet xpbar
ns.commands.xpbar.fn("off")
suite.check("xpbar off", ns.db.petXPBar == false and not Bar.frame:IsShown())
suite.check("says off", env.ChatText():find("Pet XP bar: off.", 1, true) ~= nil)
ns.commands.xpbar.fn("on")
suite.check("xpbar on", ns.db.petXPBar == true and Bar.frame:IsShown())
ns.commands.xpbar.fn("")
suite.check("no word flips it", ns.db.petXPBar == false)

suite.check("numbers", Bar.Number(1350) == "1,350" and Bar.Number(12) == "12"
    and Bar.Number(1234567) == "1,234,567")

-- Two pets with one name are two pets: swapping at the stable is no gain
-- and no level-up, whatever their levels.
do
    local guidWas = rawget(_G, "UnitGUID")
    local npc = 1201
    _G.UnitGUID = function(unit)
        if unit == "pet" then return "Pet-0-4372-0-21-" .. npc .. "-0A00B1C2D3" end
        return "Player-4372-00ABCDEF"
    end
    PetXP.sessions = {}
    Bar:Set(true)
    Bar:SetCheer(true)
    local cheers = 0
    local cheerWas = Bar.Cheer
    Bar.Cheer = function() cheers = cheers + 1 end
    pet.name, pet.level, pet.xp, pet.max = "Cat", 30, 100, 5000
    Bar:Refresh()
    npc = 1713
    pet.level, pet.xp, pet.max = 35, 200, 7000
    Bar:Refresh()
    local swapped = PetXP:Session(PetXP:Read())
    suite.check("another pet of the same name gains nothing", swapped.gained == 0,
        swapped.gained)
    suite.check("and no cheer for it", cheers == 0, cheers)
    suite.check("its session starts where it stands", swapped.startLevel == 35 and swapped.lastXP == 200)
    -- The same creature kind too, told by a level that did not go up by one.
    pet.level, pet.xp, pet.max = 32, 50, 6000
    local gain, leveled = PetXP:Update(PetXP:Read())
    suite.check("a lower level is another pet", gain == 0 and leveled == false, gain)
    pet.level, pet.xp, pet.max = 40, 10, 9000
    gain, leveled = PetXP:Update(PetXP:Read())
    suite.check("so is a jump of many levels", gain == 0 and leveled == false, gain)
    -- A real level still counts, with a GUID or without.
    pet.xp = 8900
    PetXP:Update(PetXP:Read())
    _G.UnitGUID = function() error("hidden") end
    pet.level, pet.xp, pet.max = 41, 30, 9500
    gain, leveled = PetXP:Update(PetXP:Read())
    suite.check("a real level still counts", gain == 130 and leveled == true, gain)
    Bar.Cheer = cheerWas
    _G.UnitGUID = guidWas
end

-- Put the client back for the suites after this one.
Bar:Set(false)
PetXP.sessions = {}
for _, k in ipairs({ "GetTime", "UnitClass", "UnitExists", "UnitName", "UnitLevel", "GetPetExperience" }) do
    _G[k] = saved[k]
end

suite.done()
