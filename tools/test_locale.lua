-- The translations: on a German client the windows and settings speak
-- Deutsch, on a Simplified Chinese client Chinese, on any other English, and
-- a word with no line falls back to its English key. L.Format puts values named by place
-- ("%2$s ... %1$d") in order, which the tests' Lua 5.1 cannot do itself.

local env = dofile(lfs_cwd .. "/tools/testenv.lua")
local suite = env.NewSuite("locale")

--- Every row label on every settings page, as one lookup.
local function SettingsLabels(ns)
    for _, module in ipairs(ns.moduleOrder) do
        if module.OnEnable then module:OnEnable() end
    end
    local labels = {}
    for _, page in ipairs(ns.OneSettings.hub.entries["pets"].pages) do
        for label in pairs(env.SettingsRows(ns, "pets", page.key)) do labels[label] = true end
    end
    return labels
end

-- English first.
local ns = env.Load()
local L = ns.L
suite.check("English shows English", L["Feed"] == "Feed")
suite.check("and formats as before", L.Format("Feed %s", "Bread") == "Feed Bread")
_G.UnitClass = function() return "Hunter", "HUNTER" end
ns.UI:Show()
suite.check("the pets window in English", ns.UI.subtitle:GetText() == "Hunter", ns.UI.subtitle:GetText())
suite.check("with no pet, in English", ns.UI.emptyLabel:GetText() == "No pet out.")
suite.check("the settings rows in English", SettingsLabels(ns)["Feed Warning:"] == true)

-- A German client.
ns = env.Load("deDE")
L = ns.L
_G.UnitClass = function() return "Jäger", "HUNTER" end
ns.UI:Show()
suite.check("the pets window speaks Deutsch", ns.UI.subtitle:GetText() == "Jäger", ns.UI.subtitle:GetText())
suite.check("with no pet out", ns.UI.emptyLabel:GetText() == "Kein Begleiter draußen.",
    ns.UI.emptyLabel:GetText())
local labels = SettingsLabels(ns)
suite.check("the settings rows speak Deutsch", labels["Futterwarnung:"] == true)
suite.check("and none is left in English", labels["Feed Warning:"] == nil)
suite.check("the diet words", ns.PetFood.Label("Cheese") == "Käse")
suite.check("the key binding's name", _G["BINDING_NAME_" .. ns.FeedKey.BINDING]
    == "Begleiterpflege (rufen, wiederbeleben, füttern oder heilen)")
suite.check("a word with no German line falls back to English",
    L["A string nobody translated"] == "A string nobody translated")
suite.check("and formats in English", L.Format("%d wolves, %s", 3, "grey") == "3 wolves, grey")
suite.check("values named by place go where German puts them",
    L.Format("Only %d food left that %s will eat.", 4, "Eber") == "Für Eber ist nur noch 4 Futter übrig.",
    L.Format("Only %d food left that %s will eat.", 4, "Eber"))
suite.check("a %% stays a percent sign",
    L.Format("%d%% damage", 25) == "25% Schaden")
suite.check("yards are metres", L.Format("%d,%03d yd", 1, 250) == "1.250 m")

-- The other languages: the empty window, a settings row, a diet word and
-- values named by place, each in the player's own words.
for _, lang in ipairs({
    { "zhCN", "没有召唤宠物。", "喂食提醒：", "奶酪", "野猪", "野猪愿意吃的食物只剩4份了。" },
    { "frFR", "Aucun familier sorti.", "Alerte pour nourrir :", "Fromage", "Sanglier",
        "Sanglier n'a plus que 4 nourriture à manger." },
    { "esES", "No tienes mascota fuera.", "Aviso de comida:", "Queso", "Jabalí", "A Jabalí solo le queda 4 de comida." },
    { "esMX", "No tienes mascota fuera.", "Aviso de comida:", "Queso", "Jabalí", "A Jabalí solo le queda 4 de comida." },
    { "ruRU", "Питомец не призван.", "Напоминание о корме:", "Сыр", "Кабан", "Еды, которую ест Кабан, осталось: 4." },
}) do
    local code, empty, row, cheese, boar, left = unpack(lang)
    ns = env.Load(code)
    L = ns.L
    _G.UnitClass = function() return "Hunter", "HUNTER" end
    ns.UI:Show()
    suite.check(code .. ": the pets window", ns.UI.emptyLabel:GetText() == empty, ns.UI.emptyLabel:GetText())
    labels = SettingsLabels(ns)
    suite.check(code .. ": the settings rows", labels[row] == true)
    suite.check(code .. ": and none is left in English", labels["Feed Warning:"] == nil)
    suite.check(code .. ": the diet words", ns.PetFood.Label("Cheese") == cheese)
    local said = L.Format("Only %d food left that %s will eat.", 4, boar)
    suite.check(code .. ": values go where the language puts them", said == left, said)
    suite.check(code .. ": a word with no line falls back to English",
        L["A string nobody translated"] == "A string nobody translated")
end

-- Another language that has no file shows English.
ns = env.Load("itIT")
suite.check("a client in a language with no file shows English", ns.L["Feed"] == "Feed")

_G.UnitClass, _G.GetLocale = nil, nil
suite.done()
