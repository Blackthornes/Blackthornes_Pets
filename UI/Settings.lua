-- Blackthornes Pets -- UI/Settings.lua
-- The settings window: every switch the addon has, in one place.
--
-- Built the way Tradeskills' Settings tab is (UI/SettingsPages.lua): pages
-- picked along the top, two columns of rows a page, a row being [label ..
-- control] on one line, and what it does in the row's tooltip or, with Show
-- descriptions ticked, underneath it.
--
-- Open it with /bpet settings, a click on the minimap button, or from the
-- game's own Options > AddOns list. Nothing here deletes anything.

local _, ns = ...
local L = ns.L

local SettingsUI = ns.NewModule("SettingsUI")

local Theme = ns.Theme
local Widgets = ns.Widgets

local PADDING = 18
-- From the window's top to the gold rule under the header row.
local HEADER = 44
-- The metal rim sits on the window's edge and reaches this far inward, with
-- room to spare (UI/Titanforged.lua).
local EDGE_PAD = 11

local COLUMN_GAP = 18
-- Two columns across the width every tab shares (UI/PetsTabs.lua).
local COLUMN_WIDTH = math.floor(((ns.PetsTabs and ns.PetsTabs.WIDTH or 820) - PADDING * 2 - COLUMN_GAP) / 2)
-- Where the controls start: room for a label like "Window Position:" in the
-- game's font, which runs wider than it looks.
local CONTROL_X = 150

local TITLE = "Blackthornes Pets"

-- The pages along the top (UI/SettingsPages.lua), as Tradeskills' Settings
-- tab has them. Every setting kept its saved name; only its place moved.
local PAGES = {
    { key = "pet", text = L["PET"],
      tip = L["Feeding warnings, the Feed button and taming skills on tooltips"] },
    { key = "compendium", text = L["COMPENDIUM"],
      tip = L["The Pet Compendium, the beast arrow and TomTom"] },
    -- The settings every Blackthornes addon shares (2026-11-16): reached
    -- by the one window's gear while One Window is on, so it is left off
    -- the switch then; on the switch while each addon has its own window.
    -- General became Windows and comes before All Addons, the same order
    -- in all five (the owner said build it, 2026-11-17). Its key stays
    -- "general", so a saved page still opens.
    { key = "general", text = L["WINDOWS"],
      tip = L["Window size and the Pets window"] },
    { key = "all", text = L["ALL ADDONS"] },
    { key = "about", text = L["ABOUT"],
      tip = L["How these addons are made, the version, the Discord and the other Blackthornes addons"] },
}

--- Put the settings window back where it started.
function SettingsUI:ResetPositions()
    ns.db.settingsPoint = nil
    ns.db.settingsRelativePoint = nil
    ns.db.settingsX = nil
    ns.db.settingsY = nil
    -- The place every tab opens at goes too, so the next one starts there.
    ns.db.windowLeft, ns.db.windowTop = nil, nil
    -- Laid into the one window, Settings stays there: placed on UIParent it
    -- came loose from its frame (a player's report, 2026-10-31).
    local tabs = ns.PetsTabs
    if not (tabs and tabs.Hosted and tabs:Hosted()) then
        self:RestorePosition()
        if tabs and tabs.Settle and self.frame and self.frame:IsShown() then tabs:Settle(self.frame) end
    end
    -- The Pet XP bar and the Shard Tracker too: this is their one button
    -- now ("Bar Place:" and "Tracker Place:" were rows of their own).
    if ns.PetXPBar and ns.PetXPBar.Reset then ns.PetXPBar:Reset(true) end
    if ns.PetStrip and ns.PetStrip.Reset then ns.PetStrip:Reset(true) end
    if ns.ShardTracker and ns.ShardTracker.Reset then ns.ShardTracker:Reset(true) end
    if ns.BeastArrowUI and ns.BeastArrowUI.frame then
        ns.BeastArrowUI:ResetPosition()
    else
        -- Not built this session: the saved spot goes, so it starts in place.
        ns.db.beastArrowX, ns.db.beastArrowY = nil, nil
    end
end

--- Every Blackthornes window back where it started, in every addon loaded
--- (the owner, 2026-11-12): the one window, its docked spots, the small
--- windows and each addon's own. Settings and data stay the same.
function SettingsUI:ResetAllWindows()
    local shared = ns.SharedWindow
    if shared and shared.ResetAllSpots then
        shared.ResetAllSpots()
    else
        SettingsUI:ResetPositions()
    end
    ns.Print(L["Every window is back in its first spot."])
end

if ns.SharedWindow and ns.SharedWindow.AddSpotReset then
    ns.SharedWindow.AddSpotReset("Pets", function() SettingsUI:ResetPositions() end)
end

--------------------------------------------------------------------------------
-- Pets Settings: Set Default (the owner said build it, 2026-11-23)
--------------------------------------------------------------------------------

--- Every saved key a Settings control writes, and only those. Data, window
--- spots and the ALL ADDONS choices the five addons share are left out on
--- purpose. tools/test_restoredefaults.lua clicks every control and fails
--- if one writes a key missing here.
SettingsUI.SETTING_KEYS = {
    "arrowCorpse", "arrowDanger", "arrowRoute", "arrowTrail", "beastArrow", "beastArrowSize", "feedWarnOnlyUnhappy",
    "feedWarning", "keepFood", "keepFoodCount", "lowFoodWarning",
    "neverFeedBuffFood", "petXPBar", "petXPBarCheer", "petXPBarHeight",
    "petStrip", "petStripPlace", "petXPBarPlace", "petXPBarWidth", "petXPBarWords", "quickFeed",
    "settingsDescriptions", "shardTracker", "shardTrackerClicks", "shardTrackerScale", "skillsView",
    "soulShards",
    "stoneReminder", "tamingTooltip", "tooltipShift", "useTomTom", "windowScale",
}

--- The same, for keys saved for one character.
SettingsUI.CHAR_SETTING_KEYS = {
    "feedButtonPlace",
}

--- How long the red Confirm waits for the second click, in seconds.
SettingsUI.CONFIRM_WAIT = 4

--- Puts every Pets setting back to how it started, then reloads the
--- game's interface so every window reads them again. Saved data stays.
function SettingsUI:RestoreDefaults()
    local db, defaults = ns.db, ns.DEFAULTS or {}
    if type(db) ~= "table" then return false end
    for _, key in ipairs(SettingsUI.SETTING_KEYS) do
        local value = defaults[key]
        if type(value) == "table" and CopyTable then value = CopyTable(value) end
        db[key] = value
    end
    if type(ns.charDB) == "table" then
        local charDefaults = ns.CHAR_DEFAULTS or {}
        for _, key in ipairs(SettingsUI.CHAR_SETTING_KEYS) do
            ns.charDB[key] = charDefaults[key]
        end
    end

    -- Said after the reload, once.
    db.settingsRestored = true
    if type(ReloadUI) == "function" then
        ReloadUI()
    else
        self:SayRestored()
    end
    return true
end

--- The chat line after Set Default, said once.
function SettingsUI:SayRestored()
    if not (ns.db and ns.db.settingsRestored) then return end
    ns.db.settingsRestored = nil
    ns.Print(L["Every Pets setting is back to how it started."])
end

--- A button that turns red and says Confirm on the first click, and runs
--- `onConfirm` on a second click within CONFIRM_WAIT seconds.
function SettingsUI.ConfirmButton(parent, text, onConfirm, width)
    local button, armedAt
    local function Now()
        if type(GetTime) ~= "function" then return nil end
        local ok, now = pcall(GetTime)
        return ok and type(now) == "number" and now or nil
    end
    local function Arm(on, at)
        button.armed, armedAt = on, at
        button:SetText(on and L["Confirm"] or text)
        -- Red words while it waits for the second click.
        if button.SetLabelColor then button:SetLabelColor(on and "loss" or nil) end
    end
    button = Widgets.CreateButton(parent, text, function()
        local now = Now()
        if button.armed and (not armedAt or not now
            or now - armedAt <= SettingsUI.CONFIRM_WAIT) then
            Arm(false, nil)
            onConfirm()
            return
        end
        Arm(true, now)
        if now and C_Timer and type(C_Timer.After) == "function" then
            pcall(C_Timer.After, SettingsUI.CONFIRM_WAIT, function()
                local later = Now()
                if button.armed and armedAt and later
                    and later - armedAt >= SettingsUI.CONFIRM_WAIT then
                    Arm(false, nil)
                end
            end)
        end
    end, { width = width, height = 20 })
    button.armed = false
    return button
end

--------------------------------------------------------------------------------
-- Construction
--------------------------------------------------------------------------------

function SettingsUI:Build()
    if self.frame then return self.frame end

    local frame = CreateFrame("Frame", "BlackthornesPetsSettings", UIParent)
    frame:SetSize(COLUMN_WIDTH * 2 + COLUMN_GAP + PADDING * 2, 600)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")

    Theme.Fill(frame, "window")

    -- The house frame (UI/Titanforged.lua): the gold rim, the name on a
    -- plate and the red close gem. No portrait: on a window this narrow it
    -- would sit over the first section's heading.
    if ns.Titanforged then
        local trim = ns.Titanforged:Dress(frame, {
            title = TITLE,
            close = function() SettingsUI:Hide() end,
        })
        self.trim = trim

        local left, right, top, bottom = ns.Titanforged.Reach(trim)
        if frame.SetClampRectInsets then
            frame:SetClampRectInsets(-left, right, top, -bottom)
        end
    else
        Theme.Border(frame, "borderLit")
    end

    -- The fold gem beside the close gem folds the window down to its plate
    -- (UI/FoldWindow.lua, a player asked, 2026-10-24).
    if ns.FoldWindow then
        ns.FoldWindow:Add(frame, { key = "Settings", onToggle = function(folded)
            if not folded then SettingsUI:Refresh() end
        end })
    end
    -- And left of it, the swap gem: it joins every Blackthornes addon into
    -- the one window (UI/SharedWindow.lua).
    if ns.SharedWindow and ns.SharedWindow.AddSwap then ns.SharedWindow.AddSwap(frame, "pets") end

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SettingsUI:SavePosition()
    end)

    -- The house size grip under the bottom right corner (Widgets.WindowGrip),
    -- saved as `windowScale`, the one every tab shares (`settingsScale`,
    -- from before the tabs, stays in the save unread).
    self.sizeGrip = Widgets.WindowGrip(frame, "windowScale", function()
        SettingsUI:SavePosition()
    end)

    -- Escape closes it, like the game's own windows.
    if type(UISpecialFrames) == "table" then
        table.insert(UISpecialFrames, "BlackthornesPetsSettings")
    end

    self.frame = frame
    if ns.PetsTabs then ns.PetsTabs:Attach(self, "settings") end
    -- Inside the one window, it closes with this one.
    frame:HookScript("OnHide", function() if ns.PetsTabs then ns.PetsTabs:Closed(frame) end end)
    -- The pets window puts its Feed button away while this is open.
    if ns.UI and ns.UI.WatchCover then ns.UI:WatchCover(frame) end
    self.controls = {}

    self:BuildHeader()

    self.pages = ns.SettingsPages.New(frame, {
        pages = PAGES,
        top = HEADER + 4,
        bottom = 40,
        padding = PADDING,
        columnWidth = COLUMN_WIDTH,
        columnGap = COLUMN_GAP,
        controlX = CONTROL_X,
        db = function() return ns.db end,
    })
    self:BuildPages()
    -- About (UI/About.lua): the note on how the addons are made, then the
    -- version, the Discord and the other Blackthornes addons.
    if ns.About then
        local pages = self.pages
        pages:Section("about", 1, L["HOW THESE ADDONS ARE MADE"])
        local note = pages:Place("about", 1, ns.About:Note(pages.pages.about.content, COLUMN_WIDTH))
        pages:Searchable("about", note, note.words)
        pages:Section("about", 2, L["ABOUT"])
        local info = pages:Place("about", 2, ns.About:Info(pages.pages.about.content, COLUMN_WIDTH))
        pages:Searchable("about", info, info.words)
    end
    -- The pages fit their fullest page; the window is then the size every
    -- tab shares, or more when a page needs it (UI/PetsTabs.lua).
    local pages = self.pages
    local fit = pages.Fit
    pages.Fit = function(page)
        fit(page)
        -- What the pages asked for: laid into the one window the frame
        -- fills the area, so its own size would only say how big that is.
        local need = page.need or { frame:GetWidth(), frame:GetHeight() }
        if ns.PetsTabs then ns.PetsTabs:Need("settings", need[1], need[2]) end
    end
    self:LayPet()
    pages:Fit()

    local footer = Theme.CreateLabel(frame, "tiny", "dim")
    footer:SetPoint("BOTTOMLEFT", PADDING, 14)
    footer:SetPoint("BOTTOMRIGHT", -PADDING - 90, 14)
    footer:SetText(L["Changes save as you make them."])
    self.footer = footer

    frame:Hide()
    return frame
end

--- The header row. The addon's name is on the plate across the top edge
--- and the close gem sits on the top right corner (UI/Titanforged.lua), so
--- the row is the rule under the plate.
function SettingsUI:BuildHeader()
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
    Theme.SetGradientAlpha(rule, "HORIZONTAL", "accent", 0.6, 0.05)

    -- The tab says Settings; the version sits small in the footer's right
    -- corner, as on every tab (the unified look, cards 4 and 5).
    local version = Theme.CreateLabel(frame, "tiny", "dim", "RIGHT")
    version:SetText(ns.VersionLabel())
    version:SetPoint("BOTTOMRIGHT", -PADDING, 14)
end

--- A row whose button runs a /bpet command.
--- Make a row taller by `by`, for a control that sits under the first
--- line, with its description moved down to match (as Farmer has it).
local function GrowRow(row, by)
    local top = row.compactHeight
    row.hint:ClearAllPoints()
    row.hint:SetPoint("TOPLEFT", 0, -(top + by))
    row.compactHeight = top + by
    row.fullHeight = row.fullHeight + by
    local described = ns.db and ns.db.settingsDescriptions == true
    row.shownHeight = described and row.fullHeight or row.compactHeight
    row:SetHeight(row.shownHeight)
end

local function CommandRow(pages, page, column, label, description, buttonText, command)
    local row = pages:Row(page, column, label, description)
    local button = Widgets.CreateButton(row, buttonText, function()
        ns.HandleSlash(command)
    end, { width = 100, height = 20 })
    button:SetPoint("TOPLEFT", CONTROL_X, 0)
    return row, button
end

-- The window styles, in the order their drop-down lists them.
local STYLES = { "titanforged", "blizzard" }
local STYLE_LABELS = { titanforged = "Titanforged", blizzard = "Blizzard" }

--- Titanforged or Blizzard, with Reload under it while the pick differs
--- from what is drawn, as the Text size row has. A drop-down, like Text
--- size.
function SettingsUI.WindowStyleControl(row, x)
    local reload
    local function Drawn()
        local Look = ns.BlizzardLook
        return Look and Look.Style() or "titanforged"
    end

    local stepper = Widgets.CreatePickBar(row, {
        min = 1, max = #STYLES, step = 1,
        format = function(value) return STYLE_LABELS[STYLES[value]] end,
        onChange = function(value)
            ns.db.windowStyle = STYLES[value]
            if ns.SharedChoices then ns.SharedChoices:Changed("windowStyle", STYLES[value]) end
            reload:SetShown(STYLES[value] ~= Drawn())
        end,
    })
    ns.SettingsPages.FitStepper(stepper, STYLE_LABELS)
    stepper:SetPoint("TOPLEFT", x, -2)

    -- ReloadUI is allowed from a click, and saves everything first.
    reload = Widgets.CreateButton(row, L["Reload"], function()
        if ReloadUI then ReloadUI() end
    end, { width = 60, height = 20 })
    ns.SettingsPages.ReloadUnder(row, stepper, reload)
    reload:Hide()
    stepper.reload = reload

    function stepper:Sync()
        local Look = ns.BlizzardLook
        local wanted = Look and Look.Wanted() or "titanforged"
        self:SetValue(wanted == "blizzard" and 2 or 1, true)
        reload:SetShown(wanted ~= Drawn())
    end

    return stepper
end

--- The class whose settings the Pet page shows: the hunter's or the
--- warlock's own, and nil (every setting) for anyone else or a class the
--- client won't read.
function SettingsUI.PetClass()
    if type(UnitClass) ~= "function" then return nil end
    local ok, _, token = pcall(UnitClass, "player")
    if ok and (token == "HUNTER" or token == "WARLOCK") then return token end
    return nil
end

--- Whether something on the Pet page shows for `class` (nil for all).
function SettingsUI:PetShows(item, class)
    local rule = self.petRules and self.petRules[item]
    if not rule then return true end
    if class and rule.class and rule.class ~= class then return false end
    if rule.when and not rule.when() then return false end
    return true
end

--- Lay the Pet page out with only what shows: the rest is hidden and the
--- rows under it close up. A class with nothing in the left column has its
--- settings there. The search finds only what is showing. Nothing saved
--- changes; a hidden setting keeps its value.
function SettingsUI:LayPet()
    local pages = self.pages
    local page = pages and pages.pages and pages.pages.pet
    if not (page and self.petRules) then return end
    -- Everything placed on the page, as it was built.
    if not self.petAll then
        self.petAll = { items = { page.items[1], page.items[2] }, searchables = pages.searchables }
    end
    local class = SettingsUI.PetClass()

    local columns = { {}, {} }
    for column, list in ipairs(self.petAll.items) do
        for _, entry in ipairs(list) do
            local shows = self:PetShows(entry.frame, class)
            entry.frame:SetShown(shows)
            if shows then columns[column][#columns[column] + 1] = entry end
        end
    end
    if #columns[1] == 0 then columns[1], columns[2] = columns[2], columns[1] end

    for column, list in ipairs(columns) do
        local laid, last = {}, nil
        for _, entry in ipairs(list) do
            -- The order in a column never changes, so what was built first
            -- there is first whenever it shows, and needs no gap of its own.
            local gap = last and entry.gap or 0
            entry.frame:ClearAllPoints()
            if last then
                entry.frame:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, gap)
            else
                entry.frame:SetPoint("TOPLEFT", page.content, "TOPLEFT", pages.columnX[column], 0)
            end
            laid[#laid + 1] = { frame = entry.frame, gap = gap }
            last = entry.frame
        end
        page.items[column] = laid
        page.last[column] = last
    end

    local found = {}
    for _, entry in ipairs(self.petAll.searchables) do
        if entry.page ~= "pet" or self:PetShows(entry.frame, class) then
            found[#found + 1] = entry
        else
            entry.glow:Hide()
        end
    end
    pages.searchables = found

    if pages.fitted then pages:Fit() end
end

function SettingsUI:BuildPages()
    local controls = self.controls
    local pages = self.pages

    -- Hunter pet: feeding on the left, taming on the right.
    local feedingSection = pages:Section("pet", 1, L["FEEDING"])

    -- The warning and its "only when unhappy" share a row: the second tick
    -- only matters while the first is on. The saved keys are unchanged.
    local feedRow = pages:Row("pet", 1, L["Feed Warning:"],
        L["Warns you when your pet isn't happy. Only When Unhappy waits until it's unhappy."])

    controls.feedWarning = Widgets.CreateSwitch(feedRow, nil, function(checked)
        ns.db.feedWarning = checked
    end, true)
    controls.feedWarning:SetPoint("TOPLEFT", CONTROL_X, -2)

    controls.feedWarnOnlyUnhappy = Widgets.CreateSwitch(feedRow, L["Only When Unhappy"], function(checked)
        ns.db.feedWarnOnlyUnhappy = checked
        -- The Feed button by the quests follows the same line.
        if ns.Food then ns.Food:Update() end
    end, false)
    local gap = 10
    if CONTROL_X + controls.feedWarning:GetWidth() + gap + controls.feedWarnOnlyUnhappy:GetWidth() <= COLUMN_WIDTH then
        controls.feedWarnOnlyUnhappy:SetPoint("LEFT", controls.feedWarning, "RIGHT", gap, 0)
    else
        -- Too wide for one line (German runs longer): it goes under the first.
        controls.feedWarnOnlyUnhappy:SetPoint("TOPLEFT", CONTROL_X, -22)
        GrowRow(feedRow, 20)
    end

    local lowFoodRow = pages:Row("pet", 1, L["Low Food Warning:"],
        L.Format("Warns you in chat when you have fewer than %d food your pet will eat.", ns.Food.LOW_FOOD))

    controls.lowFoodWarning = Widgets.CreateSwitch(lowFoodRow, nil, function(checked)
        ns.db.lowFoodWarning = checked
    end, true)
    controls.lowFoodWarning:SetPoint("TOPLEFT", CONTROL_X, -2)

    local buffFoodRow = pages:Row("pet", 1, L["Never Feed Buff Food:"],
        L["Food that gives a buff is always fed last. Turn this on to never feed it."])

    controls.neverFeedBuffFood = Widgets.CreateSwitch(buffFoodRow, nil, function(checked)
        ns.db.neverFeedBuffFood = checked
        if ns.Food then ns.Food:Update() end
    end, false)
    controls.neverFeedBuffFood:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Food to Keep: the tick and its number share a row; Butler mails the
    -- rest to its bank alt (Logic/Food.lua, Logic/Butler.lua).
    local keepFoodRow = pages:Row("pet", 1, L["Food to Keep:"],
        L["Keeps this many pieces of food your pet eats. Butler mails the rest to your bank alt."])

    controls.keepFood = Widgets.CreateSwitch(keepFoodRow, nil, function(checked)
        ns.Food:SetKeep(checked)
    end, false)
    controls.keepFood:SetPoint("TOPLEFT", CONTROL_X, -2)

    controls.keepFoodCount = Widgets.CreateStepper(keepFoodRow, {
        min = ns.Food.KEEP_MIN, max = ns.Food.KEEP_MAX,
        step = ns.Food.KEEP_STEP, value = ns.Food.KEEP_DEFAULT,
        onChange = function(value) ns.Food:SetKeepCount(value) end,
    })
    if CONTROL_X + controls.keepFood:GetWidth() + gap + controls.keepFoodCount:GetWidth() <= COLUMN_WIDTH then
        controls.keepFoodCount:SetPoint("LEFT", controls.keepFood, "RIGHT", gap, 0)
    else
        controls.keepFoodCount:SetPoint("TOPLEFT", CONTROL_X, -24)
        GrowRow(keepFoodRow, 22)
    end

    local quickFeedRow = pages:Row("pet", 1, L["Feed Button:"],
        L["A Feed button above your quests while your pet is hungry."])

    controls.quickFeed = Widgets.CreateSwitch(quickFeedRow, nil, function(checked)
        ns.db.quickFeed = checked
        if ns.Food then ns.Food:Update() end
        SettingsUI:LayPet()
    end, true)
    controls.quickFeed:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- On the game's pet frame, or free to drag: 1 or 2 on the choice.
    local PLACES = { L["On Pet Frame"], L["Free"] }
    local function PlaceChoice(row, onChange)
        local choice = Widgets.CreatePickBar(row, {
            min = 1, max = 2, step = 1, value = 2,
            format = function(value) return PLACES[value] end,
            onChange = function(value) onChange(value == 1) end,
        })
        ns.SettingsPages.FitStepper(choice, PLACES)
        choice:SetPoint("TOPLEFT", CONTROL_X, -2)
        return choice
    end

    local feedPlaceRow = pages:Row("pet", 1, L["Button Place:"], nil)
    controls.feedButtonPlace = PlaceChoice(feedPlaceRow, function(onFrame)
        ns.FeedButton:SetPlace(onFrame)
    end)

    -- The Pet Strip (UI/PetStrip.lua): mood, food and experience in one
    -- small strip. Off unless ticked; On Pet Frame is the first place.
    local stripRow = pages:Row("pet", 1, L["Pet Strip:"],
        L["Shows your pet's mood, food and experience in one small strip."])
    controls.petStrip = Widgets.CreateSwitch(stripRow, nil, function(checked)
        ns.PetStrip:Set(checked)
        SettingsUI:LayPet()
    end, false)
    controls.petStrip:SetPoint("TOPLEFT", CONTROL_X, -2)

    local stripPlaceRow = pages:Row("pet", 1, L["Strip Place:"], nil)
    controls.petStripPlace = PlaceChoice(stripPlaceRow, function(onFrame)
        ns.PetStrip:SetPlace(onFrame)
    end)

    -- The Pet XP bar (UI/PetXPBar.lua): a hunter's pet's XP on screen,
    -- Farmer's XP bar look. Off unless ticked.
    local xpSection = pages:Section("pet", 1, L["PET XP BAR"])

    local xpBarRow = pages:Row("pet", 1, L["Pet XP Bar:"], nil)
    controls.petXPBar = Widgets.CreateSwitch(xpBarRow, nil, function(checked)
        ns.PetXPBar:Set(checked)
        SettingsUI:LayPet()
    end, false)
    controls.petXPBar:SetPoint("TOPLEFT", CONTROL_X, -2)

    local function Range(row, stepper, text)
        local hint = Theme.CreateLabel(row, "tiny", "dim", "LEFT")
        hint:SetPoint("LEFT", stepper, "RIGHT", 8, 0)
        hint:SetText(text)
        return hint
    end

    local xpWidthRow = pages:Row("pet", 1, L["Bar Width:"], nil)
    controls.petXPBarWidth = Widgets.CreateStepper(xpWidthRow, {
        min = ns.PetXPBar.MIN_WIDTH, max = ns.PetXPBar.MAX_WIDTH,
        step = ns.PetXPBar.WIDTH_STEP, value = ns.PetXPBar.WIDTH,
        onChange = function(value) ns.PetXPBar:SetWidth(value) end,
    })
    controls.petXPBarWidth:SetPoint("TOPLEFT", CONTROL_X, -2)
    Range(xpWidthRow, controls.petXPBarWidth, L["200 to 600"])

    local xpHeightRow = pages:Row("pet", 1, L["Bar Height:"], nil)
    controls.petXPBarHeight = Widgets.CreateStepper(xpHeightRow, {
        min = ns.PetXPBar.MIN_HEIGHT, max = ns.PetXPBar.MAX_HEIGHT,
        step = ns.PetXPBar.HEIGHT_STEP, value = ns.PetXPBar.HEIGHT,
        onChange = function(value) ns.PetXPBar:SetHeight(value) end,
    })
    controls.petXPBarHeight:SetPoint("TOPLEFT", CONTROL_X, -2)
    Range(xpHeightRow, controls.petXPBarHeight, L["6 to 32"])

    local xpWordsRow = pages:Row("pet", 1, L["Show Words:"], nil)
    controls.petXPBarWords = Widgets.CreateSwitch(xpWordsRow, nil, function(checked)
        ns.PetXPBar:SetWords(checked)
    end, true)
    controls.petXPBarWords:SetPoint("TOPLEFT", CONTROL_X, -2)

    local xpCheerRow = pages:Row("pet", 1, L["Level-Up Cheer:"], nil)
    controls.petXPBarCheer = Widgets.CreateSwitch(xpCheerRow, nil, function(checked)
        ns.PetXPBar:SetCheer(checked)
    end, true)
    controls.petXPBarCheer:SetPoint("TOPLEFT", CONTROL_X, -2)

    local xpPlaceRow = pages:Row("pet", 1, L["Bar Place:"], nil)
    controls.petXPBarPlace = PlaceChoice(xpPlaceRow, function(onFrame)
        ns.PetXPBar:SetPlace(onFrame)
    end)

    local tamingSection = pages:Section("pet", 2, L["TAMING"])

    local tamingRow = pages:Row("pet", 2, L["Taming Skills:"],
        L["A beast's tooltip shows what it teaches. Green you know, red you don't."])

    -- Off, Shift or Always (UI/TooltipShift.lua): on or off stays in
    -- tamingTooltip, Shift is kept apart.
    local TooltipShift = ns.TooltipShift
    local shiftKey = ns.TamingTooltip.SHIFT_KEY
    controls.tamingTooltip = Widgets.CreatePickBar(tamingRow, {
        min = 0, max = 2, step = 1,
        format = function(value) return TooltipShift.NAMES[value] end,
        onChange = function(value)
            TooltipShift:Apply(value, shiftKey, ns.db.tamingTooltip ~= false, function(on)
                ns.db.tamingTooltip = on
            end)
        end,
    })
    ns.SettingsPages.FitStepper(controls.tamingTooltip, TooltipShift.NAMES)
    controls.tamingTooltip:SetPoint("TOPLEFT", CONTROL_X, -2)

    local warlockSection = pages:Section("pet", 2, L["WARLOCK"])

    local shardsRow = pages:Row("pet", 2, L["Soul Shards:"],
        L.Format("Shows your soul shards on the Pet tab and warns you at %d or fewer.", ns.SoulShards.LOW))

    controls.soulShards = Widgets.CreateSwitch(shardsRow, nil, function(checked)
        ns.SoulShards:Set(checked)
    end, false)
    controls.soulShards:SetPoint("TOPLEFT", CONTROL_X, -2)

    local stonesRow = pages:Row("pet", 2, L["Stone Reminder:"],
        L["Tells you after a fight when you have no Healthstone, or your Soulstone isn't on anyone."])

    controls.stoneReminder = Widgets.CreateSwitch(stonesRow, nil, function(checked)
        ns.Stones:Set(checked)
    end, false)
    controls.stoneReminder:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- The Shard Tracker (UI/ShardTracker.lua): shards and stones on screen
    -- once Drain Soul is learned. Off unless ticked.
    local trackerRow = pages:Row("pet", 2, L["Shard Tracker:"], nil)
    controls.shardTracker = Widgets.CreateSwitch(trackerRow, nil, function(checked)
        ns.ShardTracker:Set(checked)
        SettingsUI:LayPet()
    end, false)
    controls.shardTracker:SetPoint("TOPLEFT", CONTROL_X, -2)

    local trackerSizeRow = pages:Row("pet", 2, L["Tracker Size:"], nil)
    controls.shardTrackerSize = Widgets.CreatePickBar(trackerSizeRow, {
        min = 75, max = 125, step = 25, value = 100,
        format = function(percent) return ("%d%%"):format(percent) end,
        onChange = function(percent) ns.ShardTracker:SetSize(percent) end,
    })
    ns.SettingsPages.FitStepper(controls.shardTrackerSize, { "75%", "100%", "125%" })
    controls.shardTrackerSize:SetPoint("TOPLEFT", CONTROL_X, -2)

    local trackerClicksRow = pages:Row("pet", 2, L["Click to Make Stones:"],
        L["Click a stone on the Shard Tracker to make it or use it."])
    controls.shardTrackerClicks = Widgets.CreateSwitch(trackerClicksRow, nil, function(checked)
        ns.ShardTracker:SetClicks(checked)
    end, false)
    controls.shardTrackerClicks:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Who sees what on the Pet page (SettingsUI.LayPet): each class its own
    -- settings, and a switch's size rows only once it is ticked.
    local function BarOn() return ns.db ~= nil and ns.db.petXPBar == true end
    local function StripOn() return ns.db ~= nil and ns.db.petStrip == true end
    local function TrackerOn() return ns.db ~= nil and ns.db.shardTracker == true end
    self.petRules = {}
    for _, item in ipairs({ feedingSection, feedRow, lowFoodRow, buffFoodRow, keepFoodRow, quickFeedRow,
        stripRow, xpSection, xpBarRow, tamingSection, tamingRow }) do
        self.petRules[item] = { class = "HUNTER" }
    end
    self.petRules[feedPlaceRow] = { class = "HUNTER",
        when = function() return ns.db ~= nil and ns.db.quickFeed ~= false end }
    for _, item in ipairs({ xpWidthRow, xpHeightRow, xpWordsRow, xpCheerRow, xpPlaceRow }) do
        self.petRules[item] = { class = "HUNTER", when = BarOn }
    end
    for _, item in ipairs({ warlockSection, shardsRow, stonesRow, trackerRow }) do
        self.petRules[item] = { class = "WARLOCK" }
    end
    self.petRules[stripPlaceRow] = { class = "HUNTER", when = StripOn }
    self.petRules[trackerSizeRow] = { class = "WARLOCK", when = TrackerOn }
    self.petRules[trackerClicksRow] = { class = "WARLOCK", when = TrackerOn }

    -- The compendium on the left, the arrow that leads to its beasts on
    -- the right.
    pages:Section("compendium", 1, L["PET COMPENDIUM"])

    local compendiumRow = pages:Row("compendium", 1, L["Pet Compendium:"], nil)

    local openCompendium = Widgets.CreateButton(compendiumRow, L["Open"], function()
        if ns.CompendiumUI then ns.CompendiumUI:Toggle() end
    end, { width = 100, height = 20, primary = true })
    openCompendium:SetPoint("TOPLEFT", CONTROL_X, 0)
    controls.openCompendium = openCompendium

    -- The beast arrow, as the compendium's Arrow button and /bpet arrow
    -- switch it, and /bpet arrow check as a button.
    pages:Section("compendium", 2, L["ARROW"])

    local arrowRow = pages:Row("compendium", 2, L["Beast Arrow:"],
        L["Points the way to a beast. Shift-click one in the compendium to aim it."])
    controls.beastArrow = Widgets.CreateSwitch(arrowRow, nil, function(checked)
        if ns.BeastArrow then ns.BeastArrow:SetOn(checked) end
    end, false)
    controls.beastArrow:SetPoint("TOPLEFT", CONTROL_X, -2)

    local clearRow = pages:Row("compendium", 2, L["Stop Following:"], nil)
    controls.beastArrowClear = Widgets.CreateButton(clearRow, L["Clear"], function()
        ns.HandleSlash("arrow clear")
    end, { width = 64, height = 20 })
    controls.beastArrowClear:SetPoint("TOPLEFT", CONTROL_X, 0)

    -- TomTom's arrow instead of the dial, when TomTom is installed.
    local tomtomRow = pages:Row("compendium", 2, L["Use TomTom:"],
        L["With TomTom installed, its arrow shows the way instead."])
    controls.useTomTom = Widgets.CreateSwitch(tomtomRow, nil, function(checked)
        if ns.TomTom then ns.TomTom:SetOn(checked) end
    end, true)
    controls.useTomTom:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- A trip step by step to a far place (Logic/Travel.lua), on unless
    -- unticked.
    local routeRow = pages:Row("compendium", 2, L["Guide Me:"],
        L["When the place is in another zone or across the sea, the arrow leads you there step by step."])
    controls.arrowRoute = Widgets.CreateSwitch(routeRow, nil, function(checked)
        if ns.Travel then ns.Travel:SetOn(checked) end
    end, true)
    controls.arrowRoute:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Walks go around zones far above your level and the other side's
    -- towns (Logic/Travel.lua), on unless switched off.
    local dangerRow = pages:Row("compendium", 2, L["Walk Around Danger:"],
        L["Walks go around zones far above your level and the other side's towns."])
    controls.arrowDanger = Widgets.CreateSwitch(dangerRow, nil, function(checked)
        if ns.Travel then ns.Travel:SetDanger(checked) end
    end, true)
    controls.arrowDanger:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- Gold dots on the minimap show the walk ahead (UI/TravelTrail.lua),
    -- on unless switched off.
    local trailRow = pages:Row("compendium", 2, L["Trail on Minimap:"],
        L["Gold dots on the minimap show the walk ahead."])
    controls.arrowTrail = Widgets.CreateSwitch(trailRow, nil, function(checked)
        if ns.Travel then ns.Travel:SetTrail(checked) end
    end, true)
    controls.arrowTrail:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- When you die, the arrow points to your body (Logic/Travel.lua), on
    -- unless switched off.
    local corpseRow = pages:Row("compendium", 2, L["Lead Me to My Body:"],
        L["When you die, the arrow points to your body."])
    controls.arrowCorpse = Widgets.CreateSwitch(corpseRow, nil, function(checked)
        if ns.Travel then ns.Travel:SetCorpse(checked) end
    end, true)
    controls.arrowCorpse:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- How big the whole arrow is drawn, 100% unless picked (the owner,
    -- 2026-10-26). The arrow keeps its spot.
    local arrowSizeRow = pages:Row("compendium", 2, L["Arrow Size:"], nil)
    controls.arrowSize = Widgets.CreatePickBar(arrowSizeRow, {
        min = 50, max = 100, step = 25, value = 100,
        format = function(percent) return ("%d%%"):format(percent) end,
        onChange = function(percent)
            if ns.BeastArrowUI then ns.BeastArrowUI:SetSize(percent) end
        end,
    })
    ns.SettingsPages.FitStepper(controls.arrowSize, { "50%", "75%", "100%" })
    controls.arrowSize:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- General: the same two sections in every Blackthornes addon (the
    -- owner, 2026-10-29), WINDOWS on the left and ADDONS on the right, then
    -- this addon's own window rows. The minimap button always shows (the
    -- owner, 2026-10-15), alone or in the shared Blackthornes button.
    -- All Addons: the rows every Blackthornes addon shares, shown once in
    -- the one window behind its gear (the owner said build it,
    -- 2026-11-16). General keeps this addon's own. No setting was renamed
    -- and no saved choice changed.
    pages:Section("all", 1, L["ALL BLACKTHORNES ADDONS"])
    pages:Section("general", 1, L["WINDOWS"])

    -- Asked 2026-10-10: the game's own look for players who would rather
    -- the windows matched the rest of their screen. Read at login, so it
    -- waits for /reload as Text size does. See UI/BlizzardLook.lua.
    local styleRow = pages:Row("all", 1, L["Window Style:"], nil)
    controls.windowStyle = SettingsUI.WindowStyleControl(styleRow, CONTROL_X)

    -- Bigger letters in the same windows, as Tradeskills has. Every size
    -- is read as text is drawn, so it waits for /reload.
    local textRow = pages:Row("all", 1, L["Text Size:"], nil)
    controls.textSize = ns.SettingsPages.TextSizeControl(textRow, CONTROL_X, function() return ns.db end)

    -- Look choices (the owner said build it, 2026-11-26): the same three
    -- rows in every Blackthornes addon, picked once for all of them. See
    -- UI/SharedChoices.lua.
    if ns.SharedChoices and ns.SharedChoices.LOOKS then
        local fontRow = pages:Row("all", 1, L["Font:"],
            L["House, Game or Clear. Clear is plain and easy to read, and it has Russian letters."])
        controls.lookFont = ns.SettingsPages.LookControl(fontRow, CONTROL_X, "font")
        local colorsRow = pages:Row("all", 1, L["Colors:"],
            L["Warm is the look today. Darker takes the warm tint out of the glass. Blue is the cool blue look from before."])
        controls.lookColors = ns.SettingsPages.LookControl(colorsRow, CONTROL_X, "colors")
        local foldRow = pages:Row("all", 1, L["Fold Gem:"],
            L["What a folded window turns into: the round button, or a small bar with its title."])
        controls.lookFold = ns.SettingsPages.LookControl(foldRow, CONTROL_X, "fold")
    end

    -- The size the window's grip saves, for all three tabs.
    local sizeRow = pages:Row("general", 1, L["Window Size:"], nil)
    controls.windowScale = ns.SettingsPages.WindowSizeControl(sizeRow, CONTROL_X,
        function() return ns.db and ns.db.windowScale end,
        function(percent) if ns.PetsTabs then ns.PetsTabs:SetScale(percent) end end)

    -- How much the windows move: they rise in, glow and glint at Full,
    -- only fade at Subtle and stay still at Off. Full until picked.
    local effectsRow = pages:Row("all", 1, L["Effects:"], nil)
    local Motion = ns.Motion
    local effectNames = { full = L["Full"], subtle = L["Subtle"], off = L["Off"] }
    local function EffectIndex()
        local level = Motion.Level()
        for index, name in ipairs(Motion.LEVELS) do
            if name == level then return index end
        end
        return 1
    end
    controls.effects = Widgets.CreatePickBar(effectsRow, {
        min = 1, max = #Motion.LEVELS, step = 1, value = EffectIndex(),
        format = function(index) return effectNames[Motion.LEVELS[index]] end,
        onChange = function(index) Motion.SetLevel(Motion.LEVELS[index]) end,
    })
    controls.effects:SetPoint("TOPLEFT", CONTROL_X, 0)
    controls.effectsIndex = EffectIndex

    -- Quiets every sound every Blackthornes addon plays (UI/SharedChoices.lua,
    -- a player asked, 2026-11-12). Off unless ticked; ticked in one is ticked in all.
    local muteRow = pages:Row("all", 1, L["Mute All Sounds:"], nil)
    controls.muteSounds = Widgets.CreateSwitch(muteRow, nil, function(checked)
        SettingsUI:SetMuteSounds(checked)
    end, false)
    controls.muteSounds:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- One minimap button for every Blackthornes addon (UI/SharedMinimap.lua,
    -- the owner, 2026-10-28): ticked unless unticked, the same in all five.
    local combineRow = pages:Row("all", 1, L["Combine Addon Buttons:"], nil)
    controls.combineButtons = Widgets.CreateSwitch(combineRow, nil, function(checked)
        if ns.SharedMinimap then ns.SharedMinimap.SetCombined(checked) end
    end, true)
    controls.combineButtons:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- One window for every Blackthornes addon (UI/SharedWindow.lua, the
    -- owner, 2026-10-30): on unless unticked, the same in all five. Ticked
    -- or not, Settings opens again where it now belongs.
    local oneRow = pages:Row("all", 1, L["One Window:"], nil)
    controls.oneWindow = Widgets.CreateSwitch(oneRow, nil, function(checked)
        SettingsUI:SetOneWindow(checked)
    end, true)
    controls.oneWindow:SetPoint("TOPLEFT", CONTROL_X, -2)

    local windowRow = pages:Row("general", 1, L["Pets:"], nil)
    controls.openWindow = Widgets.CreateButton(windowRow, L["Open"], function()
        ns.HandleSlash("window")
    end, { width = 100, height = 20, primary = true })
    controls.openWindow:SetPoint("TOPLEFT", CONTROL_X, 0)

    local positionRow = pages:Row("all", 1, L["Window Locations:"],
        L["Puts every Blackthornes window back where it started. Your settings and data stay the same."])

    local reset = Widgets.CreateButton(positionRow, L["Set Default"], function()
        SettingsUI:ResetAllWindows()
    end, { width = 110, height = 20 })
    reset:SetPoint("TOPLEFT", CONTROL_X, 0)
    controls.resetPositions = reset

    local restoreRow = pages:Row("all", 1, L["Pets Settings:"],
        L["Puts every Pets setting back to how it started. Your saved data stays. So do your window locations and the choices on this page."])
    controls.restoreDefaults = SettingsUI.ConfirmButton(restoreRow, L["Set Default"], function()
        SettingsUI:RestoreDefaults()
    end, reset:GetWidth() or 100)
    controls.restoreDefaults:SetPoint("TOPLEFT", CONTROL_X, 0)


    -- Debug and the checks are typed only (/bpet debug, probe, arrow check;
    -- the owner, 2026-10-23): players don't need them.
    -- Core/SisterNote.lua: one chat line, once, naming the Blackthornes
    -- addons the player does not have. Off here is off in all of them.
    local sistersRow = pages:Row("all", 1, L["Sister Addons:"],
        L["Says once in chat which Blackthornes addons you don't have."])
    controls.sisters = Widgets.CreateSwitch(sistersRow, nil, function(checked)
        ns.SisterNote:SetOn(checked)
    end, true)
    controls.sisters:SetPoint("TOPLEFT", CONTROL_X, -2)

    -- UI/WhatsNew.lua: one window after an update for every Blackthornes
    -- addon. Off here is off in all of them, as the sister note is.
    pages:Section("all", 2, L["WHAT'S NEW"])
    local _, whatsNewButton = CommandRow(pages, "all", 2, L["What's New:"], nil,
        L["Open"], "whatsnew")
    controls.whatsnew = whatsNewButton

    -- One drop-down for the two What's New boxes (UI/SettingsPages.lua).
    local afterRow = pages:Row("all", 2, L["After Updates:"],
        L["Opens What's New the first time you play after an update."])
    controls.whatsNewAfter = ns.SettingsPages.AfterUpdatesControl(afterRow, CONTROL_X,
        function() return ns.WhatsNew end)

    -- The chat-only commands (food, taming, tamed, help) have no button
    -- here: they are typed only (the owner, 2026-10-15).
end

--------------------------------------------------------------------------------
-- Refresh
--------------------------------------------------------------------------------

--- Put every control back in step with what is saved. Called whenever the
--- page opens and after any /bpet command, because each of these can also be
--- changed by typing.
function SettingsUI:Refresh()
    if not (self.frame and self.frame:IsShown() and ns.db) then return end

    local controls = self.controls
    self:LayPet()
    controls.feedWarning:SetChecked(ns.db.feedWarning ~= false)
    controls.feedWarnOnlyUnhappy:SetChecked(ns.db.feedWarnOnlyUnhappy == true)
    controls.lowFoodWarning:SetChecked(ns.db.lowFoodWarning ~= false)
    controls.neverFeedBuffFood:SetChecked(ns.db.neverFeedBuffFood == true)
    controls.keepFood:SetChecked(ns.db.keepFood == true)
    controls.keepFoodCount:SetValue(tonumber(ns.db.keepFoodCount) or ns.Food.KEEP_DEFAULT, true)
    controls.quickFeed:SetChecked(ns.db.quickFeed ~= false)
    controls.feedButtonPlace:SetValue(ns.FeedButton:OnPetFrame() and 1 or 2, true)
    controls.petXPBarPlace:SetValue(ns.PetXPBar:OnPetFrame() and 1 or 2, true)
    controls.petStrip:SetChecked(ns.db.petStrip == true)
    controls.petStripPlace:SetValue(ns.PetStrip:OnPetFrame() and 1 or 2, true)
    controls.soulShards:SetChecked(ns.db.soulShards == true)
    controls.stoneReminder:SetChecked(ns.db.stoneReminder == true)
    controls.shardTracker:SetChecked(ns.db.shardTracker == true)
    controls.shardTrackerSize:SetValue(ns.ShardTracker:Size(), true)
    controls.shardTrackerClicks:SetChecked(ns.ShardTracker:ClicksOn())
    controls.petXPBar:SetChecked(ns.db.petXPBar == true)
    controls.petXPBarWidth:SetValue(ns.PetXPBar:Width(), true)
    controls.petXPBarHeight:SetValue(ns.PetXPBar:Height(), true)
    controls.petXPBarWords:SetChecked(ns.PetXPBar:ShowsWords())
    controls.petXPBarCheer:SetChecked(ns.PetXPBar:Cheers())
    controls.tamingTooltip:SetValue(ns.TooltipShift:Mode(ns.db.tamingTooltip ~= false,
        ns.TamingTooltip.SHIFT_KEY), true)
    controls.sisters:SetChecked(ns.SisterNote:IsOn())
    controls.combineButtons:SetChecked(not ns.SharedMinimap or ns.SharedMinimap.Combined())
    local One = ns.PetsTabs and ns.PetsTabs.One()
    controls.oneWindow:SetChecked(One ~= nil and One.On() == true)
    controls.whatsNewAfter:Sync()
    controls.beastArrow:SetChecked(ns.db.beastArrow == true)
    controls.useTomTom:SetChecked(ns.db.useTomTom ~= false)
    controls.arrowRoute:SetChecked(ns.db.arrowRoute ~= false)
    controls.arrowDanger:SetChecked(ns.db.arrowDanger ~= false)
    controls.arrowTrail:SetChecked(ns.db.arrowTrail ~= false)
    controls.arrowCorpse:SetChecked(ns.db.arrowCorpse ~= false)
    controls.arrowSize:SetValue(ns.BeastArrowUI and ns.BeastArrowUI.Size() or 100, true)
    controls.textSize:Sync()
    if controls.lookFont then
        controls.lookFont:Sync()
        controls.lookColors:Sync()
        controls.lookFold:Sync()
    end
    controls.windowStyle:Sync()
    controls.effects:SetValue(controls.effectsIndex(), true)
    controls.muteSounds:SetChecked(ns.Muted ~= nil and ns.Muted() == true)
    controls.windowScale:Sync()
    -- In the one window, All Addons is behind its gear, not on the switch.
    local OneAll = ns.PetsTabs and ns.PetsTabs.One and ns.PetsTabs.One()
    self.pages:SetHidden("all", OneAll ~= nil and OneAll.On() == true)
    self.pages:Refresh()
end

--- Open Settings on the All Addons page (the one window's gear).
function SettingsUI:ShowAllAddons()
    -- The one Settings window holds the All Addons pages (2026-12-04).
    if ns.OneSettings then
        ns.OneSettings:Open("all")
        return
    end
    self:Show()
    if self.pages then self.pages:Show("all") end
end

function SettingsUI:OnBeastArrowChanged()
    self:Refresh()
end

--------------------------------------------------------------------------------
-- Position
--------------------------------------------------------------------------------

function SettingsUI:SavePosition()
    if not (ns.db and self.frame) then return end

    local point, _, relativePoint, x, y = self.frame:GetPoint()

    ns.db.settingsPoint = point
    ns.db.settingsRelativePoint = relativePoint
    ns.db.settingsX = x
    ns.db.settingsY = y
    if ns.PetsTabs then ns.PetsTabs:Save(self.frame) end
end

function SettingsUI:RestorePosition()
    if not self.frame then return end

    local db = ns.db or {}

    self.frame:ClearAllPoints()
    self.frame:SetPoint(db.settingsPoint or "CENTER", UIParent,
        db.settingsRelativePoint or "CENTER", db.settingsX or 0, db.settingsY or 0)
end

--------------------------------------------------------------------------------
-- Visibility
--------------------------------------------------------------------------------

function SettingsUI:Show()
    -- With "One Window:" ticked, the one window opens on Pets instead
    -- (UI/PetsTabs.lua), and lays this window in.
    if ns.PetsTabs and ns.PetsTabs:Route("settings") then return end
    self:Build()

    if not self.frame:IsShown() then
        local how = ns.PetsTabs and ns.PetsTabs:Take(self)
        if not how then self:RestorePosition() end
        self.frame:Show()
        if not how and ns.PetsTabs then ns.PetsTabs:Settle(self.frame) end
        if how ~= "switch" then ns.Motion:Open(self.frame) end
    end
    if ns.FoldWindow then ns.FoldWindow:Unfold(self.frame) end

    self:Refresh()
end

--- Tick or untick "One Window:" in every loaded addon, and open Settings
--- again in the one window, or in its own.
function SettingsUI:SetOneWindow(on)
    local Tabs = ns.PetsTabs
    local One = Tabs and Tabs.One()
    if not One then return end
    local inside = Tabs:Hosted()
    One.SetOn(on)
    if on and not inside and self.frame and self.frame:IsShown() then
        Tabs.switching = true
        self.frame:Hide()
        Tabs.switching = false
        self:Show()
    elseif not on and inside then
        self:Show()
    end
end

function SettingsUI:Hide()
    if self.frame then self.frame:Hide() end
end

function SettingsUI:Toggle()
    if self.frame and self.frame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end

--------------------------------------------------------------------------------
-- The game's own AddOns options list
--
-- As in Farmer: a small launcher under Options > AddOns rather than this page
-- squeezed into Blizzard's frame. Every call is guarded, because a missing
-- options entry is no reason for the addon to fail to load.
--------------------------------------------------------------------------------

function SettingsUI:RegisterGameOptions()
    if self.optionsPanel then return end

    local panel = CreateFrame("Frame")
    panel.name = TITLE

    local title = Theme.CreateLabel(panel, "title", "accent")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(TITLE)

    local blurb = Theme.CreateLabel(panel, "normal", "text")
    blurb:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    blurb:SetText(L["Pets' settings have a window of their own."])

    local open = Widgets.CreateButton(panel, L["Open Pets settings"], function()
        -- The game's panel is left as it is: hiding a stock frame runs the
        -- game's own code as this addon and taints it (Equipment's Edit
        -- Mode error, 2026-10-10). Pets' window is top level in the dialog
        -- layer, so it comes up over the panel.
        SettingsUI:Show()
    end, { width = 190, height = 24 })
    open:SetPoint("TOPLEFT", blurb, "BOTTOMLEFT", 0, -14)

    local hint = Theme.CreateLabel(panel, "small", "muted")
    hint:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -10)
    hint:SetText(L["Or type /bpet settings, or click the minimap button."])

    self.optionsPanel = panel

    local registered = false

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        registered = pcall(function()
            local category = Settings.RegisterCanvasLayoutCategory(panel, TITLE)
            Settings.RegisterAddOnCategory(category)
            SettingsUI.optionsCategory = category
        end)
    end

    -- The older options API, in case this client still has it instead.
    if not registered and type(InterfaceOptions_AddCategory) == "function" then
        registered = pcall(InterfaceOptions_AddCategory, panel)
    end

    if not registered then
        ns.Debug("no game options panel to register with; /bpet settings still works")
    end

    return registered
end

function SettingsUI:OnEnable()
    self:SayRestored()
    local ok, err = pcall(self.RegisterGameOptions, self)
    if not ok then
        ns.Debug("could not add Pets to the game's options:", tostring(err))
    end
end

ns.RegisterCommand("settings", L["open the settings window"], function()
    SettingsUI:Toggle()
end)

-- Common names for the same thing, so a guess works. Kept out of the help
-- list, which would otherwise print the same line three times.
-- Mute All Sounds: kept in this addon's own save as muteSounds and
-- muteSoundsAt (never rename them) and told to every sister.
function SettingsUI:SetMuteSounds(on)
    on = on and true or false
    local at = ns.SharedChoices and ns.SharedChoices:SetMute(on) or nil
    if ns.db then
        ns.db.muteSounds = on
        ns.db.muteSoundsAt = at
    end
    if self.Refresh and self.frame and self.frame:IsShown() then pcall(self.Refresh, self) end
end

ns.RegisterCommand("mute", L["turn every Blackthornes sound off or back on (on/off)"], function(arg)
    arg = ((arg or ""):match("^%s*(.-)%s*$") or ""):lower()
    local on
    if arg == "on" then on = true
    elseif arg == "off" then on = false
    else on = not (ns.Muted and ns.Muted()) end
    SettingsUI:SetMuteSounds(on)
    ns.Print(on and L["All Blackthornes sounds are off. /bpet mute off turns them back on."]
        or L["Blackthornes sounds are back on."])
end)

ns.commands.options = ns.commands.settings
ns.commands.config = ns.commands.settings

--------------------------------------------------------------------------------
-- Choices every Blackthornes addon shares (UI/SharedChoices.lua): a change
-- made in a sister is written here the way this addon writes it itself.
--------------------------------------------------------------------------------

if ns.SharedChoices then
    local function WriteShared(choice, value)
        if not ns.db then return end
        if choice == "textSize" then
            if ns.Theme.TEXT_STEPS and ns.Theme.TEXT_STEPS[value] then ns.db.textSize = value end
        elseif choice == "windowStyle" then
            if value == "titanforged" or value == "blizzard" then ns.db.windowStyle = value end
        elseif choice == "effects" then
            if value == "full" or value == "subtle" or value == "off" then ns.Motion.SetLevel(value) end
        elseif choice == "useTomTom" then
            if ns.TomTom then ns.TomTom:SetOn(value and true or false) end
        elseif choice == "arrowRoute" then
            if ns.Travel then ns.Travel:SetOn(value and true or false) end
        elseif choice == "arrowTeleports" then
            if ns.Travel and ns.Travel.SetTeleports then ns.Travel:SetTeleports(value and true or false) end
        elseif choice == "arrowDanger" then
            if ns.Travel and ns.Travel.SetDanger then ns.Travel:SetDanger(value and true or false) end
        elseif choice == "arrowTrail" then
            if ns.Travel and ns.Travel.SetTrail then ns.Travel:SetTrail(value and true or false) end
        elseif choice == "arrowCorpse" then
            if ns.Travel and ns.Travel.SetCorpse then ns.Travel:SetCorpse(value and true or false) end
        elseif choice == "arrowSize" then
            if ns.BeastArrowUI then ns.BeastArrowUI:SetSize(value) end
        elseif choice == "muteSounds" then
            ns.db.muteSounds = value and true or false
            ns.db.muteSoundsAt = ns.SharedChoices.board.mute.at
        end
        if ns.SettingsUI and ns.SettingsUI.Refresh and ns.SettingsUI.frame and ns.SettingsUI.frame:IsShown() then pcall(ns.SettingsUI.Refresh, ns.SettingsUI) end
    end
    SettingsUI.WriteShared = WriteShared
    ns.SharedChoices:Join("Pets", WriteShared, function()
        if not ns.db then return nil end
        return ns.db.muteSounds == true, ns.db.muteSoundsAt
    end)
end

ns.RegisterCommand("windows", L["put every Blackthornes window back where it started (reset)"], function(arg)
    arg = ((arg or ""):match("^%s*(.-)%s*$") or ""):lower()
    if arg == "reset" then
        SettingsUI:ResetAllWindows()
    else
        ns.Print(L["Type /bpet windows reset to put every window back in its first spot."])
    end
end)

-- Kept folded through a /reload, its round button opens it (UI/FoldWindow.lua).
if ns.FoldWindow and ns.FoldWindow.Opener then
    ns.FoldWindow:Opener("Settings", { open = function() SettingsUI:Show() end })
end

--------------------------------------------------------------------------------
-- The one Settings window (UI/OneSettings.lua, 2026-12-04): Pets's
-- rows on the All Addons pages, built with that window's kit. They write
-- the same saved keys as the old pages.
--------------------------------------------------------------------------------

if ns.OneSettings and SettingsUI.WriteShared then
    ns.OneSettings:Join("pets", {
        name = "Pets",
        order = 4,
        icon = [[Interface\Icons\Ability_Hunter_BeastTaming]],
        db = function() return ns.db end,
        -- Pets keeps its window size and arrow size its own way.
        get = function(choice)
            if not ns.db then return nil end
            if choice == "windowScale" then return ns.db.windowScale or 100 end
            if choice == "arrowSize" then return ns.db.beastArrowSize or 100 end
            return ns.db[choice]
        end,
        write = SettingsUI.WriteShared,
        set = function(choice, value)
            if not ns.db then return end
            if choice == "windowScale" then
                if ns.PetsTabs then ns.PetsTabs:SetScale(value) end
            elseif choice == "oneWindow" then
                SettingsUI:SetOneWindow(value == true)
            elseif choice == "resetWindows" then
                SettingsUI:ResetAllWindows()
            end
        end,
        restore = function() SettingsUI:RestoreDefaults() end,
        restoreLabel = L["Pets Settings:"],
        restoreHover = L["Puts Pets' settings back to how they started. Your saved data stays."],
        open = function() SettingsUI:Show() end,
        pages = ns.OnePages and ns.OnePages.PAGES,
        page = function(pageKey, kit) if ns.OnePages then ns.OnePages.Build(pageKey, kit) end end,
    })
end
