-- Blackthornes Pets -- Core/Init.lua
-- Namespace, module registry, event dispatch and slash-command routing.
--
-- Same shape as Blackthornes Tradeskills, Farmer and Equipment, and for the
-- same reason: Ace3 and LibStub are not known to be ported to WoW: Forever, so
-- the framework is ours and is small enough to read in one sitting.

local ADDON_NAME, ns = ...
local L = ns.L

_G.BlackthornesPets = ns


local function GetMeta(field)
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        local ok, value = pcall(C_AddOns.GetAddOnMetadata, ADDON_NAME, field)
        if ok then return value end
    end
    if type(_G.GetAddOnMetadata) == "function" then
        local ok, value = pcall(_G.GetAddOnMetadata, ADDON_NAME, field)
        if ok then return value end
    end
    return nil
end

-- The newest version in CHANGELOG.md. The release PR that writes that
-- section changes this line too, and tools/check_release.py refuses a tag it
-- does not match. Played straight from the repository there is no packager
-- to fill in the TOC's version, so this is the one shown.
ns.RELEASED_VERSION = "1.30.0"

-- The TOC carries @project-version@, which the release packager rewrites to
-- the tag it is building, "v0.2.0" say. Running straight from the repository
-- the keyword arrives unsubstituted, so the version is the changelog's newest.
local function ReadVersion()
    local value = GetMeta("Version")
    if type(value) ~= "string" or value == "" or value:find("@", 1, true) then
        return ns.RELEASED_VERSION
    end
    -- Tags start with a "v"; the version itself does not.
    return (value:gsub("^[vV]", ""))
end

ns.VERSION = ReadVersion()

--- The version as players see it: "v0.2.0".
function ns.VersionLabel()
    return "v" .. ns.VERSION
end

--------------------------------------------------------------------------------
-- Output
--------------------------------------------------------------------------------

-- The house palette, shared with Tradeskills, Farmer and Equipment so the
-- four look like one set. Good and bad news borrow Tradeskills' profit green
-- and loss red.
ns.COLORS = {
    accent    = "ffc8a44d",
    good      = "ff4fd18b",
    bad       = "ffe5604f",
    muted     = "ff857c68",
    warn      = "ffe8c15a",
    text      = "ffffffff",
}

local PREFIX = "|c" .. ns.COLORS.accent .. "Pets|r "

local function Join(...)
    local n = select("#", ...)
    if n == 0 then return "" end

    local parts = {}
    for i = 1, n do
        parts[i] = tostring((select(i, ...)))
    end
    return table.concat(parts, " ")
end

-- Checks kept for Claude (the owner asked 2026-10-10): while a check such as
-- the probe runs, every line it prints is kept as well, and ns.KeepCheck
-- saves them as lastProbe in the account save, replacing the last one. The
-- game writes the save on /reload or logout, so the results can be read from
-- there instead of from screenshots.
local kept

--- A printed line as plain text: colours, links and icons taken out. A
--- secret value never reaches the save.
local function Plain(line)
    local ok, text = pcall(function()
        local isSecret = _G.issecretvalue
        if type(isSecret) == "function" and isSecret(line) then return "(secret)" end
        local plain = table.concat({ tostring(line) })
        plain = plain:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        plain = plain:gsub("|H.-|h", ""):gsub("|h", ""):gsub("|T.-|t", "")
        return plain
    end)
    return ok and text or "(unreadable)"
end

local function Keep(line)
    if kept then kept[#kept + 1] = Plain(line) end
end

function ns.Print(...)
    local frame = DEFAULT_CHAT_FRAME
    if frame then
        local line = PREFIX .. Join(...)
        frame:AddMessage(line)
        Keep(line)
    end
end

-- Raw line with no prefix, for multi-line reports where the prefix is noise.
function ns.PrintRaw(...)
    local frame = DEFAULT_CHAT_FRAME
    if frame then
        local line = Join(...)
        frame:AddMessage(line)
        Keep(line)
    end
end

function ns.Debug(...)
    if ns.db and ns.db.debug then
        ns.PrintRaw("|c" .. ns.COLORS.muted .. "Pets debug|r " .. Join(...))
    end
end

function ns.Warn(...)
    ns.Print("|c" .. ns.COLORS.warn .. Join(...) .. "|r")
end

--- Runs fn, a check that prints to chat, and saves what it printed as
--- lastProbe: which check, when, the addon version and the lines. Chat shows
--- the same as before, plus one line saying it was kept.
function ns.KeepCheck(name, fn, ...)
    kept = {}
    local ok, err = pcall(fn, ...)
    local lines = kept
    kept = nil
    if not ok then lines[#lines + 1] = "error: " .. Plain(err) end

    local db = ns.db
    if type(db) == "table" then
        db.lastProbe = {
            check = name,
            at = type(date) == "function" and date("%Y-%m-%d %H:%M:%S") or nil,
            version = ns.VERSION,
            lines = lines,
        }
        ns.Print(L["Saved. /reload to write it."])
    end
    if not ok then error(err, 0) end
end

--------------------------------------------------------------------------------
-- Module registry
--------------------------------------------------------------------------------

ns.modules = {}
ns.moduleOrder = {}

function ns.NewModule(name)
    assert(type(name) == "string", "module name must be a string")
    assert(not ns.modules[name], "duplicate module: " .. name)

    local module = { moduleName = name }
    ns.modules[name] = module
    ns.moduleOrder[#ns.moduleOrder + 1] = module
    ns[name] = module
    return module
end

--------------------------------------------------------------------------------
-- Event dispatch
--------------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame", "BlackthornesPetsEventFrame")
ns.eventFrame = eventFrame

local handlers = {}
local unknownEvents = {}
-- Events asked for with only the player and the pet as units (RegisterPetEvent).
local ownUnitsOnly = {}

--- Register an event handler.
-- On Forever, registering an event the client does not know raises a Lua error
-- rather than failing quietly, so every registration goes through pcall.
local function Register(owner, event, fn, ownUnitsWanted)
    if type(fn) ~= "function" then
        ns.Debug("RegisterEvent: no handler for", event)
        return false
    end

    local list = handlers[event]
    if not list then
        if unknownEvents[event] then return false end

        local ok, err = pcall(eventFrame.RegisterEvent, eventFrame, event)
        if not ok then
            unknownEvents[event] = err or true
            ns.Debug("event not supported by this client:", event)
            return false
        end
        list = {}
        handlers[event] = list
    end

    -- Someone wants this event for every unit: lift the filter below.
    if ownUnitsOnly[event] and not ownUnitsWanted then
        ownUnitsOnly[event] = nil
        pcall(eventFrame.RegisterEvent, eventFrame, event)
    end

    list[#list + 1] = { owner = owner, fn = fn, own = ownUnitsWanted or nil }
    return true
end

-- Ask for the player's and the pet's alone once every handler of the event
-- wants only those two, whatever order they came in.
local function Filter(event)
    local list = handlers[event]
    if not list or ownUnitsOnly[event] then return end
    for i = 1, #list do
        if not list[i].own then return end
    end
    if type(eventFrame.RegisterUnitEvent) == "function"
        and pcall(eventFrame.RegisterUnitEvent, eventFrame, event, "player", "pet") then
        ownUnitsOnly[event] = true
    end
end

function ns.RegisterEvent(owner, event, fn)
    return Register(owner, event, fn, false)
end

--- Register a UNIT_ event handler that only cares about the player and the
--- pet. The game sends these for every unit near you (party, raid,
--- nameplates), and every class paid for each one only to throw it away.
--- While every handler of the event is like this, the client is asked to
--- send the player's and the pet's alone. Handlers still check the unit
--- themselves, so a client without unit filtering, or a later handler that
--- wants every unit, behaves exactly as before.
function ns.RegisterPetEvent(owner, event, fn)
    if not Register(owner, event, fn, true) then return false end
    Filter(event)
    return true
end

--- The shared files ask for the player's own UNIT_ events this way. Here it
--- is the player and the pet, which Pets' own handlers want anyway; the
--- handler still checks the unit.
ns.RegisterPlayerEvent = ns.RegisterPetEvent

function ns.UnregisterEvent(owner, event)
    local list = handlers[event]
    if not list then return false end

    for i = #list, 1, -1 do
        if list[i].owner == owner then
            table.remove(list, i)
        end
    end

    if #list == 0 then
        handlers[event] = nil
        ownUnitsOnly[event] = nil
        pcall(eventFrame.UnregisterEvent, eventFrame, event)
    else
        -- The last handler for every unit may have gone: filter again.
        Filter(event)
    end
    return true
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end

    -- One handler erroring must not swallow the rest.
    for i = 1, #list do
        local entry = list[i]
        if entry then
            local ok, err = pcall(entry.fn, entry.owner, event, ...)
            if not ok then
                geterrorhandler()(err)
            end
        end
    end
end)

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

local initialized = false
local enabled = false

local function RunLifecycle(method)
    for i = 1, #ns.moduleOrder do
        local module = ns.moduleOrder[i]
        local fn = module[method]
        if type(fn) == "function" then
            local ok, err = pcall(fn, module)
            if not ok then
                ns.Warn(L.Format("module %s:%s failed", module.moduleName, method))
                geterrorhandler()(err)
            end
        end
    end
end

--------------------------------------------------------------------------------
-- Saved variables
--------------------------------------------------------------------------------

local DEFAULTS = {
    point = "CENTER",
    relativePoint = "CENTER",
    x = 0,
    y = 40,
    debug = false,

    -- Minimap button: where it sits on the ring, how far off the edge, and
    -- whether it is there at all. Further round than Farmer's and
    -- Tradeskills' (200 degrees) and Equipment's (230), so the four do not
    -- start stacked.
    minimapAngle = math.rad(260),
    minimapGap = 16, -- kept for old saves; the button now sits on the ring
    minimapHidden = false, -- kept for old saves; the button always shows now

    -- The warning when a hunter's pet needs feeding: on, and by default as
    -- soon as the pet is no longer happy, since only a happy pet does its
    -- 125% damage.
    feedWarning = true,
    feedWarnOnlyUnhappy = false,

    -- The warning when the bags hold little food the pet will eat.
    lowFoodWarning = true,

    -- Food to Keep: how many pieces of food the pet eats stay in the bags;
    -- Butler mails the rest to its bank alt (Logic/Food.lua, Food:KeepPlan).
    -- Off unless ticked. Never rename either key.
    keepFood = false,
    keepFoodCount = 40,

    -- A warlock's soul shards on the Pet tab, and a warning at 2 or fewer
    -- (Logic/SoulShards.lua). Off unless ticked.
    soulShards = false,

    -- A note after a fight when a warlock has no Healthstone, or the
    -- Soulstone is on nobody (Logic/Stones.lua). Off unless ticked.
    stoneReminder = false,

    -- The Shard Tracker on screen (UI/ShardTracker.lua). Off unless ticked.
    shardTracker = false,
    petXPBar = false,
    petStrip = false,

    -- Food that gives a buff (stat food) is always fed last; ticked, it is
    -- never fed at all.
    neverFeedBuffFood = false,

    -- The small Feed button above the quest tracker while the pet is hungry.
    quickFeed = true,

    -- On a tameable beast's tooltip, the pet skills taming it would teach.
    tamingTooltip = true,
    -- The beast arrow: a dial that points at a beast picked in the Pet
    -- Compendium (Logic/BeastArrow.lua). Off unless turned on; where it was
    -- dragged to is beastArrowX and beastArrowY. The beast it follows is
    -- kept per character (arrowBeast).
    beastArrow = false,
    -- With TomTom installed, its arrow shows the beast arrow's place
    -- (Logic/TomTom.lua).
    useTomTom = true,

    -- The old settings window's words under every row (kept, never read
    -- since the one Settings window), and Tradeskills' Text size.
    settingsDescriptions = false,
    textSize = "normal",

    -- Window style: "titanforged" (the house look) or "blizzard" (the
    -- game's own frames, buttons and tick boxes, asked 2026-10-10). Read at
    -- login, so a change waits for /reload. See UI/BlizzardLook.lua.
    -- Glass for a new save (2026-12-17); a saved pick is never changed.
    windowStyle = "glass",

    -- The Skills card for a hunter's pet: "list" or "grid" (the Skills
    -- Grid, 2026-11-26). Never rename it.
    skillsView = "grid",
}

local function ApplyDefaults(db, defaults)
    for key, value in pairs(defaults) do
        if db[key] == nil then
            db[key] = value
        end
    end
end

local function LoadSavedVariables()
    if type(BlackthornesPetsDB) ~= "table" then
        BlackthornesPetsDB = {}
    end
    if type(BlackthornesPetsCharDB) ~= "table" then
        BlackthornesPetsCharDB = {}
    end

    ApplyDefaults(BlackthornesPetsDB, DEFAULTS)

    ns.db = BlackthornesPetsDB
    ns.charDB = BlackthornesPetsCharDB
end

ns.LoadSavedVariables = LoadSavedVariables

-- Read-only: a settings page can put window positions back from here.
ns.DEFAULTS = DEFAULTS

local bootstrap = ns.NewModule("Bootstrap")

function bootstrap:ADDON_LOADED(_, loadedAddon)
    if loadedAddon ~= ADDON_NAME or initialized then return end
    initialized = true

    LoadSavedVariables()
    RunLifecycle("OnInitialize")
end

function bootstrap:PLAYER_LOGIN()
    if enabled then return end
    enabled = true
    RunLifecycle("OnEnable")
end

ns.RegisterEvent(bootstrap, "ADDON_LOADED", bootstrap.ADDON_LOADED)
ns.RegisterEvent(bootstrap, "PLAYER_LOGIN", bootstrap.PLAYER_LOGIN)

--------------------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------------------

ns.commands = {}
ns.commandOrder = {}

--- Register a `/bpet <name>` subcommand.
function ns.RegisterCommand(name, usage, fn)
    ns.commands[name] = { usage = usage, fn = fn }
    ns.commandOrder[#ns.commandOrder + 1] = name
end

local function ShowHelp()
    ns.Print(("|c%sBlackthornes Pets|r %s"):format(ns.COLORS.accent, ns.VersionLabel()))

    for i = 1, #ns.commandOrder do
        local name = ns.commandOrder[i]
        local command = ns.commands[name]
        ns.PrintRaw(("  |c%s/bpet %s|r  |c%s%s|r"):format(
            ns.COLORS.accent, name, ns.COLORS.muted, command.usage or ""))
    end
end

ns.RegisterCommand("help", L["show this list"], ShowHelp)

--- Typed only and left out of help (the owner, 2026-10-23): checks and debug
--- are for tracking down a problem, not for players. Set straight in
--- ns.commands, so help and Settings never list it.
function ns.RegisterHiddenCommand(name, fn)
    ns.commands[name] = { fn = fn, hidden = true }
end

--- What "on", "off" or anything else (a flip) typed after a command makes
--- of a switch that is `now` on or off.
function ns.OnOff(rest, now)
    local word = (rest or ""):lower():match("^%s*(%S*)")
    if word == "on" then return true end
    if word == "off" then return false end
    return not now
end

--- A command for a piece on screen that is a module with IsOn, Set and
--- Reset: on, off, reset, or a flip.
function ns.RegisterSwitchCommand(name, help, module, onText, offText)
    ns.RegisterCommand(name, help, function(rest)
        if (rest or ""):lower():match("^%s*(%S*)") == "reset" then
            module:Reset()
            return
        end
        local on = ns.OnOff(rest, module:IsOn())
        module:Set(on)
        if ns.SettingsUI and ns.SettingsUI.Refresh then pcall(ns.SettingsUI.Refresh, ns.SettingsUI) end
        ns.Print(on and onText or offText)
    end)
end

--- Call the method `fn` on `owner` once, `seconds` from now, however often
--- this is asked in between. `key` is the field that marks it waiting.
function ns.Once(owner, key, seconds, fn)
    if owner[key] then return end
    owner[key] = true
    C_Timer.After(seconds, function()
        owner[key] = nil
        fn(owner)
    end)
end

--- Is the game holding secure frames still (a fight)?
function ns.InCombat()
    if type(InCombatLockdown) ~= "function" then return false end
    local ok, locked = pcall(InCombatLockdown)
    return ok and locked == true
end

ns.RegisterHiddenCommand("debug", function(rest)
    if not ns.db then return end
    ns.db.debug = ns.OnOff(rest, ns.db.debug)
    ns.Print(ns.db.debug and "debug on" or "debug off")
end)

SLASH_BLACKTHORNESPETS1 = "/bpet"
SLASH_BLACKTHORNESPETS2 = "/pets"

-- Named rather than anonymous so the test suite can drive it directly; the
-- slash routing is where a command goes wrong, so it is worth testing.
function ns.HandleSlash(input)
    input = (input or ""):gsub("^%s+", ""):gsub("%s+$", "")

    local keyword, rest = input:match("^(%S+)%s*(.*)$")
    if not keyword then
        if ns.UI and ns.UI.Toggle then
            ns.UI:Toggle()
        else
            ShowHelp()
        end
        return
    end

    local command = ns.commands[keyword:lower()]
    if not command then
        ns.Warn(L.Format("unknown command: %s", keyword))
        ShowHelp()
        return
    end

    -- Wrapped because a command that errors is otherwise completely silent:
    -- this client does not show Lua errors unless scriptErrors is on, so a
    -- broken command and one that did nothing look identical from the chat
    -- frame.
    local ok, err = pcall(command.fn, rest or "")

    -- Most commands flip something the settings page shows; keep it honest
    -- if it happens to be open. Before the error handler, which may raise.
    if ns.SettingsUI then
        pcall(ns.SettingsUI.Refresh, ns.SettingsUI)
    end
    if ns.UI then
        pcall(ns.UI.Refresh, ns.UI)
    end

    if not ok then
        ns.Warn(L.Format("/bpet %s failed: %s", keyword, tostring(err)))
        geterrorhandler()(err)
    end
end

SlashCmdList["BLACKTHORNESPETS"] = ns.HandleSlash
