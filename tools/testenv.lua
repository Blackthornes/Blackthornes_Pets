-- Shared test environment: enough of the WoW client to load the addon.
--
-- Not a test itself -- runtests.py only runs tools/test_*.lua -- this is what
-- each suite calls to get a loaded addon and a chat frame that remembers what
-- was printed to it.
--
--   local env = dofile(lfs_cwd .. "/tools/testenv.lua")
--   local ns = env.Load()

local env = {}

local ROOT = lfs_cwd or "."
local ADDON = "Blackthornes_Pets"

--------------------------------------------------------------------------------
-- Widgets
--------------------------------------------------------------------------------

-- Any method a test does not care about answers as a no-op, so a window can
-- build its panels, labels and anchors undisturbed.
local function Stub(fields)
    local frame = fields or {}

    frame._shown = frame._shown or false
    frame._height = frame._height or 300
    frame._text = frame._text or ""

    function frame:Show() self._shown = true end
    function frame:Hide() self._shown = false end
    function frame:IsShown() return self._shown end
    function frame:SetShown(value) self._shown = value and true or false end

    function frame:SetHeight(value) self._height = value end
    function frame:GetHeight() return self._height end
    function frame:SetWidth(value) self._width = value end
    function frame:GetWidth() return self._width or 500 end
    function frame:SetSize(width, height) self._width, self._height = width, height end
    function frame:SetTexture(texture) self._texture = texture end
    function frame:GetTexture() return rawget(self, "_texture") end

    function frame:SetText(value) self._text = tostring(value or "") end
    function frame:SetTextColor(r, g, b) self._color = { r, g, b } end
    function frame:GetText() return self._text end
    -- About as wide as the game's small font: 6 pixels a character. With
    -- env.sizedFonts on, the width follows the font size instead: half the
    -- size a letter, the whole size for a Chinese character.
    function frame:SetFont(font, size, flags) self._fontSize = size end
    function frame:GetStringWidth()
        local text = self._text or ""
        local size = rawget(self, "_fontSize")
        if not (env.sizedFonts and size) then return #text * 6 end
        local width = 0
        -- One step per character: a lead byte starts one, and a lead byte
        -- of 0xE2 or more (three bytes) is counted as Chinese.
        for byte in text:gmatch("[%z\1-\127\194-\244]") do
            width = width + (byte:byte() >= 0xE2 and size or size / 2)
        end
        return width
    end

    function frame:SetScript(script, fn) self._scripts[script] = fn end
    function frame:RegisterForClicks(...) self._clicks = { ... } end
    -- Children, in the order made or moved in, as the game's GetChildren
    -- gives them.
    function frame:SetParent(parent)
        local before = rawget(self, "_parent")
        if before == parent then return end
        if type(before) == "table" and rawget(before, "_children") then
            for i, child in ipairs(before._children) do
                if child == self then table.remove(before._children, i) break end
            end
        end
        self._parent = parent
        if type(parent) == "table" then
            local kids = rawget(parent, "_children") or {}
            rawset(parent, "_children", kids)
            kids[#kids + 1] = self
        end
    end
    function frame:GetParent() return rawget(self, "_parent") end
    function frame:GetChildren() return unpack(rawget(self, "_children") or {}) end
    -- As the game: a plain Frame has no OnClick, and asking for one
    -- raises ("Doesn't have a OnClick script"). Only a Button has it.
    function frame:HasScript(script)
        return not (script == "OnClick" and rawget(self, "_kind") == "Frame")
    end
    function frame:GetScript(script)
        if not self:HasScript(script) then
            error("Frame:GetScript(): Doesn't have a " .. tostring(script) .. " script", 2)
        end
        return self._scripts[script]
    end
    -- Runs after whatever script was there, as the game's HookScript does.
    function frame:HookScript(script, fn)
        local before = self._scripts[script]
        self._scripts[script] = function(...)
            if before then before(...) end
            return fn(...)
        end
    end

    function frame:GetPoint()
        local p = self._point
        if p and #p == 5 then return p[1], p[2], p[3], p[4], p[5] end
        return "CENTER", nil, "CENTER", 0, 40
    end
    -- Nil until a test places the frame on screen, as before layout.
    function frame:GetLeft() return self._left end
    function frame:GetTop() return self._top end
    function frame:GetFrameLevel() return rawget(self, "_frameLevel") or 1 end
    function frame:SetFrameLevel(value) self._frameLevel = value end
    function frame:GetFrameStrata() return rawget(self, "_strata") or "MEDIUM" end
    function frame:SetFrameStrata(value) self._strata = value end
    function frame:SetAttribute(key, value) self._attributes[key] = value end
    function frame:GetAttribute(key) return self._attributes[key] end

    -- Recorded so a test can check where something was anchored.
    function frame:SetPoint(...) self._point = { ... } end
    function frame:GetCenter() return self._cx or 0, self._cy or 0 end
    function frame:GetEffectiveScale() return 1 end
    function frame:SetScale(value) self._scale = value end
    function frame:GetScale() return self._scale or 1 end

    function frame:RegisterEvent(event) self._events[event] = true end
    function frame:UnregisterEvent(event) self._events[event] = nil end

    -- Both start shown, as in the game.
    function frame:CreateTexture() return Stub({ _shown = true }) end
    function frame:CreateFontString() return Stub({ _shown = true }) end

    function frame:SetMinMaxValues(low, high) self._min, self._max = low, high end
    function frame:SetValue(value) self._value = value end
    function frame:GetValue() return self._value or 0 end

    frame._scripts = frame._scripts or {}
    frame._events = frame._events or {}
    frame._attributes = frame._attributes or {}

    return setmetatable(frame, { __index = function(self, key)
        local noop = function() end
        rawset(self, key, noop)
        return noop
    end })
end

env.Stub = Stub

--------------------------------------------------------------------------------
-- Client
--------------------------------------------------------------------------------

--- A tooltip that keeps its lines; the two sides of a double one are
--- joined with " || ".
function env.Tooltip()
    return Stub({
        _lines = {},
        SetOwner = function(self) self._lines = {} end,
        AddLine = function(self, text) self._lines[#self._lines + 1] = text end,
        AddDoubleLine = function(self, left, right) self._lines[#self._lines + 1] = left .. " || " .. right end,
        NumLines = function(self) return #self._lines end,
        ClearLines = function(self) self._lines = {} end,
    })
end

function env.InstallClient()
    env.chat = {}

    _G.UIParent = Stub({ _height = 2160 })
    -- The arrows' shared table (one Blackthornes arrow at a time) would
    -- carry one suite's arrow into the next.
    _G.BlackthornesArrows = nil
    -- The one Settings window's sign-up list, likewise.
    _G.BlackthornesOneSettings = nil

    -- A default-sized minimap, and a cursor parked somewhere unambiguous so a
    -- simulated drag lands at a known angle.
    _G.Minimap = Stub({ _width = 140, _cx = 500, _cy = 500 })
    _G.GetCursorPosition = function() return 600, 500 end

    _G.GameTooltip = env.Tooltip()
    _G.ItemRefTooltip = env.Tooltip()

    -- Timers run straight away: a test has nothing to wait for.
    _G.C_Timer = {
        After = function(_, fn) fn() end,
        NewTicker = function(_, fn) return Stub({ _fn = fn }) end,
    }

    -- Theme asks for the default font through pcall and falls back on its
    -- own, so leaving GameFontNormal absent exercises that path.
    _G.GameFontNormal = nil
    _G.Settings = nil
    _G.InterfaceOptions_AddCategory = nil

    _G.CreateFrame = function(kind, name, parent)
        local frame = Stub()
        rawset(frame, "_kind", kind)
        frame:SetParent(parent)
        if name then _G[name] = frame end
        return frame
    end

    _G.DEFAULT_CHAT_FRAME = {
        AddMessage = function(_, message) env.chat[#env.chat + 1] = message end,
    }

    _G.SlashCmdList = {}
    _G.UISpecialFrames = {}
    _G.geterrorhandler = function() return function(err) error(err, 0) end end

    -- Suites share one Lua state; what one suite saved must not leak into the
    -- next.
    _G.BlackthornesPetsDB = nil
    _G.BlackthornesSisterNote = nil
    _G.BlackthornesPetsCharDB = nil
    _G.UnitClass = nil
    _G.UnitLevel = nil
    _G.UnitExists = nil
    _G.UnitName = nil
    _G.HasPetUI = nil
    _G.GetPetHappiness = nil
    -- English unless a suite asks for another language (env.Load).
    _G.GetLocale = nil
end

--- A hunter whose pet is out, with food in the bags: `pet` holds name,
--- level, diet, bags (bag to slot to item) and items (item ID to name and
--- level). It is read live, so a test changes a field and looks again.
function env.Hunter(pet)
    _G.UnitClass = function() return "Hunter", "HUNTER" end
    _G.UnitExists = function(unit) return unit == "pet" end
    _G.UnitName = function(unit) return unit == "pet" and pet.name or "Me" end
    _G.UnitLevel = function() return pet.level end
    _G.C_PetInfo = {
        GetPetHappiness = function() return pet.happiness or 3, 100, 5 end,
        GetPetFoodTypes = function() return pet.diet end,
    }
    _G.C_Container = {
        GetContainerNumSlots = function(bag) return pet.bags[bag] and 16 or 0 end,
        GetContainerItemInfo = function(bag, slot) return pet.bags[bag] and pet.bags[bag][slot] end,
    }
    _G.C_Item = {
        GetItemInfo = function(id)
            local item = pet.items[id]
            if item then return item[1], nil, 1, item[2] end
        end,
        GetItemIconByID = function() return 133970 end,
    }
    return pet
end

--------------------------------------------------------------------------------
-- Loading
--------------------------------------------------------------------------------

--- The Lua files the TOC loads, in order. Read from the TOC itself, so a new
-- file is tested the moment it is listed and there is no second list here to
-- forget.
function env.TocFiles()
    local files = {}
    local handle = assert(io.open(ROOT .. "/" .. ADDON .. ".toc", "r"))
    for line in handle:lines() do
        line = line:gsub("\r$", "")
        if line ~= "" and not line:find("^#") and line:find("%.lua$") then
            files[#files + 1] = (line:gsub("\\", "/"))
        end
    end
    handle:close()
    return files
end

--- Load the addon exactly as the TOC does, and return its namespace.
--- `locale` ("deDE") loads it as a client in that language would.
function env.Load(locale)
    env.InstallClient()
    if locale then _G.GetLocale = function() return locale end end

    local ns = {}
    for _, file in ipairs(env.TocFiles()) do
        local chunk = assert(loadfile(ROOT .. "/" .. file))
        chunk(ADDON, ns)
    end

    -- ADDON_LOADED installs saved variables; tests that skip the event loop
    -- still need ns.db to exist.
    ns.LoadSavedVariables()
    -- "One Window:" is on unless unticked; suites test Pets's own windows
    -- unless they tick it (test_onewindow.lua checks the default).
    if ns.db then ns.db.oneWindow = false end

    -- A new save draws Glass (2026-12-17); suites test the house look unless
    -- they pick Glass (test_glassdefault.lua checks the default), and the
    -- one-time card about it stays shut unless a suite opens it.
    if ns.db then ns.db.windowStyle = "titanforged" end
    if ns.SharedChoices and type(ns.SharedChoices.board) == "table" then
        ns.SharedChoices.board.glassCard = true
    end
    return ns
end

--- Everything printed to chat since the addon loaded, as one string.
function env.ChatText()
    return table.concat(env.chat, "\n")
end

--------------------------------------------------------------------------------
-- Assertions
--------------------------------------------------------------------------------

function env.NewSuite(name)
    local suite = { name = name, checks = 0 }

    function suite.check(label, ok, detail)
        suite.checks = suite.checks + 1
        if not ok then
            error(("%s: %s%s"):format(name, label,
                detail and ("  -> " .. tostring(detail)) or ""), 0)
        end
    end

    function suite.done()
        print(("  %s: %d checks passed"):format(name, suite.checks))
    end

    return suite
end

--- The one Settings window's rows on one of this addon's pages, opened
--- and read as the player sees them: a list of { label, frame } in order,
--- and by label the first row with it (row.control is its control).
function env.SettingsRows(ns, addonKey, pageKey)
    local One = ns.OneSettings
    One:Open(addonKey, pageKey)
    local Window = One.Window
    Window:ShowPage(addonKey, pageKey)
    local list, byLabel = {}, {}
    for _, row in ipairs(Window:Content(addonKey, pageKey).kit.rows) do
        list[#list + 1] = row
        if row.label and not byLabel[row.label] then byLabel[row.label] = row.frame end
    end
    return byLabel, list
end

--- One row's control on the one Settings window, by its label.
function env.SettingsControl(ns, addonKey, pageKey, label)
    local row = env.SettingsRows(ns, addonKey, pageKey)[label]
    return row and row.control
end

--- Every frame under `frame`, its children's children too, in order.
function env.Descendants(frame, into)
    into = into or {}
    for _, child in ipairs({ frame:GetChildren() }) do
        into[#into + 1] = child
        env.Descendants(child, into)
    end
    return into
end

--- From now on every frame made remembers the textures made on it, shown
--- as the game shows a new texture, with their draw layer: frame:GetRegions()
--- and texture:GetDrawLayer() answer as in the game. Opt in, so the other
--- suites keep the plain stubs.
function env.KeepRegions()
    local make = _G.CreateFrame
    _G.CreateFrame = function(...)
        local frame = make(...)
        local regions = {}
        rawset(frame, "CreateTexture", function(_, _, layer)
            local texture = Stub({ _shown = true })
            rawset(texture, "GetDrawLayer", function() return layer or "ARTWORK" end)
            regions[#regions + 1] = texture
            return texture
        end)
        rawset(frame, "GetRegions", function() return unpack(regions) end)
        return frame
    end
end

-- What the game refuses on a secure frame in a fight.
local PROTECTED = { "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetAttribute",
    "SetSize", "SetWidth", "SetHeight", "SetScale", "SetParent", "SetFrameStrata", "SetFrameLevel" }

--- From now on a frame made from a secure template is guarded as the game
--- guards it: while InCombatLockdown answers true, a call that shows, hides,
--- places, sizes or points it does nothing and is written to env.blocked as
--- "Name:Method". Opt in, after env.Load, so the other suites keep the plain
--- stubs; a button made before the call is not guarded.
function env.GuardSecure()
    env.blocked = {}
    local make = _G.CreateFrame
    _G.CreateFrame = function(kind, name, parent, template, ...)
        local frame = make(kind, name, parent, template, ...)
        if type(template) ~= "string" or not template:find("Secure", 1, true) then return frame end
        for _, method in ipairs(PROTECTED) do
            local real = frame[method]
            if type(real) == "function" then
                rawset(frame, method, function(self, ...)
                    local lock = rawget(_G, "InCombatLockdown")
                    if type(lock) == "function" and lock() == true then
                        env.blocked[#env.blocked + 1] = (name or "a secure frame") .. ":" .. method
                        return
                    end
                    return real(self, ...)
                end)
            end
        end
        return frame
    end
end

--- Click a switch the way the player does.
function env.Click(control)
    local click = control and control:GetScript("OnClick")
    if click then click(control, "LeftButton") end
end

return env
