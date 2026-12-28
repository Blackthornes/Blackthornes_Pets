-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
    { version = "1.31.0", lines = {
        "Show All on Map is a new button in the Compendium, next to Beast Arrow. It puts a pin on your map for every beast on your list with a known spot in the zone you're in.",
        "The pins follow your filters and your search.",
        "Hover over a pin to see each beast's level and the skills it teaches. A pale blue ring means a rare is there.",
        "Click Take Off Map, or the X on the map, to clear the pins.",
    } },
    { version = "1.30.1", lines = {
        "Fights: With the Pet tab open, Pets does about 90% less work when your pet's damage, speed or armor changes, and about 65% less when the fight ends.",
        "My Pets: It redraws in about 75% less time.",
        "Memory: Pets frees up the memory the Compendium's beast list used soon after you close its windows.",
    } },
    { version = "1.30.0", lines = {
        "Boats and Skycutters: Take Me There knows more rides: Stormwind Harbor to Auberdine, Menethil Harbor to Southshore and Feathermoon Stronghold to the Forgotten Coast for the Alliance, and Steamwheedle Port to Powderfuse Port for both sides. It also knows the skycutters to Zephras Isle, from Dalaran for the Alliance and from Mulgore for the Horde.",
    } },
}
