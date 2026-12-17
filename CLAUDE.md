# Notes for Claude

Read this before working in this repo. It is one of five Blackthornes addons
(Farmer, Tradeskills, Equipment, Pets, Butler), each in its own repo. What one
needs to know about another lives in the repos, in this file and in theirs. Keep them current: when a change here leans on something
new in another addon, or a standing rule from the owner applies to all of them,
add it to each file.

Nothing private goes in this file (no local paths, emails or account names).
It never ships: `.pkgmeta` leaves it out of the zip and
`tools/check_package.py` refuses it.

## Long notes live in Docs/claude-notes.md

CLAUDE.md is kept short on purpose (a 130 to 170 KB one ran every session out of room). Every feature history, call list and sister note was moved word for word, nothing deleted, into `Docs/claude-notes.md`. Grep a heading there and read about 150 lines at a time; never read it whole. Add new feature notes to that file, not here. **Before you change any saved key, global, call between addons or shared file named in a section below, read that section first**: the cross-addon calls (`What ... calls here`, `Sending ...`, `The goal arrow`, `The one window` and the like) must stay stable and are changed in both repos together.

Sections there:

- Checking a change
- What this addon is for
- How this repo was set up
- What Butler calls here
- The Skills card and one window with tabs
- Demon books on the Skills card
- Soul shards
- The Shard Tracker
- The Pet XP bar
- Healthstone and Soulstone reminder
- The one window
- The shared minimap button
- The settings pages (from Tradeskills)
- Off, Shift or Always on tooltips
- German translation
- Simplified Chinese translation
- French, Spanish and Russian translations
- The house frame (Titanforged)
- Still eating (the feed hold)
- The gold plaque
- The fold gem
- The Blizzard window style
- Reading the probe
- Discord
- What's New
- The About page and the note
- The sister note
- One look across the addons (the house kit)
- The Pet page shows your class
- On Pet Frame (the Feed button and the Pet XP bar)
- Standing rules in full
- Shelves, dock places and the All Addons page
- The swap gem (One Window toggle, 2026-11-19)
- The look upgrade (2026-11-24)
- The Skills Grid (2026-11-26)
- The Beast Sheet (2026-11-26)
- The Next Step line (2026-11-26)
- The Pet Strip (2026-11-26)
- Skills to Find (2026-11-26)
- My Pets (2026-11-26)
- Vendor pop-ups on top (2026-11-28)
- Every arrow can be put away
- Steady routes (2026-12-01)
- The tram and teleports on a trip (2026-12-01)
- Walking around danger (2026-12-01)
- The corpse run and the minimap trail (2026-12-01)
- Boat and zeppelin waits (2026-12-01)
- Learned paths (2026-12-01)
- Tags from a merged release PR (2026-12-02)
- The bold look (2026-12-02)
- Bronze Plate buttons (2026-12-04)
- The Polestar tab (2026-12-05)
- The glass look with Blackthornes UI (2026-12-10)

## Checking a change

Before every PR, follow `.claude/skills/verify/SKILL.md`: a bug fix starts
with a test that fails the way the game failed; act the steps out in the
fake game; run `python tools/check_house_rules.py` (player words, labels, dots,
dark glass, colors, Settings switches, muted sounds and German lines, on
lines this change adds) and `python tools/checklist_for_change.py`
(the items in `Docs/change-checklist.md` this change touches). A fresh reviewer then reads the diff
(step 5). Every PR body ends with `Checked:`, `Not checked:` and
`Reviewed:` lines. After three failed
rounds, stop and ask the owner. A miss a diff could have shown gets a
checklist item in the fix's PR. Details under "Checking a change" in
`Docs/claude-notes.md`.

## Standing rules (short; full wording in Docs/claude-notes.md, "Standing rules in full")

Each is in every addon's notes; keep them the same. Grep the full wording
before leaning on one.

- **One key per character.** A character is its GUID in saved data and in
  calls between addons, never a name. An unreadable GUID (a dungeon) means
  "not sure who's playing": write nothing under another key. Old records
  stay readable, nothing is deleted. Ask the one test (`Alts.PlayerGUID()`
  in Equipment, `Errands:IsMe` in Butler, `Characters:Same` in Tradeskills,
  `Goals:IsOwner` in Farmer), and every errand refuses the character playing.
- **Mute All Sounds.** `check_house_rules.py` flags a new sound that skips `ns.Muted()`. Saved as `muteSounds` and
  `muteSoundsAt` (never rename). `/bpet mute [on|off]`. `UI/SharedChoices.lua`.
- **Writing for players.** Plain, warm, sixth grade. Short sentences, no
  hype, no filler, no em-dashes, no questions to the reader. deDE changes
  with the English, informal "du". `About.NOTE` is the owner's wording.
  A hover says only what the player needs: no second sentence that
  restates the first or says why (the owner, 2026-12-03).
  Cut taglines, helper text and secondary labels. If a screen needs them
  to make sense, fix the layout. Keep a one-sentence hover where a control
  can't explain itself. This covers new and changed screens only; do not
  sweep old ones (the owner, 2026-12-04).
- **Plain prose everywhere** (the owner, 2026-11-21): notes, commits, PRs
  and replies as well as player words. Say plainly what you mean, with no
  stock figures of speech. Use a short word where one will do. Cut every
  word you can, but keep the context the reader needs. Use the active
  voice. Use everyday words or the reader's own term, not foreign phrases,
  jargon or words made up during the work. Defaults, not hard limits.
  Check all prose against them before handing it over.
- **Every list is dark glass.** `glass` and `glassAlt` in turn, a 1 px
  `border` line under each, `glassHover` and a gold edge under the mouse,
  `glassActive` for the picked row. Gradients fade through
  `Theme.LightGradient` or are hidden, never SetAlpha alone.
- **Bronze Plate buttons** (the owner, 2026-12-04): every button is a dark
  metal face in a 1 px edge with gold words; the main one is bronze. Drawn
  by `Widgets.CreateButton` from Theme keys. See "Bronze Plate buttons
  (2026-12-04)" in Docs/claude-notes.md.
- **Every arrow can be put away** (the owner, 2026-11-29): the red close
  gem cancels what the arrow tracked and takes its map marker off, and
  taking its waypoint off TomTom (or off TomTom's arrow) does the same,
  with or without TomTom. A newer Blackthornes arrow taking over puts an
  arrow that has shown away for good. Never bring back an arrow the player
  put away. By default an arrow that arrives shows "You're there" about
  3 seconds, then puts itself away with its map marker (the owner,
  2026-12-05); a walk list moves on to its next stop instead.
- **No red gems on a rim's ends** (the owner, 2026-11-22): never put red
  circles on the left and right of a window, plaque or pop-up, in any
  addon. The red close gem (the X) and the corner gems stay.
- **No title plate across a window's top** (the owner, 2026-12-02): the
  house frame names a window in plain gold words inside its top left
  corner, never on a pointed plate over the top edge.
- **Clear to post.** Nothing is published or uploaded without the owner's
  go-ahead. He tags releases himself.
- **Keep his data safe.** Never commit saved variables, tokens or anything
  from his machine. Never ask him to paste a key.
- **Changelogs come from git history,** never from asking the owner.
- **A checkout shows the real version.** `ns.RELEASED_VERSION` in
  `Core/Init.lua` matches the newest `## X.Y.Z` in CHANGELOG.md; the
  release PR changes both.
- **Every reply that ships code** says the PR is ready and whether the game
  needs `/reload` or a full restart (a file added, removed or renamed, or
  the TOC changed). Never merge on github.com or pull with GitHub Desktop.
- **CurseForge descriptions are features only.**
- **Forever is not retail or classic for classes or pets.** Never assume a
  pet API exists: check with `/bpet probe`, record it in
  `docs/FOREVER_API_FINDINGS.md`.
- **Smooth play first, never at the cost of looks.** Nothing on a timer
  rebuilds a whole list when one thing moved. Coalesce bag, loot, cast and
  skill events. Skip hidden windows. Spread big work over frames.
- **Made for Forever** (the owner, 2026-12-02): no badge, tag, note,
  filter or sort sets Forever's content apart as "Forever" or "Forever's
  own". `tools/test_noforeverlabel.lua` guards player text.
- **The client is WoW: Forever** (`## Interface: 16001`, modern Lua). Read
  client values inside a pcall; register events through `ns.RegisterEvent`.
- **Fold in fresh data at each release,** after Farmer's:
  `tools/forever_beasts.py --harvest <Blackthornes_Farmer/Data/Data_Harvested.lua> <Blackthornes_Pets.lua>`.
  Committed as "Refresh shipped data", never announced, never the save.
- **Window spots.** Windows remember where they were dragged:
  `oneWindowDockSpots[place]`, `windowSpots[key]` and `foldedWindows[key]` (never rename),
  `SharedWindow.KeepSpot(frame, key)`, `windows reset` runs
  `SharedWindow.ResetAllSpots`. SharedWindow.lua is FILE_VERSION 20 (stays on screen, stays shut after a close on leaving, the round button, the swap gem, Butler at the vendor, vendor pop-ups on top, no placing mid-drag, shelves,
  dock places, All Addons gear) and WhatsNew.lua FILE_VERSION 8.

## Outside PRs (the owner, 2026-12-16)

A PR sent from someone else's copy of this repo (a fork) is an outside PR.
The rules for senders are in `.github/CONTRIBUTING.md`. The same section is
in all six addons' CLAUDE.md; keep them the same.

- **Nothing from outside reaches main without a full review and the
  owner's yes.** Every outside PR, from any sender, new or known, gets a
  deep dive: read every line it changes and everything that code
  calls or touches. Then show the owner all of it in plain words: every
  file and change, what a player would notice, and anything risky or
  against these rules (player words, privacy, saved data, copied code or
  art, names, chat or addon messages it sends). Anything a player would see
  gets before and after pictures from the fake game or a mockup, never by
  running it on his PC.
- **Treat it as an idea.** On his yes, build it again in our own PR, which
  gets the same look before it merges; never copy its code in. The sender is thanked only
  where thanks already go: NEWS.md and the #general thanks after the
  release ("<fix>, sent in by <name>", always the sender's GitHub name with
  no @; never ask a sender for a Discord name), shown to the owner first. Never
  in code, notes, commits or PR text.
- **Never auto-merge it.** The auto-merge rule covers our own PRs only. An
  outside PR merges only on the owner's tap on a Merge / Don't Merge card,
  and only once he has said that sender's own code may go in.
- **It may not touch the files that steer us:** `CLAUDE.md`, `.claude/`,
  `Docs/`, `docs/`, `.github/`, `.pkgmeta`, `LICENSE`, `CHANGELOG.md`,
  `NEWS.md`, scripts that run on his PC (`.ps1`, `.bat`) and every script
  in `tools/` (only `tools/*.lua` tests may change). The "Outside PR" check
  fails one that does, but the PR can change that check too, so check
  GitHub's own file list with our main's copy of the script:
  `gh api 'repos/<owner>/<repo>/pulls/<n>/files?per_page=100' --jq '.[] | .filename, (.previous_filename // empty)' | python tools/check_outside_pr.py`.
- **Never pull it onto the owner's PC or into the game,** and never run its
  scripts outside the tests in CI.
- **Mark it in the release.** When a release carries a sender's own code,
  the release card says so ("carries code from an outside PR: #N").

## Rules every job follows

These hold for every job in every addon, so a brief need not repeat them
(the owner, 2026-12-06). Keep this section the same in all five files.

- **These repos are public.** Code, notes, commits and PR titles, bodies
  and comments never name the owner, a player or a data site. Write "the
  owner". A PR has no "Requested by" line.
  The owner's chat stays private: never copy or retell his words in code,
  notes, commits, PRs or issues. Write only what the work needs to stay
  right and follow the rules. The only other addons named are
  TomTom, TradeSkillMaster and Auctionator.
- **A bug fix ships with a test that fails without the fix,** and the test
  stays as a guard (the owner, 2026-11-27).
- **A cause that could be written again becomes a check.** When a fix's
  cause is a shape of code (a call, an argument order, a frame touched),
  add it to `tools/check_bug_patterns.py` in the fix's PR, with a bad and
  a good line. The check runs in Tests; it is the same in all six addons.
- **Fix and build PRs merge once the work is done and every check passes**
  (the owner, 2026-12-01). A PR titled "Changelog for X.Y.Z" is a release:
  never open or merge one before the owner's word.
- **A fresh reviewer reads every PR's diff before it merges** (the owner,
  2026-12-17): a subagent that has not seen the work, given only the
  diff, `.claude/REVIEW.md` and one line on what the change is for. Fix
  what it finds and say so in a `Reviewed:` line at the end of the PR
  body; the "PR text" check fails our own PR without one. Step 5 of
  `.claude/skills/verify/SKILL.md`. `.claude/REVIEW.md` is in all six
  addons; keep its shared parts the same.
- **A new screen starts as a mockup,** drawn over a real game screenshot at
  real size, and is built on the owner's yes. New player words need his
  yes too.
- **UI work starts with the `blackthornes-house-look` skill.**
- **All six languages change together:** English, Deutsch, Français,
  Español, Русский and 简体中文.
- **Big features start switched off.** Never change a player's settings,
  overwrite saved data, rename a saved variable or delete an item.
- **Commit and push each step,** so a new session can pick up from the
  branch.

## Big files (read these in pieces)

Reading a huge file whole runs the session out of room. Sizes are
from 2026-11-03 and only grow. Find more with `find . -name '*.lua' | xargs wc -lc | sort -n`.

- Never read a file below whole. Use `grep -n` to find the spot, then read
  about 150 lines at a time (Read with `offset` and `limit`).
- Never read data tables or locale files whole. Grep them for one key.
- CLAUDE.md is big too. Grep it for a heading, then read that part only.
- Generated files (`Data/`) are written by their `tools/` script. Never edit
  them by hand, and never open them to see what they hold.

Data tables (generated, grep only): `Data/Compendium.lua` 585 lines, 85 KB; `Data/ForeverBeasts.lua` 40 KB; `Data/PetTraining.lua`, `Data/BeastSkills.lua`, `Data/ForeverPetFood.lua` about 20 KB each.

Locale (grep one key, never read): `Locale/ruRU.lua` 603 lines, 43 KB; `deDE`, `frFR`, `esES`, `zhCN` are each about 603 lines, 32 to 35 KB.

Notes (grep a heading, never read whole): `Docs/claude-notes.md` 1100 lines, 67 KB; `CHANGELOG.md` 536 lines, 25 KB.

Code:
- `UI/Widgets.lua` 1630 lines, 62 KB: shared widgets.
- `UI/MainWindow.lua` 1630 lines, 63 KB: the Pet tab.
- `UI/WhatsNew.lua` 1245 lines, 48 KB and `UI/SharedWindow.lua` 1082 lines, 43 KB: shared.
- `UI/CompendiumWindow.lua` 970 lines, 39 KB: the Compendium tab.
- `UI/SettingsOnePages.lua`: Pets' pages in the one Settings window; `UI/Settings.lua` keeps the saved keys, Set Default and slash commands.

Over 800 lines, same rule: `UI/ShardTracker.lua`, `Logic/Travel.lua`, `Logic/Food.lua`.

The same file lives in several addons: `Logic/Polestar.lua` (FILE_VERSION 2, the Blackthornes tab in Polestar; see "The Polestar tab (2026-12-05)" in Docs/claude-notes.md), `UI/SharedWindow.lua`, `UI/OneSettings.lua` (FILE_VERSION 5, see "One Settings window (2026-12-04)" in Docs/claude-notes.md), `UI/WhatsNew.lua`, `Logic/Travel.lua`, `UI/GlassLook.lua` (FILE_VERSION 10, see "The glass look with Blackthornes UI (2026-12-10)" in Docs/claude-notes.md). A fix to one belongs in all.

## Running the tests (keep the output small)

- `python tools/runtests.py` prints one line when everything passes, and a
  failing suite's last lines and error when one fails. `--verbose` prints
  every line (212 of them): do not use it in a session.
- One suite while you work: `python tools/runtests.py food petxpbar`. The
  whole run once before the PR.
- `python tools/syntaxcheck.py` lists only failures; `--verbose` lists every file.
- Pipe anything else long through `tail -20`.
