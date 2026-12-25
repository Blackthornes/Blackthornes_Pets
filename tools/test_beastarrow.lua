-- The beast arrow: Farmer's and Equipment's arrow, pointing at a beast from
-- the Pet Compendium, and only one Blackthornes arrow up at a time.
--
-- What matters: it is off until turned on, and /bpet arrow, the
-- compendium's Arrow button and Settings share the switch; a Shift-click on
-- a beast follows it (a plain click still pins the map); it measures in
-- yards and turns the right way for where you face; close enough is "You're
-- there"; a zone with no spot points at its middle and says so, and a beast
-- inside a dungeon gets no arrow; inside a dungeon it hides; and when
-- another addon's arrow is aimed later, this one waits hidden until that one
-- is put away.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("beastarrow")

local ns = env.Load()
-- These checks follow Mother Fang's Classic spot, so a Forever sighting in
-- the shipped data must not move her.
local realSeen = ns.ForeverBeasts.Seen
function ns.ForeverBeasts.Seen()
    local rows = {}
    for _, row in ipairs(realSeen()) do if row.name ~= "Mother Fang" then rows[#rows + 1] = row end end
    return rows
end
ns.Compendium:Invalidate()
local Arrow, ArrowUI, C, UI = ns.BeastArrow, ns.BeastArrowUI, ns.Compendium, ns.CompendiumUI

local clock = 100
_G.GetTime = function() return clock end
local inside = false
_G.IsInInstance = function() return inside, inside and "party" or "none" end
local facing = 0
_G.GetPlayerFacing = function() return facing end
local zone = "Elwynn Forest"
_G.GetRealZoneText = function() return zone end
local shift = false
_G.IsShiftKeyDown = function() return shift end

local MAPS = {
    [37] = { name = "Elwynn Forest", mapType = 3, parentMapID = 13, continent = 0,
        top = 0, left = 0, width = 3000, height = 2000 },
    [52] = { name = "Westfall", mapType = 3, parentMapID = 13, continent = 0,
        top = -1500, left = 2600, width = 2500, height = 1700 },
    [13] = { name = "Eastern Kingdoms", mapType = 2, parentMapID = 947 },
    [1] = { name = "Durotar", mapType = 3, parentMapID = 12, continent = 1,
        top = 0, left = 0, width = 2000, height = 2000 },
    [12] = { name = "Kalimdor", mapType = 2, parentMapID = 947 },
    [947] = { name = "Azeroth", mapType = 1 },
}

_G.CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
local where = { map = 37, x = 0.45, y = 0.50 }

_G.C_Map = {
    GetBestMapForUnit = function() return where.map end,
    GetPlayerMapPosition = function() return _G.CreateVector2D(where.x, where.y) end,
    GetMapInfo = function(mapID)
        local map = MAPS[mapID]
        if not map then return nil end
        return { name = map.name, mapType = map.mapType, parentMapID = map.parentMapID, mapID = mapID }
    end,
    GetMapChildrenInfo = function(mapID)
        local children = {}
        local function Under(parent)
            for id, map in pairs(MAPS) do
                if map.parentMapID == parent then
                    children[#children + 1] = { name = map.name, mapType = map.mapType, mapID = id }
                    Under(id)
                end
            end
        end
        Under(mapID)
        return children
    end,
    GetWorldPosFromMapPos = function(mapID, vector)
        local map = MAPS[mapID]
        if not (map and map.width) then return nil end
        local north = map.top - vector.y * map.height
        local west = map.left - vector.x * map.width
        return map.continent, { GetXY = function() return north, west end }
    end,
    GetMapWorldSize = function(mapID)
        local map = MAPS[mapID]
        if map and map.width then return map.width, map.height end
        return nil
    end,
}

local function near(a, b, within) return a and b and math.abs(a - b) < (within or 0.01) end

--------------------------------------------------------------------------------
-- Off until asked for
--------------------------------------------------------------------------------

suite.check("off by default", ns.db.beastArrow == false and Arrow:State(clock).mode == "off")
ns.HandleSlash("arrow")
suite.check("/bpet arrow turns it on", Arrow.IsOn())
suite.check("with no beast picked there is nothing to follow", Arrow:State(clock).mode == "none")
ArrowUI:Refresh()
suite.check("and the dial stays hidden", not (ArrowUI.frame and ArrowUI.frame:IsShown()))
ns.HandleSlash("arrow off")

--------------------------------------------------------------------------------
-- Shift-click a beast
--------------------------------------------------------------------------------

local fang = C:Get(471)
suite.check("Mother Fang is in the compendium with a spot", fang and fang.x and fang.zone == "Elwynn Forest")

UI:Show()
local row = UI.rows and UI.rows[1]
suite.check("the compendium has rows", row ~= nil)
row.entry = fang

local pinned
local savedPin = C.Pin
C.Pin = function(_, entry) pinned = entry end
row:GetScript("OnClick")(row)
suite.check("a plain click opens the beast's sheet", UI.picked == fang and pinned == nil and not Arrow.IsOn())
UI.sheet.pin:GetScript("OnClick")(UI.sheet.pin)
suite.check("and Show on Map there pins the map", pinned == fang)
UI:CloseSheet()
row.entry = fang -- the list drew again as the sheet closed
pinned = nil
shift = true
row:GetScript("OnClick")(row)
shift = false
C.Pin = savedPin
suite.check("a Shift-click follows it instead", pinned == nil and Arrow.IsOn() and ns.charDB.arrowBeast == 471)
suite.check("and says so", env.ChatText():find("pointing at Mother Fang", 1, true) ~= nil)

UI:ShowTooltip(row)
local tip = table.concat(GameTooltip._lines, "\n")
suite.check("the beast's tooltip says Shift-click aims the arrow", tip:find("Shift-click to point the arrow", 1, true) ~= nil, tip)

local state = Arrow:State(clock)
suite.check("points", state.mode == "point", state.mode)
local north = -(fang.y / 100 - 0.50) * 2000
local west = -(fang.x / 100 - 0.45) * 3000
local yards, bearing = math.sqrt(north * north + west * west), math.atan2(west, north)
suite.check("the distance in yards", near(state.yards, yards, 0.5), state.yards)
suite.check("the right way", near(state.bearing, bearing), state.bearing)
suite.check("named with its level", state.name == "Mother Fang  10", state.name)
suite.check("and where the spot comes from", state.note == "Where it lived in Classic", state.note)
facing = bearing
suite.check("facing it, straight ahead", near(Arrow:State(clock).turn, 0))
facing = 0

ArrowUI:Refresh()
suite.check("the dial shows", ArrowUI.frame and ArrowUI.frame:IsShown())
suite.check("the top line names the beast", ArrowUI.title:GetText() == "Mother Fang  10", ArrowUI.title:GetText())
suite.check("the chevron is up", ArrowUI.chevron:IsShown() and not ArrowUI.dot:IsShown())
suite.check("a slim pill, no plate", ArrowUI.plate == nil and ArrowUI.frame:GetHeight() <= 30)

--------------------------------------------------------------------------------
-- TomTom: its arrow instead of the dial, when it is installed
--------------------------------------------------------------------------------

do
    local TomTom = ns.TomTom
    local dial = ArrowUI.frame
    ArrowUI:Draw(true)
    suite.check("without TomTom the dial shows", dial:IsShown() and TomTom.uid == nil)
    suite.check("the TomTom switch is on unless unticked", TomTom.IsOn())

    -- A TomTom keeping its waypoints, as the real one's calls take them.
    local points = {}
    _G.TomTom = {
        AddWaypoint = function(self, map, x, y, opts)
            local uid = { map, x, y, title = opts and opts.title }
            points[uid] = opts
            return uid
        end,
        RemoveWaypoint = function(self, uid) points[uid] = nil end,
    }
    local function Count()
        local count = 0
        for _ in pairs(points) do count = count + 1 end
        return count
    end

    local shownState = ArrowUI.state
    ArrowUI:Draw(true)
    local uid = TomTom.uid
    suite.check("with TomTom the dial hides", not dial:IsShown(), ArrowUI.state.mode)
    suite.check("and TomTom gets one waypoint", Count() == 1, Count())
    suite.check("at the dial's place", uid and uid[1] == ArrowUI.state.target.map
        and uid[2] == ArrowUI.state.target.mx and uid[3] == ArrowUI.state.target.my)
    suite.check("named for what it follows", uid and uid.title:find("Mother Fang  10: ", 1, true) ~= nil,
        uid and uid.title)
    suite.check("on TomTom's arrow, not saved in its list",
        uid and points[uid].crazy == true and points[uid].persistent == false)
    suite.check("this arrow still holds the screen over the others", _G.BlackthornesArrows.wants["Pets"])

    ArrowUI:Draw(true)
    suite.check("drawn again, the same waypoint stays", TomTom.uid == uid and Count() == 1)

    -- The player takes our waypoint off TomTom: the arrow is put away and
    -- forgets the beast, never brought back as the pill (every arrow can
    -- be put away, the owner 2026-11-29). The map marker laid with it
    -- goes too.
    _G.TomTom.IsValidWaypoint = function(self, id) return points[id] ~= nil end
    ns.SpotMarker:Show({ map = 37, x = fang.x, y = fang.y }, { name = "Mother Fang", arrow = Arrow })
    local markerLaid = ns.SpotMarker.current ~= nil
    points[uid] = nil
    ArrowUI:Draw(true)
    suite.check("removed from TomTom: the arrow is put away", not Arrow.IsOn() and ns.charDB.arrowBeast == nil)
    suite.check("and the pill does not come back", not dial:IsShown())
    ArrowUI:Draw(true)
    suite.check("and no new waypoint is added", Count() == 0 and TomTom.uid == nil)
    suite.check("and its map marker is taken off", markerLaid and ns.SpotMarker.current == nil)
    -- TomTom clears it on arrival: you're there, so the arrow is done too,
    -- not the pill popping up in its place (2026-11-30).
    Arrow:Follow(fang)
    ArrowUI:Draw(true)
    suite.check("aimed again: TomTom has it", Arrow.IsOn() and not dial:IsShown() and Count() == 1)
    where = { map = 37, x = fang.x / 100 + 0.002, y = fang.y / 100 }
    points[TomTom.uid] = nil
    ArrowUI:Draw(true)
    suite.check("removed by TomTom on arrival: the arrow is done", not Arrow.IsOn() and not dial:IsShown())
    where = { map = 37, x = 0.45, y = 0.50 }
    -- A stop on a trip cleared on arrival keeps the pill for the next step.
    TomTom.uid, TomTom.key = { 37, 0.5, 0.5 }, nil
    local stop = { mode = "point", name = "Mother Fang", yards = 8,
        target = { map = 37, mx = 0.55, my = 0.50, zone = "Elwynn Forest" },
        trip = { line = "Take the boat", point = { map = 37, mx = 0.5, my = 0.5 } } }
    local taken = TomTom:Take(stop)
    local hadUid = TomTom.uid
    points[hadUid] = nil
    local again, forgot = TomTom:Take(stop)
    suite.check("a trip stop cleared on arrival is not forgotten", taken and not again and not forgot)
    TomTom:Clear()
    points = {}
    TomTom.refused = nil
    Arrow:Follow(fang)
    ArrowUI:Draw(true)
    uid = TomTom.uid
    suite.check("aimed again, TomTom is tried again", not dial:IsShown() and Count() == 1)

    -- Cleared from TomTom's arrow but left on its list ("Clear waypoint
    -- from crazy arrow"): put away too, or it came back on TomTom's arrow
    -- at the next reload or dungeon (2026-11-30).
    do
        local listeners = {}
        _G.TomTom.RegisterCallback = function(owner, event, fn) listeners[event] = fn end
        local addWaypoint = _G.TomTom.AddWaypoint
        _G.TomTom.AddWaypoint = function(self, map, x, y, opts)
            local id = addWaypoint(self, map, x, y, opts)
            if opts and opts.crazy and listeners.ArrowTargetChanged then
                listeners.ArrowTargetChanged("ArrowTargetChanged", id)
            end
            return id
        end
        TomTom.listening = nil
        TomTom:Clear()
        Arrow:Follow(fang)
        ArrowUI:Draw(true)
        suite.check("TomTom tells where its arrow points", listeners.ArrowTargetChanged ~= nil
            and TomTom.onArrow == true and Count() == 1)
        -- Another waypoint taking TomTom's arrow is not the player putting ours away.
        listeners.ArrowTargetChanged("ArrowTargetChanged", { 1, 0.1, 0.1 })
        ArrowUI:Draw(true)
        suite.check("another waypoint on TomTom's arrow leaves ours", Arrow.IsOn() and Count() == 1)
        listeners.ArrowTargetChanged("ArrowTargetChanged", TomTom.uid)
        listeners.ArrowTargetChanged("ArrowTargetChanged", nil)
        ArrowUI:Draw(true)
        suite.check("cleared from TomTom's arrow: the arrow is put away", not Arrow.IsOn())
        suite.check("and our waypoint leaves TomTom's list", Count() == 0)
        ArrowUI:Draw(true)
        suite.check("and it does not come back", Count() == 0 and not dial:IsShown())
        _G.TomTom.AddWaypoint = addWaypoint
        _G.TomTom.RegisterCallback = nil
        TomTom.listening = nil
    end
    Arrow:Follow(fang)
    ArrowUI:Draw(true)
    -- Another Blackthornes arrow aimed later: TomTom's goes too.
    local shared = _G.BlackthornesArrows
    shared.wants.Other, shared.claims.Other = true, 1e12
    ArrowUI:Draw(true)
    suite.check("another addon's arrow aimed later takes it away", Count() == 0)
    -- Having shown, it is put away for good, not brought back when the
    -- newer one goes (the owner, 2026-11-30).
    suite.check("and this arrow is put away for good", not Arrow.IsOn() and ns.charDB.arrowBeast == nil
        and shared.wants.Pets == nil)
    shared.wants.Other, shared.claims.Other = nil, nil
    ArrowUI:Draw(true)
    suite.check("and it does not come back once that one is put away", Count() == 0 and not Arrow.IsOn())
    -- One that never showed yet (another arrow up at login) waits, then shows.
    ArrowUI.shown = nil
    shared.wants.Other, shared.claims.Other = true, 1e12
    Arrow:Follow(fang)
    ArrowUI:Draw(true)
    suite.check("one that never showed waits behind the other", Arrow.IsOn() and Count() == 0)
    shared.wants.Other, shared.claims.Other = nil, nil
    ArrowUI:Draw(true)
    suite.check("and shows once the other goes", Arrow.IsOn() and Count() == 1)

    ns.HandleSlash("arrow tomtom off")
    ArrowUI:Draw(true)
    suite.check("arrow tomtom off: the dial again", ns.db.useTomTom == false and dial:IsShown() and Count() == 0)
    ns.HandleSlash("arrow tomtom on")
    ArrowUI:Draw(true)
    suite.check("and on: TomTom again", not dial:IsShown() and Count() == 1)

    local box = env.SettingsControl(ns, "all", "arrows", "Arrow:")
    suite.check("Settings has the Arrow pick, on TomTom", box and box:GetValue() == "tomtom")
    box.choose("ours")
    suite.check("Blackthornes unticks TomTom", ns.db.useTomTom == false and Count() == 0)
    box.choose("tomtom")
    suite.check("and TomTom ticks it again", ns.db.useTomTom == true)
    ns.SettingsUI:Hide()
    ArrowUI:Draw(true)

    ns.HandleSlash("arrow off")
    suite.check("the arrow off takes the waypoint away", Count() == 0)
    ns.HandleSlash("arrow on")

    -- A TomTom that raises, or lacks the calls: the dial, and no error.
    _G.TomTom.AddWaypoint = function() error("different version") end
    TomTom:Clear()
    TomTom.refused = nil
    local okDraw = pcall(ArrowUI.Draw, ArrowUI, true)
    suite.check("a TomTom that raises falls back to the dial", okDraw and dial:IsShown())
    _G.TomTom = { AddWaypoint = "no" }
    TomTom.refused = nil
    ArrowUI:Draw(true)
    suite.check("so does one without the calls", dial:IsShown() and not TomTom.Installed())
    local okCheck, errCheck = pcall(ns.HandleSlash, "arrow check")
    suite.check("arrow check says what TomTom does", okCheck and env.ChatText():find("TomTom", 1, true) ~= nil, errCheck)
    _G.TomTom = nil
    TomTom.refused = nil
    ArrowUI.state = shownState
end

where = { map = 37, x = fang.x / 100 + 0.002, y = fang.y / 100 }
clock = clock + 5
suite.check("close by is You're there", Arrow:State(clock).mode == "arrived")

-- It stays a moment, then puts itself away with the beast it tracked
-- (the owner, 2026-12-05).
do
    local wasBeast, wasPlace = ns.charDB.arrowBeast, ns.charDB.arrowPlace
    ArrowUI:Draw(true)
    suite.check("there, the pill shows its check", ArrowUI.frame:IsShown() and ArrowUI.check:IsShown())
    for _ = 1, (ArrowUI.ARRIVED_HOLD - 1) * 2 do
        clock = clock + 0.5
        ArrowUI:Draw()
    end
    suite.check("and stays a moment", Arrow.IsOn() and ArrowUI.frame:IsShown())
    clock = clock + 0.5
    ArrowUI:Draw()
    clock = clock + 0.5
    ArrowUI:Draw()
    suite.check("then puts itself away", not Arrow.IsOn() and not ArrowUI.frame:IsShown())
    suite.check("and forgets the beast it tracked", ns.charDB.arrowBeast == nil and ns.charDB.arrowPlace == nil)
    ArrowUI:Draw(true)
    suite.check("it does not come back by itself", not Arrow.IsOn() and not ArrowUI.frame:IsShown())
    ns.db.beastArrow = true
    ns.charDB.arrowBeast, ns.charDB.arrowPlace = wasBeast, wasPlace
    Arrow:Changed()
end

-- There with TomTom showing the place: the pill is hidden, so only the
-- driver draws, a little over a second apart. The moment still ends.
do
    local wasBeast, wasPlace = ns.charDB.arrowBeast, ns.charDB.arrowPlace
    local points = {}
    _G.TomTom = {
        AddWaypoint = function() local id = {} points[id] = true return id end,
        RemoveWaypoint = function(_, id) points[id] = nil end,
        IsValidWaypoint = function(_, id) return points[id] ~= nil end,
    }
    ns.TomTom:Clear()
    ArrowUI:Refresh()
    suite.check("there with TomTom: its arrow has the place, the pill hides",
        ArrowUI.state.mode == "arrived" and not ArrowUI.frame:IsShown() and ns.TomTom.uid ~= nil)
    clock = clock + 1.016
    ArrowUI:Refresh()
    suite.check("and it stays a moment", Arrow.IsOn())
    for _ = 1, 4 do
        clock = clock + 1.016
        if Arrow.IsOn() and not ArrowUI.frame:IsShown() then ArrowUI:Refresh() end
    end
    suite.check("then puts itself away, drawn only once a second", not Arrow.IsOn())
    suite.check("with the beast it tracked and TomTom's waypoint",
        ns.charDB.arrowBeast == nil and ns.TomTom.uid == nil and next(points) == nil)
    _G.TomTom = nil
    ns.TomTom:Clear()
    ns.db.beastArrow = true
    ns.charDB.arrowBeast, ns.charDB.arrowPlace = wasBeast, wasPlace
    Arrow:Changed()
end
where = { map = 37, x = 0.45, y = 0.50 }

-- Forever's spot wins and is named.
local copy = {}
for key, value in pairs(fang) do copy[key] = value end
copy.forever = "seen"
suite.check("a seen spot says so, without Forever", Arrow.Note({ exact = true }, copy) == "Seen by players",
    Arrow.Note({ exact = true }, copy))

--------------------------------------------------------------------------------
-- No spot, inside, far
--------------------------------------------------------------------------------

local savedGet = C.Get
local beast = { id = 9001, name = "Plains Stalker", zone = "Westfall", min = 12, max = 13 }
C.Get = function(self, id) if id == 9001 then return beast end return savedGet(self, id) end
Arrow:Follow(beast)
clock = clock + 5
state = Arrow:State(clock)
suite.check("a zone with no spot: its middle", state.mode == "point" and state.target.area, state.mode)
suite.check("and says so", state.note:find("no exact spot", 1, true) ~= nil, state.note)

beast.instance, beast.zone = "dungeon", "Wailing Caverns"
clock = clock + 5
state = Arrow:State(clock)
suite.check("a beast in a dungeon: no arrow", state.mode == "far" and state.note == "Inside a dungeon", state.note)
beast.instance, beast.zone = nil, "Westfall"

-- With "Guide Me:" unticked the arrow only names a zone across the sea
-- (test_travel.lua has it ticked).
ns.db.arrowRoute = false
zone = "Durotar"
where = { map = 1, x = 0.5, y = 0.5 }
clock = clock + 5
suite.check("from another continent: just the zone", Arrow:State(clock).distance == "Westfall")
zone = "Elwynn Forest"
where = { map = 37, x = 0.45, y = 0.50 }

suite.check("a beast with nowhere known cannot be followed",
    not Arrow:Follow({ id = 9002, name = "Mystery" }))
C.Get = savedGet
Arrow:Follow(fang)

inside = true
suite.check("inside a dungeon it hides", Arrow:State(clock).mode == "inside")
ArrowUI:Draw(true)
suite.check("the dial too", not ArrowUI.frame:IsShown())
inside = false
ArrowUI:Draw(true)
suite.check("and comes back outside", ArrowUI.frame:IsShown())

--------------------------------------------------------------------------------
-- One Blackthornes arrow at a time
--------------------------------------------------------------------------------

local shared = _G.BlackthornesArrows
suite.check("it shares its place in one table", type(shared) == "table" and shared.wants.Pets == true)

-- Farmer's arrow is aimed after this one: this one waits.
clock = clock + 5
shared.wants.Farmer = true
shared.claims.Farmer = clock
ArrowUI:Draw(true)
suite.check("another addon's arrow aimed later hides this one", not ArrowUI.frame:IsShown())
-- Having shown, it is put away for good, with the beast it tracked (the
-- owner, 2026-11-30: a waiting arrow kept coming back).
suite.check("and puts it away for good", shared.wants.Pets == nil and not Arrow.IsOn()
    and ns.charDB.arrowBeast == nil)

-- Aiming this one again brings it back on top.
clock = clock + 5
Arrow:Follow(fang)
ArrowUI:Draw(true)
suite.check("aiming this one brings it back", ArrowUI.frame:IsShown())
ArrowUI.Wins(true)
suite.check("over the other", shared.claims.Pets > shared.claims.Farmer)

-- Farmer's aimed again, then put away: this one does not come back.
clock = clock + 5
shared.claims.Farmer = clock
ArrowUI:Draw(true)
suite.check("hidden again", not ArrowUI.frame:IsShown())
shared.wants.Farmer = nil
ArrowUI:Refresh()
suite.check("the other put away, this one does not come back", not ArrowUI.frame:IsShown() and not Arrow.IsOn())
Arrow:Follow(fang)

-- Turned off, it lets the others go.
ns.HandleSlash("arrow off")
suite.check("turned off, it stops wanting", shared.wants.Pets == nil and not ArrowUI.frame:IsShown())

--------------------------------------------------------------------------------
-- The compendium's Arrow button, Settings, check
--------------------------------------------------------------------------------

suite.check("the compendium has an Arrow button", UI.arrowButton ~= nil)
-- It turns the arrow on and off, so it is named for the arrow, and the
-- chat line that sends the player to it names it the same way.
suite.check("named Beast Arrow", UI.arrowButton.label:GetText() == "Beast Arrow", UI.arrowButton.label:GetText())
UI.arrowButton:GetScript("OnClick")(UI.arrowButton)
suite.check("which turns it on", Arrow.IsOn())
UI.arrowButton:GetScript("OnEnter")(UI.arrowButton)
tip = table.concat(GameTooltip._lines, "\n")
suite.check("and says what it does", tip:find("Beast Arrow", 1, true) ~= nil
    and tip:find("Shift-click a beast to aim it.", 1, true) ~= nil, tip)

local beastRows = env.SettingsRows(ns, "pets", "compendium")
local beastSwitch = beastRows["Beast Arrow:"] and beastRows["Beast Arrow:"].control
suite.check("Settings has the switch", beastSwitch and beastSwitch:GetChecked() == true)
env.Click(beastSwitch)
suite.check("which turns it off", not Arrow.IsOn())
env.chat = {}
suite.check("the check is typed only", beastRows["Beast Arrow Check:"] == nil)
ns.HandleSlash("arrow check")
local text = env.ChatText()
suite.check("/bpet arrow check runs", text:find("beast arrow check", 1, true) ~= nil
    and text:find("world position", 1, true) ~= nil, text)

ns.db.beastArrowX, ns.db.beastArrowY = 10, 10
ns.SettingsUI:ResetPositions()
suite.check("Put it back moves the dial too", ns.db.beastArrowX == nil)
ns.SettingsUI:Hide()

ns.HandleSlash("arrow on")
ArrowUI:Close()
suite.check("the close gem's chat line names the button as it reads",
    env.ChatText():find("The " .. UI.arrowButton.label:GetText() .. " button", 1, true) ~= nil)
suite.check("the red gem turns it off", not Arrow.IsOn())

-- The step box of a trip goes with the arrow, however it is turned off (it
-- stayed on screen until its own gem was clicked, 2026-12-25).
for how, off in pairs({
    ["the red gem"] = function() ArrowUI:Close() end,
    ["/bpet arrow off"] = function() ns.HandleSlash("arrow off") end,
    ["the Settings switch"] = function() env.Click(beastSwitch) end,
}) do
    ns.HandleSlash("arrow on")
    beastSwitch:SetChecked(true)
    ns.TravelCard:Update({ mode = "trip", trip = { line = "Take the boat", index = 1, count = 2,
        plan = { key = "box " .. how, done = 0, cost = 60,
            steps = { { kind = "boat", to = { name = "Auberdine" } }, { kind = "walk", to = { name = "Fang" } } } } } })
    suite.check("a trip shows its step box", ns.TravelCard.frame:IsShown())
    off()
    suite.check("the arrow is off by " .. how, not Arrow.IsOn())
    suite.check("the step box goes with it, by " .. how, not ns.TravelCard.frame:IsShown())
end

-- The dial only moves and closes: no click, no tooltip.
ns.HandleSlash("arrow on")
local dial = ArrowUI.frame
local opened = 0
ns.CompendiumUI.Show = function() opened = opened + 1 end
suite.check("no click on the dial", dial:GetScript("OnMouseUp") == nil and ArrowUI.OnClick == nil)
suite.check("no tooltip on the dial", dial:GetScript("OnEnter") == nil and ArrowUI.ShowTooltip == nil)
dial:GetScript("OnDragStart")(dial)
dial:GetScript("OnDragStop")(dial)
suite.check("a drag opens nothing", opened == 0)
ns.HandleSlash("arrow off")

--------------------------------------------------------------------------------
-- Standing still, the dial is read about twice a second, not 33 times
-- (each read made new tables and words; memory climbed while idle in town)
--------------------------------------------------------------------------------

do
    local realDraw, realFrame, draws = ArrowUI.Draw, ArrowUI.frame, 0
    local realMoving, realFacing = rawget(_G, "IsPlayerMoving"), rawget(_G, "GetPlayerFacing")
    local moving, facing = false, 1.25
    _G.IsPlayerMoving = function() return moving end
    _G.GetPlayerFacing = function() return facing end
    ArrowUI.frame = { IsShown = function() return false end }
    ArrowUI.Draw = function() draws = draws + 1 end
    ArrowUI.since, ArrowUI.restFor, ArrowUI.settled = 0, 0, false
    for _ = 1, 100 do ArrowUI:Step(0.03) end
    suite.check("standing still it looks about twice a second", draws >= 4 and draws <= 9, draws)
    draws = 0
    facing = 2.5
    ArrowUI:Step(0.03)
    suite.check("turning shows at once", draws == 1, draws)
    draws, moving = 0, true
    for _ = 1, 10 do ArrowUI:Step(0.03) end
    suite.check("walking keeps up every step", draws == 10, draws)
    draws, moving = 0, false
    ArrowUI.Draw = function(self) draws = draws + 1; self.drawnKey = tostring(draws) end
    for _ = 1, 10 do ArrowUI:Step(0.03) end
    suite.check("words still changing keep up every step", draws == 10, draws)
    draws = 0
    _G.IsPlayerMoving = function() error("secret") end
    ArrowUI.Draw = function() draws = draws + 1 end
    for _ = 1, 10 do ArrowUI:Step(0.03) end
    suite.check("a client that won't say keeps up every step", draws == 10, draws)
    _G.IsPlayerMoving, _G.GetPlayerFacing = realMoving, realFacing
    ArrowUI.Draw, ArrowUI.frame = realDraw, realFrame
    ArrowUI.settled, ArrowUI.drawnKey, ArrowUI.drawnFacing = nil, nil, nil
end


-- A beast with a zone but no spot: Show on Map lays "Somewhere in ZONE"
-- and starts the arrow. Putting the arrow away takes that marker off too
-- (it stayed until logout, 2026-12-01).
do
    local stalker = { id = 9001, name = "Plains Stalker", zone = "Westfall", min = 12, max = 13 }
    ns.SpotMarker:Clear()
    Arrow:SetOn(true)
    C:Pin(stalker)
    local laid = ns.SpotMarker.current
    suite.check("no spot: the zone's marker is laid and the arrow follows",
        laid ~= nil and laid.area == true and ns.charDB.arrowBeast == 9001)
    Arrow:Clear()
    suite.check("the arrow put away takes the zone's marker off", laid ~= nil and ns.SpotMarker.current == nil)
end

-- 995 to 999 yards round up to a thousand and read with its comma.
suite.check("995 yards reads 1,000 yd", ns.BeastArrow.Yards(995) == "1,000 yd", ns.BeastArrow.Yards(995))
suite.check("994 yards reads 990 yd", ns.BeastArrow.Yards(994) == "990 yd", ns.BeastArrow.Yards(994))
suite.check("1,253 yards stays whole", ns.BeastArrow.Yards(1253) == "1,253 yd", ns.BeastArrow.Yards(1253))

suite.done()
