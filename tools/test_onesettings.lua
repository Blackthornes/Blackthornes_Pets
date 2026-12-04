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
suite.check("the shared file loaded", One ~= nil and One.FILE_VERSION == 1)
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
for _, label in ipairs({ "Use TomTom:", "Lead Me There:", "Use Teleports:", "Walk Around Danger:",
        "Trail on Minimap:", "Lead Me to My Body:", "Arrow Size:" }) do
    suite.check("Arrows has " .. label, Has(arrows, label), table.concat(arrows, ","))
end

-- The shared rows write this addon's own saved keys.
Window:ShowPage("all", "arrows")
local tomtom = Control("all", "arrows", "Use TomTom:")
ns.db.useTomTom = true
Window:ShowPage("all", "arrows")
suite.check("Use TomTom reads the save", tomtom:GetChecked() == true)
tomtom:GetScript("OnClick")(tomtom)
suite.check("Use TomTom writes useTomTom", ns.db.useTomTom == false)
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

-- Nothing lost: every row of the old Pet, Compendium and Windows pages has
-- a place (the shared rows went to All Addons in step 1).
local moved = {
    ["Button Place:"] = "pet:Spot on Screen:", ["Strip Place:"] = "pet:Spot on Screen:",
    ["Bar Place:"] = "pet:Spot on Screen:", ["Bar Width:"] = "pet:Width:", ["Bar Height:"] = "pet:Height:",
    ["Show Words:"] = "pet:Words on the Bar:", ["Tracker Size:"] = "pet:Size:",
    ["Pet Compendium:"] = "panels:Pet Compendium:", ["Window Size:"] = "all",
    ["Use TomTom:"] = "all", ["Guide Me:"] = "all", ["Walk Around Danger:"] = "all",
    ["Trail on Minimap:"] = "all", ["Lead Me to My Body:"] = "all", ["Arrow Size:"] = "all",
}
local oldPage = { pet = "pet", compendium = "compendium", general = "panels" }
ns.SettingsUI:Show()
local seen = 0
for old, new in pairs(oldPage) do
    for _, row in ipairs(ns.SettingsUI.pages.pages[old].rows or {}) do
        local label = row.labelText
        if label then
            seen = seen + 1
            local goes = moved[label]
            local ok = goes == "all" or (goes and onPage[goes]) or onPage[new .. ":" .. label]
            suite.check("the old " .. old .. " row " .. label .. " has a place", ok == true)
        end
    end
end
suite.check("the old pages had their rows", seen > 25, seen)
ns.SettingsUI:Hide()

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

suite.done()
