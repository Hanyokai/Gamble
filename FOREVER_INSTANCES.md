# Forever instance roster audit — 0.19.36

Audited 2026-12-13. `Gamble_ForeverInstances.lua` loads after the older Classic/Forever loot overlays. It installs factual instance, NPC and dedicated loot snapshots without querying any other addon at runtime.

## Dungeon source

Installed ForeverDungeonJournal 3.0.8, by Exehn: `Data/Dungeons.lua`, processed with `Data/SharedLoot.lua`. Only encounter rows are imported; Trash Drops, Recipes & Patterns, blueprint/recipe items, `probableLoot`, and shared loot are excluded. Rare encounters keep `rare=true`. Native appearance identifiers from `Data/Bosses.lua` are included in `BossPortraitData.lua`; artwork is rendered by WoW.

| Instance | Encounter entries | Includes rares |
| --- | ---: | --- |
| Krol'dok Stronghold | 7 | Kroog |
| Blackmaw Hold | 12 | 5 rare encounters |
| Shaper's Terrace | 11 | King Op |
| The Drowned City | 8 | 3 rare encounters |
| Alcaz Prison | 5 | No |
| Stratholme: Living | 12 | As flagged by the journal |
| Stratholme: Undead | 8 | Stonespine |

The Drowned City has five main encounters with no dedicated loot in this installed journal. They remain empty rather than being filled from general or probable drop pools. Its three rare encounters have dedicated loot.

Dungeon route order is not universal. Explicit end-boss names prevent optional rares placed at the end of a reference list from ending a series incorrectly. Group members such as Clawbert, Tor'Rel and Izha'Rel are aliases of their encounter, not additional fights. Dungeon source cross-checks:

- https://www.method.gg/wow-forever/dungeons/blackmaw-hold
- https://www.warcrafttavern.com/forever/guides/shapers-terrace
- https://wowcensus.io/forever/dungeons/kroldok-stronghold

## Stratholme

Creation offers separate Living and Undead wings. Main Gate and Service Gate aliases select the corresponding wing. A generic client zone name `Stratholme` uses the selected wing, or Living if no wing has been selected; the physical zone name alone cannot identify the intended route. Select Undead explicitly when needed.

Native journal results are restricted to the selected wing's known encounters, including aliases. A new wager stores the canonical wing name. A boss kill in the physical Stratholme instance is routed by boss name to its actual wing. Saved lockouts and peer progress use that same mapping. Switching wings does not clear the physical instance's progress. Named progress from older combined Stratholme sessions is recognized until that wing is reset. A system reset of the generic physical instance clears both wings. Older wager snapshots and the combined legacy data are preserved.

## Raids

Creation offers Hyjal Summit (13 encounters), Barrow Deeps (8 encounters) and Onyxia's Lair (Onyxia). The old Classic raids stay in the data for existing-wager compatibility but are hidden from the creation menu and nearby suggestions.

Sources for encounter names and verified representative NPC IDs:

- https://www.wowhead.com/forever/guide/raids-overview-hub-dates-locations
- https://www.wowhead.com/forever/achievement=62034/conqueror-of-the-wilds
- https://www.wowhead.com/forever/achievement=62035/conqueror-of-the-deeps
- https://www.wowhead.com/forever/npc=253861/elder-minderel
- https://www.wowhead.com/forever/npc=250075/gharalis-the-abyssal
- https://www.wowhead.com/forever/npc=250082/elder-sendariel
- https://everlookdb.com/downloads/npcs.json (Sylvestris Dusksong, NPC 257638)
- https://www.warcrafttavern.com/forever/guides/time-lost-battalion/
- https://www.warcrafttavern.com/forever/guides/sylvestris-dusksong/
- https://conquestcapped.com/guides/wow-forever/council-of-thorns/

The current raid achievement names take priority over older beta names. Aliases cover Bandalar, Summit Guardian; Kathris; Valdrus Blackthorne; Deepscar Matriarch; encounter groups; and known spelling differences. The order follows the reference encounter lists, not a claimed mandatory route. Time-Lost Battalion and Nythus have no sufficiently verified representative NPC ID in this import; matching uses encounter/member names and any encounter ID supplied by the native journal. No NPC IDs are guessed.

These additions are encounter rosters, not a claim of complete current raid loot. The installed journal contains no raid tables. Existing Onyxia loot remains unchanged; the two new raids have no invented loot snapshot.

## Validation

Lua 5.1 syntax checked. `tools/gamble-forever-instances-review.lua` exercises the real boss-loading path with a combined native Stratholme journal, checks all seven requested rosters and their dedicated loot, verifies saved lockouts, wing-specific resets, old named progress and damage-meter aliases. Existing escrow, readiness, result-display, browser and portrait regression checks also run. Live-server combat has not been exercised by these offline checks.
