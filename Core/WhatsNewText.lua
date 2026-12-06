-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.26.0", lines = {
        "The Shard Tracker is shorter, with a plain edge and a soft glow. Each shard icon turns red when shards run low.",
        "A round button at the right end of the Shard Tracker turns See-Through on. It starts off. The glass comes back while the mouse is over the bar.",
    } },
    { version = "1.25.0", lines = {
        "Pets can hand its arrow to Polestar. To turn it on: 1. Open Pets. 2. Click Settings. 3. Open All Addons, then Every Arrow. 4. Pick Polestar in Arrow:. The row shows only when Polestar is installed.",
        "The beast arrow shows \"You're there\" for about 3 seconds after you arrive, then puts itself away.",
    } },
    { version = "1.24.0", lines = {
        "Settings for all five addons open in one window. To open it: 1. Open Pets. 2. Click Settings.",
        "Buttons are dark metal plates with gold words, and the main button is bronze. Feed glows only while your pet is hungry.",
        "The Pet tab shows food on one line, with the count on the icon.",
        "My Pets, the Compendium, the Pet XP bar and Skills to Find show fewer extra lines.",
    } },
}
