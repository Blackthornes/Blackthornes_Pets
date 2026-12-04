-- Pets in the one Settings window (UI/OneSettings.lua, step 5, 2026-12-04).
--
-- What matters is that every way in opens it, that each control changes the
-- same saved value its chat command does, and that a page shows what is
-- saved rather than what it last drew.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("settings")

local ns = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER" end

local SettingsUI = ns.SettingsUI

-- A client with retail's Settings API, recording what is registered.
local registered = {}
_G.Settings = {
    RegisterCanvasLayoutCategory = function(panel, name) return { panel = panel, name = name } end,
    RegisterAddOnCategory = function(category) registered[#registered + 1] = category end,
}

for _, module in ipairs(ns.moduleOrder) do
    if module.OnEnable then module:OnEnable() end
end

suite.check("it is listed under the game's AddOns options",
    registered[1] and registered[1].name == "Blackthornes Pets")

-- Ways in.
ns.HandleSlash("settings")
suite.check("/bpet settings opens it", SettingsUI:IsShown())
ns.HandleSlash("settings")
suite.check("and closes it", not SettingsUI:IsShown())
ns.HandleSlash("options")
suite.check("/bpet options works too", SettingsUI:IsShown())
suite.check("options is not listed twice in help",
    not (function()
        for _, name in ipairs(ns.commandOrder) do
            if name == "options" or name == "config" then return true end
        end
    end)())
SettingsUI:Hide()
suite.check("Hide closes it", not SettingsUI:IsShown())

local function Labels(addon, page)
    local byLabel = env.SettingsRows(ns, addon, page)
    return byLabel
end
local function Control(addon, page, label) return env.SettingsControl(ns, addon, page, label) end

-- Motion: Full until picked, so nobody's windows change.
local motion = Control("all", "panels", "Motion:")
suite.check("motion starts at Full", ns.Motion.Level() == "full" and motion:GetValue() == "full",
    tostring(motion and motion:GetValue()))
motion.choose("subtle")
suite.check("Less is kept", ns.db.effectsLevel == "subtle" and ns.Motion.Level() == "subtle")
motion.choose("off")
suite.check("Off is kept", ns.db.effectsLevel == "off" and ns.Motion.Level() == "off")
motion.choose("full")
suite.check("Full saves nothing", ns.db.effectsLevel == nil and ns.Motion.Level() == "full")

-- Debug and the checks are typed only (the owner, 2026-10-23): no row,
-- and help leaves them out.
local everyLabel = {}
for _, page in ipairs(ns.OneSettings.hub.entries.pets.pages) do
    for label in pairs(Labels("pets", page.key)) do everyLabel[label] = true end
end
suite.check("there is no debug row", not everyLabel["Debug:"] and not everyLabel["Probe:"])
ns.HandleSlash("debug")
suite.check("/bpet debug turns debug on", ns.db.debug == true)
ns.HandleSlash("debug off")
suite.check("/bpet debug off turns it off", ns.db.debug == false)
local listed = {}
for _, name in ipairs(ns.commandOrder) do listed[name] = true end
suite.check("help leaves out debug and probe", not listed.debug and not listed.probe
    and ns.commands.debug and ns.commands.probe)

-- The sister note (Core/SisterNote.lua) now sits on All Addons.
local sisters = Control("all", "whatsnew", "Sister Addons:")
suite.check("Sister Addons is on the What's New page", sisters ~= nil)
suite.check("it starts on", sisters:GetChecked())
env.Click(sisters)
suite.check("a click turns the note off", ns.db.sisterNote == false)
ns.HandleSlash("sisters")
ns.OneSettings:Refresh()
suite.check("/bpet sisters turns it back on", ns.db.sisterNote == true and sisters:GetChecked())

-- Mute All Sounds: the switch, the command and every sister agree.
local mute = Control("all", "sounds", "Mute All Sounds:")
suite.check("Mute All Sounds starts off", not ns.Muted() and not mute:GetChecked())
env.Click(mute)
suite.check("on, every Blackthornes sound is muted", ns.Muted() == true
    and ns.db.muteSounds == true and type(ns.db.muteSoundsAt) == "number")
ns.HandleSlash("mute off")
suite.check("/bpet mute off plays them again", ns.Muted() == false and ns.db.muteSounds == false)
ns.HandleSlash("mute")
suite.check("/bpet mute alone flips it", ns.Muted() == true)
ns.HandleSlash("mute off")
suite.check("and back off", ns.Muted() == false)

-- Window Locations puts the bar, the strip and the tracker back too.
ns.db.petXPBarX, ns.db.petXPBarY = 10, 20
ns.db.shardTrackerX, ns.db.shardTrackerY = 30, 40
SettingsUI:ResetPositions()
suite.check("it puts the Pet XP bar back", ns.db.petXPBarX == nil and ns.db.petXPBarY == nil)
suite.check("and the Shard Tracker", ns.db.shardTrackerX == nil and ns.db.shardTrackerY == nil)
ns.db.shardTrackerX = 30
ns.commands.windows.fn("reset")
suite.check("/bpet windows reset puts them back too", ns.db.shardTrackerX == nil)

-- The Pet page shows your own class.
local function PetLabels() return Labels("pets", "pet") end
local hunter = PetLabels()
suite.check("a hunter sees the hunter rows", hunter["Feed Warning:"] ~= nil)
suite.check("and no warlock rows", hunter["Soul Shards:"] == nil and hunter["Shard Tracker:"] == nil)
SettingsUI:Hide()
-- A page is drawn once a session; draw it again as a warlock.
ns.OneSettings.Window.contents["pets:pet"] = nil
_G.UnitClass = function() return "Warlock", "WARLOCK" end
local warlock = PetLabels()
suite.check("a warlock sees the warlock rows", warlock["Soul Shards:"] ~= nil and warlock["Shard Tracker:"] ~= nil)
suite.check("and no hunter rows", warlock["Feed Warning:"] == nil)

-- A client with neither options API still loads.
_G.Settings = nil
local ns2 = env.Load()
_G.UnitClass = function() return "Hunter", "HUNTER" end
suite.check("no options API is not an error", ns2.SettingsUI:RegisterGameOptions() == false)

suite.done()
