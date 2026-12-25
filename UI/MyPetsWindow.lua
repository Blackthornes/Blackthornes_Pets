-- Blackthornes Pets -- UI/MyPetsWindow.lua
-- The My Pets tab, between Pet and Compendium (the owner said build it from
-- a mockup, 2026-11-26), for hunters only: a card for every pet you own,
-- the one out and the ones in the stable, as each was last seen
-- (Logic/MyPets.lua).
--
-- The bold look (the owner said build it from a mockup, 2026-12-02): one
-- stall a pet across the tab, split by thin posts. The pet out stands lit,
-- as the game draws it; a stabled pet's picture sits in a round frame in a
-- dim stall, since the game gives no model for it. Under each: its name,
-- level and family, Out Now or In the Stable, the skills it knows as small
-- icons, and how many it still has to find by taming, with Show Them to
-- open that list in the Compendium. How many stable slots are used sits in
-- the top line.
--
-- It is drawn when the tab opens and when the save changes (a pet out, the
-- stable opened), never on a timer.

local ADDON, ns = ...
local L = ns.L

local MyPetsUI = ns.NewModule("MyPetsUI")

local Theme = ns.Theme
local Widgets = ns.Widgets

local WIDTH = ns.PetsTabs and ns.PetsTabs.WIDTH or 820
local HEIGHT = ns.PetsTabs and ns.PetsTabs.HEIGHT or 586
local PADDING = 18

--- How far in from the right edge the version sits: clear of the size grip
--- in the corner in the glass look (UI/GlassLook.lua).
local function VersionInset()
    local Glass = ns.GlassLook
    local room = Glass and type(Glass.GripRoom) == "function" and Glass.GripRoom() or 0
    return math.max(PADDING, room)
end
local HEADER = 44
local FOOT = 40
local EDGE_PAD = 11
-- The slots line in the top line stops short of the gems at the right.
local GEMS = 116
local COLUMNS = 3
local ICON = 18
local FALLBACK = 84
-- Where the words start under a stall's pet, from its bottom.
local WORDS = 112
local SHOW_WIDTH = 100
local MEDIA = ([[Interface\AddOns\%s\Media\Frame\]]):format(ADDON)

--------------------------------------------------------------------------------
-- Construction
--------------------------------------------------------------------------------

function MyPetsUI:Build()
    if self.frame then return self.frame end

    local frame = CreateFrame("Frame", "BlackthornesPetsMyPets", UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")

    Theme.Fill(frame, "window")

    if ns.Titanforged then
        local dress = {
            title = "Blackthornes Pets",
            portrait = true,
            close = function() MyPetsUI:Hide() end,
        }
        if ns.PetsTabs then ns.PetsTabs.DressOptions(dress) end
        local trim = ns.Titanforged:Dress(frame, dress)
        self.trim = trim
        local left, right, top, bottom = ns.Titanforged.Reach(trim)
        if frame.SetClampRectInsets then
            frame:SetClampRectInsets(-left, right, top, -bottom)
        end
    else
        Theme.Border(frame, "borderLit")
    end

    if ns.FoldWindow then
        ns.FoldWindow:Add(frame, { key = "MyPets", onToggle = function(folded)
            if not folded then MyPetsUI:Refresh() end
        end })
    end
    if ns.SharedWindow and ns.SharedWindow.AddSwap then ns.SharedWindow.AddSwap(frame, "pets") end

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.PetsTabs then ns.PetsTabs:Save(self) end
    end)

    self.sizeGrip = Widgets.WindowGrip(frame, "windowScale", function()
        if ns.PetsTabs then ns.PetsTabs:Save(frame) end
    end)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta) MyPetsUI:ScrollBy(-delta) end)

    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, "BlackthornesPetsMyPets")
    end

    self.frame = frame
    if ns.PetsTabs then ns.PetsTabs:Attach(self, "mypets") end
    frame:HookScript("OnHide", function() if ns.PetsTabs then ns.PetsTabs:Closed(frame) end end)
    frame:HookScript("OnHide", function() if ns.Compendium then ns.Compendium:LetGoSoon() end end)
    frame:HookScript("OnHide", function() MyPetsUI:ReleaseModels() end)
    if ns.UI and ns.UI.WatchCover then ns.UI:WatchCover(frame) end

    -- The stalls fill the tab under the top line, edge to edge.
    local area = CreateFrame("Frame", nil, frame)
    area:SetPoint("TOPLEFT", EDGE_PAD, -HEADER)
    area:SetPoint("BOTTOMRIGHT", -EDGE_PAD, EDGE_PAD)
    self.area = area
    self.cards = {}

    local empty = Theme.CreateLabel(area, "normal", "muted", "CENTER")
    empty:SetPoint("TOP", area, "TOP", 0, -60)
    empty:SetPoint("LEFT", 20, 0)
    empty:SetPoint("RIGHT", -20, 0)
    empty:SetWordWrap(true)
    empty:SetText(L["Call your pet or open the stable to see your pets here."])
    empty:Hide()
    self.empty = empty

    local version = Theme.CreateLabel(frame, "tiny", "dim", "RIGHT")
    version:SetPoint("BOTTOMRIGHT", -VersionInset(), 14)
    version:SetText(ns.VersionLabel and ns.VersionLabel() or "")
    self.versionLabel = version

    -- How many stable slots are used, in the top line at the right:
    -- "Stable: 1 of 2", with the stable master line on its hover.
    local footer = Theme.CreateLabel(frame, "small", "text", "RIGHT")
    footer:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -GEMS, -18)
    self.footer = footer
    local footerLabel = Theme.CreateLabel(frame, "small", "muted", "RIGHT")
    footerLabel:SetPoint("RIGHT", footer, "LEFT", -4, 0)
    self.footerLabel = footerLabel
    local footerHover = CreateFrame("Frame", nil, frame)
    footerHover:SetPoint("TOPLEFT", footerLabel, "TOPLEFT", -4, 4)
    footerHover:SetPoint("BOTTOMRIGHT", footer, "BOTTOMRIGHT", 4, -4)
    footerHover:EnableMouse(true)
    footerHover:SetScript("OnEnter", function(hover)
        if not GameTooltip then return end
        GameTooltip:SetOwner(hover, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L["Visit a stable master to swap pets."], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    footerHover:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    footerHover:Hide()
    self.footerHover = footerHover
    version:Hide()

    frame:Hide()
    return frame
end

--- A stall, built once and kept: the light, the pet's place and the words
--- under it.
function MyPetsUI:Card(index)
    local card = self.cards[index]
    if card then return card end
    card = CreateFrame("Frame", nil, self.area)
    card.background = Theme.Fill(card, "glassAlt")

    -- The light falls only on the pet out (FillCard).
    local glow = card:CreateTexture(nil, "BACKGROUND", nil, 2)
    glow:SetTexture(MEDIA .. "Glow")
    pcall(glow.SetBlendMode, glow, "ADD")
    glow:SetVertexColor(Theme.Unpack((ns.GlassLook and type(ns.GlassLook.On) == "function"
        and ns.GlassLook.On() == true) and "text" or "accent"))
    glow:SetSize(260, 240)
    glow:SetPoint("CENTER", card, "TOP", 0, -130)
    card.glow = glow
    local cone = card:CreateTexture(nil, "BACKGROUND", nil, 3)
    cone:SetPoint("TOP", card, "TOP", 0, 0)
    cone:SetSize(170, 230)
    -- Neutral light in glass, as the Pet tab's stall.
    local neutral = ns.GlassLook and type(ns.GlassLook.On) == "function" and ns.GlassLook.On() == true
    Theme.SetGradientAlpha(cone, "VERTICAL", neutral and "text" or "accent", 0, neutral and 0.09 or 0.14)
    pcall(cone.SetBlendMode, cone, "ADD")
    if cone.SetVertexOffset then
        pcall(cone.SetVertexOffset, cone, 1, 60, 0)
        pcall(cone.SetVertexOffset, cone, 3, -60, 0)
    end
    card.cone = cone
    local floor = card:CreateTexture(nil, "BACKGROUND", nil, 1)
    floor:SetPoint("BOTTOMLEFT")
    floor:SetPoint("BOTTOMRIGHT")
    floor:SetHeight(WORDS + 40)
    Theme.SetGradientAlpha(floor, "VERTICAL", "window", 0.95, 0)

    -- A thin post on its right, between it and the next.
    local post = card:CreateTexture(nil, "ARTWORK")
    post:SetPoint("TOPRIGHT")
    post:SetPoint("BOTTOMRIGHT")
    post:SetWidth(2)
    post:SetColorTexture(Theme.Unpack("metal", 0.45))
    card.post = post

    -- Where the pet stands: the model for the pet out, else its picture in
    -- a round frame.
    local stage = CreateFrame("Frame", nil, card)
    stage:SetPoint("TOPLEFT", 8, -8)
    stage:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -8, WORDS + 8)
    card.stage = stage
    local round = CreateFrame("Frame", nil, stage)
    round:SetSize(FALLBACK, FALLBACK)
    round:SetPoint("CENTER")
    local ring = round:CreateTexture(nil, "ARTWORK")
    ring:SetTexture(MEDIA .. "Portrait")
    ring:SetAllPoints(round)
    card.icon = round:CreateTexture(nil, "OVERLAY")
    card.icon:SetPoint("TOPLEFT", 12, -12)
    card.icon:SetPoint("BOTTOMRIGHT", -12, 12)
    if card.icon.SetTexCoord then card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    card.round = round

    card.name = Theme.CreateLabel(card, "hero", "accentHi")
    card.name:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 16, WORDS - 30)
    card.name:SetPoint("RIGHT", card, "RIGHT", -12, 0)
    card.family = Theme.CreateLabel(card, "small", "muted")
    card.family:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -4)
    -- Out Now or In the Stable, after the family.
    local tag = CreateFrame("Frame", nil, card)
    tag:SetHeight(14)
    tag:SetPoint("LEFT", card.family, "RIGHT", 8, 0)
    tag.label = Theme.CreateLabel(tag, "small", "muted")
    tag.label:SetPoint("LEFT")
    card.tag = tag

    card.chipTop = -(WORDS - 30 + 0)
    card.chips = {}

    card.find = Theme.CreateLabel(card, "small", "text")
    card.find:SetPoint("BOTTOMLEFT", 16, 18)
    card.find:SetWordWrap(true)
    card.show = Widgets.CreateButton(card, L["Show Them"], function()
        MyPetsUI:ShowThem(rawget(card, "pet"))
    end, { primary = true, width = SHOW_WIDTH, height = 22 })
    card.show:SetPoint("BOTTOMRIGHT", -14, 14)
    card.find:SetPoint("RIGHT", card.show, "LEFT", -8, 0)

    self.cards[index] = card
    return card
end

--- A skill's small icon under a stall, its name and rank on the hover.
local function Chip(card, index)
    local chip = card.chips[index]
    if chip then return chip end
    chip = CreateFrame("Frame", nil, card)
    chip:SetSize(ICON, ICON)
    Theme.Fill(chip, "well")
    Theme.Border(chip, "metal")
    chip.icon = chip:CreateTexture(nil, "ARTWORK")
    chip.icon:SetPoint("TOPLEFT", 1, -1)
    chip.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    if chip.icon.SetTexCoord then chip.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    chip:EnableMouse(true)
    chip:SetScript("OnEnter", function(self)
        if not (GameTooltip and self.text) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(self.text, 1, 1, 1)
        GameTooltip:Show()
    end)
    chip:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    card.chips[index] = chip
    return chip
end

--------------------------------------------------------------------------------
-- What a card says
--------------------------------------------------------------------------------

--- The skills a pet knows, as { { name, rank } }, in name order.
function MyPetsUI.SkillList(pet)
    local list = {}
    for name, rank in pairs(pet and pet.known or {}) do
        list[#list + 1] = { name = name, rank = rank }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

--- The card's foot: what it still has to find, and whether Show Them shows.
--- Returns the words, their colour and true when Show Them belongs.
function MyPetsUI.FindText(found)
    if not found then return L["Call it out once to see its skills."], "muted", false end
    local count = #(found.now or {})
    if count == 0 and (found.have or 0) < (found.of or 0) then
        -- Not one to tame now, but not every one it could have: one you can
        -- teach it, else the level the next beast can be tamed at.
        if (found.teach or 0) > 0 then return L["Open Beast Training to teach it."], "muted", false end
        local soon = found.later and found.later[1]
        if soon and soon.level then return L.Format("Next skill at level %d", soon.level), "muted", false end
    end
    if count == 0 then return L["Has every skill for its level"], "good", false end
    if count == 1 then return L["1 skill to find"], "accent", true end
    return L.Format("%d skills to find", count), "accent", true
end

--- The value after "Stable:" in the top line: "1 of 2". Nil before the
--- stable was ever opened.
function MyPetsUI.SlotsText(used, total)
    if not total then return nil end
    return L.Format("%d of %d", used or 0, total)
end

--- Lay a stall's skill icons in one row under its family line, as many as
--- fit. Returns how many show.
local function LayChips(card, skills, width)
    local room = width - 32
    local fit = math.max(0, math.floor((room + 4) / (ICON + 4)))
    local shown = 0
    for i, skill in ipairs(skills) do
        local chip = Chip(card, i)
        chip.text = L.Format("%s Rank %d", ns.Taming:ShownName(skill.name), skill.rank)
        chip.icon:SetTexture(ns.PetSkills and ns.PetSkills.Icon(skill.name, skill.rank) or nil)
        if i > fit then
            chip:Hide()
        else
            chip:ClearAllPoints()
            chip:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 16 + (i - 1) * (ICON + 4), 48)
            chip:Show()
            shown = shown + 1
        end
    end
    for i = #skills + 1, #card.chips do card.chips[i]:Hide() end
    return shown
end

--- Is a pet out now? The save marks the pet that is with you, out or
--- put away; only the game says which.
local function PetOut()
    if type(UnitExists) ~= "function" then return false end
    local ok, exists = pcall(UnitExists, "pet")
    return ok and exists == true
end

--- Fill a stall from a saved pet.
function MyPetsUI:FillCard(card, pet, width)
    card.pet = pet
    -- With you but put away: no light, and it says so.
    local away = pet.active == true and not PetOut()
    local active = pet.active == true and not away
    card.active = active
    card.glow:SetAlpha(active and 0.22 or 0)
    card.cone:SetShown(active)
    card.background:SetColorTexture(Theme.Unpack(active and "glassAlt" or "window"))
    card.icon:SetTexture(pet.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    card.icon:SetAlpha(active and 1 or 0.7)
    card.name:SetText(pet.name or "")
    card.name:SetTextColor(Theme.Unpack(active and "accentHi" or "accent"))
    local family = pet.family
    if pet.level and family then
        family = L.Format("Level %d %s", pet.level, family)
    elseif pet.level then
        family = L.Format("Level %s", pet.level)
    end
    card.family:SetText(family or "")

    local tagText = active and L["Out Now"] or away and L["Put Away"] or L["In the Stable"]
    card.tag.label:SetText(tagText)
    card.tag.label:SetTextColor(Theme.Unpack(active and "good" or "dim"))
    card.tag:SetWidth(math.ceil(Theme.TextWidth("small", tagText) or 0) + 2)

    LayChips(card, MyPetsUI.SkillList(pet), width)

    local found = ns.MyPets and ns.MyPets:ToFind(pet)
    local text, color, button = MyPetsUI.FindText(found)
    card.find:SetText(text)
    card.find:SetTextColor(Theme.Unpack(color == "accent" and "text" or "muted"))
    card.show:SetShown(button)
    card:Show()
    self:Stage(card)
end

--- The pet out stands as the game draws it, while the tab shows; the
--- others, and the pet out while it is put away, show their picture. The model is made once and set again only
--- when the stall's pet changes.
function MyPetsUI:Stage(card)
    local shown = false
    -- Put away, the pet has no model to draw: its picture shows instead.
    if card.active and PetOut() and self.frame and self.frame:IsShown() then
        local model = rawget(card, "model")
        if model == nil then
            local ok, made = pcall(CreateFrame, "PlayerModel", nil, card.stage)
            model = ok and made or false
            if model then
                model:SetAllPoints(card.stage)
                pcall(model.SetKeepModelOnHide, model, false)
                model:Hide()
            end
            card.model = model
        end
        if model then
            if rawget(card, "modelFor") ~= card.pet then
                card.modelFor = pcall(model.SetUnit, model, "pet") and card.pet or nil
                if card.modelFor then pcall(model.SetRotation, model, 0.6) end
            end
            shown = rawget(card, "modelFor") ~= nil
            model:SetShown(shown)
        end
    elseif rawget(card, "model") then
        card.model:Hide()
        card.modelFor = nil
    end
    card.round:SetShown(not shown)
    card.modelShown = shown
end

--- The tab hid: every model is let go.
function MyPetsUI:ReleaseModels()
    for _, card in ipairs(self.cards or {}) do
        if rawget(card, "model") then
            pcall(card.model.ClearModel, card.model)
            card.model:Hide()
            card.modelFor = nil
        end
    end
end

--------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------

function MyPetsUI:Refresh()
    if not (self.frame and self.frame:IsShown()) then return end
    local pets = ns.MyPets and ns.MyPets:List() or {}
    self.pets = pets
    self.empty:SetShown(#pets == 0)
    self.offset = math.max(0, math.min(self.offset or 0, #pets - COLUMNS))
    self:Draw()
    local used, total
    if ns.MyPets then used, total = ns.MyPets:Slots() end
    local slots = MyPetsUI.SlotsText(used, total)
    self.footer:SetText(slots or "")
    self.footerLabel:SetText(slots and L["Stable:"] or "")
    self.footerHover:SetShown(slots ~= nil)
end

--- Lay the stalls out, three across, from pet `offset` on.
function MyPetsUI:Draw()
    local pets = self.pets or {}
    local width = self.area:GetWidth()
    if type(width) ~= "number" or width <= 0 then width = WIDTH - 2 * EDGE_PAD end
    local cardWidth = math.floor(width / COLUMNS)
    self.rowsShown = 1
    local first = (self.offset or 0) + 1
    local index = 0
    for at = first, math.min(#pets, first + COLUMNS - 1) do
        index = index + 1
        local card = self:Card(index)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", self.area, "TOPLEFT", (index - 1) * cardWidth, 0)
        card:SetPoint("BOTTOMLEFT", self.area, "BOTTOMLEFT", (index - 1) * cardWidth, 0)
        card:SetWidth(cardWidth)
        -- The last stall needs no post on its right.
        card.post:SetShown(index < COLUMNS)
        self:FillCard(card, pets[at], cardWidth)
    end
    for i = index + 1, #self.cards do
        local card = self.cards[i]
        card.pet = nil
        if rawget(card, "model") then card.model:Hide() end
        card.modelFor = nil
        card:Hide()
    end
end

--- The wheel moves the stalls along by one pet.
function MyPetsUI:ScrollBy(steps)
    local offset = math.max(0, math.min(#(self.pets or {}) - COLUMNS, (self.offset or 0) + steps))
    if offset == (self.offset or 0) then return end
    self.offset = offset
    self:Draw()
end

--- Show Them: the Compendium's Skills to Find, for this pet. The pet out
--- is read live; any other, put away with you too, as it was last seen.
function MyPetsUI:ShowThem(pet)
    local window = ns.CompendiumUI
    if not (pet and window) then return end
    window:Show()
    local out = pet.active == true and PetOut()
    window:ShowView("find", nil, not out and pet or nil)
end

--- The window took the size every tab shares (UI/PetsTabs.lua).
function MyPetsUI:OnTabSize()
    self:Refresh()
end

--------------------------------------------------------------------------------
-- Visibility
--------------------------------------------------------------------------------

function MyPetsUI:Show()
    if ns.PetsTabs and ns.PetsTabs:Route("mypets") then return end
    self:Build()
    if not self.frame:IsShown() then
        local how = ns.PetsTabs and ns.PetsTabs:Take(self)
        if not how then
            self.frame:ClearAllPoints()
            self.frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
        end
        self.frame:Show()
        if not how and ns.PetsTabs then ns.PetsTabs:Settle(self.frame) end
        if how ~= "switch" then
            if ns.Motion then ns.Motion:Open(self.frame) end
            if ns.Titanforged then ns.Titanforged:Opened(self.frame) end
        end
    end
    if ns.FoldWindow then ns.FoldWindow:Unfold(self.frame) end
    -- The pet out is read afresh as the tab opens.
    if ns.MyPets then ns.MyPets:ReadOut() end
    self:Refresh()
end

function MyPetsUI:Hide()
    if self.frame then self.frame:Hide() end
end

function MyPetsUI:Toggle()
    if self.frame and self.frame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end
