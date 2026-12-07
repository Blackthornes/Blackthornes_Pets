-- The Shard Tracker's click buttons sit over their slots. A stone that
-- joins a bar already showing slides in from 8 below; its button was
-- laid where the slide began, so its click spot sat low until the bags
-- next changed. The fake slots here answer where they are from their
-- anchor, as the game does.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("shardtrackerslide")

local ns = env.Load()
local Tracker = ns.ShardTracker

local counts = { [6265] = 5, [5512] = 0 }
local known = { [1120] = true }
_G.C_Item = _G.C_Item or {}
_G.C_Item.GetItemCount = function(id) return counts[id] or 0 end
_G.IsPlayerSpell = function(id) return known[id] == true end
_G.IsSpellKnown = nil
_G.UnitClass = function() return "Warlock", "WARLOCK" end
_G.IsInRaid = function() return false end
_G.GetNumGroupMembers = function() return 0 end

local LEFT, BOTTOM = 300, 700
local makeSlot = Tracker.MakeSlot
Tracker.MakeSlot = function(self, index)
    local slot = makeSlot(self, index)
    local frame = self.frame
    slot.GetLeft = function(s) return LEFT + (s._point and s._point[4] or 0) end
    slot.GetBottom = function(s)
        return BOTTOM + (frame:GetHeight() - s:GetHeight()) / 2 + (s._point and s._point[5] or 0)
    end
    return slot
end

ns.db.shardTrackerClicks = true
Tracker:Set(true)
Tracker.frame.GetLeft = function() return LEFT end
Tracker.frame.GetBottom = function() return BOTTOM end
suite.check("the bar shows with shards only", Tracker.frame:IsShown() and #Tracker.frame.slots == 1)

-- Create Healthstone is learned: its slot slides in, with a button to make one.
known[6202] = true
Tracker:Refresh()
local slot, button = Tracker.frame.slots[2], Tracker.frame.buttons[2]
suite.check("the Healthstone slot joins with a button", slot ~= nil and button ~= nil and button:IsShown())
suite.check("the slot is sliding in from below", ns.Motion:Running(slot, "slide")
    and slot._point[5] < 0, tostring(slot._point[5]))
ns.Motion:FinishAll()
local point = button._point
suite.check("the button sits where the slot ends up", point[4] == slot:GetLeft() and point[5] == slot:GetBottom(),
    tostring(point[4]) .. "," .. tostring(point[5]) .. " not " .. tostring(slot:GetLeft()) .. "," .. tostring(slot:GetBottom()))
local spot = rawget(button, "spot")
suite.check("and its kept spot is the slot's", spot[1] == slot:GetLeft() and spot[2] == slot:GetBottom())

ns.commands.tracker.fn("off")
suite.done()
