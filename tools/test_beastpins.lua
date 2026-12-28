-- Show All on Map: a pin on every beast of the Compendium's filtered list
-- that has a spot in the zone you are in (UI/BeastPins.lua). The pins follow
-- the filters and the zone, show only on that zone's map, and the bar's gem
-- or the button takes them off.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("beastpins")

local MAPS = {
    [947] = { name = "Azeroth", parentMapID = 0 },
    [1414] = { name = "Kalimdor", parentMapID = 947 },
    [1415] = { name = "Eastern Kingdoms", parentMapID = 947 },
    [1413] = { name = "The Barrens", parentMapID = 1414 },
    [1411] = { name = "Durotar", parentMapID = 1414 },
    [1454] = { name = "Orgrimmar", parentMapID = 1414 },
    [500] = { name = "Some Cave", parentMapID = 1413 },
    [600] = { name = "Wailing Caverns", parentMapID = 1413 },
}
local here, level, opened, timers, inside, fighting = 1413, 60, nil, {}, false, false

local function World(names)
    _G.C_Map = {
        GetBestMapForUnit = function() return here end,
        GetMapInfo = function(id)
            local map = MAPS[id]
            return map and { name = names and names[id] or map.name, parentMapID = map.parentMapID }
        end,
        GetMapChildrenInfo = function()
            local out = {}
            for id, map in pairs(MAPS) do
                out[#out + 1] = { name = names and names[id] or map.name, mapID = id, mapType = 3 }
            end
            return out
        end,
    }
    _G.OpenWorldMap = function(id) opened = id end
    _G.IsInInstance = function() return inside end
    _G.InCombatLockdown = function() return fighting end
    _G.UnitLevel = function() return level end
end

local ns = env.Load()
World()
_G.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local tip = {}
_G.GameTooltip = env.Stub({
    SetOwner = function(self, owner) tip = { owner = owner } self._shown = true end,
    AddLine = function(_, text) tip[#tip + 1] = text end,
    AddDoubleLine = function(_, left, right, _, _, _, r, g, b)
        tip[#tip + 1] = left .. " " .. right
        tip.color = { r, g, b }
    end,
})

local canvas = env.Stub({ _width = 1000, _height = 667, _frameLevel = 5 })
local container = env.Stub({ _width = 1000, _height = 667 })
local shownMap, zoom, levels = 1413, 1, nil
container.GetCanvasScale = function() return zoom end
_G.WorldMapFrame = env.Stub({
    _shown = false, ScrollContainer = container,
    GetCanvas = function() return canvas end,
    GetMapID = function() return shownMap end,
    GetPinFrameLevelsManager = function() return levels end,
})

local Pins, UI, C = ns.BeastPins, ns.CompendiumUI, ns.Compendium
local function Look() Pins.since = 9 Pins:Step(0) end
local function Up()
    local out = {}
    for _, pin in ipairs(Pins.pins or {}) do if pin:IsShown() then out[#out + 1] = pin end end
    return out
end
local function OnPins()
    local n = 0
    for _, pin in ipairs(Up()) do n = n + #pin.group end
    return n
end
local function InZone(zone, test)
    local n = 0
    for _, entry in ipairs(C:All()) do
        if entry.zone == zone and entry.x and (not test or test(entry)) then n = n + 1 end
    end
    return n
end

-- The button and its hover.
UI:Show()
local button = UI.allButton
suite.check("the Compendium has the button", button ~= nil and button.label:GetText() == "Show All on Map")
local barrens = InZone("The Barrens")
suite.check("The Barrens has beasts to show", barrens > 20, barrens)
button:GetScript("OnEnter")(button)
suite.check("the hover counts them and names the zone",
    tip[1] == ("Puts %d beasts from this list on your The Barrens map."):format(barrens), tip[1])

-- A click puts them up and opens the map.
button:GetScript("OnClick")(button)
suite.check("the map opens on the zone", opened == 1413, opened)
suite.check("the button now takes them off", button.label:GetText() == "Take Off Map")
suite.check("and its hover is gone", not GameTooltip:IsShown())
Look()
suite.check("nothing is drawn while the map is shut", #Up() == 0)
WorldMapFrame._shown = true
Look()
suite.check("every beast is on a pin", OnPins() == barrens, OnPins())
suite.check("beasts close together share one", #Up() < barrens, #Up())
suite.check("the bar says how many", Pins.bar:IsShown() and Pins.bar.title:GetText() == barrens .. " beasts")
suite.check("with no filter words", not Pins.bar.words:IsShown())
local clear = true
for i, a in ipairs(Up()) do
    for j, b in ipairs(Up()) do
        if i < j and (a.group.x - b.group.x) ^ 2 + (a.group.y - b.group.y) ^ 2 < Pins.JOIN ^ 2 then clear = false end
    end
end
suite.check("no two pins touch", clear)

-- Looking again at the same map does no work.
local fills, set = 0, UI.FamilyIcon
UI.FamilyIcon = function(...) fills = fills + 1 return set(...) end
Look()
suite.check("the same map is not laid again", fills == 0, fills)
UI:SortBy("level")
local first = Up()[1].group[1].name
Look()
suite.check("sorting the list moves no pin", Up()[1].group[1].name == first)
UI:SortBy("name")
UI.FamilyIcon = set

-- Zoomed in, pins keep their size on screen and split up.
local before = #Up()
zoom = 3
Look()
suite.check("zoomed in, fewer beasts share a pin", #Up() > before and OnPins() == barrens, #Up())
suite.check("and a pin keeps its size on screen", math.abs(Up()[1]:GetScale() * zoom - 1) < 0.001)
zoom = 1
Look()

-- The filters and the search are followed at once.
UI:Options().raresOnly = true
UI:Refresh()
Look()
local rares = InZone("The Barrens", function(e) return e.rank == "rare" or e.rank == "rareelite" end)
suite.check("a filter takes the others off", rares > 0 and OnPins() == rares, OnPins())
suite.check("and the bar names it", Pins.bar.words:IsShown() and Pins.bar.words:GetText() == "Rares Only")
UI:Options().raresOnly = nil
UI:ShowSearch(" Savannah|r ")
suite.check("a bar in the search is shown as typed", Pins.FilterWords() == '"Savannah||r"', Pins.FilterWords())
UI:ShowSearch("Savannah Patriarch")
Look()
suite.check("one beast reads as one", Pins.bar.title:GetText() == "1 beast" and OnPins() == 1)
UI:ShowSearch("no such beast")
Look()
suite.check("no match clears the map", #Up() == 0 and not Pins.bar:IsShown())
suite.check("and the button still takes the pins off", button.label:GetText() == "Take Off Map" and Pins:CanClick())
UI:ShowAll()
Look()
suite.check("the pins come back with the filters off", OnPins() == barrens)

-- The hover on a pin.
local many
for _, pin in ipairs(Up()) do if #pin.group > 1 then many = pin end end
suite.check("a shared pin has its count", many.count:IsShown() and many.count:GetText() == tostring(#many.group))
level = 1
many:GetScript("OnEnter")(many)
suite.check("the hover has a line a beast", #tip >= #many.group and tip[1]:find(many.group[1].name, 1, true) ~= nil)
local r, g, b = ns.Theme.Unpack("loss")
suite.check("a level above yours is red", tip.color[1] == r and tip.color[2] == g and tip.color[3] == b)
UI:ShowSearch("no such beast")
Look()
suite.check("a pin that goes takes its hover along", Pins.over == nil and not GameTooltip:IsShown())
UI:ShowAll()
level = 60

-- Only on the zone's own map.
shownMap = 1411
Look()
suite.check("another zone's map has none", #Up() == 0 and not Pins.bar:IsShown())

-- They move to the new zone, with the Compendium shut.
UI:Hide()
here = 1411
Look()
suite.check("a new zone shows its own beasts", OnPins() == InZone("Durotar") and OnPins() > 0, OnPins())

-- A level-up with the window shut: Tameable Now lets more through.
UI:Options().tameNow = true
level = 1
UI:Refresh()
Look()
local few = OnPins()
level = 60
UI:Refresh()
Look()
suite.check("a level-up is followed with the window shut", OnPins() > few, few .. " to " .. OnPins())
-- And with the window open on Skills to Find.
UI:Show()
UI:ShowView("find")
level = 1
UI:Refresh()
Look()
suite.check("or open on Skills to Find", OnPins() == few, OnPins())
level = 60
UI:ShowView("all")
UI:Hide()
UI:Options().tameNow = nil
UI:Refresh()

-- A cave shows its zone's beasts; a city and a dungeon show none.
here = 500
Look()
suite.check("a cave counts as its zone", Pins.place and Pins.place.map == 1413)
here = 1454
Look()
suite.check("a city with no beasts has none", Pins.place == nil and #Up() == 0)
here, inside = 600, true
Look()
suite.check("nor has a dungeon", Pins.place == nil)
here = nil
Look()
suite.check("nor a place the game won't give", Pins.place == nil and #Up() == 0)
inside = false

-- Under the game's own pins, over its art and the explored parts.
levels = { GetValidFrameLevel = function(_, kind)
    return ({ PIN_FRAME_LEVEL_MAP_EXPLORATION = 2002, PIN_FRAME_LEVEL_MAP_HIGHLIGHT = 2008,
        PIN_FRAME_LEVEL_FLIGHT_POINT = 2015 })[kind] or 2000
end }
suite.check("the pins sit just over the map's highlight", Pins.Level(canvas) == 2009, Pins.Level(canvas))
levels = { GetValidFrameLevel = function(_, kind)
    return kind == "PIN_FRAME_LEVEL_MAP_EXPLORATION" and 2002 or 2000
end }
suite.check("over the explored parts on a map without one", Pins.Level(canvas) == 2003)
levels = nil
suite.check("over the art on a map that won't say", Pins.Level(canvas) == 8)

-- Taken off by the bar's gem and by the button.
here, shownMap = 1413, 1413
Look()
suite.check("back in The Barrens they are up", OnPins() == barrens)
Pins.bar.gem:GetScript("OnClick")(Pins.bar.gem)
suite.check("the gem takes them off", #Up() == 0 and not Pins.bar:IsShown() and not Pins:IsOn())
suite.check("and the button offers them again", button.label:GetText() == "Show All on Map")
suite.check("nothing runs while they are off", not Pins.driver:IsShown())
opened, fighting = nil, true
button:GetScript("OnClick")(button)
suite.check("in a fight the pins go up and the map is left alone", Pins:IsOn() and opened == nil)
fighting = false
button:GetScript("OnClick")(button)
suite.check("the button takes them off too", not Pins:IsOn() and #Up() == 0)

-- With none here the button is dim, says why, and does nothing.
UI:Show()
here = 1454
Pins:ZoneChanged()
Pins:ZoneChanged()
local run = timers
timers = {}
for _, fn in ipairs(run) do fn() end
suite.check("a new zone dims it", not Pins:CanClick())
button:GetScript("OnEnter")(button)
suite.check("and the hover says why", tip[1] == "No beast on this list has a known spot here.", tip[1])
button:GetScript("OnClick")(button)
suite.check("a click does nothing", not Pins:IsOn())

-- Skills to Find has no beast list, so no button.
UI:ShowView("find")
suite.check("the button goes with the list", not button:IsShown())
UI:ShowView("all")
suite.check("and comes back with it", button:IsShown())

local saved = false
for key in pairs(ns.db) do if tostring(key):lower():find("pin", 1, true) then saved = true end end
suite.check("nothing is saved", not saved)

-- A German client names its maps in German.
local tooltip = GameTooltip
local de = env.Load("deDE")
_G.GameTooltip = tooltip
World({ [1413] = "Brachland", [1414] = "Kalimdor" })
here = 1413
local found, place = de.BeastPins.Here(de.Compendium:All())
suite.check("a German client finds its zone", place and place.zone == "The Barrens" and place.map == 1413
    and #found == barrens)
de.BeastPins:Recount(de.Compendium:All())
de.BeastPins:ShowButtonTooltip({})
suite.check("and reads its German name", tip[1] and tip[1]:find("Brachland", 1, true) ~= nil, tip[1])


-- The filter row never runs into the buttons, in any language or text size.
env.sizedFonts = true
for _, locale in ipairs({ "enUS", "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
    for _, step in ipairs({ 0, 1, 2 }) do
        local one = env.Load(locale)
        _G.C_Map = nil
        -- As wide as the game's font runs: wider than half its size a letter.
        one.Theme.TextStep = function() return step + 1 end
        one.CompendiumUI:Build()
        local ui = one.CompendiumUI
        local wide = 3 * 6 + 2 * 8 + ui.arrowButton:GetWidth() + ui.allButton:GetWidth()
        for _, box in pairs(ui.ticks) do wide = wide + box:GetWidth() end
        suite.check(("%s fits at step %d"):format(locale, step), wide * ui.barScale <= 820 - 36 + 0.01, wide)
        suite.check(("%s is not shrunk too far"):format(locale), ui.barScale > 0.8, ui.barScale)
    end
end
env.sizedFonts = nil

suite.done()
