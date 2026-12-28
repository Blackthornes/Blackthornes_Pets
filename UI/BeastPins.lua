-- Blackthornes Pets -- UI/BeastPins.lua
-- Show All on Map: a pin on every beast of the Compendium's filtered list
-- that has a known spot in the zone you are in (a player asked, 2026-12-28).
--
-- The button sits beside Beast Arrow in the Compendium. The pins follow the
-- filters and the search at once, and move to the new zone when you do. They
-- show only on that zone's map. Beasts that would touch share one pin with a
-- count. A bar at the map's bottom right says how many there are and which
-- filters are on; its red gem, or the button, takes them off. Nothing is
-- saved, so a /reload clears them.
--
-- The pins are our own frames on the map's canvas. No game frame is moved,
-- shown or hidden, and every call to one is in a pcall. They take the mouse
-- for the hover only, so a click still reaches the map.

local _, ns = ...
local L = ns.L

local BeastPins = ns.NewModule("BeastPins")

local Theme = ns.Theme
local Waypoints = ns.Waypoints
local Read, Number = Waypoints.Read, Waypoints.Number

local ROUND = [[Interface\CharacterFrame\TempPortraitAlphaMask]]
local DISC = [[Interface\AddOns\Blackthornes_Pets\Media\Glass\disc]]

BeastPins.SIZE = 18      -- a pin, at any zoom
BeastPins.JOIN = 22      -- beasts closer than this on screen share a pin
BeastPins.BADGE = 13     -- the count's disc
BeastPins.STEP = 0.2     -- seconds between looks at the map
BeastPins.SETTLE = 1     -- seconds after a zone change before looking again

-- The bar: how far it sits from the map's corner (the game's own button is
-- there), and the room inside it.
local BAR_RIGHT, BAR_BOTTOM = 48, 8
local BAR_PAD, BAR_GAP, BAR_GEM = 10, 12, 20

--------------------------------------------------------------------------------
-- Which beasts
--------------------------------------------------------------------------------

local function HereMap()
    local map = type(_G.C_Map) == "table" and _G.C_Map or nil
    return map and Number(Read(map.GetBestMapForUnit, "player")) or nil
end

--- The beasts of `lines` with a spot in the zone the player is in. A cave's
--- own map sits in its zone, so the maps around it are asked too; inside an
--- instance only its own is.
-- @return the beasts, and { zone, map } or nil when there are none
function BeastPins.Here(lines)
    local mapID = HereMap()
    local inside = Read(_G.IsInInstance) == true
    for _ = 1, 8 do
        if not mapID or mapID <= 0 then break end
        local name, parent = Waypoints.Info(mapID)
        local zone = name and Waypoints:DataZone(name, mapID)
        local found = {}
        for _, entry in ipairs(zone and lines or {}) do
            if entry.zone == zone and entry.x and entry.y then found[#found + 1] = entry end
        end
        if #found > 0 then
            local zoneMap = Waypoints:MapFor(zone)
            if zoneMap then return found, { zone = zone, map = zoneMap } end
        end
        if inside then break end
        mapID = parent
    end
    return {}, nil
end

--- Count again: after a filter, a tame, a level or a new zone. `lines` is
--- the filtered list when the caller has it.
function BeastPins:Recount(lines)
    if not lines then
        lines = ns.Compendium:List(ns.CompendiumUI:Filter())
        -- Built for this look alone when no Pets window is open.
        ns.Compendium:LetGoSoon()
    end
    self.hereMap = HereMap()
    self.found, self.place = BeastPins.Here(lines)
    -- By name, so sorting the list another way moves no pin.
    table.sort(self.found, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return (a.id or 0) < (b.id or 0)
    end)
    self.stale = nil
    self.version = (self.version or 0) + 1
    self:PaintButton()
end

--- Count again only when the list changed or the player's map did.
function BeastPins:Fresh()
    if self.stale or not self.found or self.hereMap ~= HereMap() then self:Recount() end
end

--- Beasts close together on screen, as groups { entries, x, y }: each beast
--- joins the nearest group within `reach`, which stays on its first beast.
function BeastPins.Group(list, width, height, reach)
    local groups = {}
    for _, entry in ipairs(list) do
        local x, y = entry.x / 100 * width, entry.y / 100 * height
        local best, far
        for _, group in ipairs(groups) do
            local away = (group.x - x) ^ 2 + (group.y - y) ^ 2
            if away < reach * reach and (not far or away < far) then best, far = group, away end
        end
        if best then
            best[#best + 1] = entry
        else
            groups[#groups + 1] = { entry, x = x, y = y }
        end
    end
    return groups
end

--- The filters that are on, in the words of the controls that set them.
function BeastPins.FilterWords()
    local filter, words = ns.CompendiumUI:Filter(), {}
    if filter.family then words[#words + 1] = filter.family end
    if filter.tameNow then words[#words + 1] = L["Tameable Now"] end
    if filter.raresOnly then words[#words + 1] = L["Rares Only"] end
    if filter.newSkills then words[#words + 1] = L["Teaches Me Something New"] end
    if filter.foreverOnly then words[#words + 1] = L["Seen by Players"] end
    local text = type(filter.text) == "string" and filter.text:match("^%s*(.-)%s*$") or ""
    -- A bar typed in the search is a letter here, never a colour code.
    if text ~= "" then words[#words + 1] = '"' .. text:gsub("|", "||") .. '"' end
    return table.concat(words, ", ")
end

--------------------------------------------------------------------------------
-- The pins
--------------------------------------------------------------------------------

--- The frame level the pins take: over the map's art, the parts you have
--- explored and the quest areas, under every pin of the game's own (flight
--- points, quests, your arrow). The map keeps a level for each kind of pin.
function BeastPins.Level(canvas)
    local level = (Number(Read(canvas.GetFrameLevel, canvas)) or 1) + 3
    local map = _G.WorldMapFrame
    local manager = type(map) == "table" and Read(map.GetPinFrameLevelsManager, map)
    if type(manager) ~= "table" then return level end
    -- Both are asked: for a kind it does not know, the map gives a level
    -- under the explored parts.
    for _, kind in ipairs({ "PIN_FRAME_LEVEL_MAP_EXPLORATION", "PIN_FRAME_LEVEL_MAP_HIGHLIGHT" }) do
        local kept = Number(Read(manager.GetValidFrameLevel, manager, kind))
        if kept and kept + 1 > level then level = kept + 1 end
    end
    return level
end

local function IsRare(entry) return entry.rank == "rare" or entry.rank == "rareelite" end

local function Disc(pin, layer, sub, size, key)
    local disc = pin:CreateTexture(nil, layer, nil, sub)
    disc:SetTexture(DISC)
    disc:SetSize(size, size)
    disc:SetVertexColor(Theme.Unpack(key))
    return disc
end

local function MakePin(canvas)
    local size = BeastPins.SIZE
    local pin = CreateFrame("Frame", nil, canvas)
    pin:SetSize(size, size)

    -- A dark edge, so the ring reads on bright ground.
    local edge = Disc(pin, "BACKGROUND", 0, size + 3, "window")
    edge:SetPoint("CENTER")
    pin.ring = Disc(pin, "BACKGROUND", 1, size, "accent")
    pin.ring:SetPoint("CENTER")
    local back = Disc(pin, "BORDER", 1, size - 4, "window")
    back:SetPoint("CENTER")

    local icon = pin:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("CENTER")
    icon:SetSize(size - 4, size - 4)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    -- A mask texture keeps the crop; SetMask is for a client without one.
    local rounded = pcall(function()
        local mask = pin:CreateMaskTexture()
        mask:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(icon)
        icon:AddMaskTexture(mask)
    end)
    if not rounded then pcall(icon.SetMask, icon, ROUND) end
    pin.icon = icon

    pin.badgeRim = Disc(pin, "OVERLAY", 1, BeastPins.BADGE, "accent")
    pin.badgeRim:SetPoint("CENTER", pin, "TOPRIGHT", -2, -2)
    pin.badge = Disc(pin, "OVERLAY", 2, BeastPins.BADGE - 2, "window")
    pin.badge:SetPoint("CENTER", pin.badgeRim, "CENTER")
    pin.count = Theme.CreateLabel(pin, "small", "accentHi", "CENTER")
    pcall(pin.count.SetDrawLayer, pin.count, "OVERLAY", 5)
    pin.count:SetPoint("CENTER", pin.badgeRim, "CENTER")

    pin:SetScript("OnEnter", function(self)
        BeastPins.over = self
        BeastPins:ShowTooltip(self)
    end)
    pin:SetScript("OnLeave", function()
        BeastPins.over = nil
        GameTooltip:Hide()
    end)
    -- The hover only: clicks and drags go on to the map.
    pin:EnableMouse(true)
    pcall(pin.SetMouseMotionEnabled, pin, true)
    pcall(pin.SetMouseClickEnabled, pin, false)
    return pin
end

local function FillPin(pin, group)
    pin.group = group
    local rare, family = false, group[1].family
    for _, entry in ipairs(group) do
        if IsRare(entry) then rare = true end
        if entry.family ~= family then family = nil end
    end
    local key = rare and "rare" or "accent"
    pin.ring:SetVertexColor(Theme.Unpack(key))
    pin.icon:SetTexture(ns.CompendiumUI.FamilyIcon(family))
    local many = #group > 1
    pin.badgeRim:SetShown(many)
    pin.badge:SetShown(many)
    pin.count:SetShown(many)
    if many then
        local text = tostring(#group)
        local size = math.max(BeastPins.BADGE, Theme.TextWidth("small", text) + 5)
        pin.badgeRim:SetVertexColor(Theme.Unpack(key))
        pin.badgeRim:SetSize(size, size)
        pin.badge:SetSize(size - 2, size - 2)
        pin.count:SetText(text)
    end
end

--- The hover: a line a beast with its level, red above yours, and under it
--- the skills it teaches.
function BeastPins:ShowTooltip(pin)
    local C, UI = ns.Compendium, ns.CompendiumUI
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    for _, entry in ipairs(pin.group) do
        local r, g, b = Theme.Unpack(C:CanTame(entry) == false and "loss" or "text")
        GameTooltip:AddDoubleLine(("|T%s:16:16:0:0:64:64:5:59:5:59|t %s"):format(
            UI.FamilyIcon(entry.family), UI:NameText(entry)), C.LevelText(entry), 1, 1, 1, r, g, b)
        local skills = C:Skills(entry)
        if #skills > 0 then
            GameTooltip:AddLine("      " .. UI.SkillText(skills), Theme.Unpack("text"))
        end
    end
    GameTooltip:Show()
end

--------------------------------------------------------------------------------
-- The bar on the map
--------------------------------------------------------------------------------

function BeastPins:MakeBar(corner)
    local bar = CreateFrame("Frame", nil, corner)
    bar.corner = corner
    bar:SetFrameStrata("HIGH")
    bar:EnableMouse(true)
    bar:SetPoint("BOTTOMRIGHT", corner, "BOTTOMRIGHT", -BAR_RIGHT, BAR_BOTTOM)
    Theme.Fill(bar, "window")
    Theme.Border(bar, "accent")
    bar.title = Theme.CreateLabel(bar, "normal", "text")
    bar.title:SetPoint("TOPLEFT", BAR_PAD, -8)
    bar.words = Theme.CreateLabel(bar, "normal", "muted")
    bar.words:SetPoint("TOPLEFT", bar.title, "TOPRIGHT", BAR_GAP, 0)
    bar.words:SetWordWrap(true)
    -- One long search word breaks too.
    pcall(bar.words.SetNonSpaceWrap, bar.words, true)
    local gem = ns.Titanforged.CloseGem(bar, function() BeastPins:Clear() end)
    gem:SetSize(BAR_GEM, BAR_GEM)
    gem:ClearAllPoints()
    gem:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -5, -5)
    bar.gem = gem
    return bar
end

--- The count and the filters, at most half the map wide; more words wrap and
--- the bar grows upward.
function BeastPins:FillBar(corner, wide)
    local bar = self.bar
    if not bar or bar.corner ~= corner then
        if bar then bar:Hide() end
        bar = self:MakeBar(corner)
        self.bar = bar
    end
    local count = #self.found
    local title = count == 1 and L["1 beast"] or L.Format("%d beasts", count)
    local words = BeastPins.FilterWords()
    local titleWidth = Theme.TextWidth("normal", title)
    bar.title:SetText(title)
    bar.words:SetText(words)
    bar.words:SetShown(words ~= "")

    local width = BAR_PAD + titleWidth + BAR_GAP + BAR_GEM + 5
    local height = 14
    if words ~= "" then
        local room = math.max(80, wide / 2 - width - BAR_GAP)
        local want = Theme.TextWidth("normal", words) + 1
        bar.words:SetWidth(math.min(want, room))
        if want > room then
            -- No wider than its longest line.
            local longest = Number(Read(bar.words.GetWrappedWidth, bar.words))
            if longest and longest > 0 and longest < room then room = math.ceil(longest) + 1 end
            height = math.max(height, Number(Read(bar.words.GetStringHeight, bar.words)) or 0)
        end
        width = width + BAR_GAP + math.min(want, room)
    end
    bar:SetSize(width, math.ceil(height) + 16)
    bar:Show()
end

--------------------------------------------------------------------------------
-- On the map
--------------------------------------------------------------------------------

function BeastPins:HidePins(from)
    for index = from or 1, #(self.pins or {}) do self.pins[index]:Hide() end
end

--- Lay the pins and the bar on the map shown. Done again only when the map,
--- its zoom or size, or the beasts changed. A shut map is left as it is.
function BeastPins:Draw()
    local view = ns.SpotMarker:View()
    if not view then return end
    self:Fresh()

    local map = _G.WorldMapFrame
    local corner = type(rawget(map, "ScrollContainer")) == "table" and map.ScrollContainer or map
    local wide = Number(Read(corner.GetWidth, corner)) or view.width * view.scale
    local key = ("%d:%d:%s:%s:%s:%s"):format(self.version, view.mapID, view.scale, view.width, view.height, wide)
    if key == self.key and self.canvas == view.canvas then return end
    self.key = key

    if self.canvas ~= view.canvas then
        self:HidePins()
        self.pins, self.canvas = {}, view.canvas
    end
    if not (self.place and self.place.map == view.mapID) then
        self:PutAway()
        return
    end

    local level, scale = BeastPins.Level(view.canvas), 1 / view.scale
    -- Placed in the pins' own units, which are the screen's at any zoom.
    local groups = BeastPins.Group(self.found, view.width / scale, view.height / scale, self.JOIN)
    for index, group in ipairs(groups) do
        local pin = self.pins[index]
        if not pin then
            pin = MakePin(view.canvas)
            self.pins[index] = pin
        end
        FillPin(pin, group)
        pin:SetScale(scale)
        pin:SetFrameLevel(level)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", view.canvas, "TOPLEFT", group.x, -group.y)
        pin:Show()
    end
    self:HidePins(#groups + 1)
    self:FillBar(corner, wide)

    -- The pin under the mouse may stand for other beasts now.
    local over = self.over
    if over and over:IsShown() then
        self:ShowTooltip(over)
    elseif over then
        self.over = nil
        GameTooltip:Hide()
    end
end

--- Everything off the map.
function BeastPins:PutAway()
    self:HidePins()
    if self.bar then self.bar:Hide() end
    if self.over then
        self.over = nil
        GameTooltip:Hide()
    end
end

function BeastPins:Step(elapsed)
    self.since = (self.since or 0) + (elapsed or 0)
    if self.since < self.STEP then return end
    self.since = 0
    local ok, err = pcall(self.Draw, self)
    if not ok and ns.Debug then ns.Debug("beast pins:", tostring(err)) end
end

--------------------------------------------------------------------------------
-- On and off
--------------------------------------------------------------------------------

function BeastPins:IsOn() return self.on == true end

--- Put the pins up and open the map on your zone. False when no beast on the
--- list has a spot here.
function BeastPins:Show()
    self:Fresh()
    if not self.place then return false end
    self.on, self.key = true, nil
    -- The driver runs only while the pins are up.
    if not self.driver then
        self.driver = CreateFrame("Frame", nil, UIParent)
        self.driver:SetScript("OnUpdate", function(_, elapsed) BeastPins:Step(elapsed) end)
    end
    self.since = self.STEP
    self.driver:Show()
    self:PaintButton()
    -- The game blocks an addon opening the map in a fight. The pins are on
    -- it when the player opens it.
    if Read(_G.InCombatLockdown) ~= true and type(_G.OpenWorldMap) == "function" then
        pcall(_G.OpenWorldMap, self.place.map)
    end
    return true
end

function BeastPins:Clear()
    self.on, self.key = nil, nil
    if self.driver then self.driver:Hide() end
    self:PutAway()
    self:PaintButton()
end

function BeastPins:Toggle()
    if self.on then self:Clear() else self:Show() end
end

--- The Compendium's list was drawn again, with `lines`; or, with none, it
--- would have been but its window is shut. Then the count waits until the
--- map is looked at.
function BeastPins:ListChanged(lines)
    if lines then self:Recount(lines) else self.stale = true end
end

--------------------------------------------------------------------------------
-- The button
--------------------------------------------------------------------------------

--- The button left of Beast Arrow, wide enough for either label.
function BeastPins:BuildButton(parent, beside)
    local show, off = L["Show All on Map"], L["Take Off Map"]
    local width = math.max(Theme.TextWidth("small", show), Theme.TextWidth("small", off)) + 24
    local button = ns.Widgets.CreateButton(parent, show, function(self)
        BeastPins:Toggle()
        -- The mouse is still on it: its hover changes with its label.
        BeastPins:ShowButtonTooltip(self)
    end, { width = width, height = 20 })
    button:SetPoint("RIGHT", beside, "LEFT", -8, 0)
    button:SetLabelColor("gilt")
    -- Dim, it still says why under the mouse.
    pcall(button.SetMotionScriptsWhileDisabled, button, true)
    button:HookScript("OnEnter", function(self)
        BeastPins:ShowButtonTooltip(self)
        -- And it does not light up as one that can be clicked.
        if not BeastPins:CanClick() then ns.Motion:Blend(self, "hover", 0, 0.01, self.Light) end
    end)
    button:HookScript("OnLeave", function() GameTooltip:Hide() end)
    self.button = button
    self:PaintButton()
    return button
end

--- Is there something to put up, or to take off?
function BeastPins:CanClick() return self.on == true or self.place ~= nil end

function BeastPins:PaintButton()
    local button = self.button
    if not button then return end
    local label = self.on and L["Take Off Map"] or L["Show All on Map"]
    if button.label:GetText() ~= label then button:SetText(label) end
    local live = self:CanClick()
    button:SetEnabled(live)
    -- Glass paints a resting button dim by itself.
    button:SetAlpha((live or ns.CompendiumUI.InGlass()) and 1 or 0.45)
end

function BeastPins:ShowButtonTooltip(button)
    self:Fresh()
    if self.on then
        GameTooltip:Hide()
        return
    end
    local count = #self.found
    local words = L["No beast on this list has a known spot here."]
    if self.place then
        local zone = Waypoints.ShowZone(self.place.zone)
        words = count == 1 and L.Format("Puts 1 beast from this list on your %s map.", zone)
            or L.Format("Puts %d beasts from this list on your %s map.", count, zone)
    end
    GameTooltip:SetOwner(button, "ANCHOR_TOP")
    GameTooltip:AddLine(words, 1, 1, 1, true)
    GameTooltip:Show()
end

--- A new zone: count again a moment later, once the client gives its map,
--- when the pins are up or the button can be seen.
function BeastPins:ZoneChanged()
    if self.settling then return end
    self.settling = true
    C_Timer.After(self.SETTLE, function()
        BeastPins.settling = nil
        BeastPins.stale = true
        local frame = ns.CompendiumUI.frame
        if frame and frame:IsShown() then BeastPins:Recount() end
    end)
end

function BeastPins:OnEnable()
    ns.RegisterEvent(self, "ZONE_CHANGED_NEW_AREA", function() BeastPins:ZoneChanged() end)
    ns.RegisterEvent(self, "PLAYER_ENTERING_WORLD", function() BeastPins:ZoneChanged() end)
end
