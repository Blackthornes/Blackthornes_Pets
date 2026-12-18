-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.29.0", lines = {
        "Glass is the new default look: smoked glass with a thin gold rim. If you already had a look, a card asks once if you want to try it. You can switch any time with Window Style in Settings.",
        "In the glass look, money shows as coin pictures.",
    } },
    { version = "1.28.0", lines = {
        "With Blackthornes UI, buttons, switches and gems take its new look.",
    } },
    { version = "1.27.0", lines = {
        "Warlocks see the Incubus on the Skills card, with its own chip, skills and demon books.",
        "The pet key can summon the Incubus.",
    } },
}
