-- Blackthornes Pets -- UI/Settings.lua
-- What Settings keeps: Set Default, the saved keys it resets, window spots,
-- Mute All Sounds and the join to the one Settings window, whose pages are
-- in UI/SettingsOnePages.lua.
--
-- Open it with /bpet settings, the Settings tab, a click on the minimap
-- button, or from the game's own Options > AddOns list. Nothing here
-- deletes anything.

local _, ns = ...
local L = ns.L

local SettingsUI = ns.NewModule("SettingsUI")

local Theme = ns.Theme
local Widgets = ns.Widgets

local TITLE = "Blackthornes Pets"

--- Put the settings window back where it started.
function SettingsUI:ResetPositions()
    ns.db.settingsPoint = nil
    ns.db.settingsRelativePoint = nil
    ns.db.settingsX = nil
    ns.db.settingsY = nil
    -- The place every tab opens at goes too, so the next one starts there.
    ns.db.windowLeft, ns.db.windowTop = nil, nil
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

--- Every saved key a Settings control writes, and only those (and the
--- Shard Tracker's own See-Through button, a setting kept on the bar). Data, window
--- spots and the ALL ADDONS choices the five addons share are left out on
--- purpose. tools/test_restoredefaults.lua clicks every control and fails
--- if one writes a key missing here.
SettingsUI.SETTING_KEYS = {
    "arrowBy", "arrowCorpse", "arrowDanger", "arrowRoute", "arrowTeleports", "arrowTrail", "beastArrow", "beastArrowSize",
    "feedWarnOnlyUnhappy",
    "feedWarning", "keepFood", "keepFoodCount", "lowFoodWarning",
    "neverFeedBuffFood", "petXPBar", "petXPBarCheer", "petXPBarHeight",
    "petStrip", "petStripPlace", "petXPBarPlace", "petXPBarWidth", "petXPBarWords", "quickFeed",
    "settingsDescriptions", "shardTracker", "shardTrackerClicks", "shardTrackerScale",
    "shardTrackerSeeThrough", "skillsView",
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

    -- Said after the reload, once. The one Settings window's Set Default
    -- reloads (restoreReloads): the game blocks ReloadUI from addon code.
    db.settingsRestored = true
    return true
end

--- The chat line after Set Default, said once.
function SettingsUI:SayRestored()
    if not (ns.db and ns.db.settingsRestored) then return end
    ns.db.settingsRestored = nil
    ns.Print(L["Every Pets setting is back to how it started."])
end

--------------------------------------------------------------------------------
-- The one Settings window
--
-- Since step 5 of its build (2026-12-04) every Pets page lives in the one
-- Settings window (UI/OneSettings.lua, UI/SettingsOnePages.lua). The
-- Settings tab, /bpet settings, the minimap button and the game's options
-- list open it on Pets.
--------------------------------------------------------------------------------

--- The class whose settings the Pet page shows: the hunter's or the
--- warlock's own, and nil (every setting) for anyone else or a class the
--- client won't read.
function SettingsUI.PetClass()
    if type(UnitClass) ~= "function" then return nil end
    local ok, _, token = pcall(UnitClass, "player")
    if ok and (token == "HUNTER" or token == "WARLOCK") then return token end
    return nil
end

-- Old page keys a caller may still name, and where they went.
SettingsUI.OLD_PAGES = { general = "panels", all = "all", about = "all" }

--- Read the rows showing again, after something changed a setting.
function SettingsUI:Refresh()
    if ns.OneSettings and ns.OneSettings.Refresh then ns.OneSettings:Refresh() end
end

function SettingsUI:ShowAllAddons()
    if ns.OneSettings then ns.OneSettings:Open("all") end
end

function SettingsUI:OnBeastArrowChanged()
    self:Refresh()
end

--- Open the one Settings window on Pets, on `pageKey` when given.
function SettingsUI:Show(pageKey)
    if not ns.OneSettings then return end
    local key = pageKey and (SettingsUI.OLD_PAGES[pageKey] or pageKey) or nil
    if key == "all" then
        ns.OneSettings:Open("all")
    else
        ns.OneSettings:Open("pets", key)
    end
    -- The Feed button sits a layer above every window: it goes while the
    -- window is open (UI/MainWindow.lua).
    local frame = ns.OneSettings:Frame()
    if frame and frame ~= self.watched and ns.UI and ns.UI.WatchCover then
        self.watched = frame
        ns.UI:WatchCover(frame)
    end
    if ns.UI and ns.UI.frame and ns.UI.frame:IsShown() then pcall(ns.UI.Refresh, ns.UI) end
end

function SettingsUI:Hide()
    if ns.OneSettings then ns.OneSettings:Hide() end
end

function SettingsUI:IsShown()
    return ns.OneSettings ~= nil and ns.OneSettings:IsShown()
end

function SettingsUI:Toggle()
    if self:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end

--- Tick or untick "One Window:" in every loaded addon.
function SettingsUI:SetOneWindow(on)
    local Tabs = ns.PetsTabs
    local One = Tabs and Tabs.One()
    if One then One.SetOn(on) end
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
            if value == "glass" or value == "titanforged" or value == "blizzard" then ns.db.windowStyle = value end
        elseif choice == "effects" then
            if value == "full" or value == "subtle" or value == "off" then ns.Motion.SetLevel(value) end
        elseif choice == "useTomTom" then
            if ns.TomTom then ns.TomTom:SetOn(value and true or false) end
        elseif choice == "arrowBy" then
            if ns.Polestar then ns.Polestar:SetBy(value) end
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
        if ns.SettingsUI and ns.SettingsUI.Refresh then pcall(ns.SettingsUI.Refresh, ns.SettingsUI) end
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
        restoreReloads = true,
        restoreLabel = L["Pets Settings:"],
        restoreHover = L["Puts Pets' settings back to how they started. Your saved data stays."],
        pages = ns.OnePages and ns.OnePages.PAGES,
        page = function(pageKey, kit) if ns.OnePages then ns.OnePages.Build(pageKey, kit) end end,
    })
end
