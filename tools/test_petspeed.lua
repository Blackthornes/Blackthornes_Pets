-- The speed and memory savings in Pets do the same job as the long way.
--
--   1. A client call is split into its parts once, and still asks whatever
--      function stands there now.
--   2. A pet's changed numbers redraw only how it fights, and the whole tab
--      when that part grows or shrinks.
--   3. The end of a fight redraws the Pet tab once.
--   4. The Compendium's beasts are let go a while after its window closes,
--      never while a window is open or the Beast Sheet holds one.
--   5. Beasts that teach the same skills share one list, with the same skills.
--   6. The zones kept are as far away as the borders say.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("petspeed")

local ns = env.Load()

local realTimer = _G.C_Timer
local timers = {}
_G.C_Timer = {
    After = function(wait, fn) timers[#timers + 1] = { wait = wait, fn = fn } end,
    NewTicker = function() return { Cancel = function() end } end,
}
local function RunTimers()
    local due = timers
    timers = {}
    for _, timer in ipairs(due) do timer.fn() end
end

local function Fire(event, ...)
    ns.eventFrame:GetScript("OnEvent")(ns.eventFrame, event, ...)
end

_G.UnitClass = function() return "Hunter", "HUNTER" end
_G.UnitExists = function() return true end
_G.UnitName = function() return "Boar" end
_G.UnitLevel = function() return 20 end
_G.InCombatLockdown = function() return false end
local low, armor = 10, nil
_G.UnitDamage = function() return low, low + 4 end
_G.UnitAttackSpeed = function() return 2 end
_G.UnitArmor = function() return nil, armor end
local realPetInfo = _G.C_PetInfo

-- 1. The client's answers.
_G.C_PetInfo = { GetPetHappiness = function() return 3, nil, 5 end }
local status = ns.PetStatus:Read()
suite.check("an empty answer keeps its place", status.happiness == 3 and status.damagePercent == nil
    and status.loyaltyRate == 5)
_G.C_PetInfo.GetPetHappiness = function() return 2, 100, 1 end
suite.check("a new function there is the one asked", ns.PetStatus:Read().happiness == 2)
_G.C_PetInfo.GetPetHappiness = function() error("no") end
suite.check("one that raises answers nothing", ns.PetStatus:Read().happiness == nil)
_G.C_PetInfo = nil
suite.check("and so does one that is gone", ns.PetStatus:Read().happiness == nil)
_G.C_PetInfo = { GetPetHappiness = function() return 3, 125, 5 end }

-- 2. How it fights.
local UI = ns.UI
UI:Show()
RunTimers()
local whole, Refresh = 0, UI.Refresh
UI.Refresh = function(...)
    whole = whole + 1
    return Refresh(...)
end
suite.check("the tab shows the hit", UI.hitNumber:GetText() == "10 to 14", UI.hitNumber:GetText())
low = 20
Fire("UNIT_DAMAGE", "pet")
Fire("UNIT_ATTACK_POWER", "pet")
suite.check("a burst waits for one redraw", #timers == 1, #timers)
RunTimers()
suite.check("the new hit is drawn", UI.hitNumber:GetText() == "20 to 24", UI.hitNumber:GetText())
suite.check("without laying out the whole tab", whole == 0, whole)
_G.UnitExists = function() return false end
Fire("UNIT_DAMAGE", "pet")
RunTimers()
suite.check("nothing left to show lays the whole tab out", whole == 1, whole)
_G.UnitExists = function() return true end
UI:Refresh()
UI.fightLaid.height = -1
whole = 0
Fire("UNIT_STATS", "pet")
RunTimers()
suite.check("and so does a part that grew", whole == 1 and UI.fightLaid.height > 0, whole)

-- 3. The end of a fight.
for _, module in ipairs({ ns.PetStatus, ns.Food, ns.FeedKey }) do module:OnEnable() end
RunTimers()
whole = 0
Fire("PLAYER_REGEN_ENABLED")
RunTimers()
suite.check("the end of a fight draws the tab once", whole == 1, whole)

-- 4. The Compendium's beasts.
local Compendium, Window = ns.Compendium, ns.CompendiumUI
-- The test frames do not run OnHide themselves.
local function Shut()
    Window.frame:Hide()
    Window.frame:GetScript("OnHide")(Window.frame)
end
UI:Hide()
RunTimers()
Window:Show()
RunTimers()
local shown = #Window.lines
local first = Compendium:All()
suite.check("the window has its beasts", shown > 500 and Compendium.entries == first)
Shut()
suite.check("they are not let go at once", Compendium.entries == first and #timers >= 1)
Window.frame:Show()
RunTimers()
suite.check("opened again in time, they stay", Compendium.entries == first)
Window:OpenSheet(first[1])
Shut()
RunTimers()
suite.check("the Beast Sheet's beast keeps them", Compendium.entries == first)
Window:CloseSheet()
Window.frame:Show()
ns.PetSkills.BeastIndex()
local held = setmetatable({ first[5] }, { __mode = "v" })
Shut()
RunTimers()
suite.check("closed a while, they are let go", Compendium.entries == nil and Window.lines == nil)
Window.offset = 300
ns.PetsTabs:Need("pet", nil, 760)
Window:Show()
suite.check("the list opens where it was left", Window.offset == 300, Window.offset)
suite.check("and the next look has every one again", #Window.lines == shown and Compendium.entries ~= first)
suite.check("each beast as it was", Compendium.entries[5].name == held[1].name
    and Compendium.entries[5].zone == held[1].zone)
Shut()

-- 5. Shared lists.
local read = {}
assert(loadfile(lfs_cwd .. "/Data/BeastSkills.lua"))("Blackthornes_Pets", read)
local same, lists, tables, seen = true, 0, 0, {}
for npcID, list in pairs(read.BeastSkills.BEASTS) do
    local mine = ns.BeastSkills.BEASTS[npcID]
    lists = lists + 1
    if not mine or table.concat(mine, ",") ~= table.concat(list, ",") then same = false end
    if mine and not seen[mine] then
        seen[mine] = true
        tables = tables + 1
    end
end
for npcID in pairs(ns.BeastSkills.BEASTS) do
    if not read.BeastSkills.BEASTS[npcID] then same = false end
end
suite.check("every beast teaches what the file says", same)
suite.check("from far fewer tables", tables < lists / 2, tables .. " of " .. lists)

-- 6. Zones away.
local PetSkills = ns.PetSkills
local right = true
for _, from in ipairs({ "Westfall", "Durotar", "Westfall", "Duskwood" }) do
    for _, to in ipairs({ "Duskwood", "Durotar", "Westfall", "Elwynn Forest", "Nowhere", "Duskwood" }) do
        local path = ns.Travel.ZonePath(from, to)
        local want = from == to and 0 or path and #path - 1 or PetSkills.FAR
        if PetSkills.ZonesAway(from, to) ~= want then right = false end
    end
end
suite.check("the zones kept are as far as the borders say", right)

_G.C_Timer, _G.C_PetInfo = realTimer, realPetInfo
_G.UnitClass, _G.UnitExists, _G.UnitName, _G.UnitLevel, _G.InCombatLockdown = nil, nil, nil, nil, nil
_G.UnitDamage, _G.UnitAttackSpeed, _G.UnitArmor = nil, nil, nil

suite.done()
