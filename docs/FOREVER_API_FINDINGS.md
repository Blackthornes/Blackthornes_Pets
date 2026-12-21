# What the WoW: Forever client actually does, for pets

Found with `/bpet probe` in the game, not taken from documentation.
Tradeskills and Equipment keep files like this one for professions, the
auction house, gear and talents; read them too before relying on any API.

## Hunter, level 10, Boar out (first probe, 2026-09-29)

`/bpet probe` on an orc hunter in Durotar with a level 7 Boar out.

**Present:** `UnitClass`, `UnitLevel`, `UnitExists`, `UnitName`,
`UnitCreatureFamily`, `UnitHealth`, `UnitHealthMax`, `UnitPower`,
`UnitPowerMax`, `HasPetUI`, `GetPetExperience`, `GetPetActionInfo`,
`C_StableInfo.GetStablePetInfo`, `C_StableInfo.GetNumActivePets`,
`C_StableInfo.GetNumStablePets`, `IsSpellKnown`, `C_Spell.GetSpellName`,
`C_Container.GetContainerItemInfo`, `C_Item.GetItemCount`.

**Absent:** `HasPetSpells`, `GetPetHappiness`, `GetPetLoyalty`,
`GetPetFoodTypes`, `GetPetTrainingPoints`, `GetNumStablePets`,
`GetStablePetInfo`, `GetNumStableSlots`, `GetSpellInfo`, `GetItemCount`.

What they returned:

| Call | Returned |
| --- | --- |
| `UnitClass("player")` | `Hunter, HUNTER, 3` |
| `UnitName("pet")` | `Boar` |
| `UnitCreatureFamily("pet")` | `Boar, 5` (name and family id, the retail shape) |
| `UnitLevel("pet")` | `7` (player 10) |
| `HasPetUI()` | `true, true` |
| `GetPetExperience()` | `0, 1125` (current, needed for next level) |

What that means for features:

- **The stable is the retail one.** Use `C_StableInfo`, never the classic
  `GetNumStablePets` / `GetStablePetInfo` / `GetNumStableSlots`.
- **No happiness, loyalty, diet or training-point calls under their classic
  names.** Yet the default pet frame still draws a happiness face beside the
  pet portrait. So either the mechanic lives under another name or only the
  frame is left. The probe now reads `PetFrameHappiness` and lists every
  global or `C_` function whose name looks like happiness, loyalty, diet,
  food, stable or training points; the next run answers it.
- **Pet experience works**, so a pet XP bar needs nothing new.
- **Spell and item lookups are the modern ones:** `C_Spell.*` and
  `C_Item.GetItemCount`, not `GetSpellInfo` or `GetItemCount`.

**Pet health is a secret value, even in town out of combat.** The widened
probe's second run (in Razor Hill, next to the hunter trainer) stopped at the
pet health line: `UnitHealth("pet")` came back secret. `tostring` of it
stays secret, and so does joining it with `..` (the client allows that);
only `table.concat` and comparisons raise. So a check that a value is plain
has to use `issecretvalue` where the client has it, or try `table.concat`
inside a pcall; a `..` inside a pcall proves nothing. The probe now prints "(secret)" for any value like
that. A pet frame or health warning cannot read the pet's health as a number;
it has to hand the value straight to a status bar or find another source.

**The classic mechanics are all there, under `C_PetInfo`.** The third run
(Durotar, level 7 Boar, no stable open) listed these pet-like calls:

- `C_PetInfo.GetPetHappiness`, `C_PetInfo.GetPetLoyalty`,
  `C_PetInfo.GetPetFoodTypes`, `C_PetInfo.GetPetTrainingPoints`
- `C_PlayerInfo.GetPetStableCreatureDisplayInfoID`
- `C_StableInfo`: `BuyStableSlot`, `ClosePetStables`, `GetActivePetList`,
  `GetAvailablePetSpecInfos`, `GetNextStableSlotCost`, `GetNumActivePets`,
  `GetNumStablePets`, `GetNumStableSlots`, `GetStablePetFoodTypes`,
  `GetStablePetInfo`, `GetStabledPetList`, `IsAtStableMaster`,
  `IsBonusPetSlotAvailable`, `IsPetFavorite`, `PickupStablePet`,
  `SetPetFavorite`, `SetPetSlot`

`GetNumActivePets` returned 1 and `GetNumStablePets` 0. What the four
`C_PetInfo` calls return is not recorded yet; the probe now reads them, and
summarises `GetActivePetList`, at the bottom of its output.

**What they return (fourth run, same Boar, now level 8, out of combat, not
at a stable).** They use the classic return shapes, except the food types,
which come back as a table:

| Call | Returned | Reading |
| --- | --- | --- |
| `C_PetInfo.GetPetHappiness()` | `1, 75, -10` | happiness level (1 unhappy, 2 content, 3 happy), damage percent, loyalty rate |
| `C_PetInfo.GetPetLoyalty()` | `Rebellious` | the loyalty level's name only, no number |
| `C_PetInfo.GetPetFoodTypes()` | `{ "Meat", "Fish", "Cheese", "Bread", "Fungus", "Fruit" }` | a list, not several return values |
| `C_PetInfo.GetPetTrainingPoints()` | `0, 5` | classic order is total points, points spent |
| `GetPetExperience()` | `92, 1350` | current, needed |
| `UnitPowerType("pet")` | `2, FOCUS` | the pet runs on focus, max 100 |
| `UnitHealthMax("pet")` | `231` | readable; only the current health is secret |
| `UnitPower("pet")` | secret | current focus is secret too |
| `C_StableInfo.IsAtStableMaster()` | `false` | |
| `C_StableInfo.GetActivePetList()` | a list of 1 | fields include `creatureID`, `displayID`, `experience`, `experienceNeeded`, `familyName`, `happinessLevel`, `icon`, `isExotic` (the probe shows the first eight) |

The pet frame's happiness face was shown, and the pet frame drew it red,
which matches level 1. The active list's `experience=0,
experienceNeeded=1125` was out of date against `GetPetExperience`, so read
experience from `GetPetExperience`.

The training points order still needs one check: a pet that has learned
something from a trainer should show its spent points move.

`canaccesstable` is also a global on this client, next to `issecretvalue`.

**Feeding (2026-09-30, a hunter with a scorpid).**

- A secure action button whose macro is `/cast Feed Pet` then `/use <bag>
  <slot>` feeds the pet: Feed Pet takes the food the `/use` names. The spell
  name comes from `C_Spell.GetSpellName(6991)`.
- `C_Container.GetContainerItemInfo` gave no `itemName` for the food, so
  names are read from `hyperlink` (`|h[Name]|h`), with the item cache after.
- Just after login the bags read empty, or items come back with no name,
  until the client sends them (`BAG_UPDATE_DELAYED`), so a scan then says
  nothing about how much food there is. The first `BAG_UPDATE_DELAYED` is not
  enough: the "no food" warning still showed at login after it, so the
  warning now waits ten seconds after the loading screen, an item link that
  reads `[]` counts as no name, and unnamed items are asked for
  (`C_Item.RequestLoadItemDataByID`) and read again.
- `ObjectiveTrackerFrame` exists and gives its edges, so a button can be
  placed above the quest list.

**Taming skills (not yet probed, 2026-09-30).** The beast tooltip asks two
ways whether the hunter knows a pet skill: `IsPlayerSpell` / `IsSpellKnown`
on the spell the hunter learns for it (17254 is Bite (Rank 1), 7370 Charge
(Rank 1)), and the classic craft calls `GetNumCrafts` / `GetCraftInfo` while
the Beast Training window is open (events `CRAFT_SHOW`, `CRAFT_UPDATE`). The
probe's last three lines answer which of these Forever has; record them here.

**Warlock, level 20, Voidwalker out (2026-09-30, Orgrimmar, out of combat).**
The probe was the version from before the taming lines, so it says nothing
about them.

| Call | Returned |
| --- | --- |
| `UnitClass("player")` | `Warlock, WARLOCK, 9` |
| `UnitName("pet")` | the demon's own name |
| `UnitCreatureFamily("pet")` | `Voidwalker, 16` |
| `UnitLevel("pet")` | `20` (player 20) |
| `HasPetUI()` | `true, false` (a hunter's pet gives `true, true`) |
| `GetPetExperience()` | `0, 0` |
| `UnitHealth("pet")` / `UnitHealthMax("pet")` | secret / `1293` |
| `UnitPowerType` / `UnitPower` / `UnitPowerMax` | `0, MANA` / secret / `377` |
| `PetFrameHappiness` | present, hidden |
| `C_StableInfo.GetNumActivePets` / `GetNumStablePets` | `0` / `0` |
| `C_StableInfo.GetActivePetList()` | an empty table |
| `C_PetInfo.GetPetHappiness()` / `GetPetLoyalty()` | nothing |
| `C_PetInfo.GetPetFoodTypes()` | an empty table |
| `C_PetInfo.GetPetTrainingPoints()` | `0, 0` |

So a demon has no happiness, loyalty, diet, experience or stable entry, and
its current health and mana are secret, like a hunter pet's. Its family comes
from `UnitCreatureFamily`, and the second value of `HasPetUI` tells a hunter's
pet (`true`) from a demon (`false`).

Still to probe: a hunter at the stable master with the stable open, and the
taming lines above (on a hunter).

## German and other language clients (2026-10-11)

The client hands out its own language's words: `GetPetFoodTypes` diets,
item names, spell names (Beast Training's list, the pet bar) and
`UnitCreatureFamily`'s name. So nothing is matched by English text where
an ID will do:

- Food is matched by item ID (`Data/PetFood.lua`), the English name only
  for a food with none.
- Diet words go through `PetFood.DIET_WORDS`. The German ones (Fleisch,
  Fisch, Brot, Käse, Obst, Pilz/Pilze) are classic's, **unverified** on
  Forever; `/bpet food` on a German client prints the words it gets.
- Buff food is still told from its "Use:" text; German words ("satt",
  "Erhöht Eure", "für die nächsten") sit beside the English, unverified.
  No language-neutral flag for it was found.
- Skill names read from the client are turned into the data's English
  names through the skills' spell IDs (`Taming:EnglishName`).
- A tame keeps `familyID` (`UnitCreatureFamily`'s second value, 5 for
  Boar in the first probe, the same numbers as Classic's families) beside
  the client's family name, and the compendium goes by the ID.
- Zones: the client names maps in its language, the data in English.
  `Logic/Waypoints.lua` (Equipment's copy, changed with it) keeps
  Classic's map IDs for the data's zones (`Waypoints.ZONE_MAPS`), asked
  only off an English client (`GetLocale`) and after the name: `MapFor`
  falls back on the ID, and `Waypoints:DataZone` turns the client's zone
  name into the data's for the beast arrow (`BeastArrow:Here`) and a
  tame's home (`TameRecord:Where`).

## The one window's docking

`UI/SharedWindow.lua` (2026-10-30) docks the one window beside the game's
own windows by screen position only; it never moves, hides or writes a
Blizzard frame. What it expects of Forever's retail engine, from the
retail client: `AUCTION_HOUSE_SHOW`/`AUCTION_HOUSE_CLOSED`
with `AuctionHouseFrame`, `MAIL_SHOW`/`MAIL_CLOSED` with `MailFrame`,
`MERCHANT_SHOW`/`MERCHANT_CLOSED` with `MerchantFrame`, and
`TRAINER_SHOW`/`TRAINER_CLOSED` with `ClassTrainerFrame`. The retail
client can close these through `PLAYER_INTERACTION_MANAGER_FRAME_HIDE`
(its argument an `Enum.PlayerInteractionType`: MailInfo 17, Merchant 5,
Trainer 7, Auctioneer 21) without the old close event, so that event
undocks too. Every event is registered inside a pcall.

## Feed Pet Effect (2026-11-12)

The feed hold reads the pet's buffs for Feed Pet Effect, Classic's spell
1539 (about 20 seconds after a feed), by spell ID or the client's name for
it (`C_Spell.GetSpellName(1539)`), through `C_UnitAuras.GetAuraDataByIndex
("pet", i, "HELPFUL")`, else `UnitBuff`, all in a pcall. Not yet checked on
Forever: feed the pet and run `/bpet probe` within 20 seconds; the "feed
effect name", "feed effect on pet" and "aura calls" lines say what the
client gives. A buff that can't be read never holds feeding.

## Skill and family icons (2026-11-24)

The skills card and the Compendium's tags read a skill's icon with
`C_Spell.GetSpellTexture(spell)`, else `GetSpellTexture(spell)`, in a pcall
(`PetSkills.SpellIcon`). With neither, or no answer, the line draws with no
icon. The Compendium names the game's family icons by path
(`Interface\Icons\Ability_Hunter_Pet_Wolf` and the like) and asks
`GetFileIDFromPath` whether the client has each; one it lacks, or a family
with no icon here (Fox), wears Beast Taming's. Not yet checked on Forever:
`/bpet probe` prints "skill icon" and "family icons".

## The stable, open (`/bpet stable`, 2026-11-26)

A hunter at a stable master with the stable open, a level 26 Cat
out and a level 12 Scorpid in the stable:

- `C_StableInfo.IsAtStableMaster()` is `true`.
- `GetNumActivePets()` 1, `GetNumStablePets()` 1, `GetNumStableSlots()` 1,
  `GetNextStableSlotCost()` 50000 (5 gold).
- `GetActivePetList()` and `GetStabledPetList()` each give a list of tables
  with `name`, `familyName` (no family number), `level`, `experience`,
  `experienceNeeded`, `happinessLevel`, `loyaltyLevel`, `loyaltyName`,
  `icon`, `displayID`, `creatureID`, `petNumber`, `slotID` (1 for the pet
  out, 2 for the first stabled), `type`, `isExotic`, `isFavorite`,
  `specID`, `specialization` and `petAbilities`.
- `loyaltyLevel` counts from 1: the Cat read `loyaltyLevel=5` with
  `loyaltyName=Faithful`, the Scorpid 3 with `Submissive`. The loyalty
  gems learn each level's name from this pair (`MyPets:LearnLoyalty`).
- `petAbilities` lists far more spells than a pet of that level knows (every
  rank of Bite for a level 26 Cat), so it is not what the pet knows. My Pets
  takes a pet's skills only from the spell book while it is out.
- `GetStablePetInfo(slot)` answers for slots 1 and 2 with the same tables;
  slot 0 gives nothing.
- `GetStablePetFoodTypes(1)` gives `{ "Meat", "Fish" }`.
- No attack speed in the stable lists; My Pets keeps it from the pet out.

Not yet known: whether the two lists answer away from the stable. My Pets
asks anyway and only marks a pet gone while `IsAtStableMaster()` is true.

## The stack split pop-up's layer (2026-11-28)

- Not read from the client yet. Blizzard's own UI files for retail and
  Classic both build `StackSplitFrame` at strata `HIGH`, toplevel, and
  leave `MerchantFrame` at the default, `MEDIUM`. Forever runs a retail
  engine, so it most likely matches.
- So the one window, `HIGH` and toplevel too, covered the pop-up whenever
  it was raised last. Docked at the vendor it now takes the vendor
  window's layer (read in a pcall; `MEDIUM` when that fails or is not under
  `HIGH`). See "Vendor pop-ups on top" in Docs/claude-notes.md.
- To check in game at a vendor: `/dump StackSplitFrame:GetFrameStrata()`
  and `/dump MerchantFrame:GetFrameStrata()`.

## Snapping glass lines to whole pixels (2026-12-19, not yet probed)

The glass look's one-pixel lines (UI/GlassLook.lua, the edges of a sunk
list and a raised band, FILE_VERSION 18) call `Texture:SetSnapToPixelGrid(true)`
and `Texture:SetTexelSnappingBias(0)`, as retail does for thin lines, so a
line stays one sharp pixel at any UI scale. Not yet seen on Forever. Both
calls run inside a pcall: a client without them draws the same line,
perhaps a little soft at some scales, and nothing breaks.
