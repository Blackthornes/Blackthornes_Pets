-- The skills on the Pet tab: a List / Grid switch at the Skills heading.
-- Grid is the tiles (the bold look): each skill the game's icon with a
-- diamond for each rank, gold for known, a gold edge for what the pet can
-- get now, grey for later. Each rank's facts come from PetSkills.GridRow.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("skillsgrid")

local ns = env.Load()
local UI, PetSkills = ns.UI, ns.PetSkills

-- A boar at level 12 that knows Bite 1 and Charge 1; the hunter has learned
-- Bite 2 from Beast Training.
ns.charDB.beastTraining = nil
local learned = { [17262] = true }
_G.IsPlayerSpell = function(id) return learned[id] == true end
local plan = PetSkills:Plan({ Bite = 1, Charge = 1 }, 12, 5)

local function Find(name)
    for _, row in ipairs(plan.grid) do
        if row.name == name then return row end
    end
end

local bite = Find("Bite")
suite.check("the grid has a line for each skill the pet can learn", bite ~= nil and Find("Growl") ~= nil)
suite.check("a skill this family can't learn has none", Find("Claw") == nil)
suite.check("every rank is a box", bite and #bite.ranks == #(function()
    local out = {}
    for rank in pairs(ns.PetTrainingData.SKILLS.Bite) do
        if type(rank) == "number" then out[#out + 1] = rank end
    end
    return out
end)())
suite.check("rank 1 is known", bite.ranks[1].state == "known")
suite.check("rank 2 can be had now, as the list says", bite.ranks[2].state == "now" and bite.ranks[2].from == "hunter")
suite.check("rank 3 is later", bite.ranks[3].state == "later")
suite.check("its next step is rank 2", bite.next and bite.next.rank == 2 and bite.next.cost ~= nil)
local learn
for _, entry in ipairs(plan.learn) do if entry.name == "Bite" then learn = entry end end
suite.check("the grid agrees with the list", learn and learn.rank == bite.next.rank)

-- Family skills come first, then the ones every pet can learn.
local firstAll
for index, row in ipairs(plan.grid) do
    if row.all and not firstAll then firstAll = index end
    if firstAll and not row.all then firstAll = -1 end
end
suite.check("family skills come before the shared ones", firstAll and firstAll > 1, firstAll)

-- The note at the right.
local note, now = UI.GridNote(bite)
suite.check("the note names the rank, who teaches it and the cost",
    now and note == ("Rank 2: Beast Training, %d points"):format(bite.next.cost), note)
local stamina = { name = "Great Stamina", ranks = {}, next = { rank = 3, cost = 15, from = "trainer" } }
suite.check("a pet trainer's rank", (UI.GridNote(stamina)) == "Rank 3: pet trainer, 15 points", (UI.GridNote(stamina)))
note, now = UI.GridNote({ name = "Growl", ranks = {}, next = { rank = 4, level = 30 } })
suite.check("a rank waiting on a level", note == "Rank 4 at level 30" and not now, note)
note = UI.GridNote({ name = "Dash", ranks = {}, next = { rank = 1, tame = true } })
suite.check("a rank to tame", note == "Rank 1: Tame a beast that knows it", note)
suite.check("nothing once every rank is known", (UI.GridNote({ name = "Bite", ranks = {} })) == "")

-- A box's hover tells its rank.
local lines = UI.GridBoxLines(bite, bite.ranks[2])
suite.check("the hover names the skill and rank", lines[1] == "Bite Rank 2", lines[1])
suite.check("and says the pet can get it now", lines[2] == "You can get it now", lines[2])
suite.check("its pet level", lines[3] == ("Pet level %d"):format(bite.ranks[2].level), lines[3])
suite.check("and its cost and teacher", lines[4] and lines[4]:find("from your Beast Training", 1, true), lines[4])
suite.check("a known rank says so", UI.GridBoxLines(bite, bite.ranks[1])[2] == "Your pet knows it")
suite.check("a later rank says it needs a level", UI.GridBoxLines(bite, bite.ranks[#bite.ranks])[2] == "Needs a higher level")

-- The card: the tiles by default (the bold look, 2026-12-02); List kept
-- once picked.
_G.UnitClass = function() return "Hunter", "HUNTER" end
UI:Show()
ns.db.skillsView = nil
suite.check("the tiles are the default", UI.SkillsView() == "grid")
UI:ShowSkills(plan, nil, -300)
suite.check("the switch shows for a hunter's pet", UI.skillsSwitch:IsShown())
suite.check("the tiles show", UI.tiles[1] and UI.tiles[1]:IsShown())
suite.check("and the key beside the heading", UI.gridKey:IsShown())
suite.check("the list doesn't", not (UI.skillRows[1] and UI.skillRows[1]:IsShown()))
suite.check("a tile for each skill", #UI.tiles >= #plan.grid and UI.tiles[#plan.grid]:IsShown())
suite.check("the first tile is a family skill", UI.tiles[1].name:GetText() == plan.grid[1].name, UI.tiles[1].name:GetText())
local biteTile
for _, tile in ipairs(UI.tiles) do if tile.data == bite then biteTile = tile end end
suite.check("a diamond for each rank", biteTile and biteTile.gems[#bite.ranks]:IsShown()
    and not (biteTile.gems[#bite.ranks + 1] and biteTile.gems[#bite.ranks + 1]:IsShown()))
suite.check("gold where the pet knows the rank", biteTile.gems[1].state == "known" and biteTile.gems[2].state ~= "known")
suite.check("a gold edge when the next rank can be learned now", biteTile.state == "now")
local growl
for _, tile in ipairs(UI.tiles) do if tile.data and tile.data.name == "Growl" then growl = tile end end
suite.check("a skill it knows nothing of yet is grey", growl and (growl.data.have or 0) == 0
    and UI.TileState(growl.data) ~= "known")
suite.check("the hover tells the rank it can get now", UI.TileLines(bite)[1] == "Bite Rank 2"
    and UI.TileLines(bite)[2] == "You can get it now", UI.TileLines(bite)[1])
-- The tiles wrap onto a second row when they run past the width.
local perRow = math.floor(UI.fullWidth / 58)
local many = {}
for i = 1, perRow + 2 do many[i] = { name = "Skill " .. i, have = 1, ranks = { { rank = 1, state = "known" } } } end
UI:ShowTiles(many, -30)
suite.check("ten or more skills wrap to a second row", UI.tiles[perRow + 1].row == 1 and UI.tiles[perRow + 1].column == 0
    and UI.tiles[perRow + 1]._point[5] < UI.tiles[1]._point[5], UI.tiles[perRow + 1]._point[5])
suite.check("every tile stays inside the width", (perRow - 1) * 58 + 58 <= UI.fullWidth)

local realRefresh = UI.Refresh
UI.Refresh = function(self) self:ShowSkills(plan, nil, -300) end
UI.skillsSwitch.buttons.list:GetScript("OnClick")(UI.skillsSwitch.buttons.list)
suite.check("a click on List is kept", ns.db.skillsView == "list")
suite.check("List is a bronze plate with bright gold words",
    UI.skillsSwitch.buttons.list.label._color[1] == select(1, ns.Theme.Unpack("accentHi")))
suite.check("the tiles are put away", not UI.tiles[1]:IsShown() and not UI.gridKey:IsShown())
suite.check("the list shows", UI.skillRows[1]:IsShown())
UI.skillsSwitch.buttons.grid:GetScript("OnClick")(UI.skillsSwitch.buttons.grid)
suite.check("and Grid brings the tiles back", ns.db.skillsView == "grid" and UI.tiles[1]:IsShown())

-- A demon has tiles and no switch: what it knows, the book to buy, later.
local demonPlan = { kind = "demon", known = { { name = "Firebolt", rank = 4 } },
    learn = { { name = "Firebolt", rank = 5, cost = 12000 } },
    later = { { name = "Blood Pact", rank = 1, level = 30 } } }
UI:ShowSkills(demonPlan, nil, -300)
suite.check("a demon has no switch", not UI.skillsSwitch:IsShown())
suite.check("but has tiles", UI.tiles[1]:IsShown() and UI.tiles[1].name:GetText() == "Firebolt"
    and UI.tiles[2]:IsShown() and not UI.tiles[3]:IsShown())
suite.check("the book to buy gives a gold edge", UI.tiles[1].state == "now" and #UI.tiles[1].data.ranks == 5)
suite.check("the one for later is grey", UI.tiles[2].state == "later")
suite.check("and no list", not UI.skillRows[1]:IsShown())

-- Restore Defaults puts it back.
local keyed = false
for _, key in ipairs(ns.SettingsUI.SETTING_KEYS) do if key == "skillsView" then keyed = true end end
suite.check("Restore Defaults puts the tiles back", keyed and ns.DEFAULTS.skillsView == "grid")

ns.db.skillsView = nil
UI.Refresh = realRefresh
_G.UnitClass = nil
_G.IsPlayerSpell = nil
-- The longest words: in every language the heading, the key and the
-- switch fit on the Skills line side by side.
for _, locale in ipairs({ "deDE", "frFR", "esES", "ruRU", "zhCN" }) do
    local loaded = env.Load(locale)
    _G.UnitClass = function() return "Hunter", "HUNTER" end
    loaded.UI:Show()
    local LUI, Theme = loaded.UI, loaded.Theme
    local need = Theme.TextWidth("large", loaded.L["Skills"]) + 12 + LUI.gridKey._width + 12 + LUI.skillsSwitch._width
    local plan2 = loaded.PetSkills:Plan({ Bite = 1 }, 12, 5)
    LUI:ShowSkills(plan2, nil, -300)
    if need <= LUI.fullWidth then
        suite.check(locale .. ": the key sits beside the heading", LUI.keyUnder == false)
    else
        suite.check(locale .. ": too long, the key goes under the heading and fits there",
            LUI.keyUnder == true and LUI.gridKey._width <= LUI.fullWidth
                and LUI.tiles[1]._point[5] < -24 - 24, LUI.gridKey._width)
    end
    _G.UnitClass = nil
end

suite.done()
