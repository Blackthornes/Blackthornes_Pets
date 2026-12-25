# Change checklist

Things we got wrong before, each with what sets it off. Before a PR, run
`python tools/checklist_for_change.py` and it prints only the items this
change touches (usually a handful). Make sure of each one, or say in the PR
why it does not apply.

When something slips through anyway (a fix that passed the tests but not the
game, a reviewer's catch), add an item here in the same PR as the fix, if the
miss can be spotted from a diff. Take an item out when the code it guards is
gone. Keep each item short: the full story lives in Docs/claude-notes.md.

Fields: `Files` is matched against each changed path, `Lines` against each
added or removed line (both are regular expressions; either one matching is
enough). `Check` is what to make sure of. `Why` is the miss behind it.

## A file shared by all five addons
Files: ^(UI/(SharedWindow|WhatsNew|SharedMinimap|About|HouseKit|TooltipShift|FoldWindow|BlizzardLook|SharedChoices|TravelMap|GlassLook|OneSettings|TravelCard|TooltipBlock)|Logic/(Travel|ClassTraining|Polestar)|Core/SisterNote)\.lua$
Check: Make the same change in each sister addon that has this file, and bump
  FILE_VERSION when the file has one. The number lives in the file only.
Why: Fixes landed in one addon only, and the newest copy loaded first won.

## Dragging or placing a window
Lines: StartMoving|StopMovingOrSizing|ClearAllPoints|KeepSpot|SetUserPlaced|OnDragStart|OnDragStop
Check: Nothing places the window while it is dragged, a spot is saved only
  on the drop, and it stays on screen. The fake game cannot show a drag, so
  the PR says "Not checked: dragging in game".
Why: The one window snapped back under the cursor mid-drag (2026-11-16),
  with every test green.

## The one window's size or place
Files: ^tools/test_windowonscreen\.lua$
Lines: SharedWindow\.(Fit|Room|Reach|KeepOnScreen|Settle)|one:SetHeight|one:SetWidth|OnSizeChanged
Check: All of the one window stays on screen: its height is capped to
  `SharedWindow.Room` and `KeepOnScreen` moves it up when its bottom would
  leave the screen. Keep the `OnSizeChanged` hook and the move in `Fit`;
  `tools/test_windowonscreen.lua` must pass.
Why: The window hung off the bottom four times (last 2026-12-01). Each
  fix capped only the height, so a low saved top, or an addon that grew it
  without asking, ran it off the screen again.

## A saved key
Lines: muteSounds|muteSoundsAt|windowSpots|oneWindowDockSpots|formerCharacters|retiredInto|SavedVariables
Check: Never rename or drop a saved key. Old saves must still load: read the
  old shape, write the new one, delete nothing.
Why: Renamed keys lost players' data; old records are kept on purpose.

## Who is playing
Lines: UnitName\(\s*"player"|GetUnitName|GetRealmName|UnitGUID
Check: A character is its GUID, never a name. A GUID that will not read
  means write nothing and offer nothing for an alt. Use the one test for
  "same character" in this addon, and refuse an errand aimed at the one
  playing.
Why: Errands were sent to the character playing, and a reload wiped alts'
  saved gear (2026-10-11).

## A sound
Lines: PlaySound
Check: Every PlaySound and PlaySoundFile asks ns.Muted() first, fallbacks too.
Why: Mute All Sounds must quiet every sound in all five addons.

## Reading the client
Lines: \bC_[A-Za-z]+\.[A-Za-z]+\(|\bGet[A-Z][A-Za-z]+Info\(
Check: Client values are read inside a pcall. Inside an instance some come
  back as secret values that raise when touched. Never assume an API exists
  on Forever: note what the probe shows in docs/FOREVER_API_FINDINGS.md.
Why: Forever is a retail engine with classic rules; several calls are
  missing or locked in dungeons.

## Events, timers and redraws
Lines: RegisterEvent|OnUpdate|C_Timer\.(After|NewTicker|NewTimer)
Check: Register through ns.RegisterEvent. Coalesce bag, loot, cast and skill
  bursts. Nothing on a timer rebuilds a whole list when one thing moved, and
  hidden windows skip the work.
Why: Hitches while crafting and a once-a-second minimap redraw (2026-10-09).

## Walking a table that may change
Lines: \bpairs\(
Check: If anything inside the loop can add to or clear the table being
  walked, walk a copy instead.
Why: "invalid key to next" when a worker started another worker (2026-11).

## Player words
Lines: L\[\s*"|L\.Format\(
Check: Plain, warm, sixth grade, no em-dashes, hype or questions
  (`python tools/check_house_rules.py`). New words need the owner's yes. deDE and
  the other locales change with the English.
Why: The writing rule holds for every word a player reads.

## A call between the addons
Lines: _G\.Blackthornes|BlackthornesTS_API
Check: Calls between addons stay stable and run inside a pcall. A change to
  one is made in both repos together, after reading its section in
  Docs/claude-notes.md.
Why: A sister addon reading an old name breaks silently.

## The TOC, or a file added, removed or renamed
Files: \.toc$
Check: The reply says the game needs a full restart, not /reload. A new
  file is listed in the TOC in the right load order.
Why: A /reload does not pick up new files.

## A release version
Lines: RELEASED_VERSION|^## \d+\.\d+\.\d+
Check: ns.RELEASED_VERSION in Core/Init.lua matches the newest version in
  CHANGELOG.md (`python tools/check_release.py`).
Why: A checkout must show the real version number.

## Generated data
Files: ^Data/
Check: Data files are written by their tools/ script, never by hand.
Why: Hand edits were lost at the next fold-in.

## Defaults and settings
Lines: [Dd]efaults?\s*=|DEFAULTS
Check: Big new features start off. Never change a setting the player
  already chose.
Why: Standing rule from the owner.

## Pet calls (Pets)
Lines: \bGetPet[A-Za-z]*\(|\bUnit[A-Za-z]*\(\s*"pet"|PetHasActionBar|HasPetUI
Check: Forever's pets are not retail's or classic's. Check the call with
  /bpet probe and write it down in docs/FOREVER_API_FINDINGS.md.
Why: Pet APIs we assumed were missing on Forever.

## The feed hold (Pets)
Lines: Feed|eating
Check: The Feed buttons stay held while the pet is still eating. Try feeding
  in game: the fake game cannot show the eating buff's timing.
Why: Still eating (2026-11) needed a game check after tests passed.

## Two values from one call
Lines: local \w+, \w+ = [^,]+ and [\w.:]+\(
Check: `local x, y = thing and Call()` keeps only the first value, so `y` is
  always nil. Declare the locals, then `if thing then x, y = Call() end`.
Why: The trip line never drew on the world map: y was nil and the draw
  raised inside its pcall, in all five addons (2026-11-20).

## An arrow's timer, or which arrow shows the place
Lines: PutAwayOnArrival|ARRIVED_HOLD|ARRIVED_GAP|arrivedAt|arrowBy|useTomTom
Check: Act it out three ways: our pill showing, TomTom holding the place,
  and Polestar holding it. While another arrow holds the place the pill is
  hidden and only the driver draws, a little over a second apart. Whatever
  reads `arrowBy` must agree with `PolestarLink.ArrowBy`.
Why: The arrow never put itself away on arrival with TomTom or Polestar,
  and the Arrow pick read TomTom while our pill showed (2026-12-06), with
  every test green.

## Hiding pieces to show again later
Lines: bareRim|Bare\(
Check: Run the hide step twice in a row, then the show step: every piece
  comes back. A second hide must keep the first list, not a new empty one
  of pieces it finds hidden already.
Why: A tab shown again inside the one window kept no rim pieces, so Pets'
  own window came back without its rim (2026-12-10), with every test green.

## Something in a window's top right corner
Lines: "TOPRIGHT"|SetRoom\(
Check: In the glass look the gems sit inside the window's top right
  corner, not on its rim. A button or tab there starts
  `Glass.GemRoom(frame)` in from the right edge (in line with the gems at
  `Glass.GEM_Y` for a button), and goes back where it was when the gems
  are put away inside the one window.
Why: The glass gems sat over Butler's Bags button and Equipment's Settings
  tab (2026-12-10).

## A see-through color out over the world
Lines: "header"|hanging
Check: In the glass look `header`, rows and hovers are faint tints made to
  lie on a window. A piece that hangs outside the window (a hanging tab)
  needs a solid key such as `window` under any tint.
Why: The picked hanging tab was painted `header`, and the world showed
  through Butler's Your Bags tab (2026-12-10).

## A wrapper over a game call
Lines: \.SetClampRectInsets = |\.Set[A-Z][A-Za-z]+ = function
Check: Code that wraps a frame's Set call so it changes what the game gets
  also wraps the matching Get, so the Get answers what the Set was given.
  Read, changed and set back, the value must stay the same.
Why: The glass look added the bar's room to every clamp inset set, but
  the game's GetClampRectInsets answered with the bar in it. Butler reads
  the insets and sets them back, so each visit to Butler moved the one
  window's highest spot one bar further down (2026-12-10).

## A secure button
Lines: Secure[A-Za-z]*Template
Check: A secure button is made, sized, placed, shown and hidden only out of
  a fight. A window that can first open in a fight makes it when the fight
  ends. `env.GuardSecure()` in the fake game refuses such a call in a fight
  and lists it in `env.blocked`; act the first open in a fight out with it.
Why: The Pets window first opened in a fight built its two Feed buttons
  there. The game refuses each call, so they had no size until a reload
  (2026-12-12).

## A dead pet
Lines: happiness|[Hh]ungry|FeedMacro
Check: A dead pet (`status.dead`) can't eat: nothing tells the player to
  feed it and no Feed button shows for it.
Why: The Feed button and the chat note skipped a dead pet, but the Next
  Step line and the Pet Strip still offered Feed (2026-12-12).

## A skill's name
Files: ^Data/(BeastSkills|PetTraining)\.lua$
Lines: skill\.name|EnglishName
Check: A skill has one name everywhere. The client's training list names
  it; Classic's taming list follows (`Taming.OLD_NAMES` keeps a saved old
  name readable). `tools/test_oneskillname.lua` fails when a spell has two.
Why: "Screech" in one list was "Demoralizing Screech" in the other, so the
  skill showed twice on a beast and Skills to Find never found a beast for
  it (2026-12-12).

## A skill's name on screen
Lines: skill\.name|entry\.name|self\.beast|SkillName|ShownName
Check: Every skill name a player reads goes through `UI.SkillName` (or
  `Taming:ShownName`); the English name stays only as a key. A new screen
  with skill names is drawn in `tools/test_skillnamesweep.lua`, which fails
  on any English name.
Why: Each fix checked only its own screen, so the next one was missed: the
  "Skills to Find:" line, the list rows' hovers and /bpet tamed were still
  English after two passes (2026-12-14).

## A zone's name on screen
Lines: \.zone\b
Check: A zone a player reads goes through `Waypoints.ShowZone`; the English
  name stays only as a key.
Why: The Compendium, the arrow and Next Step showed English zone names to
  players of the other five languages (2026-12-22).

## A setting on the All Addons pages
Lines: OneSettings\.WriteAll\(|SETTING_KEYS|Shared\.CHOICES
Check: A choice Pets keeps in its own save is in `SettingsUI.SETTING_KEYS`,
  so Set Default puts it back, or in the kept list of
  `tools/test_restoredefaults.lua` when it is shared by all five on purpose.
  A row that shows only with another addon installed is clicked there too.
Why: The "Arrow:" pick shows only with TomTom or Polestar, so the test never
  clicked it and Set Default left it while it put useTomTom back
  (2026-12-14).

## The pet with you, out or put away
Lines: \.active\b
Check: `pet.active` means the pet with the hunter, out or put away. Read it
  live only while a pet is out (`UnitExists("pet")`); else use what was
  saved.
Why: Show Them on a put-away pet opened an empty Skills to Find while its
  card counted skills from the save (2026-12-14).

## Something of Blackthornes UI's read as a frame shows
Lines: rawget\(_G, Glass\.BAR\)|BlackthornesUIBar
Check: Blackthornes UI loads after the five, so its bar is not built when
  a panel open at login is. What is read from the bar is read again once
  the world comes in, and when the bar shows, hides, changes size or is
  moved (Unlock Bar: a drag ends in SetPoint and fires no OnSizeChanged).
  Only a bar along the screen's top keeps windows below it.
Why: Panels open at login were built before the bar, so nothing held them
  below it until they were closed and opened again (2026-12-12).

## A Settings row greyed out
Lines: Grey\(|SetAlpha\(off
Check: A greyed row does nothing when clicked: on the row itself (a click
  anywhere on a row flips its switch), on its control, and on each button
  of a stepper. Pass the control to `Grey`, never nil.
Why: With Pet XP Bar off, its greyed rows still flipped and stepped
  (2026-12-21).

## A number guessed once and used for hours
Files: ^(Logic/Travel\.lua|Data/Travel\.lua|tools/make_travel\.py)$
Check: A guessed length (a ship's loop, a respawn) is never run forward for
  hours, since a small miss grows each time round. Take it from the client's
  tables, or stop using it after a while. A spot that stands for a thing (a
  sign for its ship) is checked against where the thing itself is.
Why: A zeppelin's loop was guessed at 270 seconds for 356, so its wait was
  wrong within the hour and sent a player the long way round (2026-12-23).

## A piece with an On Pet Frame place
Lines: OnPetFrame
Check: While it sits on the pet frame, a drag and a right-click leave the
  saved Free spot alone, and its hover offers neither. Do the same in the
  Feed button, the Pet Strip and the Pet XP bar.
Why: The fix of 2026-12-01 reached the XP bar's drag only. The strip and the
  Feed button still saved the pet frame's place over the Free spot
  (2026-12-25).

## A place saved in two keys
Lines: SavePosition|windowLeft|windowTop
Check: Whatever a drag saves, Set Default (`SettingsUI:ResetPositions`)
  clears, every key of it, and an open window moves at once.
Why: Set Default cleared the shared place, and each window opened at its own
  older one (2026-12-25).

## A list's columns, or a sheet beside it
Lines: BuildRow|LayColumns|FillSheet
Check: Grow the window with the Beast Sheet open, and draw the list again
  after a level-up: new rows keep the narrow columns and the sheet's words
  change with the list.
Why: New rows laid Family and Where over Level and Teaches, and the sheet
  kept an old level (2026-12-25).
