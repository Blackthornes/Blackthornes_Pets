-- The compact Shard Tracker (the owner, 2026-12-06): a plain edge in place
-- of the gold rim, slots close together, and a round See-Through button
-- whose glass thins and comes back under the mouse.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("shardtrackercompact")

local ns = env.Load()
local Tracker = ns.ShardTracker

local counts = { [6265] = 5, [5512] = 1, [1254] = 0, [5522] = 0, [5232] = 1 }
local known = { [1120] = true, [6202] = true, [6366] = true, [2362] = true, [693] = true }
_G.C_Item = _G.C_Item or {}
_G.C_Item.GetItemCount = function(id) return counts[id] or 0 end
_G.IsPlayerSpell = function(id) return known[id] == true end
_G.IsSpellKnown = nil
_G.UnitClass = function() return "Warlock", "WARLOCK" end
_G.IsInRaid = function() return false end
_G.GetNumGroupMembers = function() return 0 end
local mouseOn = false
_G.MouseIsOver = function() return mouseOn end

Tracker:Set(true)
suite.check("it shows", Tracker:Refresh() == true and Tracker.frame:IsShown())
local frame = Tracker.frame
local slots = #Tracker:Slots()

-- Compact: the old plaque was 50 tall and 74 a slot with 12 at each end.
suite.check("shorter than the old plaque", frame:GetHeight() <= 30, tostring(frame:GetHeight()))
local old = slots * 74 + 24
suite.check("narrower than the old plaque", frame:GetWidth() < old * 0.75,
    frame:GetWidth() .. " vs " .. old)
suite.check("slots sit close", Tracker.GAP <= 2 and Tracker.PAD <= 4)

-- The plain edge: one glass fill and the border, no gold rim pieces.
suite.check("one glass fill", frame.glass ~= nil)
suite.check("no gold rim left in the file", not io.open(lfs_cwd .. "/UI/ShardTracker.lua"):read("*a")
    :find("RIM_TOP", 1, true))

-- A low shard count turns the icon's thin border red.
local edge = frame.slots[1].iconFrame
function edge:SetColorTexture(r, g, b) self._fill = { r, g, b } end
counts[6265] = 1
Tracker:Refresh()
suite.check("low shards: red icon border", edge._fill and math.abs(edge._fill[1] - Tracker.RED[1]) < 0.01)
counts[6265] = 5
Tracker:Refresh()
suite.check("back to the plain border", edge._fill and math.abs(edge._fill[1] - Tracker.RED[1]) > 0.05)

-- The round button.
local round = frame.round
suite.check("the round button is at the right end", round ~= nil and round._point
    and round._point[1] == "RIGHT")
round:GetScript("OnEnter")(round)
suite.check("its hover says See-Through", table.concat(GameTooltip._lines, " | "):find("See-Through:", 1, true) ~= nil)
round:GetScript("OnLeave")(round)

local glass = frame.glass
function glass:SetAlpha(a) self._alpha = a end
frame.solid = nil
Tracker:ApplySeeThrough()
suite.check("off by default: full glass", ns.db.shardTrackerSeeThrough ~= true and glass._alpha == 1)
suite.check("nothing looks for the mouse while off", frame:GetScript("OnUpdate") == nil)

round:GetScript("OnClick")(round)
suite.check("a click turns it on", ns.db.shardTrackerSeeThrough == true)
suite.check("the glass thins", glass._alpha == Tracker.SEE_GLASS, tostring(glass._alpha))
local look = frame:GetScript("OnUpdate")
suite.check("it looks for the mouse", look ~= nil)
mouseOn = true
look(frame, Tracker.LOOK)
suite.check("the mouse brings the glass back", glass._alpha == 1)
mouseOn = false
look(frame, Tracker.LOOK / 2)
suite.check("not before the next look", glass._alpha == 1)
look(frame, Tracker.LOOK / 2)
suite.check("the mouse gone, thin again", glass._alpha == Tracker.SEE_GLASS)

round:GetScript("OnClick")(round)
suite.check("a second click turns it off", ns.db.shardTrackerSeeThrough == false and glass._alpha == 1)
suite.check("and stops looking", frame:GetScript("OnUpdate") == nil)

suite.done()
