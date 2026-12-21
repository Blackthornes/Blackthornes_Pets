-- Blackthornes Pets -- UI/ShardTracker.lua
-- The Shard Tracker (the owner said build it, 2026-11-06, from a mockup):
-- a small bar on the screen with a warlock's soul shards and, once
-- each is learned, Healthstones, Firestones, Spellstones and Soulstones. Nothing shows
-- until Drain Soul is known, since shards mean nothing before it.
--
-- The plaque itself is our own frame on UIParent with nothing the game
-- guards, so it can be dragged in a fight too. It wore the house plaque's
-- gold rim until 2026-12-06 (no red gems, the owner, 2026-11-11).
--
-- The stones can be clicked (the owner said build it, 2026-11-11): with
-- one in the bags a click uses it (a Healthstone), puts it on your target
-- or you (a Soulstone), holds it in your off hand (a Firestone or
-- Spellstone in Classic) or uses it (Forever's, which go on your weapon); with
-- none it casts the best rank of the spell that makes one. Soul Shards
-- stay a count. Casting needs the game's secure buttons, so each stone has
-- one on UIParent laid over its slot by screen position, never a child of
-- the plaque (a guarded child would stop the plaque moving in a fight).
-- Their spells and places change only out of combat; a stone used or the
-- plaque moved in a fight waits for PLAYER_REGEN_ENABLED, and a button
-- whose slot moved is see-through until then. A count going up pops with a gold ring, going
-- down dips; shards at SoulShards.LOW or fewer turn red; a stone at 0 greys
-- out; a slot that appears slides in once. Effects Full moves all of it,
-- Subtle holds the glow still, Off holds everything still.
--
-- The Soulstone's time and holder (the owner said build it, 2026-11-26,
-- from a mockup): while it is on someone the slot shows the minutes left
-- (green, orange under LOW_TIME) over "On <whole name>", and the slot grows
-- to fit the name, never cut. In a dungeon the game hides buffs, so the
-- time can't show there; the slot keeps its count. A Soulstone in the bags
-- and on nobody says "Ready". The minutes tick on a timer that redraws
-- only while a time shows, once a minute.
--
-- Click to Make Stones (shardTrackerClicks, never rename it): the secure
-- buttons sit over the stones only while it is ticked. It starts off for a
-- new player; a player who had the tracker on before it came keeps
-- clicking (ClicksStart, once).
--
-- Compact, with a plain edge and a round See-Through button (the owner,
-- 2026-12-06, from a mockup): the look of Farmer's Grind to 60 mini panel
-- and Kills & Loot, not the gold rim. Slots sit close, each icon in a thin
-- border (red while shards run low), the count beside it. The round button
-- at the right end flips See-Through (shardTrackerSeeThrough, off unless
-- clicked): the glass thins to SEE_GLASS of itself and comes back while
-- the mouse is over the bar, looked for every LOOK seconds only while it
-- is see-through and shown.
--
-- Saved, account wide, never rename them: shardTracker (off unless
-- ticked), shardTrackerScale (75, 100 or 125; nil for 100), shardTrackerX
-- and shardTrackerY (its bottom left on UIParent, nil for its first spot).
-- Counts are read inside a pcall, a moment after a burst of events.

local ADDON, ns = ...
local L = ns.L

local ShardTracker = ns.NewModule("ShardTracker")

ShardTracker.SIZES = { 75, 100, 125 }
-- How long a burst of bag, spell and aura events waits before one look.
ShardTracker.SETTLE = 0.3
-- The plain edge, the room inside it, and the room between slots.
ShardTracker.RIM = 1
ShardTracker.PAD = 4
ShardTracker.GAP = 2
ShardTracker.HEIGHT = 30
-- A slot's narrowest width; a long count or name grows it.
ShardTracker.SLOT = 40
ShardTracker.ICON = 22
ShardTracker.COUNT_SIZE = 14
ShardTracker.BREATHE = 1.6
-- The round See-Through button at the right end.
ShardTracker.ROUND = 14
-- How much of the glass stays while see-through (Farmer's More), and how
-- often the mouse is looked for then.
ShardTracker.GLASS = 0.88
ShardTracker.SEE_GLASS = 0.3
ShardTracker.LOOK = 0.1
-- Its first spot, from the top of the screen.
ShardTracker.FIRST_Y = -150

ShardTracker.RED = { 0.878, 0.325, 0.247 }
ShardTracker.VIOLET = { 0.608, 0.361, 1 }
ShardTracker.GOLD = { 0.97, 0.84, 0.48 }
ShardTracker.GREEN = { 0.42, 0.85, 0.55 }
ShardTracker.ORANGE = { 0.95, 0.6, 0.25 }
-- Under this many seconds the Soulstone's time turns orange.
ShardTracker.LOW_TIME = 300
-- The small line under the Soulstone's time.
ShardTracker.SUB_SIZE = 9

-- Icons the client gives for each, these when it won't say.
ShardTracker.KINDS = {
    { key = "shards", title = L["Soul Shards"], item = 6265, fallback = 134075 },
    { key = "health", title = L["Healthstone"], item = 5512, fallback = 135230 },
    { key = "fire", title = L["Firestone"], item = 1254,
        fallback = [[Interface\Icons\INV_Ammo_FireTar]] },
    { key = "spell", title = L["Spellstone"], item = 5522,
        fallback = [[Interface\Icons\INV_Misc_Gem_Sapphire_01]] },
    { key = "soul", title = L["Soulstone"], item = 5232, fallback = 136210 },
}

local GLOW_ART = ([[Interface\AddOns\%s\Media\Frame\Glow.tga]]):format(ADDON)
local ROUND_ART = [[Interface\CharacterFrame\TempPortraitAlphaMask]]

local function Level()
    local Motion = ns.Motion
    return Motion and Motion.Level and Motion.Level() or "full"
end

local function ItemIcon(kind)
    if C_Item and C_Item.GetItemIconByID then
        local ok, icon = pcall(C_Item.GetItemIconByID, kind.item)
        if ok and icon then return icon end
    end
    return kind.fallback
end

--- An alpha that breathes between 1 and `low`, played by the game.
local function Breathing(region, low, duration)
    if type(region.CreateAnimationGroup) ~= "function" then return nil end
    local ok, group = pcall(region.CreateAnimationGroup, region)
    if not (ok and group) then return nil end
    pcall(group.SetLooping, group, "BOUNCE")
    local ok2, fade = pcall(group.CreateAnimation, group, "Alpha")
    if not (ok2 and fade) then return nil end
    pcall(fade.SetFromAlpha, fade, 1)
    pcall(fade.SetToAlpha, fade, low)
    pcall(fade.SetDuration, fade, duration)
    pcall(fade.SetSmoothing, fade, "IN_OUT")
    return group
end

--------------------------------------------------------------------------------
-- What it shows
--------------------------------------------------------------------------------

--- Is it turned on?
function ShardTracker:IsOn()
    return ns.db ~= nil and ns.db.shardTracker == true
end

--- Should it be on screen: on, a warlock, and Drain Soul known.
function ShardTracker:Wanted()
    local SoulShards = ns.SoulShards
    return self:IsOn() and SoulShards ~= nil and SoulShards.IsWarlock()
        and SoulShards.KnowsDrainSoul()
end

--- The slots to show, in order, each { key, count, low, empty, onSomeone }.
--- Nil when the tracker should not show.
function ShardTracker:Slots()
    if not self:Wanted() then return nil end
    local Stones, SoulShards = ns.Stones, ns.SoulShards
    local slots = {}
    local shards = SoulShards:Count()
    slots[#slots + 1] = { key = "shards", count = shards,
        low = shards ~= nil and shards <= SoulShards.LOW }
    if Stones and Stones.Knows(Stones.HEALTH_SPELLS) then
        local count = Stones:HealthstoneCount()
        slots[#slots + 1] = { key = "health", count = count, empty = count == 0 }
    end
    if Stones and Stones.Knows(Stones.FIRE_SPELLS) then
        local count = Stones:FirestoneCount()
        slots[#slots + 1] = { key = "fire", count = count, empty = count == 0,
            held = Stones:HeldFirestone() ~= nil }
    end
    if Stones and Stones.Knows(Stones.SPELL_SPELLS) then
        local count = Stones:SpellstoneCount()
        slots[#slots + 1] = { key = "spell", count = count, empty = count == 0 }
    end
    if Stones and Stones.Knows(Stones.SOUL_SPELLS) then
        local count = Stones:SoulstoneCount()
        -- One walk over the group says who has it, for how long and
        -- their name: in a raid each walk reads every member's buffs.
        local onSomeone, unit, ends = Stones:SoulstoneLook()
        local data = { key = "soul", count = count, empty = count == 0, onSomeone = onSomeone }
        if onSomeone then
            data.left = Stones.LeftOf(ends)
            data.holder = Stones.NameOf(unit)
        elseif onSomeone == false and type(count) == "number" and count > 0 then
            data.ready = true
        end
        slots[#slots + 1] = data
    end
    return slots
end

--------------------------------------------------------------------------------
-- The frame
--------------------------------------------------------------------------------

function ShardTracker:Build()
    if self.frame then return self.frame end
    local RIM = self.RIM

    local frame = CreateFrame("Frame", "BlackthornesPetsShardTracker", UIParent)
    frame:SetHeight(self.HEIGHT)
    frame:SetWidth(self.SLOT + (RIM + self.PAD) * 2)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:Hide()

    -- The plain edge and soft glow of Kills & Loot, not the gold rim.
    local Theme = ns.Theme
    local glow = CreateFrame("Frame", nil, frame)
    glow:SetAllPoints(frame)
    glow:SetFrameLevel(math.max(0, (frame:GetFrameLevel() or 1) - 1))
    if Theme.Halo then Theme.Halo(glow, 8, 0.08) end
    frame.glow = glow
    frame.glass = Theme.Fill(frame, "window", self.GLASS)
    Theme.Border(frame, "border")

    frame.round = self:MakeRound(frame)
    frame.round:SetPoint("RIGHT", frame, "RIGHT", -(RIM + self.PAD), 0)

    -- Dragging moves it, a fight or not: it has nothing the game guards.
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(f) f:StartMoving() end)
    frame:SetScript("OnDragStop", function(f)
        f:StopMovingOrSizing()
        if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end
        ShardTracker:SaveSpot()
    end)
    frame:SetScript("OnMouseUp", function(_, mouse)
        if mouse == "RightButton" then ShardTracker:Reset(true) end
    end)

    frame.slots = {}
    frame.buttons = {}
    self.frame = frame
    self:PaintRound()
    self:ApplySeeThrough()
    return frame
end

--------------------------------------------------------------------------------
-- See-through
--------------------------------------------------------------------------------

--- Is it see-through? Off unless the round button was clicked.
function ShardTracker:SeeThroughOn()
    return ns.db ~= nil and ns.db.shardTrackerSeeThrough == true
end

--- The round button: flips See-Through on or off.
function ShardTracker:FlipSeeThrough()
    if not ns.db then return end
    ns.db.shardTrackerSeeThrough = not self:SeeThroughOn()
    self:PaintRound()
    self:ApplySeeThrough()
end

--- The round button, like Farmer's Grind to 60 panel's: a ring, empty
--- while off and with its left half gold while see-through
--- (HouseKit.SeeMark, 2026-12-21).
function ShardTracker:MakeRound(parent)
    local Theme = ns.Theme
    local size = self.ROUND
    local round = CreateFrame("Button", nil, parent)
    round:SetSize(size, size)
    round.back = round:CreateTexture(nil, "ARTWORK")
    round.back:SetAllPoints()
    round.back:SetTexture(ROUND_ART)
    round.back:SetVertexColor(Theme.Unpack("border"))
    round.face = round:CreateTexture(nil, "ARTWORK", nil, 1)
    round.face:SetPoint("CENTER")
    round.face:SetSize(size - 3, size - 3)
    round.face:SetTexture(ROUND_ART)
    round.face:SetVertexColor(Theme.Unpack("glass"))
    round.half = round:CreateTexture(nil, "ARTWORK", nil, 2)
    round.half:SetPoint("LEFT", round.face, "LEFT", 0, 0)
    round.half:SetSize((size - 3) / 2, size - 3)
    round.half:SetTexture(ROUND_ART)
    pcall(round.half.SetTexCoord, round.half, 0, 0.5, 0, 1)
    if ns.HouseKit and ns.HouseKit.SeeMark then ns.HouseKit.SeeMark(round, size) end
    round:SetScript("OnClick", function() ShardTracker:FlipSeeThrough() end)
    round:SetScript("OnEnter", function(b)
        b.back:SetVertexColor(Theme.Unpack("accent"))
        if not GameTooltip then return end
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:AddLine(L["See-Through:"], Theme.Unpack("heading"))
        GameTooltip:Show()
    end)
    round:SetScript("OnLeave", function(b)
        b.back:SetVertexColor(Theme.Unpack("border"))
        if GameTooltip then GameTooltip:Hide() end
    end)
    return round
end

function ShardTracker:PaintRound()
    local round = self.frame and self.frame.round
    if not round then return end
    local on = self:SeeThroughOn()
    local kit = ns.HouseKit
    if kit and kit.PaintSee then
        kit.PaintSee(round, on)
    else
        round.half:SetVertexColor(ns.Theme.Unpack(on and "accentHi" or "accent"))
        round.half:SetAlpha(on and 1 or 0.75)
    end
end

--- Thin glass while see-through and the mouse is off the bar; full glass
--- otherwise. Looks for the mouse only while see-through and shown.
function ShardTracker:ApplySeeThrough()
    local frame = self.frame
    if not frame then return end
    local see = self:SeeThroughOn()
    if see then
        if not rawget(frame, "looking") then
            frame.looking = true
            local waited = 0
            frame:SetScript("OnUpdate", function(f, elapsed)
                waited = waited + (elapsed or 0)
                if waited < ShardTracker.LOOK then return end
                waited = 0
                ShardTracker:SetSolid(ShardTracker.MouseOn(f))
            end)
        end
    elseif rawget(frame, "looking") then
        frame.looking = nil
        frame:SetScript("OnUpdate", nil)
    end
    frame.solid = nil
    self:SetSolid(not see or self.MouseOn(frame))
end

--- Is the mouse over the bar?
function ShardTracker.MouseOn(frame)
    if type(MouseIsOver) ~= "function" then return false end
    local ok, on = pcall(MouseIsOver, frame)
    return ok and on == true
end

--- Full glass (`solid`) or thin. Only does work when it changes.
function ShardTracker:SetSolid(solid)
    local frame = self.frame
    if not frame then return end
    solid = solid and true or false
    if rawget(frame, "solid") == solid then return end
    frame.solid = solid
    frame.glass:SetAlpha(solid and 1 or self.SEE_GLASS)
    frame.glow:SetAlpha(solid and 1 or 0)
end

--- One slot: icon in a thin border, its count beside it, and its glows.
function ShardTracker:MakeSlot(index)
    local frame = self.frame
    local slot = CreateFrame("Frame", nil, frame)
    slot:SetSize(self.SLOT, self.HEIGHT - (self.RIM + 2) * 2)
    slot:EnableMouse(true)

    -- The violet halo behind the shard, and the gold ring a rise flashes.
    local halo = slot:CreateTexture(nil, "BORDER", nil, 1)
    halo:SetTexture(GLOW_ART)
    pcall(halo.SetBlendMode, halo, "ADD")
    halo:SetSize(self.ICON + 14, self.ICON + 14)
    halo:SetAlpha(0)
    slot.halo = halo
    slot.haloBreathe = Breathing(halo, 0.4, self.BREATHE * 1.25)

    -- The thin border round the icon: `border`, red while shards run low.
    local frameTex = slot:CreateTexture(nil, "BORDER", nil, 2)
    frameTex:SetSize(self.ICON, self.ICON)
    frameTex:SetPoint("LEFT", slot, "LEFT", 0, 0)
    frameTex:SetColorTexture(ns.Theme.Unpack("border"))
    halo:SetPoint("CENTER", frameTex, "CENTER")
    local well = slot:CreateTexture(nil, "BORDER", nil, 3)
    well:SetPoint("TOPLEFT", frameTex, "TOPLEFT", 1, -1)
    well:SetPoint("BOTTOMRIGHT", frameTex, "BOTTOMRIGHT", -1, 1)
    well:SetColorTexture(ns.Theme.Unpack("glassAlt"))
    local icon = slot:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", well, "TOPLEFT")
    icon:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT")
    pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92)
    slot.icon, slot.iconFrame = icon, frameTex

    local ring = slot:CreateTexture(nil, "OVERLAY", nil, 1)
    ring:SetTexture(GLOW_ART)
    pcall(ring.SetBlendMode, ring, "ADD")
    ring:SetPoint("CENTER", frameTex, "CENTER")
    ring:SetSize(self.ICON, self.ICON)
    ring:SetVertexColor(1, 0.85, 0.4)
    ring:SetAlpha(0)
    slot.ring = ring

    local count = slot:CreateFontString(nil, "OVERLAY")
    slot.count = count
    self:SetCountSize(slot, 1)
    count:SetPoint("LEFT", frameTex, "RIGHT", 5, 0)
    count:SetShadowOffset(1, -1)
    count:SetShadowColor(0, 0, 0, 1)

    -- The small line under the Soulstone's time: who has it.
    local sub = slot:CreateFontString(nil, "OVERLAY")
    pcall(sub.SetFont, sub, (ns.Theme and ns.Theme.FONT) or [[Fonts\FRIZQT__.TTF]], self.SUB_SIZE, "")
    sub:SetPoint("TOPLEFT", count, "BOTTOMLEFT", 0, -1)
    sub:SetShadowOffset(1, -1)
    sub:SetShadowColor(0, 0, 0, 1)
    sub:SetTextColor(ns.Theme.Unpack("muted"))
    sub:Hide()
    slot.sub = sub

    -- The gold dot while the Soulstone is on someone.
    local dotGlow = slot:CreateTexture(nil, "OVERLAY", nil, 2)
    dotGlow:SetTexture(GLOW_ART)
    pcall(dotGlow.SetBlendMode, dotGlow, "ADD")
    dotGlow:SetSize(10, 10)
    dotGlow:SetPoint("CENTER", frameTex, "TOPRIGHT", -1, -1)
    dotGlow:SetVertexColor(1, 0.85, 0.4)
    local dot = slot:CreateTexture(nil, "OVERLAY", nil, 3)
    dot:SetSize(4, 4)
    dot:SetPoint("CENTER", dotGlow, "CENTER")
    dot:SetColorTexture(1, 0.88, 0.5, 1)
    slot.dot, slot.dotGlow = dot, dotGlow
    dot:Hide()
    dotGlow:Hide()

    -- Drags and right-clicks on a slot are the tracker's.
    slot:RegisterForDrag("LeftButton")
    slot:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
    slot:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)
    slot:SetScript("OnMouseUp", function(_, mouse)
        if mouse == "RightButton" then ShardTracker:Reset(true) end
    end)
    slot:SetScript("OnEnter", function(s) ShardTracker:ShowTooltip(s) end)
    slot:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    slot.index = index
    frame.slots[index] = slot
    return slot
end

function ShardTracker:SetCountSize(slot, scale)
    local font = (ns.Theme and ns.Theme.FONT) or [[Fonts\FRIZQT__.TTF]]
    pcall(slot.count.SetFont, slot.count, font,
        math.max(8, math.floor(self.COUNT_SIZE * scale + 0.5)), "OUTLINE")
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

local function CountText(count)
    if count == nil then return "?" end
    return tostring(count)
end

--- Minutes left, rounded up, as the slot shows them ("18 min").
function ShardTracker.MinutesText(seconds)
    return L.Format("%d min", math.max(1, math.ceil(seconds / 60)))
end

-- The width its words need, never cut: the larger of the two reads.
local function TextWidth(text)
    local most = 0
    for _, name in ipairs({ "GetUnboundedStringWidth", "GetStringWidth" }) do
        local fn = text[name]
        local ok, width = false, nil
        if type(fn) == "function" then ok, width = pcall(fn, text) end
        if ok and type(width) == "number" and width > most then most = width end
    end
    return most
end

--- A slot's width for words this wide: icon, room, words, room.
function ShardTracker.SlotWidth(words)
    local self = ShardTracker
    return math.max(self.SLOT, math.ceil(self.ICON + 5 + (words or 0) + 6))
end

--- Paint one slot for what it holds now; animate what changed.
function ShardTracker:Paint(slot, data, index)
    local kind
    for _, k in ipairs(self.KINDS) do if k.key == data.key then kind = k end end
    local old = rawget(slot, "data")
    slot.data = data
    slot.kind = kind

    slot.icon:SetTexture(ItemIcon(kind))
    pcall(slot.icon.SetDesaturated, slot.icon, data.empty and true or false)

    local textR, textG, textB = ns.Theme.Unpack("text")
    local textAlpha = 1
    if data.low then
        textR, textG, textB = unpack(self.RED)
        slot.iconFrame:SetColorTexture(self.RED[1], self.RED[2], self.RED[3], 1)
    else
        if data.empty then
            textR, textG, textB = ns.Theme.Unpack("muted")
            textAlpha = 0.6
        end
        slot.iconFrame:SetColorTexture(ns.Theme.Unpack("border"))
    end
    local text = CountText(data.count)
    local subText
    if data.key == "soul" and data.onSomeone then
        if data.left then
            text = self.MinutesText(data.left)
            textR, textG, textB = unpack(data.left < self.LOW_TIME and self.ORANGE or self.GREEN)
        end
        if data.holder then subText = L.Format("On %s", data.holder) end
    elseif data.ready then
        text = L["Ready"]
    end
    slot.count:SetText(text)
    slot.count:SetTextColor(textR, textG, textB)
    slot.count:SetAlpha(textAlpha)
    -- Over the holder's name when there is one, else in the middle. A dip
    -- moves it from this place and back to it.
    slot.countPoint, slot.countY = subText and "BOTTOMLEFT" or "LEFT", subText and -1 or 0
    self:PlaceCount(slot, 0)
    slot.sub:SetText(subText or "")
    slot.sub:SetShown(subText ~= nil)

    -- Wide enough for its words, never cut: a whole name grows the slot.
    local words = math.max(TextWidth(slot.count), subText and TextWidth(slot.sub) or 0)
    slot:SetWidth(self.SlotWidth(words))

    -- The halo: violet behind the shard, red when shards run low.
    local level = Level()
    if data.key == "shards" then
        local c = data.low and self.RED or self.VIOLET
        slot.halo:SetVertexColor(c[1], c[2], c[3])
        slot.halo:SetAlpha(level == "off" and 0.55 or 0.8)
        local breathe = rawget(slot, "haloBreathe")
        if breathe then pcall(level == "full" and breathe.Play or breathe.Stop, breathe) end
    else
        slot.halo:SetAlpha(0)
    end

    slot.dot:SetShown(data.onSomeone and true or false)
    slot.dotGlow:SetShown(data.onSomeone and true or false)

    -- What moved since the last look.
    if old and old.key == data.key and type(old.count) == "number" and type(data.count) == "number" then
        if data.count > old.count then
            self:Pop(slot)
        elseif data.count < old.count then
            self:Dip(slot)
        end
    end
end

--- Put a slot's words at their place, `drop` lower (a dip's depth).
function ShardTracker:PlaceCount(slot, drop)
    slot.count:ClearAllPoints()
    slot.count:SetPoint(rawget(slot, "countPoint") or "LEFT", slot.iconFrame, "RIGHT", 5,
        (rawget(slot, "countY") or 0) + (drop or 0))
end

--- A count going up: it grows and settles, with a gold ring.
function ShardTracker:Pop(slot)
    local Motion = ns.Motion
    if Level() == "off" or not (Motion and Motion.Run) then return end
    Motion:Run(slot.count, "pop", 0.45, function(p)
        ShardTracker:SetCountSize(slot, 1 + 0.35 * math.sin(math.pi * p))
    end, { ease = false, done = function() ShardTracker:SetCountSize(slot, 1) end })
    Motion:Run(slot.ring, "ring", 0.6, function(p)
        local size = ShardTracker.ICON * (1 + 1.2 * p)
        slot.ring:SetSize(size, size)
        slot.ring:SetAlpha(0.9 * (1 - p))
    end)
end

--- A count going down: it drops a little and comes back.
function ShardTracker:Dip(slot)
    local Motion = ns.Motion
    if Level() == "off" or not (Motion and Motion.Run) then return end
    Motion:Run(slot.count, "dip", 0.4, function(p)
        ShardTracker:PlaceCount(slot, -4 * math.sin(math.pi * p))
    end, { ease = false, done = function() ShardTracker:PlaceCount(slot, 0) end })
end

--- A slot that appeared slides in from below, once.
function ShardTracker:SlideIn(slot)
    local Motion = ns.Motion
    if Level() == "off" or not (Motion and Motion.Run) then
        slot:SetAlpha(1)
        return
    end
    Motion:Run(slot, "slide", 0.35, function(p)
        slot:SetAlpha(p)
        slot:ClearAllPoints()
        slot:SetPoint("LEFT", ShardTracker.frame, "LEFT", slot.x, -8 * (1 - p))
    end, { done = function()
        slot:ClearAllPoints()
        slot:SetPoint("LEFT", ShardTracker.frame, "LEFT", slot.x, 0)
    end })
end

--- Read and draw. Hides it when it should not show.
function ShardTracker:Refresh()
    local slots = self:Slots()
    if not slots then
        if self.frame then
            self.frame:Hide()
            self:UpdateButtons()
        end
        return false
    end
    local frame = self:Build()
    local RIM, PAD = self.RIM, self.PAD
    local x = RIM + PAD
    for index, data in ipairs(slots) do
        if index > 1 then x = x + self.GAP end
        local slot = frame.slots[index] or self:MakeSlot(index)
        local fresh = not rawget(slot, "placed") or rawget(slot, "key") ~= data.key
        -- A wider slot before it (a holder's name) moves it along.
        local moved = not fresh and rawget(slot, "x") ~= x
        slot.x = x
        slot.key = data.key
        self:Paint(slot, data, index)
        x = x + (slot:GetWidth() or self.SLOT)
        slot:Show()
        if fresh or moved then
            slot.placed = true
            slot:ClearAllPoints()
            slot:SetPoint("LEFT", frame, "LEFT", slot.x, 0)
            -- Slide in only when a slot joins a tracker already showing.
            if fresh and frame:IsShown() and index > 1 then self:SlideIn(slot) end
        end
    end
    for index = #slots + 1, #frame.slots do
        frame.slots[index]:Hide()
        frame.slots[index].placed = nil
        frame.slots[index].data = nil
    end
    frame:SetWidth(x + self:TailWidth())

    if not frame:IsShown() then
        self:ApplyScale()
        self:Place()
        frame:Show()
    end
    self:Glow()
    self:UpdateButtons()
    self:Tick(slots)
    return true
end

--- The bar's width after its last slot: room, the round button, the edge.
function ShardTracker:TailWidth()
    return self.PAD + self.ROUND + self.PAD + self.RIM
end

--- While the Soulstone's time shows, look again when its minute turns
--- over. One timer at a time; none while no time shows.
function ShardTracker:Tick(slots)
    local left
    for _, data in ipairs(slots or {}) do
        if data.key == "soul" and data.left then left = data.left end
    end
    if not left or self.ticking or not (C_Timer and C_Timer.After) then return end
    local wait = left % 60
    if wait < 1 then wait = wait + 60 end
    self.ticking = true
    C_Timer.After(wait + 0.1, function()
        ShardTracker.ticking = nil
        if ShardTracker.frame and ShardTracker.frame:IsShown() then ShardTracker:Refresh() end
    end)
end

--- The soft glow round it, held still like Kills & Loot's.
function ShardTracker:Glow()
    local glow = self.frame and self.frame.glow
    if glow then glow:Show() end
end

--- One look a moment after a burst of events.
--- The group's buffs changed. In a raid they change all the time, and a
--- look reads every member's, so a burst of them waits GROUP_SETTLE seconds
--- as one. The warlock's own buffs and bags still look at once (Soon).
ShardTracker.GROUP_SETTLE = 2

function ShardTracker:SoonGroup()
    if self.groupPending then return end
    if not (C_Timer and C_Timer.After) then
        self:Soon()
        return
    end
    self.groupPending = true
    C_Timer.After(self.GROUP_SETTLE, function()
        ShardTracker.groupPending = nil
        ShardTracker:Soon()
    end)
end

function ShardTracker:Soon()
    if self.pending then return end
    if not (C_Timer and C_Timer.After) then
        self:Refresh()
        return
    end
    self.pending = true
    C_Timer.After(self.SETTLE, function()
        ShardTracker.pending = nil
        ShardTracker:Refresh()
    end)
end

--------------------------------------------------------------------------------
-- Clicking a stone
--------------------------------------------------------------------------------

local function InCombat()
    if type(InCombatLockdown) ~= "function" then return false end
    local ok, locked = pcall(InCombatLockdown)
    return ok and locked == true
end
ShardTracker.InCombat = InCombat

-- What /use and /equip are given: the item's name when the client knows
-- it, else its item string.
local function ItemText(id)
    local name
    if C_Item and type(C_Item.GetItemNameByID) == "function" then
        local ok, value = pcall(C_Item.GetItemNameByID, id)
        if ok and type(value) == "string" and value ~= "" then name = value end
    end
    return name or ("item:" .. id)
end

--- What a click on a stone's slot does now: { type, item, spell,
--- macrotext, words }, words being the hover's last line. Nil for Soul
--- Shards, which are a count only.
function ShardTracker:ActionFor(data)
    local Stones = ns.Stones
    if not (Stones and data) then return nil end
    local function Make(spells)
        local id = Stones.BestKnown(spells)
        if not id then return { words = nil } end
        return { type = "spell", spell = Stones.SpellName(id) or id,
            words = L["Click to make one. Uses 1 shard."] }
    end
    -- Held in the off hand where the game lets it be (Classic), else used
    -- from the bags (Forever's Firestone and Spellstone).
    local function UseOrHold(best)
        if Stones.CanHold(best) then
            return { type = "macro", macrotext = "/equip " .. ItemText(best),
                words = L["Click to hold it in your off hand."] }
        end
        return { type = "item", item = "item:" .. best, words = L["Click to use it."] }
    end
    if data.key == "health" then
        local best = Stones.BestOf(Stones.HEALTHSTONES)
        if best then
            return { type = "item", item = "item:" .. best, words = L["Click to use it."] }
        end
        return Make(Stones.HEALTH_SPELLS)
    elseif data.key == "soul" then
        local best = Stones.BestOf(Stones.SOULSTONES)
        if best then
            return { type = "macro",
                macrotext = "/use [@target,help,nodead][@player] " .. ItemText(best),
                words = L["Click to put it on your target, or on you."] }
        end
        return Make(Stones.SOUL_SPELLS)
    elseif data.key == "fire" then
        local held = Stones:HeldFirestone()
        local best = Stones.BestOf(Stones.FIRESTONES, held)
        if best then return UseOrHold(best) end
        if held then return { words = L["You are holding one."] } end
        return Make(Stones.FIRE_SPELLS)
    elseif data.key == "spell" then
        local best = Stones.BestOf(Stones.SPELLSTONES)
        if best then return UseOrHold(best) end
        return Make(Stones.SPELL_SPELLS)
    end
    return nil
end

--- The secure button over one slot, made once.
function ShardTracker:ButtonFor(index)
    local frame = self.frame
    local button = frame.buttons[index]
    if button then return button end
    local ok, made = pcall(CreateFrame, "Button", "BlackthornesPetsShardTrackerStone" .. index,
        UIParent, "SecureActionButtonTemplate")
    if not (ok and made) then return nil end
    button = made
    button:SetFrameStrata(frame:GetFrameStrata())
    button:RegisterForClicks("LeftButtonUp")
    -- Cast on the mouse going up, so a drag does not cast first.
    button:SetAttribute("useOnKeyDown", false)

    local light = button:CreateTexture(nil, "HIGHLIGHT")
    light:SetAllPoints(button)
    light:SetColorTexture(1, 0.82, 0.3, 0.16)
    pcall(light.SetBlendMode, light, "ADD")
    local edge = button:CreateTexture(nil, "HIGHLIGHT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetPoint("BOTTOMRIGHT")
    edge:SetHeight(1)
    edge:SetColorTexture(1, 0.85, 0.4, 0.9)

    -- Drags and right-clicks are still the plaque's.
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
    button:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)
    button:HookScript("OnMouseUp", function(_, mouse)
        if mouse == "RightButton" then ShardTracker:Reset(true) end
    end)
    button:SetScript("OnEnter", function(b)
        local slot = frame.slots[index]
        if slot then ShardTracker:ShowTooltip(slot, b) end
    end)
    button:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    button:Hide()
    frame.buttons[index] = button
    self:WatchFightEnd()
    return button
end

--- Once a stone has a button, a fight's end is always heard, the tracker
--- on or off: switched off in a fight, its buttons can only go then.
function ShardTracker:WatchFightEnd()
    if self.watchingFights then return end
    self.watchingFights = true
    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function()
        if ShardTracker.buttonsWaiting then ShardTracker:UpdateButtons() end
    end)
end

local ATTRIBUTES = { "type", "item", "spell", "macrotext" }

--- Where a slot rests on screen: its left and bottom. Worked out from the
--- bar, not read off the slot, since a slot sliding in is drawn 8 lower
--- for a moment and its button was once laid there.
function ShardTracker:SlotSpot(slot)
    local frame = self.frame
    local ok, left, bottom = pcall(function()
        return frame:GetLeft() + slot.x, frame:GetBottom() + (frame:GetHeight() - slot:GetHeight()) / 2
    end)
    if ok and type(left) == "number" and type(bottom) == "number" then return left, bottom end
    return slot:GetLeft(), slot:GetBottom()
end

--- Set each stone's button for what a click does now, and lay it over its
--- slot. Out of combat only; in a fight it waits, and a button whose slot
--- may have moved goes see-through until then.
function ShardTracker:UpdateButtons()
    local frame = self.frame
    if not frame then return end
    if InCombat() then
        self.buttonsWaiting = true
        for _, button in pairs(frame.buttons) do
            local slot = frame.slots[button.index or 0]
            local spot = slot and slot:IsShown() and frame:IsShown()
                and { self:SlotSpot(slot) }
            local was = rawget(button, "spot")
            if not (spot and was and spot[1] == was[1] and spot[2] == was[2]) then
                pcall(button.SetAlpha, button, 0)
            end
        end
        return
    end
    self.buttonsWaiting = nil
    local scale = frame:GetScale() or 1
    local clicks = self:ClicksOn()
    for index, slot in ipairs(frame.slots) do
        local data = rawget(slot, "data")
        local action = clicks and frame:IsShown() and slot:IsShown() and data and self:ActionFor(data)
        local button = action and self:ButtonFor(index)
        if button then
            button.index = index
            button.action = action
            for _, key in ipairs(ATTRIBUTES) do button:SetAttribute(key, action[key]) end
            button:SetScale(scale)
            button:SetFrameLevel((frame:GetFrameLevel() or 1) + 20)
            button:SetSize(slot:GetWidth(), slot:GetHeight())
            button:ClearAllPoints()
            local left, bottom = self:SlotSpot(slot)
            if type(left) == "number" and type(bottom) == "number" then
                button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
            else
                button:SetPoint("CENTER", slot, "CENTER")
            end
            button.spot = { left, bottom }
            button:SetAlpha(1)
            button:Show()
        elseif frame.buttons[index] then
            local stale = frame.buttons[index]
            stale.action = nil
            for _, key in ipairs(ATTRIBUTES) do stale:SetAttribute(key, nil) end
            stale:Hide()
        end
    end
    for index, button in pairs(frame.buttons) do
        if not frame.slots[index] or not frame.slots[index]:IsShown() then button:Hide() end
    end
end

--------------------------------------------------------------------------------
-- The hover
--------------------------------------------------------------------------------

function ShardTracker:ShowTooltip(slot, owner)
    local data, kind = slot.data, slot.kind
    if not (data and kind and GameTooltip) then return end
    GameTooltip:SetOwner(owner or slot, "ANCHOR_BOTTOM")
    GameTooltip:AddLine(kind.title, 1, 0.82, 0.3)
    local gold = self.GOLD
    if GameTooltip.AddDoubleLine then
        GameTooltip:AddDoubleLine(L["In your bags"], CountText(data.count),
            0.9, 0.9, 0.9, gold[1], gold[2], gold[3])
    else
        GameTooltip:AddLine(L["In your bags"] .. "  " .. CountText(data.count))
    end
    if data.key == "soul" and data.onSomeone and ns.Stones then
        local name = ns.Stones:SoulstoneHolderName()
        if name then GameTooltip:AddLine(L.Format("On %s", name), 1, 1, 1) end
    end
    local action = owner and rawget(owner, "action")
    if action and action.words then
        GameTooltip:AddLine(action.words, 0.4, 0.9, 0.4, true)
    end
    GameTooltip:AddLine(L["Drag to move it. Right-click to put it back."], 0.5, 0.5, 0.5, true)
    GameTooltip:Show()
end

--------------------------------------------------------------------------------
-- Place and size
--------------------------------------------------------------------------------

--- The size picked: 75, 100 or 125.
function ShardTracker:Size()
    local size = ns.db and ns.db.shardTrackerScale
    for _, allowed in ipairs(self.SIZES) do
        if size == allowed then return size end
    end
    return 100
end

function ShardTracker:SetSize(size)
    if not ns.db then return end
    local fits = false
    for _, allowed in ipairs(self.SIZES) do if size == allowed then fits = true end end
    if not fits then size = 100 end
    ns.db.shardTrackerScale = size ~= 100 and size or nil
    if self.frame then
        self:ApplyScale()
        self:Place()
        self:UpdateButtons()
    end
end

function ShardTracker:ApplyScale()
    if self.frame then self.frame:SetScale(self:Size() / 100) end
end

--- The spot the player dragged it to, or nil.
function ShardTracker:Spot()
    local x, y = ns.db and ns.db.shardTrackerX, ns.db and ns.db.shardTrackerY
    if type(x) == "number" and type(y) == "number" then return x, y end
    return nil
end

--- Where it sits: the spot kept in screen units, so a new size keeps it.
function ShardTracker:Place()
    local frame = self.frame
    if not frame then return end
    frame:ClearAllPoints()
    local scale = self:Size() / 100
    local x, y = self:Spot()
    if x then
        frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    else
        -- Never dragged: the next free place on the shared top shelf.
        local sw = ns.SharedWindow
        local placed = sw and sw.ShelfPlace and sw.ShelfPlace(frame, "shards.pets", {
            free = function() return ShardTracker:Spot() == nil end,
            place = function() ShardTracker:Place() end,
        })
        if not placed then
            frame:SetPoint("TOP", UIParent, "TOP", 0, self.FIRST_Y / scale)
        end
    end
end

--- Keep where it was dropped, as its bottom left on UIParent.
function ShardTracker:SaveSpot()
    local frame = self.frame
    if not (frame and ns.db) then return end
    local ok, left, bottom, scale = pcall(function()
        return frame:GetLeft(), frame:GetBottom(),
            frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    end)
    if not (ok and type(left) == "number" and type(bottom) == "number" and type(scale) == "number") then
        return
    end
    ns.db.shardTrackerX, ns.db.shardTrackerY = left * scale, bottom * scale
    self:Place()
    self:UpdateButtons()
end

--- Back to its first spot.
function ShardTracker:Reset(quiet)
    if not ns.db then return end
    ns.db.shardTrackerX, ns.db.shardTrackerY = nil, nil
    self:Place()
    self:UpdateButtons()
    if not quiet then ns.Print(L["Shard tracker is back in its first spot."]) end
end

--------------------------------------------------------------------------------
-- On and off
--------------------------------------------------------------------------------

local function OnAura(_, _, unit)
    if type(unit) ~= "string" then return end
    if not (ShardTracker.frame and ShardTracker.frame:IsShown()) then return end
    if unit == "player" then
        ShardTracker:Soon()
    elseif unit:find("^party%d") or unit:find("^raid%d") then
        ShardTracker:SoonGroup()
    end
end

--- Listen only while it is turned on, so nobody else pays for it.
function ShardTracker:Listen(on)
    if on and not self.listening then
        self.listening = true
        local function Look() ShardTracker:Soon() end
        for _, event in ipairs({ "BAG_UPDATE_DELAYED", "LEARNED_SPELL_IN_TAB", "SPELLS_CHANGED",
            "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED" }) do
            ns.RegisterEvent(self, event, Look)
        end
        ns.RegisterEvent(self, "UNIT_AURA", OnAura)
    elseif not on and self.listening then
        self.listening = nil
        if ns.UnregisterEvent then
            for _, event in ipairs({ "BAG_UPDATE_DELAYED", "LEARNED_SPELL_IN_TAB", "SPELLS_CHANGED",
                "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED",
                "UNIT_AURA" }) do
                ns.UnregisterEvent(self, event)
            end
        end
    end
end

--- Does a click on a stone make it or use it? Click to Make Stones.
function ShardTracker:ClicksOn()
    return ns.db ~= nil and ns.db.shardTrackerClicks == true
end

--- Once: a player who had the tracker on before Click to Make Stones came
--- keeps clicking; everyone else starts with it off.
function ShardTracker:ClicksStart()
    if ns.db and ns.db.shardTrackerClicks == nil then
        ns.db.shardTrackerClicks = ns.db.shardTracker == true
    end
end

--- Tick or untick Click to Make Stones. In a fight the buttons wait.
function ShardTracker:SetClicks(on)
    if not ns.db then return end
    ns.db.shardTrackerClicks = on and true or false
    self:UpdateButtons()
end

--- Turn it on or off, from Settings or /bpet tracker.
function ShardTracker:Set(on)
    ns.db.shardTracker = on and true or false
    self:Listen(on)
    self:Refresh()
end

function ShardTracker:OnEnable()
    self:ClicksStart()
    if self:IsOn() then
        self:Listen(true)
        self:Soon()
    end
end

ns.RegisterCommand("tracker", L["show your soul shards and stones on screen (on, off, reset)"], function(rest)
    local word = (rest or ""):lower():match("^%s*(%S*)")
    if word == "reset" then
        ShardTracker:Reset()
        return
    end
    local on
    if word == "on" then
        on = true
    elseif word == "off" then
        on = false
    else
        on = not ShardTracker:IsOn()
    end
    ShardTracker:Set(on)
    if ns.SettingsUI and ns.SettingsUI.Refresh then pcall(ns.SettingsUI.Refresh, ns.SettingsUI) end
    ns.Print(on and L["Shard tracker: on."] or L["Shard tracker: off."])
end)
