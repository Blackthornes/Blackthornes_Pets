-- Blackthornes Pets: its own pages in the one Settings window
-- (UI/OneSettings.lua, step 4 of the build the owner said yes to,
-- 2026-12-04). Words from the Pets word table. Every row writes the saved
-- key the old Settings page writes; no key was renamed. The old pages stay
-- until step 5. UI/Settings.lua joins with these pages.

local _, ns = ...
local L = ns.L or setmetatable({ Format = string.format }, { __index = function(_, key) return key end })

local Widgets = ns.Widgets

local OnePages = {}
ns.OnePages = OnePages

OnePages.PAGES = {
    { key = "pet", text = L["Pet"] },
    { key = "compendium", text = L["Compendium"] },
    { key = "panels", text = L["Panels"] },
}

local Page = {}
OnePages.Page = Page

function OnePages.Build(pageKey, kit)
    local build = Page[pageKey]
    if build then build(kit) end
end

local function db() return ns.db end
local function OnKey(key) return function() return db()[key] ~= false end end
local function OffKey(key) return function() return db()[key] == true end end
local function Lay() if ns.SettingsUI and ns.SettingsUI.LayPet then pcall(ns.SettingsUI.LayPet, ns.SettingsUI) end end

local function Size(frame, fallback)
    local ok, width = pcall(frame.GetWidth, frame)
    return ok and tonumber(width) or fallback
end

local function Grey(row, control, off)
    row:SetAlpha(off and 0.4 or 1)
    if control and control.EnableMouse then control:EnableMouse(not off) end
end

--- On the game's pet frame, or free to drag.
local function Spot(kit, onFrame, setPlace, shown)
    local row, control = kit:Pick(L["Spot on Screen:"], nil, {
        { text = L["On Pet Frame"], value = 1 }, { text = L["Free"], value = 2 },
    }, function() return onFrame() and 1 or 2 end, function(value) setPlace(value == 1) end)
    kit:OnSync(function() Grey(row, control, not shown()) end)
    return row
end

--------------------------------------------------------------------------------
-- Pet
--------------------------------------------------------------------------------

function Page.pet(kit)
    local class = ns.SettingsUI and ns.SettingsUI.PetClass and ns.SettingsUI.PetClass()
    if class ~= "WARLOCK" then
        kit:Section(L["Feeding and Taming"])
        -- Feed Warning and Only When Unhappy as one choice; a choice
        -- writes only the key that changes.
        kit:Pick(L["Feed Warning:"], L["Only When Unhappy waits until it's unhappy."], {
            { text = L["Off"], value = "off" }, { text = L["On"], value = "on" },
            { text = L["Only When Unhappy"], value = "unhappy" },
        }, function()
            if db().feedWarning == false then return "off" end
            return db().feedWarnOnlyUnhappy == true and "unhappy" or "on"
        end, function(value)
            if value == "off" then
                db().feedWarning = false
            else
                db().feedWarning = true
                local unhappy = value == "unhappy"
                if (db().feedWarnOnlyUnhappy == true) ~= unhappy then
                    db().feedWarnOnlyUnhappy = unhappy
                    if ns.Food then ns.Food:Update() end
                end
            end
        end, { maxWidth = 320 })
        kit:Switch(L["Low Food Warning:"],
            L.Format("Warns you in chat when you have fewer than %d food your pet will eat.", ns.Food.LOW_FOOD),
            OnKey("lowFoodWarning"), function(on) db().lowFoodWarning = on end)
        kit:Switch(L["Never Feed Buff Food:"], L["Buff food is fed last either way."], OffKey("neverFeedBuffFood"),
            function(on)
                db().neverFeedBuffFood = on
                if ns.Food then ns.Food:Update() end
            end)
        -- The switch and how many, side by side, as before.
        local keepRow = kit:Row(L["Food to Keep:"], L["Butler mails the rest to your bank alt."])
        local holder = CreateFrame("Frame", nil, keepRow)
        holder:SetHeight(22)
        local keep = Widgets.CreateSwitch(holder, nil, function(checked) ns.Food:SetKeep(checked) end, false)
        local count = Widgets.CreateStepper(holder, {
            min = ns.Food.KEEP_MIN, max = ns.Food.KEEP_MAX, step = ns.Food.KEEP_STEP, value = ns.Food.KEEP_DEFAULT,
            onChange = function(value) ns.Food:SetKeepCount(value) end,
        })
        keep:SetPoint("LEFT", holder, "LEFT", 0, 0)
        count:SetPoint("LEFT", keep, "RIGHT", 10, 0)
        holder:SetWidth(Size(keep, 40) + 10 + Size(count, 118))
        kit:Place(keepRow, holder)
        kit:OnSync(function()
            keep:SetChecked(db().keepFood == true)
            count:SetValue(tonumber(db().keepFoodCount) or ns.Food.KEEP_DEFAULT, true)
        end)
        kit:Switch(L["Feed Button:"], L["Above your quests while your pet is hungry."], OnKey("quickFeed"), function(on)
            db().quickFeed = on
            if ns.Food then ns.Food:Update() end
            Lay()
            kit:Sync()
        end)
        Spot(kit, function() return ns.FeedButton:OnPetFrame() end, function(on) ns.FeedButton:SetPlace(on) end,
            function() return db().quickFeed ~= false end)
        kit:Switch(L["Pet Strip:"], L["Mood, food and XP in one small strip."], OffKey("petStrip"), function(on)
            ns.PetStrip:Set(on)
            Lay()
            kit:Sync()
        end)
        Spot(kit, function() return ns.PetStrip:OnPetFrame() end, function(on) ns.PetStrip:SetPlace(on) end,
            function() return db().petStrip == true end)
        local TooltipShift = ns.TooltipShift
        local shiftKey = ns.TamingTooltip.SHIFT_KEY
        kit:Pick(L["Taming Skills:"], L["Green you know, red you don't."], {
            { text = TooltipShift.NAMES[0], value = 0 }, { text = TooltipShift.NAMES[1], value = 1 },
            { text = TooltipShift.NAMES[2], value = 2 },
        }, function() return TooltipShift:Mode(db().tamingTooltip ~= false, shiftKey) end, function(value)
            TooltipShift:Apply(value, shiftKey, db().tamingTooltip ~= false, function(on) db().tamingTooltip = on end)
        end)

        kit:Section(L["Pet XP Bar"])
        local function BarOn() return db().petXPBar == true end
        kit:Switch(L["Pet XP Bar:"], nil, BarOn, function(on)
            ns.PetXPBar:Set(on)
            Lay()
            kit:Sync()
        end)
        local barRows = {}
        local function Track(row, control) barRows[#barRows + 1] = { row, control } end
        Track(kit:Stepper(L["Width:"], nil,
            { min = ns.PetXPBar.MIN_WIDTH, max = ns.PetXPBar.MAX_WIDTH, step = ns.PetXPBar.WIDTH_STEP },
            function() return ns.PetXPBar:Width() end, function(value) ns.PetXPBar:SetWidth(value) end))
        Track(kit:Stepper(L["Height:"], nil,
            { min = ns.PetXPBar.MIN_HEIGHT, max = ns.PetXPBar.MAX_HEIGHT, step = ns.PetXPBar.HEIGHT_STEP },
            function() return ns.PetXPBar:Height() end, function(value) ns.PetXPBar:SetHeight(value) end))
        Track(kit:Switch(L["Words on the Bar:"], nil, function() return ns.PetXPBar:ShowsWords() end,
            function(on) ns.PetXPBar:SetWords(on) end))
        Track(kit:Switch(L["Level-Up Cheer:"], nil, function() return ns.PetXPBar:Cheers() end,
            function(on) ns.PetXPBar:SetCheer(on) end))
        Spot(kit, function() return ns.PetXPBar:OnPetFrame() end, function(on) ns.PetXPBar:SetPlace(on) end, BarOn)
        kit:OnSync(function()
            for _, pair in ipairs(barRows) do Grey(pair[1], nil, not BarOn()) end
        end)
    end

    if class ~= "HUNTER" then
        kit:Section(L["Warlock"])
        kit:Switch(L["Soul Shards:"],
            L.Format("Shows your soul shards on the Pet tab and warns you at %d or fewer.", ns.SoulShards.LOW),
            OffKey("soulShards"), function(on) ns.SoulShards:Set(on) end)
        kit:Switch(L["Stone Reminder:"], L["After a fight, when you have no Healthstone or no one has your Soulstone."],
            OffKey("stoneReminder"), function(on) ns.Stones:Set(on) end)
        local function TrackerOn() return db().shardTracker == true end
        kit:Switch(L["Shard Tracker:"], nil, TrackerOn, function(on)
            ns.ShardTracker:Set(on)
            Lay()
            kit:Sync()
        end)
        local sizeRow, size = kit:Pick(L["Size:"], nil, {
            { text = "75%", value = 75 }, { text = "100%", value = 100 }, { text = "125%", value = 125 },
        }, function() return ns.ShardTracker:Size() end, function(percent) ns.ShardTracker:SetSize(percent) end)
        local clickRow, clicks = kit:Switch(L["Click to Make Stones:"], L["On the Shard Tracker, makes or uses a stone."],
            function() return ns.ShardTracker:ClicksOn() end, function(on) ns.ShardTracker:SetClicks(on) end)
        kit:OnSync(function()
            Grey(sizeRow, size, not TrackerOn())
            Grey(clickRow, clicks, not TrackerOn())
        end)
    end
end

--------------------------------------------------------------------------------
-- Compendium
--------------------------------------------------------------------------------

function Page.compendium(kit)
    kit:Section(L["Compendium"])
    kit:Switch(L["Beast Arrow:"], L["Shift-click a beast in the compendium to aim it."], OffKey("beastArrow"),
        function(on) if ns.BeastArrow then ns.BeastArrow:SetOn(on) end end)
    kit:Button(L["Stop Following:"], nil, L["Clear"], function() ns.HandleSlash("arrow clear") end)
end

--------------------------------------------------------------------------------
-- Panels
--------------------------------------------------------------------------------

function Page.panels(kit)
    kit:Section(L["Panels"])
    kit:Button(L["Pets:"], nil, L["Open"], function() ns.HandleSlash("window") end)
    kit:Button(L["Pet Compendium:"], nil, L["Open"], function()
        if ns.CompendiumUI then ns.CompendiumUI:Toggle() end
    end)
end
