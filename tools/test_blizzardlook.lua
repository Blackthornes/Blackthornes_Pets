-- The Blizzard window style (asked 2026-10-10), outside WoW.
-- Tradeskills' test, with Pets' flat saved table and widgets.
--
-- What must hold:
--   1. Titanforged stays the default: with nothing saved, or before the
--      saved settings are in, windows wear the house frame.
--   2. Picked, the palette is the game's, windows get the silver rim, a
--      title, the portrait and the game's close button, which closes.
--   3. Buttons wear the game's red, down while held, with a gold label even
--      on the main action. The secure Feed buttons keep their template.
--   4. Tick boxes and the compendium's scroll thumb wear the game's art.
--   5. A client without a piece of art keeps that widget in the house look.
--   6. The choice is read once: changing it waits for /reload.

local ns

-- Tests share one Lua state, so the globals replaced here are put back.
local saved = { CreateFrame = CreateFrame, UIParent = UIParent, CreateColor = CreateColor,
    GameTooltip = GameTooltip }

local Fake = dofile(lfs_cwd .. "/tools/fakeframe.lua")
local Region = Fake.Region

-- Frames remember their children, so a test can find the ones a widget keeps
-- to itself (a menu's entries).
local templates = {}
CreateFrame = function(_, _, parent, template)
    local frame = Region(parent)
    frame.template = template
    templates[#templates + 1] = template
    if type(parent) == "table" and rawget(parent, "children") then
        parent.children[#parent.children + 1] = frame
    end
    return frame
end
UIParent = Region()
CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
GameTooltip = Region()

-- Pets keeps its settings flat in ns.db. `saved` is what the saved table
-- will hold; it is put in place (ns.db) once a test says the saved settings
-- are in.
local function Fresh(saved)
    ns = {}
    ns.settings = saved or {}
    for _, path in ipairs({ "/UI/Theme.lua", "/UI/BlizzardLook.lua", "/UI/Widgets.lua", "/UI/Titanforged.lua" }) do
        local chunk = assert(loadfile(lfs_cwd .. path))
        chunk("Blackthornes_Pets", ns)
    end
    return ns
end

local passed, failed = 0, 0

local function check(label, got, want)
    local ok = got == want
    if ok then passed = passed + 1 else failed = failed + 1 end
    print(string.format("  %-58s %-10s %s", label, tostring(got), ok and "ok" or
        ("WRONG, wanted " .. tostring(want))))
end

local function Dress(ns)
    local window = Region()
    window:SetSize(560, 420)
    local closed = { done = false }
    local trim = ns.Titanforged:Dress(window, {
        title = "Blackthornes Pets", portrait = true,
        close = function() closed.done = true end,
    })
    return window, trim, closed
end

print("")
print("the default")

Fresh()
check("before the saved settings are in: Titanforged", ns.BlizzardLook.Style(), "titanforged")
ns.db = ns.settings
check("nothing saved: Titanforged", ns.BlizzardLook.Style(), "titanforged")
local _, trim = Dress(ns)
check("the house frame, corner gems and all", #trim.corners, 4)
check("not the Blizzard trim", trim.blizzard, nil)
check("the house gold kept", ns.Theme.colors.accent[1] < 0.9, true)
local houseButton = ns.Widgets.CreateButton(Region(), "Open it", nil, { primary = true })
check("the main action keeps its gold face", houseButton.blizzardFace, nil)

print("")
print("picked")

Fresh({ windowStyle = "blizzard" })
local houseGold = ns.Theme.colors.accent[3]
ns.db = ns.settings
check("the Blizzard style is on", ns.BlizzardLook.On(), true)
check("the game's gold in the palette", ns.Theme.colors.accent[1] == 1 and ns.Theme.colors.accent[3] == 0, true)
check("which it was not before", houseGold > 0, true)

local window, btrim, closed = Dress(ns)
check("the Blizzard trim", btrim.blizzard, true)
check("kept on the window", window.titan, btrim)
check("no corner gems", #btrim.corners, 0)
check("the name on the title", btrim.plate.label.text, "Blackthornes Pets")
check("wide enough for it", btrim.plate.width >= #"Blackthornes Pets" * 6 + 30, true)
check("a portrait in a silver ring", btrim.portrait ~= nil, true)
local ring = btrim.portrait.regions[1]
check("greyed to silver", ring and ring.desaturated, true)
check("with no tint where the client greys it", ring and ring.vertex, nil)
Fake.greys = false
local _, grey = Dress(ns)
ring = grey.portrait.regions[1]
check("a client that cannot grey it tints it silver", ring and ring.vertex and ring.vertex[1], 0.75)
Fake.greys = true
check("the game's close button", btrim.closeButton.template, "UIPanelCloseButton")
btrim.closeButton.scripts.OnClick(btrim.closeButton)
check("which closes the window", closed.done, true)
ns.Titanforged:Opened(window)
ns.Titanforged:StartGlint(window, 0)
check("no portrait light or glint to run", btrim.glint, nil)
local left, _, top = ns.Titanforged.Reach(btrim)
check("kept on screen like the house frame", left == 20 and top == 20, true)

print("")
print("buttons")

local Widgets, ART = ns.Widgets, ns.BlizzardLook.ART
local button = Widgets.CreateButton(Region(), "Pet Compendium", nil, { primary = true, width = 120 })
check("wears the game's red", button.blizzardFace ~= nil, true)
check("resting art", button.blizzardFace.pieces[2].texture, ART.button)
check("cut as the game cuts it", button.blizzardFace.pieces[1].coords[2], 0.09375)
check("the house face out of sight", button.background.alpha, 0)
check("and its sheen", button.sheen.alpha, 0)
check("a gold label on the main action", button.label.textColor[3] == 0 and button.label.textColor[1] == 1, true)
button.scripts.OnMouseDown(button)
check("down while held", button.blizzardFace.pieces[2].texture, ART.buttonDown)
button.scripts.OnMouseUp(button)
check("up again", button.blizzardFace.pieces[2].texture, ART.button)
button.scripts.OnMouseDown(button)
button:Hide()
button:Show()
check("hidden mid-press, it opens up", button.blizzardFace.pieces[2].texture, ART.button)
check("and lets go", rawget(button, "held"), nil)
local narrow = Widgets.CreateButton(Region(), "+", nil, { width = 22 })
check("a narrow button's caps don't cross", narrow.blizzardFace.pieces[1].width, 11)
narrow:SetWidth(120)
check("they grow back when it widens", narrow.blizzardFace.pieces[1].width, 12)
button.scripts.OnEnter(button)
ns.Motion:FinishAll()
check("the house face stays out of sight under the mouse", button.background.alpha, 0)
local overWorld = Widgets.CreateButton(Region(), "Feed", nil, { baseColor = { 0, 0, 0, 1 } })
check("a button with a face of its own keeps it", overWorld.blizzardFace, nil)
local feed = Widgets.CreateButton(Region(), "Feed", nil, {
    name = "BlackthornesPetsTestFeed", template = "SecureActionButtonTemplate", primary = true })
check("the Feed button keeps its secure template", feed.template, "SecureActionButtonTemplate")
check("and wears the game's red", feed.blizzardFace ~= nil, true)

print("")
print("tick boxes and thumbs")

local box = Widgets.CreateCheckbox(Region(), "Show it", nil, false)
local stock
for _, region in ipairs(box.children[1].regions) do
    if region.texture == ART.checkTick then stock = region end
end
check("the game's tick", stock ~= nil, true)
check("hidden while unticked", stock.shown, false)
box.scripts.OnClick(box)
check("shown when ticked", stock.shown, true)
check("the house tick out of sight", box.tick.alpha, 0)
box:SetDisabled(true)
check("and kept so when disabled", box.tick.alpha, 0)

-- Greyed and unlit while disabled: it looked like a box that would click.
box:SetDisabled(true)
local well, glow
for _, region in ipairs(box.children[1].regions) do
    if region.texture == ART.check then well = region end
    if region.texture == ART.checkHighlight then glow = region end
end
check("a disabled box is dimmed", well.alpha, 0.5)
check("and its tick with it", stock.alpha, 0.5)
box.scripts.OnEnter(box)
check("and does not light under the mouse", glow.shown, false)
box:SetDisabled(false)
check("bright again once it can be clicked", well.alpha, 1)
box.scripts.OnEnter(box)
check("and lights again", glow.shown, true)
box.scripts.OnLeave(box)

local thumb = Region()
check("the compendium's thumb can be the game's knob", ns.BlizzardLook.Thumb(thumb), true)
check("its art", thumb.texture, ART.knob)

print("")
print("a client without the art")

Fake.missing[ART.button] = true
Fresh({ windowStyle = "blizzard" })
ns.db = ns.settings
local plain = ns.Widgets.CreateButton(Region(), "Max", nil, {})
check("the button keeps the house look", plain.blizzardFace, nil)
check("its face showing", plain.background.alpha, 1)
local main = ns.Widgets.CreateButton(Region(), "Scan", nil, { primary = true })
local hi = { ns.Theme.Unpack("accentHi") }
check("the main action's label stays readable on its face", main.label.textColor[1] == hi[1] and main.label.textColor[3] == hi[3], true)
local lines = ns.BlizzardLook.ProbeLines()
check("the probe names what is missing", lines[2]:find("button", 1, true) ~= nil, true)
Fake.missing[ART.button] = nil

print("")
print("changing it")

ns.db.windowStyle = "titanforged"
check("waits for /reload", ns.BlizzardLook.Style(), "blizzard")
check("the setting says what comes next", ns.BlizzardLook.Wanted(), "titanforged")
check("the probe says so", ns.BlizzardLook.ProbeLines()[1]:find("after /reload", 1, true) ~= nil, true)
local function CloseButtons()
    local count = 0
    for _, template in ipairs(templates) do
        if template == "UIPanelCloseButton" then count = count + 1 end
    end
    return count
end
local before = CloseButtons()
ns.BlizzardLook.ProbeLines()
check("running the probe again adds no frames", CloseButtons(), before)

ns.Motion:FinishAll()
for key, value in pairs(saved) do _G[key] = value end
_G.BlackthornesPetsTestFeed = nil

print("")
print(string.format("%d passed, %d failed", passed, failed))
assert(failed == 0, "blizzard look tests failed")
