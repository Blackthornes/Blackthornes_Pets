-- The Pets window's own rim comes back after the one window (bug pass,
-- 2026-12-10).
--
-- Inside the one window a tab is laid in bare: the rim bands drawn on its
-- own frame (the BORDER layer) are hidden and kept, to show again when Pets
-- leaves. Laid in a second time (a tab shown again inside the one window),
-- it found them hidden already and kept nothing, so they never came back:
-- with One Window turned off, Pets' own window had no rim until /reload.
--
-- What must hold:
--   1. Inside the one window the Pet tab's rim is hidden.
--   2. After Pet, Compendium, Pet and One Window turned off, the Pet and
--      Compendium windows show their whole rim again.
--   3. The same after the one window is opened and left a second time.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("onewindowrim")

_G.BlackthornesWindow = nil
local ns = env.Load()
env.KeepRegions()
local UI, Compendium, Tabs, SW = ns.UI, ns.CompendiumUI, ns.PetsTabs, ns.SharedWindow

ns.MinimapButton.button = env.Stub()
ns.MinimapButton:JoinShared()
local hub = _G.BlackthornesWindow

-- How many rim bands a window's frame has, and how many show.
local function Rim(frame)
    local count, shown = 0, 0
    for _, region in ipairs({ frame:GetRegions() }) do
        if region:GetDrawLayer() == "BORDER" then
            count = count + 1
            if region:IsShown() then shown = shown + 1 end
        end
    end
    return count, shown
end

local function Leave()
    SW.SetOn(false)
    local onHide = hub.frame:GetScript("OnHide")
    if onHide then onHide(hub.frame) end
end

-- 1.
SW.SetOn(true)
UI:Show()
local count, shown = Rim(UI.frame)
suite.check("the Pet window has its rim bands", count > 0, count)
suite.check("hidden inside the one window", shown == 0, shown)

-- 2.
Tabs:Open("compendium")
Tabs:Open("pet")
Leave()
suite.check("Pets left the one window", not Tabs:Hosted())
UI:Show()
count, shown = Rim(UI.frame)
suite.check("the Pet window's whole rim is back", count > 0 and shown == count, shown .. " of " .. count)
Compendium:Show()
count, shown = Rim(Compendium.frame)
suite.check("the Compendium's whole rim is back", count > 0 and shown == count, shown .. " of " .. count)

-- 3.
SW.SetOn(true)
UI:Show()
Tabs:Open("compendium")
Tabs:Open("pet")
Tabs:Open("compendium")
suite.check("back in the one window", Tabs:Hosted() and select(2, Rim(Compendium.frame)) == 0)
Leave()
Compendium:Show()
count, shown = Rim(Compendium.frame)
suite.check("the rim is back the second time too", count > 0 and shown == count, shown .. " of " .. count)

_G.BlackthornesWindow = nil
suite.done()
