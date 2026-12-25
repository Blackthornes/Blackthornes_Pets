-- Blackthornes Pets -- UI/MainWindow.lua
-- The pets window: the pet that is out and how it is doing, and what a
-- hunter's pet or a warlock's demon can learn next.
--
-- It is what a click on the minimap button and a bare /bpet open. Built like
-- the settings window (same header, palette and row heights) so the two read
-- as one set, and like Equipment's gear window, which is the same shape.

local ADDON, ns = ...
local L = ns.L

local UI = ns.NewModule("UI")

local Theme = ns.Theme
local Widgets = ns.Widgets

--- Is the game holding secure frames still (a fight)?
local function InCombat()
    if type(InCombatLockdown) ~= "function" then return false end
    local ok, locked = pcall(InCombatLockdown)
    return ok and locked == true
end

local PADDING = 18

--- How far in from the right edge the version sits: clear of the size grip
--- in the corner in the glass look (UI/GlassLook.lua).
local function VersionInset()
    local Glass = ns.GlassLook
    local room = Glass and type(Glass.GripRoom) == "function" and Glass.GripRoom() or 0
    return math.max(PADDING, room)
end
-- From the window's top to the gold rule under the header row.
local HEADER = 44
-- The metal rim sits on the window's edge and reaches this far inward, with
-- room to spare (UI/Titanforged.lua).
local EDGE_PAD = 11
-- As wide as the other tabs (UI/PetsTabs.lua), so the window keeps its
-- size as the tabs are clicked.
local WIDTH = ns.PetsTabs and ns.PetsTabs.WIDTH or 820
-- The least the Pet tab asks for. The window is the other tabs' height
-- when that is more, and the stall and the lines fill it.
local HEIGHT = 430

-- The bold look (the owner said build it from a mockup, 2026-12-02): the
-- pet stands in a lit stall on the left, as the game draws it, with its
-- name, mood, loyalty and experience under it on a dark fade. Right of it,
-- with no boxes: the Next Step line, the food, how it fights and its skills
-- as the game's icons. A warlock's demon stands in the stall the same way.
local GAP = 10
-- The stall: about a third of the window, the whole height under the top
-- line.
local STALL = 300
-- The lines right of the stall start this far past it.
local SIDE_GAP = 20
-- The name, level, mood and experience under the pet: the dark fade is
-- this much taller than the words, so the pet's feet fade into it.
local FADE_EXTRA = 50
-- The round frame the pet's picture sits in when the game gives no model.
local FALLBACK = 96
-- The experience bar under the pet.
local XP_BAR = 6
-- The food line: the icon and its name.
local FOOD_LINE = 40
-- The space under the lines for the version and the footer.
local FOOT = 30
-- The Next Step line (the owner said build it from a mockup, 2026-11-26):
-- one line with a gold edge down its left, two when it has a second line.
local NEXT_HEIGHT = 44
local NEXT_ONE = 30
-- How a drag turns the pet: radians a pixel, and where it starts, turned a
-- little toward you.
local TURN_SPEED = 0.012
local TURN_START = 0.6

-- Loyalty's six levels, by the name C_PetInfo.GetPetLoyalty gives (it
-- gives no number). The German names are the classic client's. In any
-- language, a name the stable has shown with its number is known too
-- (MyPets.LoyaltyLevel); a name in neither shows as words alone, with no
-- gems.
local LOYALTY_LEVELS = {
    { "rebellious", "rebellisch" },
    { "unruly", "widerspenstig", "aufsässig" },
    { "submissive", "unterwürfig" },
    { "dependable", "zuverlässig" },
    { "faithful", "treu", "loyal" },
    { "best friend", "bester freund" },
}

--- 1 to 6 for a loyalty name, or nil when it is not one we know.
function UI.LoyaltyLevel(name)
    if type(name) ~= "string" then return nil end
    local lower = name:lower()
    for level, names in ipairs(LOYALTY_LEVELS) do
        for _, known in ipairs(names) do
            if lower == known then return level end
        end
    end
    if ns.MyPets and ns.MyPets.LoyaltyLevel then return ns.MyPets.LoyaltyLevel(name) end
    return nil
end

-- The status values, by key, and which card each one sits in. `rows` keeps
-- the label and value of every one, so the tests and the food check can read
-- what is shown.
local FIGHT_ROWS = {
    { key = "health", label = L["Health:"] },
    { key = "speed", label = L["Attack Speed:"] },
    { key = "attackPower", label = L["Attack Power:"] },
    { key = "armor", label = L["Armor:"] },
    { key = "resistances", label = L["Resistances:"] },
}

--------------------------------------------------------------------------------
-- Construction
--------------------------------------------------------------------------------

function UI:Build()
    if self.frame then return self.frame end

    local frame = CreateFrame("Frame", "BlackthornesPetsWindow", UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")

    Theme.Fill(frame, "window")

    -- The house frame (UI/Titanforged.lua): a gold rim with corner gems, the
    -- paw in a round portrait, the name in its top left corner and a red
    -- close gem.
    if ns.Titanforged then
        local dress = {
            title = "Blackthornes Pets",
            portrait = true,
            close = function() UI:Hide() end,
        }
        if ns.PetsTabs then ns.PetsTabs.DressOptions(dress) end
        local trim = ns.Titanforged:Dress(frame, dress)
        self.trim = trim

        -- Kept on the screen whole: the portrait and plate reach out past
        -- the top left, and the corner gems past every edge.
        local left, right, top, bottom = ns.Titanforged.Reach(trim)
        if frame.SetClampRectInsets then
            frame:SetClampRectInsets(-left, right, top, -bottom)
        end
    else
        Theme.Border(frame, "borderLit")
    end

    -- The fold gem beside the close gem folds the window down to its plate
    -- (UI/FoldWindow.lua, a player asked, 2026-10-24). The Feed button sits
    -- over the window but is not part of it, so in a fight, while it shows,
    -- the window stays open.
    if ns.FoldWindow then
        ns.FoldWindow:Add(frame, {
            key = "Main",
            canFold = function()
                local fighting = InCombatLockdown and InCombatLockdown()
                local feeding = (UI.feedButton and UI.feedButton:IsShown())
                    or (UI.nextFeedButton and UI.nextFeedButton:IsShown())
                return not (fighting and feeding)
            end,
            onToggle = function(folded)
                if folded then
                    UI:PlaceFeedButton(nil)
                    UI:ReleaseModel()
                else
                    UI:Refresh()
                end
            end,
        })
    end
    -- And left of it, the swap gem: it joins every Blackthornes addon into
    -- the one window (UI/SharedWindow.lua).
    if ns.SharedWindow and ns.SharedWindow.AddSwap then ns.SharedWindow.AddSwap(frame, "pets") end

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        UI:SavePosition()
    end)

    -- The house size grip under the bottom right corner (Widgets.WindowGrip),
    -- saved as `windowScale`.
    self.sizeGrip = Widgets.WindowGrip(frame, "windowScale", function()
        UI:SavePosition()
    end)

    -- Escape closes it, like the game's own windows.
    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, "BlackthornesPetsWindow")
    end

    self.frame = frame
    -- Pet, Compendium and Settings hang below it (UI/PetsTabs.lua).
    if ns.PetsTabs then ns.PetsTabs:Attach(self, "pet") end
    -- Inside the one window, it closes with this one.
    frame:HookScript("OnHide", function() if ns.PetsTabs then ns.PetsTabs:Closed(frame) end end)
    frame:HookScript("OnHide", function() if ns.Compendium then ns.Compendium:LetGoSoon() end end)
    self:BuildHeader()

    -- With no pet out: a faint gold paw (the house emblem, our own art) and
    -- the words under it, so the window is not a bare dark sheet.
    local paw = frame:CreateTexture(nil, "ARTWORK")
    paw:SetSize(96, 96)
    paw:SetPoint("CENTER", 0, 18)
    paw:SetTexture(([[Interface\AddOns\%s\Media\Frame\Emblem]]):format(ADDON))
    paw:SetVertexColor(Theme.Unpack("accent", 0.14))
    paw:Hide()
    self.emptyPaw = paw

    local empty = Theme.CreateLabel(frame, "normal", "muted", "CENTER")
    empty:SetPoint("TOP", paw, "BOTTOM", 0, -6)
    empty:SetText(L["No pet out."])
    self.emptyLabel = empty

    self:BuildStatus()
    self:BuildFeedButton()
    self:WatchStats()
    self:WatchModel()

    -- The Feed button lives outside the window (see BuildFeedButton), so it
    -- has to be told when the window goes.
    frame:HookScript("OnHide", function()
        UI:PlaceFeedButton(nil)
        -- The pet's model is let go while nothing shows it.
        UI:ReleaseModel()
    end)

    -- The installed version, small and faint in the bottom right corner,
    -- for every class, so a player can see at a glance which one they run.
    local version = Theme.CreateLabel(frame, "tiny", "dim", "RIGHT")
    version:SetPoint("BOTTOMRIGHT", -VersionInset(), 14)
    version:SetText(ns.VersionLabel())
    self.versionLabel = version

    local footer = Theme.CreateLabel(frame, "small", "muted")
    footer:SetPoint("BOTTOMLEFT", PADDING, 14)
    footer:SetPoint("BOTTOMRIGHT", version, "BOTTOMLEFT", -12, 0)
    self.footer = footer

    frame:Hide()
    return frame
end

--- The header row. The window's name is on the plate across the top edge
--- and the close gem sits on the top right corner (UI/Titanforged.lua), so
--- the row holds whose pets these are, clear of the portrait on the left.
--- Settings and the Compendium are tabs below the window now.
function UI:BuildHeader()
    local frame = self.frame

    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", EDGE_PAD, -EDGE_PAD)
    header:SetPoint("TOPRIGHT", -EDGE_PAD, -EDGE_PAD)
    header:SetHeight(HEADER - EDGE_PAD)

    -- A gold rule under it, bright at the left and fading out to the right.
    local rule = header:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    rule:SetHeight(1)
    if ns.GlassLook and type(ns.GlassLook.On) == "function" and ns.GlassLook.On() == true then
        -- In glass a faint etched line; the open tab's gold line is the one accent.
        rule:SetColorTexture(1, 1, 1, 0.08)
    else
        Theme.SetGradientAlpha(rule, "HORIZONTAL", "accent", 0.6, 0.05)
    end

    -- Whose pets these are ("Hunter", "Warlock") is no line of its own any
    -- more (the unified look, card 4): it shows on the portrait's hover.
    local subtitle = Theme.CreateLabel(header, "small", "muted")
    subtitle:SetPoint("LEFT", header, "LEFT", 48, -4)
    subtitle:Hide()
    self.subtitle = subtitle
    local portrait = CreateFrame("Frame", nil, header)
    portrait:SetPoint("TOPLEFT", -EDGE_PAD, EDGE_PAD)
    portrait:SetSize(48, 48)
    portrait:EnableMouse(true)
    portrait:SetScript("OnEnter", function(owner)
        local text = UI.subtitle and UI.subtitle:GetText()
        if not text or text == "" then return end
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:AddLine(text, 1, 1, 1)
        GameTooltip:Show()
    end)
    portrait:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.portraitHover = portrait
end

--------------------------------------------------------------------------------
-- The pet card's pieces
--------------------------------------------------------------------------------

--- Words without their colour codes, for measuring.
local function Bare(text)
    if type(text) ~= "string" then return "" end
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
UI.Bare = Bare

--- A bar in a dark well: `bar:Set(fraction)` eases its fill there.
local function CreateBar(parent, colorKey, height)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetHeight(height or 12)
    bar.background = Theme.Fill(bar, "well")
    Theme.Border(bar, "border", 0.9)

    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", 1, 1)
    fill:SetColorTexture(Theme.Unpack(colorKey))
    fill:SetWidth(1)
    bar.fill = fill

    -- A light along the top of the fill, so it reads as lit glass.
    local shine = bar:CreateTexture(nil, "OVERLAY")
    shine:SetPoint("TOPLEFT", fill, "TOPLEFT")
    shine:SetPoint("TOPRIGHT", fill, "TOPRIGHT")
    shine:SetHeight(math.max(math.floor((height or 12) / 2), 1))
    shine:SetColorTexture(1, 1, 1, 0.18)
    bar.shine = shine

    -- Fifths, like the game's own experience bar.
    for i = 1, 4 do
        local tick = bar:CreateTexture(nil, "OVERLAY", nil, 1)
        tick:SetPoint("TOP", bar, "TOPLEFT", 0, -1)
        tick:SetPoint("BOTTOM", bar, "BOTTOMLEFT", 0, 1)
        tick:SetWidth(1)
        -- In the glass look the bar reads as cut into parts.
        local Glass = ns.GlassLook
        if Glass and type(Glass.On) == "function" and Glass.On() == true then
            tick:SetColorTexture(0, 0, 0, 0.7)
        else
            tick:SetColorTexture(1, 1, 1, 0.08)
        end
        tick.fifth = i
        bar["tick" .. i] = tick
    end

    Theme.Halo(bar, 4, 0, colorKey)

    -- Kept here rather than on the frame: the fill as drawn, where it is
    -- going, and how wide the bar is.
    local shown, target, barWidth = 0, nil, 150

    local function Draw(fraction)
        shown = fraction
        local inner = math.max(barWidth - 2, 1)
        fill:SetWidth(math.max(math.floor(inner * fraction + 0.5), 1))
        fill:SetShown(fraction > 0)
        shine:SetShown(fraction > 0)
    end

    function bar:Set(fraction)
        fraction = math.min(math.max(tonumber(fraction) or 0, 0), 1)
        -- The window redraws on every pet event, so a bar that has not moved
        -- is left as it is.
        if target == fraction then return end
        target = fraction
        Theme.SetHalo(self, fraction > 0 and 0.25 or 0)
        local from = shown
        if ns.Motion then
            ns.Motion:Run(self, "fill", 0.35, function(p)
                Draw(from + (fraction - from) * p)
            end)
        else
            Draw(fraction)
        end
    end

    --- Where the bar is going, 0 to 1, or nil before it is first set.
    function bar:Fraction() return target end

    function bar:SetBarWidth(width)
        barWidth = width
        self:SetWidth(width)
        for i = 1, 4 do
            local x = math.floor(width * i / 5)
            self["tick" .. i]:SetPoint("TOP", self, "TOPLEFT", x, -1)
            self["tick" .. i]:SetPoint("BOTTOM", self, "BOTTOMLEFT", x, 1)
        end
        Draw(shown)
    end

    return bar
end

--- Plain words with a palette colour: what the old chips said, now with no
--- box round them. `words:Set(text, colorKey)` shows or hides them.
local function CreateWords(parent, size)
    local words = CreateFrame("Frame", nil, parent)
    words:SetHeight(16)
    words.label = Theme.CreateLabel(words, size or "small", "text")
    words.label:SetPoint("LEFT", 0, 0)

    function words:Set(text, colorKey)
        self:SetShown(text ~= nil)
        if not text then return end
        self.label:SetText(text)
        self.label:SetTextColor(Theme.Unpack(colorKey or "text"))
        self:SetWidth(math.ceil(Theme.TextWidth(size or "small", Bare(text))) + 2)
    end

    return words
end

--- A small gold diamond: a square turned a quarter, as the loyalty and
--- rank marks are drawn.
local function Diamond(parent, size, layer)
    local gem = parent:CreateTexture(nil, layer or "ARTWORK")
    gem:SetSize(size, size)
    gem:SetColorTexture(Theme.Unpack("border"))
    if gem.SetRotation then pcall(gem.SetRotation, gem, math.pi / 4) end
    return gem
end
UI.Diamond = Diamond

local MEDIA = ([[Interface\AddOns\%s\Media\Frame\]]):format(ADDON)

--- The stall's light: a dark floor, a warm glow round the pet, a soft cone
--- of light from the top and a shadow under its feet. Our own flat colours
--- and the house glow, drawn once.
local function LightStall(stall)
    stall.background = Theme.Fill(stall, "glassAlt")
    -- In the glass look the light is neutral, as the auction house's glass.
    local Glass = ns.GlassLook
    local neutral = Glass and type(Glass.On) == "function" and Glass.On() == true
    local lightKey = neutral and "text" or "accent"
    stall.lightKey = lightKey

    -- Darker at the floor, so the pet stands on something.
    local floor = stall:CreateTexture(nil, "BACKGROUND", nil, 1)
    floor:SetPoint("BOTTOMLEFT")
    floor:SetPoint("BOTTOMRIGHT")
    floor:SetHeight(140)
    Theme.SetGradientAlpha(floor, "VERTICAL", "window", 0.9, 0)

    local glow = stall:CreateTexture(nil, "BACKGROUND", nil, 2)
    glow:SetTexture(MEDIA .. "Glow")
    pcall(glow.SetBlendMode, glow, "ADD")
    glow:SetVertexColor(Theme.Unpack(lightKey))
    glow:SetAlpha(neutral and 0.12 or 0.22)
    glow:SetSize(STALL + 60, 300)
    stall.glow = glow

    -- The cone: narrow at the top, wide at the floor, fading as it falls.
    -- Where the client can't move a texture's corners it is a soft column.
    local cone = stall:CreateTexture(nil, "BACKGROUND", nil, 3)
    cone:SetPoint("TOP", stall, "TOP", 0, 0)
    cone:SetSize(STALL - 60, 280)
    Theme.SetGradientAlpha(cone, "VERTICAL", lightKey, 0, neutral and 0.1 or 0.16)
    pcall(cone.SetBlendMode, cone, "ADD")
    if cone.SetVertexOffset then
        local narrow = math.floor((STALL - 60) * 0.36)
        pcall(cone.SetVertexOffset, cone, 1, narrow, 0)
        pcall(cone.SetVertexOffset, cone, 3, -narrow, 0)
    end
    stall.cone = cone

    local shadow = stall:CreateTexture(nil, "BORDER")
    shadow:SetTexture(MEDIA .. "Glow")
    shadow:SetVertexColor(0, 0, 0)
    shadow:SetAlpha(0.8)
    shadow:SetSize(200, 40)
    stall.shadow = shadow

    -- A fine line down its right side, where the lines start.
    local side = stall:CreateTexture(nil, "ARTWORK")
    side:SetPoint("TOPRIGHT")
    side:SetPoint("BOTTOMRIGHT")
    side:SetWidth(1)
    side:SetColorTexture(Theme.Unpack("border", 0.8))
end

function UI:BuildStatus()
    local frame = self.frame
    self.rows = {}

    -- Everything about the pet, so it all goes at once when none is out.
    local body = CreateFrame("Frame", nil, frame)
    body:SetPoint("TOPLEFT", EDGE_PAD, -HEADER)
    body:SetPoint("BOTTOMRIGHT", -EDGE_PAD, EDGE_PAD)
    self.body = body

    self:BuildStall(body)

    -- The lines right of the stall. Each is laid out from the top in
    -- ShowSide, the ones with nothing to say left out.
    local side = CreateFrame("Frame", nil, body)
    side:SetPoint("TOPLEFT", body, "TOPLEFT", STALL + SIDE_GAP, -14)
    side:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -(PADDING - EDGE_PAD), FOOT - EDGE_PAD)
    self.side = side
    local inner = WIDTH - 2 * EDGE_PAD - STALL - SIDE_GAP - (PADDING - EDGE_PAD)
    self.fullWidth = inner

    self:BuildFood(side)
    self:BuildFight(side)

    -- One fine line between how it fights and its skills.
    local rule = side:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetColorTexture(Theme.Unpack("border", 0.8))
    rule:Hide()
    self.skillsRule = rule

    self:BuildNextStep()
    self:BuildSkills()
end

--- The stall on the left: the pet as the game draws it, and its name, mood,
--- loyalty and experience under it.
function UI:BuildStall(body)
    local stall = CreateFrame("Frame", nil, body)
    stall:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    stall:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", 0, 0)
    stall:SetWidth(STALL)
    LightStall(stall)
    self.stall = stall

    -- The words under the pet sit on a dark fade, with no box.
    local info = CreateFrame("Frame", nil, stall)
    info:SetPoint("BOTTOMLEFT", stall, "BOTTOMLEFT", 22, 16)
    info:SetPoint("BOTTOMRIGHT", stall, "BOTTOMRIGHT", -22, 16)
    info:SetHeight(110)
    info:SetFrameLevel(stall:GetFrameLevel() + 5)
    self.info = info
    local fade = stall:CreateTexture(nil, "ARTWORK", nil, 1)
    fade:SetPoint("BOTTOMLEFT", stall, "BOTTOMLEFT", 0, 0)
    fade:SetPoint("BOTTOMRIGHT", stall, "BOTTOMRIGHT", -1, 0)
    fade:SetHeight(110 + 16 + FADE_EXTRA)
    Theme.SetGradientAlpha(fade, "VERTICAL", "window", 0.95, 0)
    self.infoFade = fade

    -- Where the pet stands: the model, or its picture in a round frame.
    local stage = CreateFrame("Frame", nil, stall)
    stage:SetPoint("TOPLEFT", stall, "TOPLEFT", 10, -10)
    stage:SetPoint("TOPRIGHT", stall, "TOPRIGHT", -10, -10)
    stage:SetPoint("BOTTOM", info, "TOP", 0, -24)
    self.stage = stage
    stall.glow:SetPoint("CENTER", stage, "CENTER", 0, -10)
    stall.shadow:SetPoint("CENTER", stage, "BOTTOM", 0, 20)

    local fallback = CreateFrame("Frame", nil, stage)
    fallback:SetSize(FALLBACK, FALLBACK)
    fallback:SetPoint("CENTER", stage, "CENTER", 0, 0)
    local ring = fallback:CreateTexture(nil, "ARTWORK")
    ring:SetTexture(MEDIA .. "Portrait")
    ring:SetAllPoints(fallback)
    local face = fallback:CreateTexture(nil, "OVERLAY")
    face:SetPoint("TOPLEFT", fallback, "TOPLEFT", 12, -12)
    face:SetPoint("BOTTOMRIGHT", fallback, "BOTTOMRIGHT", -12, 12)
    fallback:Hide()
    self.fallback, self.portrait = fallback, face

    local name = Theme.CreateLabel(info, "hero", "accentHi")
    name:SetPoint("TOPLEFT", info, "TOPLEFT", 0, 0)
    name:SetPoint("RIGHT", info, "RIGHT", 0, 0)
    name:SetWordWrap(true)
    self.nameLabel = name

    local sub = Theme.CreateLabel(info, "small", "muted")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    sub:SetPoint("RIGHT", info, "RIGHT", 0, 0)
    self.rows.pet = { value = sub }

    -- Mood: a dot in its colour, the word and the damage it does.
    local mood = CreateFrame("Frame", nil, info)
    mood:SetHeight(18)
    local dot = mood:CreateTexture(nil, "ARTWORK")
    dot:SetSize(7, 7)
    dot:SetPoint("LEFT", 0, 0)
    dot:SetTexture(([[Interface\AddOns\%s\Media\Arrow\Dot]]):format(ADDON))
    mood.dot = dot
    mood.value = Theme.CreateLabel(mood, "normal", "text")
    mood.value:SetPoint("LEFT", dot, "RIGHT", 6, 0)
    self.meters = { happiness = mood }
    self.rows.happiness = mood

    -- Loyalty: six gold diamonds, as many lit as its level, and its word.
    local loyalty = CreateFrame("Frame", nil, info)
    loyalty:SetHeight(18)
    loyalty.gems = {}
    for i = 1, 6 do
        local gem = Diamond(loyalty, 7)
        gem:SetPoint("LEFT", 2 + (i - 1) * 12, 0)
        loyalty.gems[i] = gem
    end
    loyalty.value = Theme.CreateLabel(loyalty, "small", "muted")
    self.meters.loyalty, self.rows.loyalty = loyalty, loyalty

    -- A warlock's soul shards (Logic/SoulShards.lua), where the mood would be.
    self.shardChip = CreateWords(info, "small")

    -- Experience: a thin bar the stall's width and the numbers under it.
    local xp = CreateFrame("Frame", nil, info)
    xp:SetHeight(XP_BAR + 18)
    local bar = CreateBar(xp, "xp", XP_BAR)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetBarWidth(STALL - 44)
    xp.bar = bar
    xp.label = Theme.CreateLabel(xp, "small", "muted")
    xp.label:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -5)
    xp.label:SetText(L["Experience:"])
    xp.value = Theme.CreateLabel(xp, "small", "muted")
    xp.value:SetPoint("LEFT", xp.label, "RIGHT", 4, 0)
    self.meters.experience, self.rows.experience = xp, xp

    -- Training points free, the whole count under the mouse.
    self.trainingChip = CreateWords(info, "small")
    self.rows.training = { value = self.trainingChip.label }
    self.trainingChip:EnableMouse(true)
    self.trainingChip:SetScript("OnEnter", function(chip)
        if not (chip.detail and GameTooltip) then return end
        GameTooltip:SetOwner(chip, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L["Training points"], 1, 0.82, 0)
        GameTooltip:AddLine(chip.detail, 1, 1, 1)
        GameTooltip:Show()
    end)
    self.trainingChip:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

--- The food line: the food it eats next, how many and how long they last,
--- and Feed at its right.
function UI:BuildFood(side)
    local line = CreateFrame("Frame", nil, side)
    line:SetHeight(FOOD_LINE)
    self.foodCard, self.foodLine = line, line

    local slot = CreateFrame("Frame", nil, line)
    slot:SetSize(32, 32)
    slot:SetPoint("LEFT", 0, 0)
    Theme.Fill(slot, "well")
    Theme.Border(slot, "metal")
    local icon = slot:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    -- The food's quality ring, as every addon's lists draw it.
    if ns.ItemLook then ns.ItemLook.Attach(icon) end
    -- The food on one line; the count sits on the icon, as the game shows
    -- it in bags, and how long it lasts waits on the hover.
    local foodName = Theme.CreateLabel(line, "normal", "text")
    foodName:SetPoint("LEFT", slot, "RIGHT", 12, 0)
    foodName:SetPoint("RIGHT", line, "RIGHT", -(90 + 12), 0)
    local foodSub = Theme.CreateLabel(line, "small", "muted")
    foodSub:Hide()
    self.foodIcon, self.foodName = icon, foodName
    self.rows.food = { value = foodSub }

    -- The food is an item like any in your bags: the game's own tooltip
    -- under the mouse, with what the pet eats under it. Shift-click links
    -- it in chat, Ctrl-click tries it on.
    line:EnableMouse(true)
    line:SetScript("OnEnter", function(owner)
        local itemID = UI.foodItemID
        local shown = itemID and Widgets.ItemTooltip(owner, itemID)
        if not shown then
            if not (GameTooltip and UI.foodDiet) then return end
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        end
        local lasts = UI.rows.food and UI.rows.food.value:GetText()
        if lasts and lasts ~= "" then GameTooltip:AddLine(lasts, 1, 1, 1, true) end
        if UI.foodDiet then
            GameTooltip:AddLine(L["Eats"], Theme.Unpack("accent"))
            GameTooltip:AddLine(UI.foodDiet, 0.9, 0.9, 0.9, true)
        end
        GameTooltip:Show()
    end)
    line:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    line:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and UI.foodItemID then Widgets.ItemClick(UI.foodItemID) end
    end)
end

--- How it fights: damage a second large in gold, then a hit, then one
--- small line of the rest.
function UI:BuildFight(side)
    local fight = CreateFrame("Frame", nil, side)
    fight:SetHeight(48)
    self.fightCard = fight

    -- "Damage a Second:" and "Hit:" in gold before their numbers; the big
    -- number still leads.
    local dpsCaption = Theme.CreateLabel(fight, "small", "accent")
    dpsCaption:SetText(L["Damage a Second:"])
    local dps = Theme.CreateLabel(fight, "hero", "accentHi")
    local hit = Theme.CreateLabel(fight, "normal", "text")
    local hitCaption = Theme.CreateLabel(fight, "small", "accent")
    hitCaption:SetText(L["Hit:"])
    self.dpsNumber, self.dpsCaption = dps, dpsCaption
    self.hitNumber, self.hitCaption = hit, hitCaption
    -- Kept under its old name too: the damage line as a whole.
    self.rows.damage = { value = hit }

    local stats = Theme.CreateLabel(fight, "small", "accent")
    stats:SetWordWrap(true)
    self.statLine = stats
    self.rows.stats = { value = stats }
end

--------------------------------------------------------------------------------
-- The Next Step line
--
-- One line under the top card with the best next thing to do and one button
-- for it (Logic/NextStep.lua works out which). Feed is a secure button of
-- its own, like the food card's, since feeding is protected.
--------------------------------------------------------------------------------

function UI:BuildNextStep()
    -- No box: the line stands out by a gold edge down its left alone.
    local line = CreateFrame("Frame", nil, self.side)
    line:SetHeight(NEXT_HEIGHT)
    line:Hide()
    local edge = line:CreateTexture(nil, "ARTWORK")
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetWidth(3)
    edge:SetColorTexture(Theme.Unpack("accentHi"))
    line.edge = edge

    local button = Widgets.CreateButton(line, L["Take Me There"], function() UI:DoNextStep() end,
        { primary = true, width = 100, height = 22 })
    button:SetPoint("RIGHT", 0, 0)

    local textX = 14
    local text = Theme.CreateLabel(line, "normal", "text")
    text:SetPoint("TOPLEFT", line, "TOPLEFT", textX, -8)
    local sub = Theme.CreateLabel(line, "small", "muted")
    sub:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -3)

    self.nextLine, self.nextButton = line, button
    self.nextText, self.nextSub, self.nextTextX = text, sub, textX
    -- Feed is a secure button over the line's own, as the food card's is:
    -- BuildFeedButtons makes both.
end

--- What the line should say now, from what the tab already read.
function UI:NextStepFor(status, plan, trainer)
    if not (ns.NextStep and status and status.exists) then return nil end
    local stacks = status.foods and ns.Food:Latest(status) or {}
    local find = plan and plan.kind ~= "demon" and ns.PetSkills.CurrentToFind
        and ns.PetSkills:CurrentToFind() or nil
    local money
    if plan and plan.kind == "demon" and type(GetMoney) == "function" then
        local ok, value = pcall(GetMoney)
        money = ok and ns.PetStatus.Plain(value) or nil
        if type(money) ~= "number" then money = nil end
    end
    local ok, step = pcall(ns.NextStep.Pick, {
        status = status, stacks = stacks, plan = plan, trainer = trainer, find = find, money = money,
    })
    return ok and step or nil
end

--- Lay the line out at `top`. Returns how tall it is, or nil when hidden.
function UI:ShowNextStep(step, top)
    local line = self.nextLine
    self.nextStep = step
    if not (line and step) then
        if line then line:Hide() end
        return nil
    end
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", self.side, "TOPLEFT", 0, top)
    line:SetPoint("TOPRIGHT", self.side, "TOPRIGHT", 0, top)

    local button = self.nextButton
    local hasButton = step.button ~= nil and step.kind ~= "feed"
    button:SetShown(hasButton)
    local right = -12
    if hasButton then
        button.label:SetText(step.button)
        local width = math.max(80, math.ceil(button.label:GetStringWidth() or 0) + 28)
        button:SetWidth(width)
        right = -(width + 12)
    elseif step.kind == "feed" then
        right = -(90 + 12)
    end

    local text, sub = self.nextText, self.nextSub
    text:SetText(step.text or "")
    text:SetTextColor(Theme.Unpack(step.kind == "done" and "muted" or "text"))
    text:ClearAllPoints()
    text:SetPoint("TOPLEFT", line, "TOPLEFT", self.nextTextX, step.sub and -8 or -9)
    text:SetPoint("RIGHT", line, "RIGHT", right, 0)
    sub:SetShown(step.sub ~= nil)
    sub:SetText(step.sub or "")
    sub:ClearAllPoints()
    sub:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -3)
    sub:SetPoint("RIGHT", line, "RIGHT", right, 0)

    -- A line too long for its room wraps, and the card grows with it.
    local height = step.sub and NEXT_HEIGHT or NEXT_ONE
    local textHeight = text.GetStringHeight and text:GetStringHeight()
    local subHeight = step.sub and sub.GetStringHeight and sub:GetStringHeight()
    if type(textHeight) == "number" then
        local need = 8 + textHeight + (type(subHeight) == "number" and (3 + subHeight) or 0) + 9
        height = math.max(height, math.ceil(need))
    end
    line:SetHeight(height)
    line:Show()
    return height
end

--- The line's button: Okay puts the low food line away, Show the Way points
--- the arrow at the trainer or the beast. Feed is the secure button.
function UI:DoNextStep()
    local step = self.nextStep
    if not step then return end
    if step.kind == "food" then
        local status = ns.PetStatus:Read()
        ns.NextStep:Dismiss(status.name)
        self:Refresh()
    elseif step.kind == "train" and step.trainer then
        if ns.BeastArrow then ns.BeastArrow:FollowPlace(step.trainer) end
    elseif step.kind == "find" and step.beast then
        -- The beast arrow, as the Compendium's Show the Way; the map pin
        -- when the arrow can't point at it.
        local window = ns.CompendiumUI
        local aimed = window and window.AimArrow and window:AimArrow(step.beast)
        if not aimed and ns.Compendium then ns.Compendium:Pin(step.beast) end
    end
end

--------------------------------------------------------------------------------
-- The skills card
--
-- A hunter's pet (a player asked, the owner said build it from a mockup,
-- 2026-10-22): under the food and fight cards, what the pet knows, what it
-- can learn now and what comes later (Logic/PetSkills.lua), and the nearest
-- pet trainer with Show the Way. The window grows to fit it.
--
-- A warlock's demon has the same card (the owner said build it from a
-- mockup, 2026-10-24): what the demon knows, the grimoires to buy now and
-- later (Logic/DemonSkills.lua), a chip for each demon to look at its books,
-- and the nearest demon trainer once one has been seen.
--------------------------------------------------------------------------------

local SKILL_HEAD = 20
-- The Skills heading, and the line under the skills with Show Them.
local CARD_HEAD = 24
local FIND_LINE = 36
local SKILL_ROW = 22
-- A skill's own icon at the start of its line, and where its name starts
-- with and without one.
local SKILL_ICON = 16
local SKILL_TEXT = 12
local SKILL_TEXT_ICON = SKILL_TEXT + SKILL_ICON + 8
-- The least the left column (what the pet knows) takes of the card, and the
-- most, as a share of it.
local SKILL_LEFT_LEAST = 180
local SKILL_LEFT_SHARE = 0.45
local SKILL_FOOT = 34
local CHIP_ROW = 30
local CHIP_HEIGHT = 20

-- The warlock's demons as the chips name them, each a literal so the
-- language files can carry it.
UI.DEMON_NAMES = {
    Imp = L["Imp"],
    Voidwalker = L["Voidwalker"],
    Succubus = L["Succubus"],
    Incubus = L["Incubus"],
    Felhunter = L["Felhunter"],
}

--- A copper amount in coin colours: "1g 80s".
function UI.Money(copper)
    copper = math.floor(tonumber(copper) or 0)
    local gold, silver, rest = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    if gold > 0 then parts[#parts + 1] = ("|cffffd100%d%s|r"):format(gold, _G.GOLD_AMOUNT_SYMBOL or "g") end
    if silver > 0 then parts[#parts + 1] = ("|cffc7c7cf%d%s|r"):format(silver, _G.SILVER_AMOUNT_SYMBOL or "s") end
    if rest > 0 or #parts == 0 then parts[#parts + 1] = ("|cffeda55f%d%s|r"):format(rest, _G.COPPER_AMOUNT_SYMBOL or "c") end
    return table.concat(parts, " ")
end

--- A section's heading inside the card: its name on the left and what the
--- right column says.
local function SkillHeading(card, left, right)
    local head = CreateFrame("Frame", nil, card)
    head:SetHeight(SKILL_HEAD)
    local name = Theme.CreateLabel(head, "tiny", "heading")
    name:SetPoint("LEFT", 12, -1)
    name:SetText(left)
    local value = Theme.CreateLabel(head, "tiny", "heading", "RIGHT")
    value:SetPoint("RIGHT", -10, -1)
    value:SetText(right)
    head.left, head.right = name, value
    return head
end

--- A skill line: dark glass, the skill on the left and its rank, cost or
--- when on the right. A beast skill lights up under the mouse and opens the
--- Compendium on the beasts that teach it.
local function CreateSkillRow(card)
    local row = CreateFrame("Button", nil, card)
    row:SetHeight(SKILL_ROW)
    row.background = Theme.Fill(row, "glass")
    local line = row:CreateTexture(nil, "BORDER")
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(Theme.Unpack("border", 0.6))
    local edge = row:CreateTexture(nil, "ARTWORK")
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetWidth(2)
    edge:SetColorTexture(Theme.Unpack("accentHi"))
    edge:Hide()
    row.value = Theme.CreateLabel(row, "small", "text", "RIGHT")
    row.value:SetPoint("RIGHT", -10, 0)
    -- The skill's own icon from the game, in a fine metal frame. With no
    -- icon to show, the name starts where the icon would.
    local slot = CreateFrame("Frame", nil, row)
    slot:SetSize(SKILL_ICON, SKILL_ICON)
    slot:SetPoint("LEFT", SKILL_TEXT, 0)
    Theme.Fill(slot, "well")
    Theme.Border(slot, "metal")
    row.icon = slot:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("TOPLEFT", 1, -1)
    row.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    if row.icon.SetTexCoord then row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    row.iconSlot = slot
    -- A name too long for its line wraps, and the line grows (ShowSkills).
    row.label = Theme.CreateLabel(row, "normal", "text")
    row.label:SetPoint("LEFT", SKILL_TEXT, 0)
    row.label:SetWordWrap(true)

    row:SetScript("OnEnter", function(self)
        self.background:SetColorTexture(Theme.Unpack("glassHover"))
        edge:Show()
        if self.beast and GameTooltip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(UI.SkillName(self.beast), Theme.Unpack("accent"))
            GameTooltip:AddLine(L["Click to see the beasts that teach it."], 0.9, 0.9, 0.9, true)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        self.background:SetColorTexture(Theme.Unpack(self.glassKey or "glass"))
        edge:Hide()
        if GameTooltip then GameTooltip:Hide() end
    end)
    row:SetScript("OnClick", function(self)
        if self.beast then UI:ShowBeastsFor(self.beast) end
    end)
    return row
end

--- A demon chip: dark glass with the demon's name, gold edged while it is
--- the one shown.
local function CreateDemonChip(parent)
    local chip = CreateFrame("Button", nil, parent)
    chip:SetHeight(CHIP_HEIGHT)
    chip.background = Theme.Fill(chip, "glass")
    Theme.Border(chip, "border", 0.6)
    chip.edge = chip:CreateTexture(nil, "ARTWORK")
    chip.edge:SetPoint("TOPLEFT")
    chip.edge:SetPoint("BOTTOMLEFT")
    chip.edge:SetWidth(2)
    chip.edge:SetColorTexture(Theme.Unpack("accentHi"))
    chip.label = Theme.CreateLabel(chip, "small", "muted")
    chip.label:SetPoint("CENTER", 0, 0)
    chip:SetScript("OnEnter", function(self)
        if self.tip then
            if GameTooltip then
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:AddLine(self.tip, 1, 1, 1, true)
                GameTooltip:Show()
            end
            return
        end
        if not self.picked then self.background:SetColorTexture(Theme.Unpack("glassHover")) end
    end)
    chip:SetScript("OnLeave", function(self)
        if GameTooltip then GameTooltip:Hide() end
        self.background:SetColorTexture(Theme.Unpack(self.picked and "glassActive" or "glass"))
    end)
    chip:SetScript("OnClick", function(self)
        if not self.tip then UI:PickDemon(self.demon) end
    end)
    return chip
end

--- A click on a demon chip: its books show until another is picked.
function UI:PickDemon(demon)
    self.demonPick = demon
    self:Refresh()
end

function UI:BuildSkills()
    -- No box round it: a plain heading, then the tiles or the list.
    local card = CreateFrame("Frame", nil, self.side)
    card:Hide()
    self.skillsCard = card
    local heading = CreateFrame("Frame", nil, card)
    heading:SetPoint("TOPLEFT")
    heading:SetPoint("TOPRIGHT")
    heading:SetHeight(CARD_HEAD)
    heading.label = Theme.CreateLabel(heading, "large", "accentHi")
    heading.label:SetPoint("LEFT", 0, 0)
    heading.label:SetText(L["Skills"])
    self.skillsHeading = heading
    self:BuildSkillsSwitch(heading)
    self.tiles = {}
    self.skillHeads = {
        known = SkillHeading(card, L["YOUR PET KNOWS"], L["RANK"]),
        learn = SkillHeading(card, L["CAN LEARN NOW"], L["COST"]),
        later = SkillHeading(card, L["LATER"], L["WHEN"]),
    }
    self.skillRows = {}

    local chips = CreateFrame("Frame", nil, card)
    chips:SetHeight(CHIP_ROW)
    chips:Hide()
    self.demonChips, self.demonChipRow = {}, chips

    local foot = CreateFrame("Frame", nil, card)
    foot:SetHeight(SKILL_FOOT)
    Theme.Fill(foot, "glass")
    local way = Widgets.CreateButton(foot, L["Take Me There"], function() UI:ShowTheWayToTrainer() end,
        { primary = true, width = 100, height = 22 })
    way:SetPoint("RIGHT", -8, 0)
    -- A fine line between the two columns.
    local divide = card:CreateTexture(nil, "ARTWORK")
    divide:SetWidth(1)
    divide:SetColorTexture(Theme.Unpack("border", 0.6))
    divide:Hide()
    self.skillDivide = divide
    local trainer = Theme.CreateLabel(foot, "small", "muted")
    trainer:SetPoint("LEFT", 12, 0)
    trainer:SetPoint("RIGHT", way, "LEFT", -10, 0)
    trainer:SetWordWrap(false)
    self.skillFoot, self.skillWay, self.skillTrainer = foot, way, trainer

    -- Under the skills, a hunter's: how many it still has to find by taming,
    -- with Show Them for the Compendium's list.
    local find = CreateFrame("Frame", nil, card)
    find:SetHeight(FIND_LINE)
    find:Hide()
    local rule = find:CreateTexture(nil, "ARTWORK")
    rule:SetPoint("TOPLEFT")
    rule:SetPoint("TOPRIGHT")
    rule:SetHeight(1)
    rule:SetColorTexture(Theme.Unpack("border", 0.8))
    local show = Widgets.CreateButton(find, L["Show Them"], function() UI:ShowSkillsToFind() end,
        { primary = true, width = 100, height = 22 })
    show:SetPoint("RIGHT", 0, -4)
    local words = Theme.CreateLabel(find, "small", "text")
    words:SetPoint("LEFT", 0, -4)
    words:SetPoint("RIGHT", show, "LEFT", -12, 0)
    words:SetWordWrap(true)
    self.findLine, self.findText, self.findShow = find, words, show
end

--- Skills a beast teaches when tamed: those a click looks up in the
--- Compendium.
function UI.IsBeastSkill(name)
    if not UI.beastSkillNames then
        UI.beastSkillNames = {}
        for _, skill in pairs(ns.BeastSkills and ns.BeastSkills.SKILLS or {}) do
            UI.beastSkillNames[skill.name] = true
        end
    end
    return UI.beastSkillNames[name] == true
end

--- A skill's name as the player's game writes it; the English name stays
--- the key for icons, tags and lookups.
function UI.SkillName(name)
    return ns.Taming and ns.Taming.ShownName and ns.Taming:ShownName(name) or name
end

--- The words on a demon's skill line.
function UI.DemonSkillLines(plan, section)
    local muted = ns.COLORS.muted
    local out = {}
    for _, skill in ipairs(plan[section] or {}) do
        local label, value
        if section == "known" then
            label, value = UI.SkillName(skill.name), L.Format("Rank %d", skill.rank)
        else
            local name = section == "learn" and ns.DemonSkills.BookName(skill)
                or L.Format("%s (Rank %d)", UI.SkillName(skill.name), skill.rank)
            label = ("%s |c%s\194\183 %s|r"):format(name, muted, L["Demon trainer"])
            if section == "learn" then
                value = skill.cost and UI.Money(skill.cost) or ""
            else
                value = L.Format("Level %d", skill.level)
            end
        end
        out[#out + 1] = { label = label, value = value, muted = section == "later",
            icon = ns.PetSkills and ns.PetSkills.Icon(skill.name, skill.rank) }
    end
    return out
end

--- The words on a skill line: { label, value, beast } for each line of a
--- plan's section. `beast` is set for a skill taming teaches.
function UI.SkillLines(plan, section)
    if plan.kind == "demon" then return UI.DemonSkillLines(plan, section) end
    local muted = ns.COLORS.muted
    local out = {}
    for _, skill in ipairs(plan[section] or {}) do
        local name = L.Format("%s Rank %d", UI.SkillName(skill.name), skill.rank)
        local label, value = name, nil
        if section == "known" then
            value = L.Format("Rank %d", skill.rank)
            label = UI.SkillName(skill.name)
        elseif section == "learn" then
            local from = skill.from == "hunter" and L["from your Beast Training"] or L["from a pet trainer"]
            label = ("%s |c%s\194\183 %s|r"):format(name, muted, from)
            if skill.cost then
                value = skill.cost == 1 and L.Format("%d point", skill.cost) or L.Format("%d points", skill.cost)
            end
        else
            value = skill.level and L.Format("Pet level %d", skill.level) or L["Tame a beast that knows it"]
        end
        out[#out + 1] = { label = label, value = value or "", beast = UI.IsBeastSkill(skill.name) and skill.name or nil,
            muted = section == "later", icon = ns.PetSkills.Icon(skill.name, skill.rank) }
    end
    return out
end

--- Lay the skills out from `top` in the lines right of the stall. Returns
--- how tall they are, or nil when there is nothing to show and they hide.
function UI:ShowSkills(plan, trainer, top)
    local card = self.skillsCard
    local any = plan and (#plan.known + #plan.learn + #plan.later > 0)
    if not (any or trainer) then
        card:Hide()
        return nil
    end
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", self.side, "TOPLEFT", 0, top)
    card:SetPoint("TOPRIGHT", self.side, "TOPRIGHT", 0, top)
    card:Show()

    local demon = plan and plan.kind == "demon"
    self.skillHeads.known.left:SetText(demon and L["YOUR DEMON KNOWS"] or L["YOUR PET KNOWS"])
    self.skillHeads.learn.left:SetText(demon and L["CAN BUY NOW"] or L["CAN LEARN NOW"])

    local y = -(CARD_HEAD + 1)
    y = self:ShowDemonChips(demon and plan or nil, y)

    -- The List / Grid switch shows for a hunter's pet with skills to tile.
    -- A demon always has tiles.
    local canGrid = not demon and plan and plan.grid and #plan.grid > 0
    self.skillsSwitch:SetShown(canGrid and true or false)
    local tiled = demon and any or (canGrid and UI.SkillsView() == "grid")
    self:PaintSkillsSwitch()
    local lines = {}
    for _, section in ipairs({ "known", "learn", "later" }) do
        lines[section] = (plan and not tiled) and UI.SkillLines(plan, section) or {}
    end

    -- Two columns (the owner said build it from a mockup, 2026-11-24): what
    -- the pet knows on the left, what it can learn now and later on the
    -- right. With only one side to show, it takes the whole width.
    local inner = self.fullWidth - 2
    local hasLeft = #lines.known > 0
    local hasRight = #lines.learn + #lines.later > 0
    local two = hasLeft and hasRight
    local leftWidth = two and UI.SkillsLeftWidth(lines.known, inner) or inner
    self.skillColumns = two and { leftWidth, inner - leftWidth - 1 } or { inner }

    local used = 0
    local function Lay(sections, x, width, from)
        local at = from
        for _, section in ipairs(sections) do
            local head = self.skillHeads[section]
            local list = lines[section]
            if #list > 0 then
                head:ClearAllPoints()
                head:SetPoint("TOPLEFT", card, "TOPLEFT", x, at)
                head:SetWidth(width)
                head:Show()
                at = at - SKILL_HEAD
                for index, line in ipairs(list) do
                    used = used + 1
                    local row = self.skillRows[used]
                    if not row then
                        row = CreateSkillRow(card)
                        self.skillRows[used] = row
                    end
                    at = at - self:FillSkillRow(row, line, index, x, at, width)
                end
            end
        end
        return at
    end

    for _, section in ipairs({ "known", "learn", "later" }) do self.skillHeads[section]:Hide() end
    local leftEnd = hasLeft and Lay({ "known" }, 1, leftWidth, y) or y
    local rightEnd = y
    if hasRight then
        rightEnd = Lay({ "learn", "later" }, two and (1 + leftWidth + 1) or 1,
            two and (inner - leftWidth - 1) or inner, y)
    end
    for i = used + 1, #self.skillRows do self.skillRows[i]:Hide() end

    local divide = self.skillDivide
    divide:SetShown(two)
    if two then
        divide:ClearAllPoints()
        divide:SetPoint("TOPLEFT", card, "TOPLEFT", 1 + leftWidth, y)
        divide:SetHeight(math.max(y - math.min(leftEnd, rightEnd), 1))
    end
    y = math.min(leftEnd, rightEnd)
    local tiles
    if tiled then tiles = demon and UI.DemonTiles(plan) or plan.grid end
    y = self:ShowTiles(tiles, y)

    -- The trainer line goes with the list. With the tiles, the Next Step
    -- line above names the trainer when there is one to visit.
    self.skillTrainerPlace = trainer
    local foot = trainer ~= nil and not tiled
    self.skillFoot:SetShown(foot)
    if foot then
        local shownZone = ns.Waypoints and ns.Waypoints.ShowZone(trainer.zone) or trainer.zone
        self.skillTrainer:SetText(demon and L.Format("Demon trainer: %s", ("%s, %s"):format(trainer.name or "", shownZone))
            or L.Format("Pet trainer: %s", ("%s, %s"):format(trainer.name, shownZone)))
        self.skillFoot:ClearAllPoints()
        self.skillFoot:SetPoint("TOPLEFT", card, "TOPLEFT", 1, y - 2)
        self.skillFoot:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, y - 2)
        y = y - 2 - SKILL_FOOT
    end

    local found = not demon and plan and ns.PetSkills.CurrentToFind and ns.PetSkills:CurrentToFind() or nil
    y = self:ShowFindLine(UI.FindLineText(found), y)
    return -y + 2
end

--- How wide the left column is: wide enough for its longest line, no less
--- than SKILL_LEFT_LEAST and no more than its share of the card.
function UI.SkillsLeftWidth(lines, inner)
    local widest = 0
    for _, line in ipairs(lines) do
        widest = math.max(widest, Theme.TextWidth("normal", Bare(line.label))
            + Theme.TextWidth("small", Bare(line.value)))
    end
    local needed = SKILL_TEXT_ICON + math.ceil(widest) + 10 + 10 + 8
    return math.min(math.max(SKILL_LEFT_LEAST, needed), math.floor(inner * SKILL_LEFT_SHARE))
end

--- Fill one skill line and place it at (x, y) in the card, `width` wide.
--- A name too long for the line wraps and the line grows. Returns how tall
--- the line is.
function UI:FillSkillRow(row, line, index, x, y, width)
    row.glassKey = index % 2 == 1 and "glass" or "glassAlt"
    row.background:SetColorTexture(Theme.Unpack(row.glassKey))
    row.value:SetText(line.value)
    row.value:SetTextColor(Theme.Unpack(line.muted and "muted" or "text"))
    row.beast = line.beast

    local icon = line.icon
    row.iconSlot:SetShown(icon ~= nil)
    if icon then row.icon:SetTexture(icon) end
    local textLeft = icon and SKILL_TEXT_ICON or SKILL_TEXT

    local room = width - textLeft - 10 - math.ceil(Theme.TextWidth("small", Bare(line.value))) - 10
    row.label:ClearAllPoints()
    row.label:SetPoint("LEFT", row, "LEFT", textLeft, 0)
    row.label:SetWidth(math.max(room, 60))
    row.label:SetText(line.label)

    local height = SKILL_ROW
    local ok, textHeight = pcall(row.label.GetStringHeight, row.label)
    if ok and type(textHeight) == "number" and textHeight + 8 > height then
        height = math.ceil(textHeight + 8)
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self.skillsCard, "TOPLEFT", x, y)
    row:SetSize(width, height)
    row:Show()
    return height
end

--------------------------------------------------------------------------------
-- The skill tiles (the bold look, 2026-12-02): each skill one tile, the
-- game's own icon with a diamond for each rank under it, gold where the pet
-- knows the rank, and its name. A bright gold edge says the next rank can
-- be learned now; a grey icon says later. The same facts as the list
-- (PetSkills.GridRow), kept on the List / Grid switch as Grid
-- (`skillsView`). A warlock's demon has tiles too, with no switch.
--------------------------------------------------------------------------------

local TILE_ICON = 44
-- Ten ranks have to fit in a tile with room to spare, or one skill's marks
-- run into the next one's.
local TILE_PITCH = 64
local TILE_GEM = 4
local TILE_GEM_STEP = 5
local TILE_ROW_GAP = 10
local TILE_NAME_LINES = 24
local SWITCH_WIDTH = 52
local SWITCH_HEIGHT = 18

--- "list" or "grid": how the Skills card shows a hunter's pet. The tiles
--- unless List was picked.
function UI.SkillsView()
    return ns.db and ns.db.skillsView == "list" and "list" or "grid"
end

--- A click on List or Grid: kept, and the card drawn again.
function UI:SetSkillsView(view)
    if ns.db then ns.db.skillsView = view == "list" and "list" or "grid" end
    self:PaintSkillsSwitch()
    if self.Refresh then self:Refresh() end
end

--- List and Grid side by side at the right of the card's heading.
function UI:BuildSkillsSwitch(heading)
    local switch = CreateFrame("Frame", nil, heading)
    switch:SetSize(SWITCH_WIDTH * 2, SWITCH_HEIGHT)
    switch:SetPoint("RIGHT", heading, "RIGHT", -4, 0)
    Theme.Fill(switch, "well")
    Theme.Border(switch, "borderLit")
    switch:Hide()
    switch.buttons = {}
    for index, view in ipairs({ "list", "grid" }) do
        local button = CreateFrame("Button", nil, switch)
        button:SetSize(SWITCH_WIDTH, SWITCH_HEIGHT)
        button:SetPoint("LEFT", switch, "LEFT", (index - 1) * SWITCH_WIDTH, 0)
        button.background = Theme.Fill(button, "plateBottom")
        button.label = Theme.CreateLabel(button, "small", "muted")
        Theme.PlateLabel(button.label)
        button.label:SetPoint("CENTER", 0, 0)
        button.label:SetText(view == "list" and L["List"] or L["Grid"])
        button.view = view
        button:SetScript("OnEnter", function(self)
            if UI.SkillsView() ~= self.view then
                self.label:SetTextColor(Theme.Unpack("accentHi"))
            end
        end)
        button:SetScript("OnLeave", function() UI:PaintSkillsSwitch() end)
        button:SetScript("OnClick", function(self) UI:SetSkillsView(self.view) end)
        switch.buttons[view] = button
    end
    -- Wide enough for the longer word in any language.
    local widest = math.max(Theme.TextWidth("small", L["List"]), Theme.TextWidth("small", L["Grid"]))
    local width = math.max(SWITCH_WIDTH, math.ceil(widest) + 20)
    switch:SetWidth(width * 2)
    switch.buttons.list:SetWidth(width)
    switch.buttons.grid:SetWidth(width)
    switch.buttons.grid:ClearAllPoints()
    switch.buttons.grid:SetPoint("LEFT", switch, "LEFT", width, 0)
    self.skillsSwitch = switch
end

--- The picked half is a bronze plate with bright gold words; the other a
--- plain dark plate (the Bronze Plate look).
function UI:PaintSkillsSwitch()
    local switch = self.skillsSwitch
    if not switch then return end
    local view = UI.SkillsView()
    for key, button in pairs(switch.buttons) do
        local picked = key == view
        Theme.PaintPlate(button.background, picked, 0)
        button.label:SetTextColor(Theme.Unpack(picked and "accentHi" or "muted"))
    end
end

--- The words on a box's hover: the skill and rank, then how it stands,
--- its pet level, its cost and who teaches it.
function UI.GridBoxLines(row, box)
    local out = { L.Format("%s Rank %d", UI.SkillName(row.name), box.rank) }
    if box.state == "known" then
        out[#out + 1] = L["Your pet knows it"]
    elseif box.state == "now" then
        out[#out + 1] = L["You can get it now"]
    elseif box.from == "tame" and not box.high then
        out[#out + 1] = L["Tame a beast that knows it"]
    else
        out[#out + 1] = L["Needs a higher level"]
    end
    if box.level then out[#out + 1] = L.Format("Pet level %d", box.level) end
    if box.from ~= "free" then
        local cost = box.cost and (box.cost == 1 and L.Format("%d point", box.cost) or L.Format("%d points", box.cost))
        local from = box.from == "hunter" and L["from your Beast Training"]
            or box.from == "trainer" and L["from a pet trainer"] or nil
        if cost and from then
            out[#out + 1] = ("%s %s"):format(cost, from)
        elseif cost then
            out[#out + 1] = cost
        end
    end
    return out
end

--- The words at the right of a grid line: the next rank and how to get it.
--- Nothing once the pet knows every rank. The second value is true while
--- the step can be taken now.
function UI.GridNote(row)
    local step = row.next
    if not step then return "", false end
    if step.cost or step.from then
        local who = step.from == "hunter" and L["Beast Training"] or L["pet trainer"]
        if step.cost then
            local cost = step.cost == 1 and L.Format("%d point", step.cost) or L.Format("%d points", step.cost)
            return L.Format("Rank %d: %s, %s", step.rank, who, cost), true
        end
        return L.Format("Rank %d: %s", step.rank, who), true
    end
    if step.level then return L.Format("Rank %d at level %d", step.rank, step.level), false end
    return L.Format("Rank %d: %s", step.rank, L["Tame a beast that knows it"]), false
end

--- A tile's look by its state: "now" (the next rank can be learned now),
--- "known" (it knows a rank, nothing to learn yet) or "later".
function UI.TileState(data)
    for _, rank in ipairs(data.ranks or {}) do
        if rank.state == "now" then return "now" end
    end
    if (data.have or 0) > 0 then return "known" end
    return "later"
end

--- A demon's skills as tiles: what it knows, the book it can buy now and
--- the next one later, one tile a skill, in that order.
function UI.DemonTiles(plan)
    local order, byName = {}, {}
    local function Get(name)
        local tile = byName[name]
        if not tile then
            tile = { name = name, have = 0, ranks = {}, demon = true }
            byName[name] = tile
            order[#order + 1] = tile
        end
        return tile
    end
    for _, skill in ipairs(plan.known or {}) do Get(skill.name).have = skill.rank end
    for _, skill in ipairs(plan.learn or {}) do Get(skill.name).learn = skill end
    for _, skill in ipairs(plan.later or {}) do
        local tile = Get(skill.name)
        if not tile.later then tile.later = skill end
    end
    for _, tile in ipairs(order) do
        for rank = 1, tile.have do tile.ranks[#tile.ranks + 1] = { rank = rank, state = "known" } end
        local top = tile.have
        if tile.learn and tile.learn.rank > top then
            for rank = top + 1, tile.learn.rank do tile.ranks[#tile.ranks + 1] = { rank = rank, state = "now" } end
            top = tile.learn.rank
        end
        if tile.later and tile.later.rank > top then
            for rank = top + 1, tile.later.rank do tile.ranks[#tile.ranks + 1] = { rank = rank, state = "later" } end
        end
    end
    return order
end

--- The words on a tile's hover. A hunter's: the rank it can get now, else
--- the next one later, else the last it knows (UI.GridBoxLines). A
--- demon's: what it knows, the book to buy and the next one later.
function UI.TileLines(data)
    if data.demon then
        local out = { UI.SkillName(data.name) }
        if data.have > 0 then out[#out + 1] = L.Format("Rank %d", data.have) end
        if data.learn then
            local cost = data.learn.cost and (" " .. UI.Money(data.learn.cost)) or ""
            out[#out + 1] = ns.DemonSkills.BookName(data.learn) .. cost
        end
        if data.later and data.later.level then
            out[#out + 1] = ("%s: %s"):format(L.Format("%s (Rank %d)", UI.SkillName(data.later.name), data.later.rank),
                L.Format("Level %d", data.later.level))
        end
        return out
    end
    local pick
    for _, rank in ipairs(data.ranks or {}) do
        if rank.state == "now" then pick = rank break end
    end
    if not pick then
        for _, rank in ipairs(data.ranks or {}) do
            if rank.state == "later" then pick = rank break end
        end
    end
    pick = pick or (data.ranks or {})[#(data.ranks or {})]
    if not pick then return { UI.SkillName(data.name) } end
    -- The skill, its rank and when the next one can be learned: "Claw",
    -- "Rank 3 of 8", "Can learn Rank 4 now".
    local out = { UI.SkillName(data.name) }
    if (data.have or 0) > 0 then out[#out + 1] = L.Format("Rank %d of %d", data.have, #data.ranks) end
    if pick.state == "now" then
        out[#out + 1] = ("|c%s%s|r"):format(ns.COLORS.good, L.Format("Can learn Rank %d now", pick.rank))
    elseif pick.state == "later" then
        local box = UI.GridBoxLines(data, pick)
        box[1] = L.Format("Rank %d", pick.rank)
        for _, text in ipairs(box) do out[#out + 1] = text end
    end
    return out
end

--- Paint a tile in its state's look.
function UI.PaintTile(tile, state)
    tile.state = state
    local now, later = state == "now", state == "later"
    Theme.SetBorderColor(tile.slot, now and "accentHi" or (later and "border" or "metal"))
    Theme.SetHalo(tile.slot, now and 0.45 or 0, "accentHi")
    if tile.icon.SetDesaturated then pcall(tile.icon.SetDesaturated, tile.icon, later) end
    tile.icon:SetAlpha(later and 0.45 or 1)
    tile.name:SetTextColor(Theme.Unpack(now and "accentHi" or (later and "dim" or "text")))
end

local function CreateTile(card)
    local tile = CreateFrame("Button", nil, card)
    tile:SetSize(TILE_PITCH, TILE_ICON + TILE_GEM_STEP + TILE_NAME_LINES)
    local slot = CreateFrame("Frame", nil, tile)
    slot:SetSize(TILE_ICON, TILE_ICON)
    slot:SetPoint("TOP", tile, "TOP", 0, 0)
    Theme.Fill(slot, "well")
    Theme.Border(slot, "metal")
    Theme.Halo(slot, 5, 0, "accentHi")
    tile.slot = slot
    tile.icon = slot:CreateTexture(nil, "ARTWORK")
    tile.icon:SetPoint("TOPLEFT", 1, -1)
    tile.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    if tile.icon.SetTexCoord then tile.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    tile.gems = {}
    tile.name = Theme.CreateLabel(tile, "small", "text", "CENTER")
    tile.name:SetPoint("TOP", slot, "BOTTOM", 0, -(TILE_GEM_STEP + 6))
    tile.name:SetWidth(TILE_PITCH - 2)
    tile.name:SetWordWrap(true)

    tile:SetScript("OnEnter", function(self)
        Theme.SetBorderColor(self.slot, "accentHi")
        if not (GameTooltip and self.data) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        for i, text in ipairs(UI.TileLines(self.data)) do
            if i == 1 then
                GameTooltip:AddLine(text, Theme.Unpack("accent"))
            else
                GameTooltip:AddLine(text, 0.9, 0.9, 0.9, true)
            end
        end
        if self.beast then
            GameTooltip:AddLine(L["Click to see the beasts that teach it."], 0.6, 0.6, 0.6, true)
        end
        GameTooltip:Show()
    end)
    tile:SetScript("OnLeave", function(self)
        UI.PaintTile(self, self.state)
        if GameTooltip then GameTooltip:Hide() end
    end)
    tile:SetScript("OnClick", function(self)
        if self.beast then UI:ShowBeastsFor(self.beast) end
    end)
    return tile
end

--- Fill one tile from a skill's data.
--- A tile's icon (false when the game has none yet) and its name.
local function TileFace(data)
    return ns.PetSkills and ns.PetSkills.Icon(data.name, math.max(data.have or 0, 1)) or false, UI.SkillName(data.name)
end

local function FillTile(tile, data)
    tile.data = data
    tile.beast = not data.demon and UI.IsBeastSkill(data.name) and data.name or nil
    tile.face, tile.said = TileFace(data)
    tile.icon:SetTexture(tile.face or nil)
    tile.name:SetText(tile.said)
    local ranks = data.ranks or {}
    local span = #ranks * TILE_GEM_STEP - (TILE_GEM_STEP - TILE_GEM)
    local start = math.floor((TILE_PITCH - span) / 2)
    for i, rank in ipairs(ranks) do
        local gem = tile.gems[i]
        if not gem then
            gem = Diamond(tile, TILE_GEM)
            tile.gems[i] = gem
        end
        gem:ClearAllPoints()
        gem:SetPoint("TOPLEFT", tile, "TOPLEFT", start + (i - 1) * TILE_GEM_STEP, -(TILE_ICON + 4))
        gem:SetColorTexture(Theme.Unpack(rank.state == "known" and "accentHi" or "border"))
        gem.state = rank.state
        gem:Show()
    end
    for i = #ranks + 1, #tile.gems do tile.gems[i]:Hide() end
    UI.PaintTile(tile, UI.TileState(data))
end

--- Do the tiles laid out last still show `list` at `y`? The client can give
--- a skill's name or icon late, so those are asked again.
local function StillLaid(self, list, y, perRow)
    local laid = self.tilesLaid
    if not (laid and laid.list == list and laid.y == y and laid.perRow == perRow) then return false end
    for index, data in ipairs(list) do
        local icon, name = TileFace(data)
        if self.tiles[index].face ~= icon or self.tiles[index].said ~= name then return false end
    end
    return true
end

--- Lay the tiles out from `y`, as many a row as fit, or hide them when
--- `list` is nil. A long name wraps under its tile. Returns where the card
--- goes on. The plan is the same table until something in it changes
--- (PetSkills:Current), so tiles already laid out from it are left alone.
function UI:ShowTiles(list, y)
    local card = self.skillsCard
    if not list then
        self.tilesLaid = nil
        for _, tile in ipairs(self.tiles) do tile:Hide() end
        return y
    end
    local perRow = math.max(1, math.floor(self.fullWidth / TILE_PITCH))
    if StillLaid(self, list, y, perRow) then return self.tilesLaid.ends end
    local rowTall, at = 0, y - 6
    for index, data in ipairs(list) do
        local tile = self.tiles[index]
        if not tile then
            tile = CreateTile(card)
            self.tiles[index] = tile
        end
        FillTile(tile, data)
        local column = (index - 1) % perRow
        if column == 0 and index > 1 then
            at = at - rowTall - TILE_ROW_GAP
            rowTall = 0
        end
        local nameTall = TILE_NAME_LINES
        local ok, textHeight = pcall(tile.name.GetStringHeight, tile.name)
        if ok and type(textHeight) == "number" and textHeight > 0 then nameTall = math.ceil(textHeight) end
        local tall = TILE_ICON + TILE_GEM_STEP + 6 + nameTall
        rowTall = math.max(rowTall, tall)
        tile:SetHeight(tall)
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", card, "TOPLEFT", column * TILE_PITCH, at)
        tile.column, tile.row = column, math.floor((index - 1) / perRow)
        tile:Show()
    end
    for i = #list + 1, #self.tiles do self.tiles[i]:Hide() end
    local ends = at - rowTall - 4
    self.tilesLaid = { list = list, y = y, perRow = perRow, ends = ends }
    return ends
end

--- The words under a hunter's skills: "Skills to Find: Dash, Prowl". Nil
--- when there are none.
function UI.FindLineText(found)
    local now = found and found.now or {}
    if #now == 0 then return nil end
    local names, seen = {}, {}
    for _, entry in ipairs(now) do
        if not seen[entry.name] then
            seen[entry.name] = true
            names[#names + 1] = UI.SkillName(entry.name)
        end
    end
    return ("|c%s%s|r %s"):format(ns.COLORS.accent, L["Skills to Find:"], table.concat(names, ", "))
end

--- Lay the line under the skills at `y`, or hide it. Returns where the
--- card goes on.
function UI:ShowFindLine(text, y)
    local line = self.findLine
    line:SetShown(text ~= nil)
    if not text then return y end
    self.findText:SetText(text)
    local height = FIND_LINE
    local ok, textHeight = pcall(self.findText.GetStringHeight, self.findText)
    if ok and type(textHeight) == "number" and textHeight + 16 > height then height = math.ceil(textHeight + 16) end
    line:SetHeight(height)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", self.skillsCard, "TOPLEFT", 0, y - 6)
    line:SetPoint("TOPRIGHT", self.skillsCard, "TOPRIGHT", 0, y - 6)
    return y - 6 - height
end

--- Show Them: the Compendium's Skills to Find, for the pet out.
function UI:ShowSkillsToFind()
    local window = ns.CompendiumUI
    if not window then return end
    window:Show()
    if window.ShowView then window:ShowView("find") end
end

--- What a dim chip says for a demon still to come, and its hover.
function UI.LockedChipText(demon, level)
    local name = UI.DEMON_NAMES[demon] or demon
    return L.Format("%s at level %d", name, level),
        L.Format("Your trainer has a quest for it at level %d.", level)
end

--- The demon chips under the card's heading: one for each demon the
--- warlock has, then a dim one for each still to come, with the level it
--- opens at. Shown while there are two or more. Returns where the lines go.
function UI:ShowDemonChips(plan, y)
    local row = self.demonChipRow
    local demons = plan and plan.demons or {}
    local locked = plan and plan.locked or {}
    local chips = {}
    for _, demon in ipairs(demons) do chips[#chips + 1] = { demon = demon } end
    for _, entry in ipairs(locked) do
        chips[#chips + 1] = { demon = entry.name, level = entry.level }
    end
    if #chips < 2 then
        row:Hide()
        return y
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", self.skillsCard, "TOPLEFT", 1, y)
    row:SetPoint("TOPRIGHT", self.skillsCard, "TOPRIGHT", -1, y)
    row:Show()
    local x, lines = 12, 1
    local ok, width = pcall(self.skillsCard.GetWidth, self.skillsCard)
    local room = (ok and tonumber(width) or 0) - 2
    if room < 100 then room = 400 end
    for index, entry in ipairs(chips) do
        local chip = self.demonChips[index]
        if not chip then
            chip = CreateDemonChip(row)
            self.demonChips[index] = chip
        end
        local demon = entry.demon
        chip.demon = demon
        chip.picked = not entry.level and demon == plan.demon
        if entry.level then
            chip.label:SetText((UI.LockedChipText(demon, entry.level)))
            chip.tip = select(2, UI.LockedChipText(demon, entry.level))
            chip.label:SetTextColor(Theme.Unpack("dim"))
            chip:SetAlpha(0.7)
        else
            chip.label:SetText(UI.DEMON_NAMES[demon] or demon)
            chip.tip = false
            chip.label:SetTextColor(Theme.Unpack(chip.picked and "accentHi" or "muted"))
            chip:SetAlpha(1)
        end
        chip.background:SetColorTexture(Theme.Unpack(chip.picked and "glassActive" or "glass"))
        chip.edge:SetShown(chip.picked)
        local width = math.ceil((chip.label:GetStringWidth() or 60) + 24)
        -- A chip that would run past the card's edge starts a new line.
        if x > 12 and x + width > room - 12 then
            x, lines = 12, lines + 1
        end
        chip:SetWidth(width)
        chip:ClearAllPoints()
        chip:SetPoint("TOPLEFT", row, "TOPLEFT", x, -((CHIP_ROW - CHIP_HEIGHT) / 2) - (lines - 1) * CHIP_ROW)
        chip:Show()
        x = x + width + 6
    end
    for i = #chips + 1, #self.demonChips do self.demonChips[i]:Hide() end
    row:SetHeight(lines * CHIP_ROW)
    return y - lines * CHIP_ROW
end

--- Show the Way: the beast arrow points at the trainer the card names, a
--- pet trainer or a demon trainer.
function UI:ShowTheWayToTrainer()
    local trainer = self.skillTrainerPlace
    if trainer and ns.BeastArrow then ns.BeastArrow:FollowPlace(trainer) end
end

--- A click on a beast skill: the Compendium, searching for that skill.
function UI:ShowBeastsFor(name)
    local window = ns.CompendiumUI
    if not (window and window.ShowSkill) then return end
    window:ShowSkill(UI.SkillName(name))
end

--- The Feed buttons: the food card's, and the Next Step line's over that
--- line's own. Each is a secure action button, because casting Feed Pet is
--- protected, and belongs to UIParent rather than to this window: a window
--- holding a secure button cannot be closed or moved in combat. They are
--- anchored over the window only while out of combat, and let go of as
--- combat starts, which PLAYER_REGEN_DISABLED fires just before.
---
--- The game lets nothing size, place or point a secure button in combat, so
--- a window first opened in a fight has none yet: they are made when the
--- fight ends (PLAYER_REGEN_ENABLED) or at the next draw out of one.
function UI:BuildFeedButton()
    self:BuildFeedButtons()
    ns.RegisterEvent(self, "PLAYER_REGEN_DISABLED", function() UI:PlaceFeedButton(nil, true) end)
    ns.RegisterEvent(self, "PLAYER_REGEN_ENABLED", function()
        if UI.feedButton or not (UI.frame and UI.frame:IsShown()) then return end
        pcall(UI.Refresh, UI)
    end)
end

--- Make both Feed buttons, once, out of combat. True when they are there.
function UI:BuildFeedButtons()
    if self.feedButton then return true end
    if InCombat() then return false end

    local function Make(name)
        local button = Widgets.CreateButton(UIParent, L["Feed"], nil, {
            name = name,
            template = "SecureActionButtonTemplate",
            primary = true,
            width = 90,
            height = 22,
        })
        -- A layer above the window's own. On the same layer, the window
        -- rises over the button whenever it is opened or clicked, since the
        -- game brings a toplevel window to the front.
        button:SetFrameStrata("FULLSCREEN_DIALOG")
        button:RegisterForClicks("AnyUp", "AnyDown")
        button:Hide()
        return button
    end

    local button = Make("BlackthornesPetsFeedButton")
    button:HookScript("OnEnter", function(owner)
        if not (UI.feedEating and GameTooltip) then return end
        GameTooltip:SetOwner(owner, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Your pet is still eating."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function()
        if UI.feedEating and GameTooltip then GameTooltip:Hide() end
    end)
    self.nextFeedButton = Make("BlackthornesPetsNextFeedButton")
    self.feedButton = button
    return true
end

-- The pet's speed, damage and the rest move with buffs, which come in
-- bursts, so one redraw follows a moment after the last of them, and only
-- while the window is up.
local STAT_SETTLE = 0.2

function UI:WatchStats()
    local function Soon()
        if not (UI.frame and UI.frame:IsShown()) or UI.statsPending then return end
        if not (C_Timer and C_Timer.After) then return pcall(UI.RefreshFight, UI) end
        UI.statsPending = true
        C_Timer.After(STAT_SETTLE, function()
            UI.statsPending = nil
            pcall(UI.RefreshFight, UI)
        end)
    end
    for _, event in ipairs({
        "UNIT_ATTACK_SPEED", "UNIT_DAMAGE", "UNIT_ATTACK_POWER", "UNIT_RESISTANCES",
        "UNIT_MAXHEALTH", "UNIT_STATS",
    }) do
        ns.RegisterPetEvent(self, event, function(_, _, unit)
            if unit == nil or unit == "pet" then Soon() end
        end)
    end
end

--- Draw only how the pet fights again, where it stands. The rest of the tab
--- is laid out again only when that part grew or shrank.
function UI:RefreshFight()
    if not (self.frame and self.frame:IsShown()) then return end
    local laid = self.fightLaid
    if not laid then return self:Refresh() end
    if self:ShowFight(ns.PetStatus:ReadStats(), laid.top) ~= laid.height then self:Refresh() end
end

--- Point the Feed button at a stack of food and put it over the window, or,
--- with no stack, take it away. Does nothing in combat, when the game will
--- not allow it, unless `beforeCombat` says combat is only about to start.
function UI:PlaceFeedButton(stack, beforeCombat)
    if InCombat() and not beforeCombat then return end
    -- None yet (the window was first opened in a fight): made now, unless
    -- a fight is about to start.
    if not self.feedButton and (beforeCombat or not self:BuildFeedButtons()) then return end
    local button = self.feedButton

    local folded = ns.FoldWindow and ns.FoldWindow:IsFolded(self.frame)
    local open = self.frame and self.frame:IsShown() and not UI.Covered() and not folded
    self:PlaceNextFeed(stack and open and self.nextStep and self.nextStep.kind == "feed"
        and self.nextStep.stack or nil)
    if stack and open then
        -- While the pet is still eating it holds: "Eating (14s)".
        local left = ns.Food.Eating and ns.Food:Eating()
        button:SetAttribute("type", "macro")
        button:SetAttribute("macrotext", not left and ns.Food:FeedMacro(stack) or nil)
        self.feedEating = left ~= nil
        -- Plain "Feed": the food line beside it names the food.
        if left then
            button:SetText(L.Format("Eating (%ds)", left))
        else
            button:SetText(L["Feed"])
        end
        button:ClearAllPoints()
        -- At the right of the food line, where the food is.
        button:SetPoint("RIGHT", self.foodCard or self.frame, "RIGHT", 0, 0)
        button:SetFrameLevel(self.frame:GetFrameLevel() + 10)
        button:Show()
        self.feedStack = stack
    else
        button:Hide()
        button:ClearAllPoints()
        button:SetAttribute("macrotext", nil)
        self.feedStack = nil
        self.feedEating = nil
    end
    self:PlaceVersion()
end

--- The Next Step line's Feed button, over the line's right end, or away.
function UI:PlaceNextFeed(stack)
    local button = self.nextFeedButton
    if not button then return end
    if stack and self.nextLine and self.nextLine:IsShown() then
        local left = ns.Food.Eating and ns.Food:Eating()
        button:SetAttribute("type", "macro")
        button:SetAttribute("macrotext", not left and ns.Food:FeedMacro(stack) or nil)
        button:SetText(left and L.Format("Eating (%ds)", left) or L["Feed"])
        button:ClearAllPoints()
        button:SetPoint("RIGHT", self.nextLine, "RIGHT", 0, 0)
        button:SetFrameLevel(self.frame:GetFrameLevel() + 10)
        button:Show()
    else
        button:Hide()
        button:ClearAllPoints()
        button:SetAttribute("macrotext", nil)
    end
end

--- The ticker's countdown while the pet eats: only the words change.
function UI:ShowEatingLeft(left)
    if InCombat() then return end
    local next = self.nextFeedButton
    if next and next:IsShown() then next:SetText(L.Format("Eating (%ds)", left)) end
    local button = self.feedButton
    if not (button and self.feedEating and button:IsShown()) then return end
    button:SetText(L.Format("Eating (%ds)", left))
end

--- The version stays in the corner, under the cards. The Feed button sits
--- inside the food card now, so it no longer covers it.
function UI:PlaceVersion()
    local version = self.versionLabel
    if not version then return end
    version:ClearAllPoints()
    version:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -VersionInset(), 12)
end

--- Is the Settings window or the Pet Compendium open? The Feed button sits
--- a layer above every window, so it is put away while either is up, or it
--- would show through them and take their clicks.
function UI.Covered()
    -- The one Settings window (UI/OneSettings.lua) holds Settings now.
    local One = ns.OneSettings
    if One and One.IsShown then
        local ok, shown = pcall(One.IsShown, One)
        if ok and shown then return true end
    end
    for _, window in ipairs({ ns.SettingsUI, ns.CompendiumUI }) do
        local frame = window and rawget(window, "frame")
        if frame then
            local ok, shown = pcall(frame.IsShown, frame)
            if ok and shown then return true end
        end
    end
    return false
end

--- Settings and the Compendium tell the pets window when they open or
--- close, so the Feed button goes and comes back with them.
function UI:WatchCover(frame)
    if not (frame and frame.HookScript) then return end
    local function Again()
        if UI.frame and UI.frame:IsShown() then pcall(UI.Refresh, UI) end
    end
    frame:HookScript("OnShow", Again)
    frame:HookScript("OnHide", Again)
end

--- One line on where the Feed button is, for /bpet food.
function UI:FeedButtonState()
    local button = self.feedButton
    if not button then return "the Feed button was not built" end
    local ok, text = pcall(function()
        local shown = button:IsShown() and "shown" or "hidden"
        local visible = button:IsVisible() and "visible" or "not visible"
        return ("Feed button %s, %s, layer %s %s, window %s %s"):format(shown, visible,
            tostring(button:GetFrameStrata()), tostring(button:GetFrameLevel()),
            self.frame and tostring(self.frame:GetFrameStrata()) or "-",
            self.frame and tostring(self.frame:GetFrameLevel()) or "-")
    end)
    return ok and text or "could not read the Feed button"
end

--- The icon of an item, by its ID, or nil.
local function ItemIcon(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemIconByID then
        local ok, icon = pcall(C_Item.GetItemIconByID, itemID)
        if ok and icon then return icon end
    end
    if type(GetItemIcon) == "function" then
        local ok, icon = pcall(GetItemIcon, itemID)
        if ok and icon then return icon end
    end
    return nil
end

-- The palette key for each happiness level's colour (PetStatus names them
-- by the shared colours, where "bad" is the window's "loss").
local function MoodColor(level)
    local info = level and ns.PetStatus.HAPPINESS[level]
    if not info then return nil end
    return info.color == "bad" and "loss" or info.color
end

--- The words under the pet: its name, level and family, mood, loyalty,
--- experience and training points, laid out from the bottom up so they sit
--- on the stall's floor, with what has nothing to say left out.
function UI:ShowStall(status)
    local PetStatus = ns.PetStatus
    local info = self.info
    self.nameLabel:SetText(status.name or L["Your pet"])

    -- "Level 27 Cat". A pet named for its family has no family word.
    local family = status.family ~= status.name and status.family or nil
    local sub
    if status.level and family then
        sub = L.Format("Level %d %s", status.level, family)
    elseif status.level then
        sub = L.Format("Level %s", status.level)
    else
        sub = family
    end
    self.rows.pet.value:SetText(sub or "")

    local width = STALL - 44
    local y = 0
    local function Place(piece, height)
        piece:ClearAllPoints()
        piece:SetPoint("BOTTOMLEFT", info, "BOTTOMLEFT", 0, y)
        y = y + height
    end

    -- Training points free, at the very bottom.
    local free, chip = status.trainingFree, nil
    if free and status.trainingTotal and (status.trainingTotal > 0 or status.trainingSpent > 0) then
        if free < 0 then
            chip = { L.Format("%d training points over", -free), "loss" }
        elseif free == 1 then
            chip = { L["1 training point free"], "good" }
        else
            chip = { L.Format("%d training points free", free), free > 0 and "good" or "muted" }
        end
    end
    self.trainingChip:Set(chip and chip[1] or nil, chip and chip[2] or nil)
    self.trainingChip.detail = PetStatus:TrainingText(status)
    if chip then Place(self.trainingChip, 18) end

    local xp = self.meters.experience
    local xpText = PetStatus:ExperienceText(status)
    xp:SetShown(xpText ~= nil)
    xp.value:SetShown(xpText ~= nil)
    if xpText then
        xp.value:SetText(xpText)
        xp:SetWidth(width)
        Place(xp, XP_BAR + 18 + 4)
        xp.bar:Set(status.xp / status.xpMax)
    end

    -- Mood and loyalty share a line when they fit, else loyalty goes under.
    local mood = self.meters.happiness
    local info2 = status.happiness and PetStatus.HAPPINESS[status.happiness]
    local moodText
    if info2 then
        moodText = ("|c%s%s|r"):format(ns.COLORS[info2.color] or ns.COLORS.text, info2.name)
        if status.damagePercent then
            moodText = ("%s |c%s%s|r"):format(moodText, ns.COLORS.muted,
                L.Format("%d%% damage", status.damagePercent))
        end
        mood.dot:SetVertexColor(Theme.Unpack(MoodColor(status.happiness)))
    end
    mood:SetShown(moodText ~= nil)
    mood.value:SetShown(moodText ~= nil)
    mood.value:SetText(moodText or "")

    local loyalty = self.meters.loyalty
    local loyaltyText = PetStatus:LoyaltyText(status)
    loyalty:SetShown(loyaltyText ~= nil)
    loyalty.value:SetShown(loyaltyText ~= nil)
    if loyaltyText then
        local level = UI.LoyaltyLevel(status.loyalty)
        for i, gem in ipairs(loyalty.gems) do
            gem:SetShown(level ~= nil)
            gem:SetColorTexture(Theme.Unpack(level and i <= level and "accentHi" or "border"))
        end
        loyalty.value:SetText(loyaltyText)
        loyalty.value:ClearAllPoints()
        -- With no gems to show, the words take their place.
        loyalty.value:SetPoint("LEFT", loyalty, "LEFT", level and (6 * 12 + 4) or 0, 0)
        loyalty.wide = (level and (6 * 12 + 4) or 0) + math.ceil(Theme.TextWidth("small", Bare(loyaltyText)))
        loyalty:SetWidth(loyalty.wide)
    end
    local moodWide = moodText and (13 + math.ceil(Theme.TextWidth("normal", Bare(moodText)))) or 0
    local together = moodText and loyaltyText and moodWide + 16 + loyalty.wide <= width
    if loyaltyText and not together then Place(loyalty, 18) end
    if moodText then
        mood:SetWidth(width)
        Place(mood, 20)
        if together then
            loyalty:ClearAllPoints()
            loyalty:SetPoint("RIGHT", mood, "RIGHT", 0, 0)
        end
    end
    self.loyaltyBeside = together and true or false

    -- A warlock's soul shards, where a hunter's mood would be.
    local shards, shardColor
    if ns.SoulShards then shards, shardColor = ns.SoulShards:Chip() end
    self.shardChip:Set(shards, shardColor)
    if shards then Place(self.shardChip, 18) end

    y = y + 4
    self.rows.pet.value:ClearAllPoints()
    self.rows.pet.value:SetPoint("RIGHT", info, "RIGHT", 0, 0)
    self.rows.pet.value:SetPoint("BOTTOMLEFT", info, "BOTTOMLEFT", 0, y)
    y = y + 16
    self.nameLabel:ClearAllPoints()
    self.nameLabel:SetPoint("RIGHT", info, "RIGHT", 0, 0)
    self.nameLabel:SetPoint("BOTTOMLEFT", info, "BOTTOMLEFT", 0, y + 2)
    local nameTall = Theme.sizes.hero + 6
    local ok, textHeight = pcall(self.nameLabel.GetStringHeight, self.nameLabel)
    if ok and type(textHeight) == "number" and textHeight > nameTall then nameTall = math.ceil(textHeight) end
    y = y + 2 + nameTall
    info:SetHeight(y)
    self.infoFade:SetHeight(y + 16 + FADE_EXTRA)
end

--------------------------------------------------------------------------------
-- The pet as the game draws it
--
-- A model of the pet out (PlayerModel, SetUnit "pet"), drawn only while the
-- tab shows, again only when the pet or its look changes (UNIT_PET,
-- UNIT_MODEL_CHANGED), and let go of as the window hides. A drag turns it;
-- nothing else runs on OnUpdate. When the game gives no model the pet's
-- picture shows in a round frame instead.
--------------------------------------------------------------------------------

--- The model frame, made the first time it is needed, or false when the
--- client can't make one.
function UI:Model()
    if self.model ~= nil then return self.model end
    local ok, model = pcall(CreateFrame, "PlayerModel", nil, self.stage)
    if not ok or not model then
        self.model = false
        return false
    end
    model:SetAllPoints(self.stage)
    model:SetFrameLevel(self.stall:GetFrameLevel() + 2)
    pcall(model.SetKeepModelOnHide, model, false)
    model:EnableMouse(true)
    model:SetScript("OnMouseDown", function() UI:StartTurn() end)
    model:SetScript("OnMouseUp", function() UI:StopTurn() end)
    model:SetScript("OnHide", function() UI:StopTurn() end)
    model:Hide()
    self.model = model
    return model
end

--- Show the pet in the stall: the model when the game gives one, else its
--- picture in the round frame. Done again only when `modelDrawn` was let go.
function UI:DrawModel()
    if not (self.frame and self.frame:IsShown() and self.stall and self.body:IsShown()) then return end
    if self.modelDrawn then return end
    self.modelDrawn = true
    local model = self:Model()
    local shown = false
    if model then
        local ok = pcall(model.SetUnit, model, "pet")
        if ok then
            pcall(model.SetRotation, model, self.turn or TURN_START)
            shown = true
        end
    end
    if model then model:SetShown(shown) end
    self.fallback:SetShown(not shown)
    self.modelShown = shown
    if not shown and type(SetPortraitTexture) == "function" then
        pcall(SetPortraitTexture, self.portrait, "pet")
    end
end

--- Let the model go: it is drawn again the next time the tab shows.
function UI:ReleaseModel()
    self.modelDrawn = nil
    self:StopTurn()
    local model = self.model
    if model then
        pcall(model.ClearModel, model)
        model:Hide()
    end
end

--- The pet changed, or how it looks: drawn again now if the tab shows.
function UI:ModelChanged()
    self.modelDrawn = nil
    self:DrawModel()
end

function UI:WatchModel()
    ns.RegisterPetEvent(self, "UNIT_PET", function(_, _, unit)
        if unit == nil or unit == "player" then UI:ModelChanged() end
    end)
    ns.RegisterPetEvent(self, "UNIT_MODEL_CHANGED", function(_, _, unit)
        if unit == "pet" then UI:ModelChanged() end
    end)
end

--- Drag to turn: the pet follows the mouse while the button is held.
function UI:StartTurn()
    local model = self.model
    if not model or type(GetCursorPosition) ~= "function" then return end
    local ok, x = pcall(GetCursorPosition)
    if not ok or type(x) ~= "number" then return end
    local from, start = x, self.turn or TURN_START
    model:SetScript("OnUpdate", function(frame)
        local okNow, now = pcall(GetCursorPosition)
        if not okNow or type(now) ~= "number" then return end
        UI.turn = start + (now - from) * TURN_SPEED
        pcall(frame.SetRotation, frame, UI.turn)
    end)
end

function UI:StopTurn()
    if self.model then self.model:SetScript("OnUpdate", nil) end
end

--- The food line: the food it eats next, how many there are and how long
--- they keep it happy. Returns the stacks, best first.
function UI:ShowFood(status, top)
    local line = self.foodCard
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", self.side, "TOPLEFT", 0, top)
    line:SetPoint("TOPRIGHT", self.side, "TOPRIGHT", 0, top)

    -- The kept scan, unless the bags changed: this runs on every pet event
    -- and the status check while the window is open.
    local stacks = ns.Food:Latest(status)
    local best = stacks[1]
    local total = ns.Food:Count(stacks)
    local hours = ns.Butler and ns.Butler.Hours and ns.Butler.Hours(stacks)
    self.foodItemID = best and tonumber(best.itemID) or nil
    self.foodDiet = ns.PetStatus:FoodText(status)
    self.foodIcon:SetShown(best ~= nil)
    if best then
        local icon = ItemIcon(best.itemID)
        if icon then self.foodIcon:SetTexture(icon) end
        if ns.ItemLook then
            ns.ItemLook.SetItem(self.foodIcon, best.itemID)
            ns.ItemLook.SetCount(self.foodIcon, total)
        end
        self.foodName:SetText(ns.Food.ShownName(best))
        local sub
        if hours and hours >= 0.1 then
            local shown = hours >= 2 and ("%d"):format(math.floor(hours + 0.5)) or ("%.1f"):format(hours)
            sub = L.Format("%d in your bags, about %s hours", total, shown)
        elseif hours then
            sub = ("%s, |c%s%s|r"):format(L.Format("%d in your bags (%s)", total, ns.Food:EffectLabel(best.effect)),
                ns.COLORS.bad, L["Not enough food to keep it happy"])
        else
            sub = L.Format("%d in your bags (%s)", total, ns.Food:EffectLabel(best.effect))
        end
        if total < ns.Food.LOW_FOOD then
            sub = sub .. (", |c%s%s|r"):format(ns.COLORS.warn, L["running low"])
        end
        self.rows.food.value:SetText(sub)
    else
        self.foodName:SetText(L["No food"])
        self.rows.food.value:SetText(("|c%s%s|r"):format(ns.COLORS.bad, L["None in your bags"]))
    end
    return stacks, FOOD_LINE
end

--- How it fights: damage a second large, a hit beside it, the rest on one
--- small line under them. Returns how tall it is.
function UI:ShowFight(stats, top)
    local PetStatus = ns.PetStatus
    local fight = self.fightCard
    fight:ClearAllPoints()
    fight:SetPoint("TOPLEFT", self.side, "TOPLEFT", 0, top)
    fight:SetPoint("TOPRIGHT", self.side, "TOPRIGHT", 0, top)

    local height = 0
    local hasHit = stats.damageMin ~= nil
    local hasDps = hasHit and stats.dps ~= nil
    self.dpsNumber:SetShown(hasDps)
    self.dpsCaption:SetShown(hasDps)
    self.hitNumber:SetShown(hasHit)
    self.hitCaption:SetShown(hasHit)
    if hasHit then
        self.hitCaption:ClearAllPoints()
        if hasDps then
            self.dpsNumber:SetText(("%.1f"):format(stats.dps))
            self.dpsNumber:ClearAllPoints()
            self.dpsNumber:SetPoint("TOPLEFT", fight, "TOPLEFT",
                math.ceil(Theme.TextWidth("small", L["Damage a Second:"])) + 6, 0)
            self.dpsCaption:ClearAllPoints()
            self.dpsCaption:SetPoint("BOTTOMRIGHT", self.dpsNumber, "BOTTOMLEFT", -6, 3)
            self.hitCaption:SetPoint("BOTTOMLEFT", self.dpsNumber, "BOTTOMRIGHT", 16, 3)
        else
            self.hitCaption:SetPoint("TOPLEFT", fight, "TOPLEFT", 0, -6)
        end
        self.hitNumber:SetText(L.Format("%d to %d", stats.damageMin, stats.damageMax))
        self.hitNumber:ClearAllPoints()
        self.hitNumber:SetPoint("BOTTOMLEFT", self.hitCaption, "BOTTOMRIGHT", 4, -1)
        height = Theme.sizes.hero + 8
    end

    local parts = {}
    for _, spec in ipairs(FIGHT_ROWS) do
        local value = ({
            health = PetStatus:HealthText(stats),
            speed = PetStatus:SpeedText(stats),
            attackPower = PetStatus:AttackPowerText(stats),
            armor = PetStatus:ArmorText(stats),
            resistances = PetStatus:ResistanceText(stats),
        })[spec.key]
        -- Each label in gold, its value in white (Label: Value).
        if value then parts[#parts + 1] = ("%s |c%s%s|r"):format(spec.label, ns.COLORS.text, value) end
    end
    local line = self.statLine
    line:SetShown(#parts > 0)
    if #parts > 0 then
        line:SetText(table.concat(parts, "    "))
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", fight, "TOPLEFT", 0, -height)
        line:SetPoint("RIGHT", fight, "RIGHT", 0, 0)
        local tall = 14
        local ok, textHeight = pcall(line.GetStringHeight, line)
        if ok and type(textHeight) == "number" and textHeight > tall then tall = math.ceil(textHeight) end
        height = height + tall
    end
    fight:SetShown(height > 0)
    fight:SetHeight(math.max(height, 1))
    return height
end

--- Fill the tab from a PetStatus reading: everything with nothing to say
--- is left out, and what is left closes up.
function UI:ShowStatus(status)
    self.body:SetShown(status.exists == true)
    self.emptyLabel:SetShown(not status.exists)
    self.emptyPaw:SetShown(not status.exists)
    self.rows.pet.value:SetShown(status.exists == true)
    if not status.exists then
        self:ReleaseModel()
        self:PlaceFeedButton(nil)
        self:SetPetHeight(HEIGHT)
        self.fightLaid = nil
        return
    end

    self:ShowStall(status)
    self:DrawModel()

    local plan, trainer = self:SkillPlan()
    local y = 0
    local nextHeight = self:ShowNextStep(self:NextStepFor(status, self:StepPlan(plan), trainer), y)
    self.nextExtra = nextHeight and (nextHeight + 16) or 0
    y = y - self.nextExtra

    local stacks
    if status.foods then
        self.foodCard:Show()
        local height
        stacks, height = self:ShowFood(status, y)
        y = y - height - 16
    else
        self.foodCard:Hide()
    end

    local fightHeight = self:ShowFight(ns.PetStatus:ReadStats(), y)
    self.fightLaid = { top = y, height = fightHeight }
    if fightHeight > 0 then y = y - fightHeight - 14 end

    self:ShowSkillsUnder(y, plan, trainer)
    self:PlaceFeedButton(stacks and stacks[1] or nil)
end

--- The skills under how it fights, past one fine line. The window grows to
--- fit them, never below its usual height.
function UI:ShowSkillsUnder(top, plan, trainer)
    if plan == nil and trainer == nil then plan, trainer = self:SkillPlan() end
    local rule = self.skillsRule
    local skillsHeight = (plan or trainer) and self:ShowSkills(plan, trainer, top - 14) or nil
    if not skillsHeight then
        self.skillsCard:Hide()
        rule:Hide()
        self:SetPetHeight(math.max(HEIGHT, HEADER + 14 + (-top) + FOOT))
        return
    end
    rule:ClearAllPoints()
    rule:SetPoint("TOPLEFT", self.side, "TOPLEFT", 0, top)
    rule:SetPoint("TOPRIGHT", self.side, "TOPRIGHT", 0, top)
    rule:Show()
    self.skillsCard:SetHeight(skillsHeight)
    self:SetPetHeight(math.max(HEIGHT, HEADER + 14 + (-(top - 14)) + skillsHeight + FOOT))
end

--- The skills plan for the pet or demon out, and its nearest trainer.
function UI:SkillPlan()
    local plan = ns.PetSkills and ns.PetSkills:Current()
    local trainer = plan and ns.PetSkills:Trainer()
    if not plan and ns.DemonSkills then
        plan = ns.DemonSkills:Current(self.demonPick)
        trainer = plan and ns.DemonSkills:Trainer()
    end
    return plan, trainer
end

--- The plan the Next Step line reads: the demon that is out, even when the
--- Skills card shows another demon's chip.
function UI:StepPlan(plan)
    if type(plan) == "table" and plan.demon and plan.out and plan.demon ~= plan.out and ns.DemonSkills then
        return ns.DemonSkills:Current(nil) or plan
    end
    return plan
end

--- How tall the Pet tab needs to be. Every tab grows with it when it needs
--- more than the others (UI/PetsTabs.lua).
function UI:SetPetHeight(height)
    self.petHeight = height
    if ns.PetsTabs then
        ns.PetsTabs:Need("pet", nil, height)
    elseif self.frame then
        self.frame:SetHeight(height)
    end
end

--------------------------------------------------------------------------------
-- Filling it in
--------------------------------------------------------------------------------

--- The player's class token ("HUNTER", "WARLOCK"), or nil if unreadable.
function UI:PlayerClass()
    if type(UnitClass) ~= "function" then return nil end
    local ok, _, token = pcall(UnitClass, "player")
    if ok and type(token) == "string" then return token end
    return nil
end

--- Whether this character's class keeps pets the addon is for.
function UI:HasPetClass()
    local class = self:PlayerClass()
    return class == "HUNTER" or class == "WARLOCK"
end

--- Bring the window up to date with the character.
function UI:Refresh()
    if not (self.frame and self.frame:IsShown()) then return end

    local class = self:PlayerClass()
    if class == "HUNTER" then
        self.subtitle:SetText(L["Hunter"])
    elseif class == "WARLOCK" then
        self.subtitle:SetText(L["Warlock"])
    else
        self.subtitle:SetText("")
    end

    if self:HasPetClass() then
        self.footer:SetText("")
        self:ShowStatus(ns.PetStatus:Read())
    else
        self.footer:SetText(L["Pets is for hunters and warlocks."])
        self:ShowStatus({ exists = false })
        self.emptyLabel:Hide()
    end
end

--------------------------------------------------------------------------------
-- Position and visibility
--------------------------------------------------------------------------------

function UI:SavePosition()
    if not (ns.db and self.frame) then return end
    local point, _, relativePoint, x, y = self.frame:GetPoint()
    ns.db.point, ns.db.relativePoint, ns.db.x, ns.db.y = point, relativePoint, x, y
    if ns.PetsTabs then ns.PetsTabs:Save(self.frame) end
end

function UI:RestorePosition()
    if not self.frame then return end
    local db = ns.db or {}
    self.frame:ClearAllPoints()
    self.frame:SetPoint(db.point or "CENTER", UIParent, db.relativePoint or "CENTER",
        db.x or 0, db.y or 40)
end

function UI:Show()
    -- With "One Window:" ticked, the one window opens on Pets instead
    -- (UI/PetsTabs.lua), and lays this window in.
    if ns.PetsTabs and ns.PetsTabs:Route("pet") then return end
    self:Build()
    if not self.frame:IsShown() then
        self.tilesLaid = nil
        -- Opened from another tab, it takes that tab's place and does not
        -- open again with a flourish: it is the same window.
        local how = ns.PetsTabs and ns.PetsTabs:Take(self)
        if not how then self:RestorePosition() end
        self.frame:Show()
        if not how and ns.PetsTabs then ns.PetsTabs:Settle(self.frame) end
        if how ~= "switch" then
            ns.Motion:Open(self.frame)
            -- A light runs round the portrait as it opens.
            if ns.Titanforged then ns.Titanforged:Opened(self.frame) end
        end
    end
    -- Asked for again while folded: open it full.
    if ns.FoldWindow then ns.FoldWindow:Unfold(self.frame) end
    self:Refresh()
end

function UI:Hide()
    if self.frame then self.frame:Hide() end
end

-- The window's key, under Options, Keybindings, AddOns (Bindings.xml).
-- No key is set for the player. It does what /bpet on its own does, so
-- with the one window on it opens or closes this addon's tab.
_G.BINDING_HEADER_BLACKTHORNESPETS = "Blackthornes Pets"
_G.BINDING_CATEGORY_BLACKTHORNESPETS = _G.BINDING_HEADER_BLACKTHORNESPETS
_G.BINDING_NAME_BLACKTHORNESPETS_TOGGLE = L["Open or close the window"]

function UI:Toggle()
    if self.frame and self.frame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end

ns.RegisterCommand("window", L["open the pets window (so does /bpet on its own)"], function()
    UI:Toggle()
end)

-- Kept folded through a /reload, its round button opens it (UI/FoldWindow.lua).
if ns.FoldWindow and ns.FoldWindow.Opener then
    ns.FoldWindow:Opener("Main", { open = function() UI:Show() end })
end
