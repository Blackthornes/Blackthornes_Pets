-- Core/WhatsNewText.lua
-- Written by tools/make_whatsnew.py from NEWS.md. Never edit it by hand:
-- change NEWS.md and run the tool. UI/WhatsNew.lua shows it.

local _, ns = ...

ns.WHATS_NEW = {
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
    { version = "1.22.0", lines = {
        "The arrow keeps the way you are on unless a new one is clearly quicker, takes the Deeprun Tram, and goes around zones far above your level and the other side's towns.",
        "Boat and zeppelin steps tell you when the next one leaves, after your first ride. Walks over a zone line follow the roads and tunnels you have walked.",
        "When you die, the arrow points to your body, and gold dots on the minimap show the walk ahead.",
        "To change any of these: 1. Open Pets. 2. Click Settings. 3. Open the Compendium page. 4. Find Walk Around Danger:, Trail on Minimap: and Lead Me to My Body: next to Guide Me:.",
    } },
}
