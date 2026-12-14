-- Skill names on every screen, in the player's language.
--
-- The game names each pet and demon skill in the player's language; the data
-- keeps the English name as the key. Three passes found a screen that showed
-- the key: the Next Step line and My Pets hovers (2026-12-08), then the
-- Skills card's "Skills to Find:" line and its rows' hovers (2026-12-14).
-- Each fix was checked on its own screen, so the next screen was missed.
--
-- This suite guards them all at once. The client here names every skill
-- in capitals with a mark ("BITE~"), every text and hover written while
-- the screens are drawn is kept, every hover is opened, and no data
-- English name may show anywhere. A new screen is covered when it is
-- drawn below.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("skillnamesweep")

local ns = env.Load()
local UI, Taming = ns.UI, ns.Taming

--------------------------------------------------------------------------------
-- The client names every skill its own way
--------------------------------------------------------------------------------

local english = {}   -- spell id -> the data's English name
local names = {}     -- every English name, once
local function Add(name, ...)
    if type(name) ~= "string" then return end
    names[name] = true
    for _, id in ipairs({ ... }) do
        if type(id) == "number" then english[id] = name end
    end
end
for spell, skill in pairs(ns.BeastSkills.SKILLS) do Add(skill.name, spell, skill.teach) end
for name, ranks in pairs(ns.PetTrainingData.SKILLS) do
    for rank, row in pairs(ranks) do
        if type(rank) == "number" and type(row) == "table" then Add(name, row.spell, row.teach) end
    end
end
for _, demon in pairs(ns.DemonBooksData.DEMONS) do
    for name, ranks in pairs(demon.skills) do
        for rank, row in pairs(ranks) do
            if type(rank) == "number" and type(row) == "table" then Add(name, row.spell) end
        end
    end
end

-- Suites share one Lua state: what is changed here is put back at the end.
local kept = {}
for _, key in ipairs({ "GetSpellInfo", "C_PetInfo", "C_StableInfo", "UnitGUID", "UnitCreatureFamily",
    "UnitAttackSpeed", "GetPetExperience" }) do
    kept[key] = rawget(_G, key)
end
_G.C_Spell = _G.C_Spell or {}
_G.C_Item = _G.C_Item or {}
local keptSpellName = _G.C_Spell.GetSpellName
local keptItemName, keptItemLoad = _G.C_Item.GetItemNameByID, _G.C_Item.RequestLoadItemDataByID

local function Shown(name) return name:upper() .. "~" end
_G.C_Spell.GetSpellName = function(id)
    local name = english[id]
    return name and Shown(name) or nil
end
_G.GetSpellInfo = function(id)
    local name = english[id]
    return name and Shown(name) or nil
end
-- Grimoires the game hasn't loaded: their line falls back to the skill.
_G.C_Item.GetItemNameByID = function() return nil end
_G.C_Item.RequestLoadItemDataByID = function() end
Taming.shownNames, Taming.skillNames = nil, nil
suite.check("the client names Bite its own way", Taming:ShownName("Bite") == "BITE~", Taming:ShownName("Bite"))

--------------------------------------------------------------------------------
-- Keep every word written: texts, buttons, hovers and chat
--------------------------------------------------------------------------------

local written = {}
local function Note(where, text)
    if type(text) == "string" and text ~= "" then written[#written + 1] = { where = where, text = text } end
end
local frames = {}
local function Watch(object, where)
    local set = object.SetText
    rawset(object, "SetText", function(self, value, ...)
        Note(where, value)
        return set(self, value, ...)
    end)
    rawset(object, "SetFormattedText", function(self, pattern, ...)
        local text = tostring(pattern):format(...)
        Note(where, text)
        return set(self, text)
    end)
end
local make = _G.CreateFrame
_G.CreateFrame = function(...)
    local frame = make(...)
    Watch(frame, "frame")
    frames[#frames + 1] = frame
    local makeText = frame.CreateFontString
    rawset(frame, "CreateFontString", function(...)
        local text = makeText(...)
        Watch(text, "text")
        return text
    end)
    return frame
end
for _, tip in ipairs({ _G.GameTooltip, _G.ItemRefTooltip }) do
    local add, double, set = tip.AddLine, tip.AddDoubleLine, tip.SetText
    rawset(tip, "AddLine", function(self, text, ...) Note("hover", text) return add(self, text, ...) end)
    rawset(tip, "AddDoubleLine", function(self, left, right, ...)
        Note("hover", left)
        Note("hover", right)
        return double(self, left, right, ...)
    end)
    rawset(tip, "SetText", function(self, text, ...) Note("hover", text) return set(self, text, ...) end)
end

-- Open every hover on a frame that shows, then close it.
local hovered = 0
local function HoverAll()
    for _, frame in ipairs(frames) do
        local enter = frame:IsShown() and frame:GetScript("OnEnter")
        if enter then
            if pcall(enter, frame) then hovered = hovered + 1 end
            local leave = frame:GetScript("OnLeave")
            if leave then pcall(leave, frame) end
        end
    end
end

--------------------------------------------------------------------------------
-- A hunter with a cat out
--------------------------------------------------------------------------------

local GUID = "Player-1-0000ABCD"
_G.UnitGUID = function(unit) return unit == "player" and GUID or nil end
_G.UnitClass = function() return "Hunter", "HUNTER" end
local petOut, family = true, "Cat"
_G.UnitExists = function(unit) return unit ~= "pet" or petOut end
_G.UnitName = function(unit) return unit == "pet" and "Shadowpaw" or "Hunter" end
_G.UnitCreatureFamily = function() return family end
_G.UnitLevel = function(unit) return unit == "pet" and 30 or 32 end
_G.UnitAttackSpeed = function() return 2 end
_G.GetPetExperience = function() return 400, 5000 end
_G.C_PetInfo = {
    GetPetHappiness = function() return 3, 125, 10 end,
    GetPetLoyalty = function() return "Faithful" end,
    GetPetFoodTypes = function() return { "Meat", "Fish" } end,
    GetPetTrainingPoints = function() return 120, 40 end,
}
ns.PetSkills.Known = function() return petOut and family == "Cat" and { Bite = 2, Claw = 2, Growl = 1 } or nil end

-- The hunter read Beast Training once: Bite 4 and Claw 3 are known.
ns.charDB.beastTraining = { readAt = 1, known = { ["Bite#4"] = true, ["Claw#3"] = true, ["Dash#1"] = true } }
-- One tame on record.
ns.db.tamedBeasts = { [2384] = { name = "Starving Mountain Lion", level = 23, family = "Cat",
    skills = { { name = "Bite", rank = 3, spell = 16827 }, { name = "Claw", rank = 3, spell = 16829 } } } }

-- The Pet tab: its Next Step, the Skills card as a list and as the grid,
-- the "Skills to Find:" line, and every hover on them.
for _, view in ipairs({ "list", "grid" }) do
    ns.db.skillsView = view
    UI:Show()
    UI:Refresh()
    HoverAll()
end
suite.check("the Pet tab drew the cat", UI.body:IsShown())

-- My Pets: the cat as it was last seen, and its skill icons.
_G.C_StableInfo = {
    IsAtStableMaster = function() return true end,
    GetActivePetList = function() return { { creatureID = 2384, familyName = "Cat", happinessLevel = 3,
        icon = 132185, level = 30, loyaltyLevel = 5, loyaltyName = "Faithful", name = "Shadowpaw",
        petNumber = 2493004, slotID = 1, type = "Beast" } } end,
    GetStabledPetList = function() return {} end,
    GetNumStableSlots = function() return 1 end,
    GetStablePetFoodTypes = function() return { "Meat", "Fish" } end,
}
ns.MyPets:ReadStable()
ns.MyPets:ReadOut()
ns.PetsTabs:Open("mypets")
HoverAll()

-- The Compendium: its rows and their skill tags, a Beast Sheet, a search
-- by a skill's name, and Skills to Find for the pet out.
local Compendium = ns.CompendiumUI
Compendium:Show()
Compendium:ShowView("all")
HoverAll()
local row = Compendium.rows and Compendium.rows[1]
if row and row:GetScript("OnClick") then row:GetScript("OnClick")(row) end
HoverAll()
Compendium:ShowSearch(Taming:ShownName("Bite"))
HoverAll()
Compendium:ShowView("find")
HoverAll()

-- The taming lines on a beast's hover, for beasts that teach a skill.
local tamingLines = 0
for index, entry in ipairs(ns.Compendium:All()) do
    if index > 60 then break end
    for _, line in ipairs(ns.TamingTooltip:Lines(entry.id) or {}) do
        Note("taming hover", line.left)
        tamingLines = tamingLines + 1
    end
end
suite.check("beasts' hovers were read", tamingLines > 0, tamingLines)

-- Chat: what the hunter knows and what was tamed.
ns.HandleSlash("taming")
ns.HandleSlash("tamed")

--------------------------------------------------------------------------------
-- A warlock with an imp out
--------------------------------------------------------------------------------

_G.UnitClass = function() return "Warlock", "WARLOCK" end
family = "Imp"
_G.C_PetInfo = nil
ns.DemonSkills.Known = function() return { Firebolt = 2, ["Blood Pact"] = 1 } end
UI:Show()
UI:Refresh()
HoverAll()
suite.check("the Pet tab drew the imp", UI.body:IsShown())

for _, line in ipairs(env.ChatText and { env.ChatText() } or {}) do Note("chat", line) end

--------------------------------------------------------------------------------
-- No English name anywhere
--------------------------------------------------------------------------------

local function Escape(text) return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
local patterns = {}
for name in pairs(names) do
    patterns[#patterns + 1] = { name = name, pattern = "%f[%w]" .. Escape(name) .. "%f[%W]" }
end
table.sort(patterns, function(a, b) return a.name < b.name end)

local shownMarks, leaks, seen = 0, {}, {}
for _, entry in ipairs(written) do
    -- Colour codes and textures aside, as the player reads it.
    local plain = entry.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    if plain:find("~", 1, true) then shownMarks = shownMarks + 1 end
    for _, p in ipairs(patterns) do
        if plain:find(p.pattern) then
            local key = entry.where .. ": " .. plain
            if not seen[key] then
                seen[key] = true
                leaks[#leaks + 1] = ("%s (%s)"):format(key, p.name)
            end
        end
    end
end

suite.check("the screens wrote words", #written > 100, #written)
suite.check("hovers were opened", hovered > 10, hovered)
suite.check("the client's names showed", shownMarks > 10, shownMarks)
suite.check("no skill shows its data English name", #leaks == 0, table.concat(leaks, " || "))

for key, value in pairs(kept) do _G[key] = value end
for _, key in ipairs({ "GetSpellInfo", "C_PetInfo", "C_StableInfo", "UnitGUID", "UnitCreatureFamily",
    "UnitAttackSpeed", "GetPetExperience" }) do
    if kept[key] == nil then _G[key] = nil end
end
_G.C_Spell.GetSpellName = keptSpellName
_G.C_Item.GetItemNameByID, _G.C_Item.RequestLoadItemDataByID = keptItemName, keptItemLoad
Taming.shownNames, Taming.skillNames = nil, nil

suite.done()
