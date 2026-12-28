# News

What each release says in the Discord server's #general channel: a few
short bullets per version, in plain words for players, saying what they'll
notice, then one line thanking, by their Discord name, everyone whose
feedback or report led to the changes (each name once; no line when nobody
asked). Each release PR writes the new version's section here next to its
CHANGELOG.md section, and after the upload `tools/post_general.py` posts it
under a line with the addon's name and version that points players to
#announcements for the full list. No link or addon card goes with it. This
is the only report that names players. A version with no section here posts
nothing in #general.
This file does not ship in the addon, but its newest sections do, without
the thanks line: `python tools/make_whatsnew.py` writes them into
Core/WhatsNewText.lua for the in-game What's New window. Run it after
writing a section; the release check refuses a tag while it is behind.

The window shows new features only. Write a section's features first, then
a "Fixes and changes:" line with the fixes and other changes under it: those
go to Discord but stay out of the window, and a section of only fixes puts
nothing in it. Say what each feature does in a few plain words, the way you'd
tell a friend: no hype, no questions to the reader, no exclamation marks
outside the thanks line, no dashes as punctuation, no "now you can". The
tool prints a note for a shipped line that reads like an advert.

## 1.31.0

- Show All on Map is a new button in the Compendium, next to Beast Arrow. It puts a pin on your map for every beast on your list with a known spot in the zone you're in.
- The pins follow your filters and your search.
- Hover over a pin to see each beast's level and the skills it teaches. A pale blue ring means a rare is there.
- Click Take Off Map, or the X on the map, to clear the pins.

## 1.30.2

Fixes and changes:
- Closing the beast arrow on a trip closes its step box too.
- Window Locations: Set Default puts the Pets windows and the Feed button back in their first spots.
- With the Beast Sheet open, the list's Family and Where no longer cover Level and Teaches.
- The Beast Sheet changes when you level up or tame a new pet.
- A beast tamed where the game gives no position keeps the spot already known for it.
- Changing Window Size keeps Pets inside the one window.
- Beasts that share a name are listed lowest level first.
- `/bpet taming` also lists the skills a pet trainer teaches or a pet starts with.
- On the pet frame, a drag or a right-click no longer moves the spot you saved for the Feed button, the Pet Strip or the Pet XP bar.
- Find a Setting leaves out Colors: when your Window Style hides it.
- Floating panels close the gap when the step box moves off their shelf.
- What's New uses the font you picked.

## 1.30.1

**This round of updates is all about making the Blackthornes addons faster and lighter on memory.** Here is what got better.

- Fights: With the Pet tab open, Pets does about 90% less work when your pet's damage, speed or armor changes, and about 65% less when the fight ends.
- My Pets: It redraws in about 75% less time.
- Memory: Pets frees up the memory the Compendium's beast list used soon after you close its windows.

## 1.30.0

- Boats and Skycutters: Take Me There knows more rides: Stormwind Harbor to Auberdine, Menethil Harbor to Southshore and Feathermoon Stronghold to the Forgotten Coast for the Alliance, and Steamwheedle Port to Powderfuse Port for both sides. It also knows the skycutters to Zephras Isle, from Dalaran for the Alliance and from Mulgore for the Horde.

Fixes and changes:
- The wait shown for a boat or zeppelin goes by how long the ship's round trip really takes.
- A trip from Orgrimmar to Undercity takes the zeppelin that goes straight there, not the one to Grom'gol.
- Take Me There keeps your trip and its steps while you are out at sea.

## 1.29.7

Fixes and changes:
- The next skill points at an ordinary beast first, and at a rare or an elite only when no ordinary beast is close.
- When a skill's best rank is out of reach, the best rank you can tame now is listed too.
- Skill Ranks counts only ranks a known beast teaches. My Pets says "Next skill at level 41" when there is nothing to tame yet.
- The rank marks under a skill stay under its own icon.
- The feed warning waits for the fight to end.
- Zone names show in your game's language in the Compendium, Next Step and the arrow.
- A click on a skill turns off old Compendium filters first. A search shows how many beasts match.
- The Pet XP bar's hover opens above the bar when there is no room below it.
- The Pet Strip goes see-through again after it was put away.
- A beast there is only one of goes by its name.
- The Pet tab redraws faster, and Pets uses less memory.
- In the glass look, notes that float at the top of the screen, like "Shadowpaw is content. Feed it.", have a dark back.

## 1.29.6

Fixes and changes:
- The marks on the round window buttons (close, fold, swap) are drawn in one matching style, and read better over a bright world.
- Drop-down arrows, the search box and the picked line in right-click menus have new marks to match.
- The See-Through button on the shard bar is an empty ring while off, and half gold while on.

## 1.29.5

Fixes and changes:
- Loyalty gems show in every language, once the pet has been seen at a stable.
- My Pets no longer lists pets you let go long ago.
- Greyed-out rows in Settings no longer answer clicks.
- Open on the Panels page in Settings only opens a window.
- The Compendium's filters are toggle buttons.
- What's New: Open in Settings only opens the window. A second click no longer closes it.

## 1.29.4

Fixes and changes:
- For warlocks, the Pet tab's next step is about the demon you have out, even with another demon picked.
- The beast arrow shows 1,000 yd when you are 995 to 999 yards away.

## 1.29.3

Fixes and changes:
- In the glass look, words have a soft shadow.
- In the glass look, lists are a step darker, and filter and heading rows a step lighter.
- In the glass look, a soft light runs just inside the window's edge.

## 1.29.2

Fixes and changes:
- In the glass look, grey words and red numbers are easier to read.
- In the glass look, grey, blue and purple item names are easier to read. Shaman names take the same lighter blue.
- In the glass look, words on the picked row and on the row under the mouse are easier to read.

## 1.29.1

Fixes and changes:
- Try Glass on the new look card, and the Reload buttons in Settings, reload your game again.

## 1.29.0

- Glass is the new default look: smoked glass with a thin gold rim. If you already had a look, a card asks once if you want to try it. You can switch any time with Window Style in Settings.
- In the glass look, money shows as coin pictures.

## 1.28.3

Fixes and changes:
- The window no longer opens again on Butler after you leave a vendor.

## 1.28.2

Fixes and changes:
- The Compendium no longer says the Galestrider and Ornery Galestrider teach Dust Cloud.

## 1.28.1

Fixes and changes:
- Each addon now has its own section, with its name, on the Key Bindings page.

## 1.28.0

- With Blackthornes UI, buttons, switches and gems take its new look.

Fixes and changes:
- With Polestar picked under Arrow:, Take Me There no longer opens a place already checked off.
- My Pets keeps a new tame apart from a stabled pet with the same name and family.
- Next Step counts every stack of your pet's food.
- Skills to Find leaves off a later rank you already know.

## 1.27.11

Fixes and changes:
- Pets no longer reacts to spells cast by other players nearby.
- The Soulstone reminder check uses less memory.
- Calling your pet reads it once, not once for each event.
- Windows with buttons the game guards in a fight wait for the fight to end before they move below Blackthornes UI's bar.

## 1.27.10

Fixes and changes:
- With Blackthornes UI, windows stay below its bar only while the bar is along the top of the screen.

## 1.27.9

Fixes and changes:
- Set Default puts the "Arrow:" pick back.
- Show Them on My Pets works for a pet that is put away.
- Skill names show in your game's language on the Skills card, its hovers and /bpet tamed.
- The Pet Strip's time to the next meal is right after your pet eats several pieces in a row.

## 1.27.8

Fixes and changes:
- A dead pet is no longer told to eat on the Pet tab or the Pet Strip.
- Demoralizing Screech shows once on a beast, not twice.
- Skills to Find names a beast whose family can learn the skill.
- The Pet tab's Feed buttons work after you first open Pets in a fight.

## 1.27.7

Fixes and changes:
- Your pet can eat food far below its level again, and the Feed button finds it.

## 1.27.6

Fixes and changes:
- A dead pet no longer gets a "Feed it" warning.

## 1.27.5

Fixes and changes:
- The Pets window keeps its border after you turn off One Window.
- With Farmer on, middle-click the minimap button to bring back Kills & Loot.
- Trips keep the right spot for where your Hearthstone lands.

## 1.27.4

Fixes and changes:
- With Polestar picked under Arrow:, our route lines stay off the minimap.

## 1.27.3

Fixes and changes:
- Shriekling Fledgling and Shriekling Matriarch show as Birds of Prey.
- More skill names show in your game's language, and the Compendium search finds them.

## 1.27.2

Fixes and changes:
- The beast arrow puts itself away when you open the pet trainer's window.
- The Shard Tracker does less work in raids.
- Set Default turns Use Teleports back on.
- Pet and demon skill names show in your game's language.

## 1.27.1

Fixes and changes:
- Buttons that start an arrow say Take Me There.
- Butler holds your pet's food while the pet is dead, put away or not called yet.
- Set Default turns off See-Through on the Shard Tracker.
- A new stone on the Shard Tracker can be clicked right where it shows.

## 1.27.0

- Warlocks see the Incubus on the Skills card, with its own chip, skills and demon books.
- The pet key can summon the Incubus.

Fixes and changes:
- An Incubus out is no longer shown as the Succubus.

## 1.26.0

- The Shard Tracker is shorter, with a plain edge and a soft glow. Each shard icon turns red when shards run low.
- A round button at the right end of the Shard Tracker turns See-Through on. It starts off. The glass comes back while the mouse is over the bar.

## 1.25.1

Fixes and changes:
- The beast arrow puts itself away about 3 seconds after you arrive when TomTom or Polestar shows the way.
- With Polestar picked and not installed, TomTom gets the place.

## 1.25.0

- Pets can hand its arrow to Polestar. To turn it on: 1. Open Pets. 2. Click Settings. 3. Open All Addons, then Every Arrow. 4. Pick Polestar in Arrow:. The row shows only when Polestar is installed.
- The beast arrow shows "You're there" for about 3 seconds after you arrive, then puts itself away.

## 1.24.0

- Settings for all five addons open in one window. To open it: 1. Open Pets. 2. Click Settings.
- Buttons are dark metal plates with gold words, and the main button is bronze. Feed glows only while your pet is hungry.
- The Pet tab shows food on one line, with the count on the icon.
- My Pets, the Compendium, the Pet XP bar and Skills to Find show fewer extra lines.

## 1.23.1

Fixes and changes:
- The Shard Tracker's stone buttons go away after a fight even when the tracker is off.
- The Soulstone time stays inside its slot on the Shard Tracker.
- My Pets shows the pet's picture when the pet is put away, not an empty stall.
- On My Pets, a pet that is with you but not out says Put Away.

## 1.23.0

## 1.22.2

Fixes and changes:
- Windows no longer have the pointed name plate on top. The name sits in the top left corner.

## 1.22.1

Fixes and changes:
- The Compendium shows every beast the same way.

## 1.22.0

- The arrow keeps the way you are on unless a new one is clearly quicker, takes the Deeprun Tram, and goes around zones far above your level and the other side's towns.
- Boat and zeppelin steps tell you when the next one leaves, after your first ride. Walks over a zone line follow the roads and tunnels you have walked.
- When you die, the arrow points to your body, and gold dots on the minimap show the walk ahead.
- To change any of these: 1. Open Pets. 2. Click Settings. 3. Open the Compendium page. 4. Find Walk Around Danger:, Trail on Minimap: and Lead Me to My Body: next to Guide Me:.

Fixes and changes:
- The one window stays on screen when a page makes it taller, and after a change of screen size or UI scale.

## 1.21.2

Fixes and changes:
- Closing the beast arrow takes the "Somewhere in" map marker off the map.
- Family and Where no longer show over the beast list when the Beast Sheet is open.
- Dragging the Pet XP bar with Bar Place on On Pet Frame no longer changes the spot saved for Free.

## 1.21.1

Fixes and changes:
- Closing the beast arrow with the red X forgets the beast or trainer and takes off the map marker.
- Taking Pets' waypoint off TomTom, or clearing it from TomTom's arrow, puts the arrow away for good.
- A newer Blackthornes arrow puts this one away for good once it has shown.

## 1.21.0

- Settings use switches in place of check boxes, and short lists show each choice side by side. Click anywhere on a row to flip its switch.

## 1.20.0

- Colors has a third pick, Blue, the cool blue look from before. To turn it on: 1. Open the addon. 2. Click Settings. 3. Open the All Addons page. 4. Click Colors until it reads Blue. 5. Type /reload.

## 1.19.2

Fixes and changes:
- My Pets no longer keeps a pet you let go or renamed as a second pet, and the stable slot line reads right.
- Right-clicking the small Feed button puts it back without using food.
- Skills to Find shows the pet you have out after you close and open the Compendium.
- A fold gem on a window set to a round button no longer reads "Expand this window" at the wrong time.
- The vendor window sits under the stack split pop-up and other buy pop-ups.

## 1.19.1

Fixes and changes:
- The Compendium shows 39 more beasts that teach Forever's pet skills.

## 1.19.0

- A new My Pets tab lists every pet you own, out and in the stable.
- The Compendium has Skills to Find and a Beast Sheet for each beast.
- The Pet tab has a Next Step line and an optional Pet Strip.
- The Skills card has a List and Grid switch.
- The Shard Tracker shows Soulstone time and holder.

Fixes and changes:
- The minimap button stays where a button drawer puts it.

## 1.18.5

Fixes and changes:
- Various bug fixes for Pets.

## 1.18.4

Fixes and changes:
- Various bug fixes for Pets.

## 1.18.3

Fixes and changes:
- The guide arrow is now a slim bar that takes less room.

## 1.18.2

Fixes and changes:
- Various bug fixes.

## 1.18.1

Fixes and changes:
- Various bug fixes.

## 1.18.0

- The All Addons page in Settings has a Set Default button. Click Confirm and this addon's settings go back to how they started.

## 1.17.0

- The Pet tab shows the pet's bars beside its name, and skills in two columns with icons.
- New skills show in gold.
- A faint paw shows when no pet is out.
- The Compendium has icons for families and skills.

## 1.16.1

Fixes and changes:
- Various bug fixes.

## 1.16.0

- Windows fold into a round button with the Pets badge.

Fixes and changes:
- Folding the One Window no longer shuts it for good.

## 1.15.0

- Panels and rows have a warm brown-black look.
- The food line links in chat and shows the item's tooltip.
- Pets has its own key in Key Bindings.

## 1.14.1

Fixes and changes:
- Kills go to the right mob again.

## 1.14.0

- Pets keeps a number of pet food in your bags. Butler can mail the extra to your bank alt. Turn it on in Settings, Pet page, Feeding.

## 1.13.1

Fixes and changes:
- The trip line and stop dots now draw on the world map.
- The Pet XP bar no longer mixes up two pets with the same name.
- The Soulstone reminder stays quiet when buffs can't be read.

## 1.13.0

- Every window has a gold gem on its title bar. Click it to switch between the one window and separate windows.

## 1.12.1

Fixes and changes:
- The Spellstone shows on the Shard Tracker bar next to Firestone, and clicking Firestone uses the one in your bags.

## 1.12.0

- Blackthornes now has one button on your addon bar.
- Settings pages sit in the same order in every Blackthornes addon.
- At a vendor, the window opens on Butler.
- Various bug fixes for Pets.

## 1.11.1

Fixes and changes:
- The window stays where you drag it.

## 1.11.0

- The Feed button and Pet XP bar can sit on the game's pet frame.
- The Pet page shows only what fits your class.
- Settings has an All Addons page for what every addon shares.
- The window can dock in more places and you can resize it by hand.
Fixes and changes:
- Tamed beasts show as tamed in the Compendium.
- Long meter names and headings no longer run into each other.

## 1.10.0

- Windows now remember where you drag them, so they come back in the same spot.
- A new button on the General page puts every window back where it started.
- The Feed button waits while your pet is still eating, and counts down.

## 1.9.0

- A new box mutes every sound from all the Blackthornes addons at once. It starts off.

## 1.8.0

- The Shard Tracker is clickable now. Use your Healthstone, Soulstone or Firestone right from it.
- New Firestone slot for warlocks.
- A cleaner look for the Shard Tracker.

## 1.7.3

Fixes and changes:

- Pet food in your reagent bag now counts.

## 1.7.2

Fixes and changes:

- Holding Shift over a tooltip no longer causes an error.

## 1.7.1

Fixes and changes:

- The words on the Pet XP bar no longer run into each other. The bar grows to fit them when it has to.

## 1.7.0

- Hunters can show a bar for their pet's XP. It shows how long to the next level and XP an hour. You can size it and move it. It is in Settings, on the Pet page, under Pet XP Bar.

## 1.6.1

Fixes and changes:

- Pets now finds your pet's food on French, Spanish, Russian and Chinese clients.

## 1.6.0

- Warlocks get a Shard Tracker, a small plaque that shows your soul shards and stones. It starts off. Turn it on in Settings, on the Pet page.

Fixes and changes:

- The shard warning waits until you've learned Drain Soul.
- The Feed button no longer picks buff food over plain food when you've told it not to.

## 1.5.0

- You can drag the small Feed button where you want it. Right-click puts it back.

## 1.4.5

Fixes and changes:

- One Window keeps its size when it docks while folded.

## 1.4.4

Fixes and changes:

- Various bug fixes for Pets.

## 1.4.3

Fixes and changes:

- Various bug fixes for Pets.

## 1.4.2

Fixes and changes:

- Various bug fixes for Pets.

## 1.4.1

Fixes and changes:

- Settings in the one window now fit all their text.

## 1.4.0

- The one window now stays next to the auction house.
- Pet food gets a soft ring for its quality.

Fixes and changes:

- Various bug fixes for Pets.

## 1.3.0

- All your Blackthornes addons share one window. A strip down the left has a button for each addon you have, and the tabs of the one you pick sit beside it. At the auction house, mailbox, vendor and trainer it sits next to the game's window, and it goes back when you close that one. Turn it off with One Window on the General page.

Fixes and changes:

- Various bug fixes for Pets.

## 1.2.0

- The search and family picker are at the top. Each beast takes one line. Click a heading to sort, or right-click a beast for a menu.
- Settings has a new General page for how the windows look.

Fixes and changes:

- Various bug fixes for Pets.

## 1.1.0

- One minimap button now covers every Blackthornes addon you have. Click it to pick one. Turn it off with Combine Addon Buttons on the General page.
- Show on Map puts a gold marker with the beast's name on the spot.

Fixes and changes:

- Several bug fixes for text that wrapped over the line under it.

## 1.0.1

- The small Feed button has the gold plaque look.

Fixes and changes:

- Various UI improvements.

## 1.0.0

- A warlock's Pet tab shows the demon's books, and dim chips with a level for demons not gotten yet.
- Soul Shards shows your count and warns when it's low. Stone Reminder says after a fight if a Healthstone or Soulstone is missing. Both are under Warlock on the Pet page and off until ticked.
- Arrow Size picks 50%, 75% or 100% for the guide arrow.
- A small gem beside the close button folds a window down to its title.

Fixes and changes:

- Word choices in Settings are now drop-downs.

## 0.21.0

- The Pet tab shows what your pet knows, what it can learn now and what comes later, and where the pet trainer is.
- Pet, Compendium and Settings are tabs in one window now.
- Every window has a size grip, and the General page has an Effects choice.

Fixes and changes:

- New food and count lines.
- Several bug fixes for the Compendium map pins and the tabs.

## 0.20.0

- The taming skills on a beast's tooltip can be Off, Shift or Always. You pick in Settings.

## 0.19.0

- Pets speaks Simplified Chinese, French, Spanish and Russian now if your game is in one of those.

## 0.18.1

Fixes and changes:

- Food names use their rarity color.
- Various fixes to Pets.

## 0.18.0

Fixes and changes:

- The pets window has a new look.
- The hours your food lasts are right now.

## 0.17.0

- The pets window shows how your pet fights: health, attack speed, damage, attack power, armor and resistances.

Fixes and changes:

- Various fixes to Pets.

## 0.16.1

Fixes and changes:

- Several bug fixes for feeding and the Compendium.

## 0.16.0

- This is the largest AddOn update so far across the whole suite of Blackthornes addons.
- The pet arrow lies back like a compass on the ground. It's a bit smaller, too.
- If the arrow would cover Farmer's XP bar, it sits just under it instead.
- Settings has an About page with the Discord invite and how to report a bug.
- Beasts spotted in dungeons still get a spot on the map you can follow.

Fixes and changes:

- What's New only shows new features now.

## 0.15.1

Fixes and changes:

- Tamed pets keep the right skill ranks.
- No more Lua error from the Pet care key in dungeons.

## 0.15.0

Fixes and changes:

- Foxes show what they eat in the Compendium.
- The Compendium uses the dark list look.

## 0.14.0

- The Compendium's family picker is a dropdown list.

Fixes and changes:

- The Compendium's scroll bar can be dragged without moving the window.
- Sort by Speed to see the fastest pets first. Click again for the slowest.

## 0.13.0

- Pets is in Deutsch on a German client.

Fixes and changes:

- Feeding, taming and the map work on German clients.

## 0.12.0

- The Pet care key casts Mend Pet in a fight.
- A key to dismiss your pet.

## 0.11.0

- The feed key is now one Pet care key: it calls, revives or feeds your pet, and warlocks get their last demon.
- Tame the beast the arrow was leading you to and the arrow goes away by itself.

## 0.10.1

- The Pet Compendium shows a new tame and its speed right away.

## 0.10.0

- The Pet Compendium now shows how fast each beast attacks, so you can find the fastest pet in a family.

## 0.9.1

- Demons don't show an empty training points line anymore.
- Dragging the beast arrow won't count as a click anymore.

## 0.9.0

- Your pet now eats food that buffs you last, so you keep it for yourself. You can also tell it to never eat that food.
- You can pick a new window look that matches the game's own windows. The gold look is still the default.
- The Feed button doesn't get in the way of other windows anymore, plus a few other fixes.

## 0.8.0

Hey everyone! A new Pets update just went up.

You can see which version you have in the corner of the pets window and on the minimap button.

Settings got a makeover. It has pages, a search box and bigger text if you want it. Pets also runs lighter now.

Restart the game fully after you update. Have fun!

## 0.7.0

Hey everyone! A small Pets update just went up.

If you use TomTom, the beast arrow now hands the beast's spot to TomTom so you only see one arrow on your screen.

Restart the game fully after you update. Happy taming!
