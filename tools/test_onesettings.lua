-- The one Settings window (UI/OneSettings.lua, 2026-12-04): three columns,
-- the emblem, the All Addons pages, and Pets's rows there. Every row
-- writes the saved key it always has.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("onesettings")

local ns = env.Load()
for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

local One = ns.OneSettings
suite.check("the shared file loaded", One ~= nil and One.FILE_VERSION == 9)
suite.check("Pets joined", One.hub.entries["pets"] ~= nil and One.hub.entries["pets"].name == "Pets")
suite.check("this copy draws the window", One.Drawer().api == One)

local Window = One.Window
One:Open()
suite.check("it opens on All Addons", Window.addon == "all")
suite.check("at the mockup's size", Window.frame:GetWidth() == 940 and Window.frame:GetHeight() == 580,
    tostring(Window.frame:GetWidth()) .. "x" .. tostring(Window.frame:GetHeight()))

local addonWords = {}
for _, item in ipairs(Window.addonItems) do
    if item:IsShown() ~= false then addonWords[#addonWords + 1] = item.text:GetText() end
end
suite.check("the left column lists All Addons and Pets",
    table.concat(addonWords, ",") == "All Addons,Pets", table.concat(addonWords, ","))

local pageKeys = {}
for _, item in ipairs(Window.pageItems) do pageKeys[#pageKeys + 1] = item.key end
suite.check("the All Addons pages, in order", table.concat(pageKeys, " ") == "visual panels arrows sounds whatsnew about", table.concat(pageKeys, " "))

local function Labels(addon, page)
    local content = Window:Content(addon, page)
    local list = {}
    for _, row in ipairs(content.kit.rows) do list[#list + 1] = row.label end
    return list, content
end

local function Has(list, label)
    for _, each in ipairs(list) do if each == label then return true end end
    return false
end

local function Control(addon, page, label)
    local content = Window:Content(addon, page)
    for _, row in ipairs(content.kit.rows) do
        if row.label == label then return row.frame.control end
    end
end

local panels = Labels("all", "panels")
for _, label in ipairs({ "All Addons in One Window:", "One Minimap Button:", "Window Size:", "Folded Windows:",
        "Motion:", "Window Locations:", "Pets Settings:" }) do
    suite.check("Panels has " .. label, Has(panels, label), table.concat(panels, ","))
end
local arrows = Labels("all", "arrows")
for _, label in ipairs({ "Lead Me There:", "Use Teleports:", "Walk Around Danger:",
        "Trail on Minimap:", "Lead Me to My Body:", "Arrow Size:" }) do
    suite.check("Arrows has " .. label, Has(arrows, label), table.concat(arrows, ","))
end

-- Visual Styles: Glass, Gold Frame and Game; Colors only with Gold Frame
-- (2026-12-17). A pick there answers the one-time card about glass.
do
    Window:ShowPage("all", "visual")
    local function Row(label)
        local content = Window:Content("all", "visual")
        for _, row in ipairs(content.kit.rows) do
            if row.label == label then return row.frame end
        end
    end
    local style = Row("Window Style:")
    suite.check("Window Style is on Visual Styles", style ~= nil)
    suite.check("Colors is there", Row("Colors:") ~= nil)
    local pick = style.control
    pick.choose("glass")
    suite.check("Glass writes windowStyle", ns.db.windowStyle == "glass", tostring(ns.db.windowStyle))
    suite.check("and answers the card", ns.SharedChoices:Look("glass") == "tried")
    suite.check("Colors hides with Glass", Row("Colors:"):IsShown() == false)
    pick.choose("titanforged")
    suite.check("Gold Frame writes windowStyle", ns.db.windowStyle == "titanforged")
    suite.check("and keeps the look", ns.SharedChoices:Look("glass") == "kept")
    suite.check("Colors shows with Gold Frame", Row("Colors:"):IsShown() ~= false)
    pick.choose("blizzard")
    suite.check("Game writes windowStyle", ns.db.windowStyle == "blizzard")
    suite.check("Colors hides with Game", Row("Colors:"):IsShown() == false)
    pick.choose("titanforged")
end

-- The shared rows write this addon's own saved keys.
Window:ShowPage("all", "arrows")
suite.check("without TomTom or Polestar there is no Arrow pick", not Has(Labels("all", "arrows"), "Arrow:"))
_G.TomTom = { AddWaypoint = function() return {} end, RemoveWaypoint = function() end }
for id in pairs(Window.contents) do if tostring(id):find("arrows", 1, true) then Window.contents[id] = nil end end
Window:ShowPage("all", "arrows")
local arrowBy = Control("all", "arrows", "Arrow:")
suite.check("with TomTom the Arrow pick shows", arrowBy ~= nil)
arrowBy.choose("ours")
suite.check("Arrow: Blackthornes writes arrowBy and unticks useTomTom", ns.db.arrowBy == "ours" and ns.db.useTomTom == false)
arrowBy.choose("tomtom")
suite.check("Arrow: TomTom ticks useTomTom", ns.db.arrowBy == "tomtom" and ns.db.useTomTom == true)
_G.TomTom = nil
local size = Control("all", "arrows", "Arrow Size:")
size.choose(75)
suite.check("Arrow Size writes beastArrowSize", ns.db.beastArrowSize == 75, tostring(ns.db.beastArrowSize))

Window:ShowPage("all", "sounds")
local mute = Control("all", "sounds", "Mute All Sounds:")
local wasMuted = ns.Muted and ns.Muted() == true
mute:GetScript("OnClick")(mute)
suite.check("Mute All Sounds flips the mute", (ns.Muted() == true) == not wasMuted)
mute:GetScript("OnClick")(mute)

-- Window Size writes the Pets window's own size.
Window:ShowPage("all", "panels")
Control("all", "panels", "Window Size:"):SetValue(120)
suite.check("Window Size writes windowScale", ns.db.windowScale == 120, tostring(ns.db.windowScale))

-- The emblem turns only while Motion is Full.
suite.check("the emblem is built", Window.emblem ~= nil and Window.emblem.ring ~= nil)
ns.Motion.SetLevel("off")
suite.check("Motion Off: the ring sits still", One.MayTurn() == false)
ns.Motion.SetLevel("full")
suite.check("Motion Full: the ring turns", One.MayTurn() == true)

-- The one window's gear opens the All Addons pages here.
Window:Hide()
ns.SettingsUI:ShowAllAddons()
suite.check("the gear opens the one Settings window", Window.frame:IsShown() ~= false and Window.addon == "all")

-- Step 4: Pets' own pages. A page is built inside a pcall, so one that
-- stops part way shows only as missing rows.
local entry = One.hub.entries["pets"]
local keys = {}
for _, page in ipairs(entry.pages or {}) do keys[#keys + 1] = page.key end
suite.check("Pets lists its three pages", table.concat(keys, " ") == "pet compendium panels", table.concat(keys, " "))
Window:PickAddon("pets")
local last = { pet = "Click to Make Stones:", compendium = "Stop Following:", panels = "Pet Compendium:" }
local onPage = {}
for _, key in ipairs(keys) do
    Window:ShowPage("pets", key)
    local rows = Labels("pets", key)
    suite.check("the " .. key .. " page builds to its last row", rows[#rows] == last[key], tostring(rows[#rows]))
    for _, label in ipairs(rows) do onPage[key .. ":" .. label] = true end
end

-- Step 5: the old pages are gone. The old ways in open the one window on
-- the right page.
suite.check("the old page builder is gone", ns.SettingsUI.pages == nil and ns.SettingsPages == nil)
Window:Hide()
ns.SettingsUI:Show()
suite.check("Settings opens Pets' pages", ns.SettingsUI:IsShown() and Window.addon == "pets", tostring(Window.addon))
ns.SettingsUI:Show("general")
suite.check("the old Windows page opens Panels", Window.addon == "pets" and Window.page == "panels", tostring(Window.page))
ns.SettingsUI:Show("about")
suite.check("the old About page opens All Addons", Window.addon == "all", tostring(Window.addon))
ns.SettingsUI:Hide()
suite.check("Hide closes it", not ns.SettingsUI:IsShown())
ns.HandleSlash("settings")
suite.check("/bpet settings opens it", ns.SettingsUI:IsShown())
ns.SettingsUI:Toggle()
suite.check("Toggle closes it", not ns.SettingsUI:IsShown())

-- Feed Warning folds two old switches into one choice and writes only the
-- key that changes.
Window:ShowPage("pets", "pet")
local feed = Control("pets", "pet", "Feed Warning:")
ns.db.feedWarning, ns.db.feedWarnOnlyUnhappy = nil, nil
feed.choose("unhappy")
suite.check("Only When Unhappy writes both keys", ns.db.feedWarning == true and ns.db.feedWarnOnlyUnhappy == true)
feed.choose("off")
suite.check("Off writes feedWarning only", ns.db.feedWarning == false and ns.db.feedWarnOnlyUnhappy == true)
feed.choose("on")
suite.check("On keeps the warning for any mood", ns.db.feedWarning == true and ns.db.feedWarnOnlyUnhappy == false)
local low = Control("pets", "pet", "Low Food Warning:")
local wasLow = ns.db.lowFoodWarning ~= false
low:GetScript("OnClick")(low)
suite.check("Low Food Warning writes lowFoodWarning", (ns.db.lowFoodWarning ~= false) == not wasLow)

-- What's New: Open only opens; a second click leaves the window up.
Window:ShowPage("all", "whatsnew")
local newsButton
for _, row in ipairs(Window:Content("all", "whatsnew").kit.rows) do
    if row.label == "What's New:" then newsButton = row.frame.control end
end
local newsOwner = ns.WhatsNew.Owner()
if newsOwner.frame then newsOwner.frame:Hide() end
newsOwner.closing = nil
if newsButton then
    newsButton:GetScript("OnClick")(newsButton)
    suite.check("What's New: Open opens the window", newsOwner.frame and newsOwner.frame:IsShown())
    newsButton:GetScript("OnClick")(newsButton)
    suite.check("a second click leaves it open", newsOwner.frame:IsShown() == true and not newsOwner.closing)
else
    suite.check("the What's New Open button was found", false)
end

suite.done()
