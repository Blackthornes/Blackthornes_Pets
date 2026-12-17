-- Pets' own parts of the glass look (UI/GlassLook.lua decides it is on):
--   1. The Compendium's Teaches column is plain words, never tags, and the
--      empty list names switches; the house look keeps tags and boxes.
--   2. All Beasts | Skills to Find is one two-part pick, the picked half
--      with the glass gold tint.
--   3. The Pet Strip, which stands on the game's pet frame, gets a glass
--      body of its own: see-through at rest, whole under the mouse, and
--      its flat fill and edge put away.
--   4. The stall's light is neutral in glass, gold in the house look.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("petsglass")
local check = suite.check

_G.UnitClass = function() return "Hunter", "HUNTER" end

--- Load the addon with the glass look forced on or off.
local function Load(glass)
    local ns = env.Load()
    local Glass = ns.GlassLook
    Glass.On = function() return glass end
    return ns
end

local SKILLS = { { name = "Bite", rank = 3 }, { name = "Shell Shield", rank = 1 } }

for _, glass in ipairs({ true, false }) do
    local look = glass and "glass" or "house"
    local ns = Load(glass)
    local L = ns.L
    local UI = ns.CompendiumUI
    local realKnows = ns.Taming.Knows
    ns.Taming.Knows = function() return false end

    -- 1. Teaches and the empty list.
    UI:Show()
    local row = UI.rows[1]
    local entry = { name = "Aku'mai Fisher", family = "Turtle", minLevel = 23, maxLevel = 24, zone = "Blackfathom Deeps" }
    local realSkills = ns.Compendium.Skills
    ns.Compendium.Skills = function() return SKILLS end
    UI:FillRow(row, entry, 30)
    local tags = rawget(row, "tags") or {}
    local tagShown = false
    for _, tag in ipairs(tags) do tagShown = tagShown or tag:IsShown() end
    if glass then
        check(look .. ": Teaches is plain words", not tagShown and row.skills:GetText():find("Bite 3", 1, true) ~= nil
            and row.skills:GetText():find("Shell Shield 1", 1, true) ~= nil, row.skills:GetText())
    else
        check(look .. ": Teaches keeps its tags", tagShown and row.skills:GetText() == "", row.skills:GetText())
    end
    ns.Compendium.Skills = realSkills

    local said
    local realSet = UI.empty.Set
    UI.empty.Set = function(self, text, ...) said = text return realSet(self, text, ...) end
    UI.searchText = "zzzz no such beast zzzz"
    UI:Refresh()
    local want = glass and L["No beast matches. Turn off a switch or clear the search."]
        or L["No beast matches. Untick a box or clear the search."]
    check(look .. ": the empty list names what the filters are", said == want, tostring(said))
    UI.empty.Set = realSet
    UI.searchText = nil
    ns.Taming.Knows = realKnows

    -- 2. The view pick.
    local switch = UI.viewSwitch
    check(look .. ": the view pick is there", switch ~= nil)
    if switch then
        local Glass = ns.GlassLook
        local realPaint = Glass.PaintPicked
        local painted = {}
        Glass.PaintPicked = function(fill, label) painted[#painted + 1] = fill end
        switch:Pick("find")
        if glass then
            check(look .. ": only the picked half gets the gold tint",
                #painted == 1 and painted[1] == switch.buttons.find.background, #painted)
        else
            check(look .. ": the house plate, no glass tint", #painted == 0, #painted)
        end
        Glass.PaintPicked = realPaint
        switch:Pick("all")
    end

    -- 3. The Pet Strip.
    local Strip = ns.PetStrip
    Strip.frame = nil
    local frame = Strip:Build()
    if glass then
        check(look .. ": the strip has a glass body", type(frame.glass) == "table")
        check(look .. ": its flat fill is put away", not frame.background:IsShown())
        check(look .. ": see-through at rest", frame.glass:GetAlpha() == Strip.GLASS_REST, frame.glass:GetAlpha())
        Strip.hot = nil
        Strip:SetHot(true)
        check(look .. ": whole under the mouse", frame.glass:GetAlpha() == Strip.GLASS_HOT, frame.glass:GetAlpha())
        Strip:SetHot(false)
        check(look .. ": see-through again once the mouse leaves", frame.glass:GetAlpha() == Strip.GLASS_REST)
        check(look .. ": the experience bar is cut into parts", #(frame.bar.cuts or {}) == Strip.XP_PARTS - 1)
    else
        check(look .. ": the strip keeps the house fill", rawget(frame, "glass") == nil)
        check(look .. ": no cuts on the bar", rawget(frame.bar, "cuts") == nil)
    end
    Strip.frame = nil
end

-- 5. Tabs along the top in glass; hanging below in the house look.
for _, glass in ipairs({ true, false }) do
    local look = glass and "glass" or "house"
    local ns = Load(glass)
    ns.CompendiumUI:Show()
    local strip = rawget(ns.CompendiumUI, "tabStrip")
    check(look .. ": the Compendium has its tabs", strip ~= nil)
    if strip then
        local point = strip._point or {}
        if glass then
            check(look .. ": along the window's top", rawget(strip, "onTop") == true and point[3] == "TOPLEFT",
                tostring(point[3]))
        else
            check(look .. ": hanging below", rawget(strip, "onTop") == nil and point[3] == "BOTTOMLEFT",
                tostring(point[3]))
        end
    end
    check(look .. ": the header starts below the tabs' band",
        ns.PetsTabs.Band() == (glass and ns.PetsTabs.TOP_BAND or 0))
end

suite.done()
