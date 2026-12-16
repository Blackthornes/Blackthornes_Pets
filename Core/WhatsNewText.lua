-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.28.0", lines = {
        "With Blackthornes UI, buttons, switches and gems take its new look.",
    } },
    { version = "1.27.0", lines = {
        "Warlocks see the Incubus on the Skills card, with its own chip, skills and demon books.",
        "The pet key can summon the Incubus.",
    } },
    { version = "1.26.0", lines = {
        "The Shard Tracker is shorter, with a plain edge and a soft glow. Each shard icon turns red when shards run low.",
        "A round button at the right end of the Shard Tracker turns See-Through on. It starts off. The glass comes back while the mouse is over the bar.",
    } },
}
