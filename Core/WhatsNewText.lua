-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.21.0", lines = {
        "Settings use switches in place of check boxes, and short lists show each choice side by side. Click anywhere on a row to flip its switch.",
    } },
    { version = "1.20.0", lines = {
        "Colors has a third pick, Blue, the cool blue look from before. To turn it on: 1. Open the addon. 2. Click Settings. 3. Open the All Addons page. 4. Click Colors until it reads Blue. 5. Type /reload.",
    } },
    { version = "1.19.0", lines = {
        "A new My Pets tab lists every pet you own, out and in the stable.",
        "The Compendium has Skills to Find and a Beast Sheet for each beast.",
        "The Pet tab has a Next Step line and an optional Pet Strip.",
        "The Skills card has a List and Grid switch.",
        "The Shard Tracker shows Soulstone time and holder.",
    } },
}
