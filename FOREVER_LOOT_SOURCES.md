# Forever loot audit — 2026-12-13

## Scope and result

All 336 entries in Gamble's 35 supported instance lists were checked
by NPC ID, not by an item's name or dungeon name.

- 219 entries have recorded Forever corpse loot.
- 1410 observed NPC/item relationships were matched.
- 713 item relationships added to the existing lists.
- 9 existing item labels corrected using the current client item ID/name.
- 27 unobserved, generic `Item N` placeholder rows removed.

This is NOT a complete official current loot table. A community observation
proves an item was recorded on that NPC in Forever, not that every possible
drop is known or that a historical observation survived every hotfix.
Absence in an observed sample does not prove a rare or quest drop was removed.
Unknown existing relations are retained with `legacy-unverified` evidence,
and are visibly marked **Unverified** in the item picker.

## Sources and licenses

- **Forever Drop Tables contributors**:
  https://github.com/valcheffnet/DropTables
  Source: `data/shared.json`, built 2026-12-13T01:04:24+00:00.
  Loot data under **CC BY-SA 4.0**. Full supplied notice/license is included
  in `LICENSE-FOREVER-LOOT.txt`.
- Imports credited by that snapshot include **Efficient Games**
  (https://efficient.games), CC BY 4.0; **Everloot contributors**
  (https://everloot.app), CC BY-SA 4.0; and **Blackthornes Farmer**,
  Copyright (c) 2026 Blackthornes, MIT (full notice below).
- Item names: **EverlookDB** client export, build 1.60.1.71346,
  https://everlookdb.com/downloads/items.json
  and https://everlookdb.com/credits.html.
- The initial independent Everloot API audit covered 86 entries and 463
  relationships. When that API rate-limited further access, no attempts were
  made to bypass its limit; the independently published Drop Tables export
  was used for the shipped dataset instead.

Derived data in `Gamble_ForeverLoot.lua` remains CC BY-SA 4.0: it was filtered
to Gamble NPCs, converted from corpse counts to per-boss presence lists, and
merged with separately labeled existing unverified rows. Imported code is not
executed or used. No other addon is queried, required, or loaded at runtime.
All icons and item tooltips are supplied by WoW.

## Method and limitations

1. Resolve the NPC using Gamble's explicit metadata/portrait audit.
2. Match only that numeric NPC ID in the source; do not move loot between
   similarly named bosses. Also compare the export's NPC name against the boss,
   explicit aliases or named encounter members; conflicting identities are rejected.
   No identity conflicts occurred in this snapshot. No dungeon-wide loot is
   assigned to every boss.
3. Accept positive recorded corpse drops only. Fishing, containers, skinning
   and measured-zero rows are not assigned to a creature's ordinary loot.
4. Match item labels against current client item IDs. Existence of an item
   alone does not validate its drop source.
5. Quest drops are deliberately excluded by the source's merged export.
   Existing quest drops are therefore retained as unverified, not deleted.
6. Counts from several group-size buckets are pooled. Source contributor
   counts refer to the NPC, not necessarily every individual item.
7. No drop chances are claimed; historical records and coverage are incomplete.
   Group encounters can contain loot from several NPCs: the record covers only
   the explicitly resolved NPC, not an asserted complete encounter loot table.
8. Existing saved wagers and their agreed item lists are not rewritten.
   The new tables apply when a new boss/drop list is loaded.
9. Native WoW-journal results, when available, remain preferred.

Reproduce with:
`tools/audit-gamble-loot.py --drop-tables --summary`.
For a machine-readable update plan, use `--drop-tables --patch`.
The script is read-only and refuses incomplete/error snapshots.
No API key or installed journal addon is needed.

## Per-entry coverage

“Legacy” means not verified by these current public observations. “Recorded”
does not mean all possible drops have been discovered.

| Instance | Entry | NPC ID | Recorded relations | Unverified legacy relations | Added | Removed placeholders |
| --- | --- | --- | --- | --- | --- | --- |
| Blackfathom Deeps | Aku'mai | 4829 | 9 | 7 | 6 | 0 |
| Blackfathom Deeps | Baron Aquanis | 12876 | 1 | 3 | 1 | 0 |
| Blackfathom Deeps | Gelihast | 6243 | 15 | 7 | 10 | 0 |
| Blackfathom Deeps | Ghamoo-ra | 4887 | 9 | 3 | 5 | 0 |
| Blackfathom Deeps | Lady Sarevess | 4831 | 8 | 4 | 5 | 0 |
| Blackfathom Deeps | Lorgus Jett | 12902 | 7 | 2 | 4 | 0 |
| Blackfathom Deeps | Old Serra'kis | 4830 | 10 | 4 | 7 | 0 |
| Blackfathom Deeps | Twilight Lord Kelris | 4832 | 5 | 6 | 2 | 0 |
| Blackrock Depths | Ambassador Flamelash | 9156 | 3 | 3 | 0 | 0 |
| Blackrock Depths | Anub'shiah | 9031 | 1 | 3 | 0 | 0 |
| Blackrock Depths | Bael'Gar | 9016 | 2 | 2 | 0 | 0 |
| Blackrock Depths | Chest of The Seven | — | 0 | 8 | 0 | 3 |
| Blackrock Depths | Coren Direbrew | 23872 | 0 | 12 | 0 | 0 |
| Blackrock Depths | Dark Coffer | — | 0 | 11 | 0 | 1 |
| Blackrock Depths | Emperor Dagran Thaurissan | 9019 | 8 | 6 | 2 | 0 |
| Blackrock Depths | Eviscerator | 9029 | 1 | 3 | 0 | 0 |
| Blackrock Depths | Fineous Darkvire | 9056 | 1 | 4 | 0 | 0 |
| Blackrock Depths | General Angerforge | 9033 | 4 | 3 | 1 | 0 |
| Blackrock Depths | Golem Lord Argelmach | 8983 | 7 | 0 | 3 | 0 |
| Blackrock Depths | Gorosh the Dervish | 9027 | 0 | 4 | 0 | 0 |
| Blackrock Depths | Grizzle | 9028 | 3 | 4 | 1 | 0 |
| Blackrock Depths | Guzzler | — | 0 | 16 | 0 | 1 |
| Blackrock Depths | Hedrum the Creeper | 9032 | 0 | 4 | 0 | 0 |
| Blackrock Depths | High Interrogator Gerstahn  | 9018 | 6 | 1 | 2 | 0 |
| Blackrock Depths | Houndmaster Grebmar | 9319 | 2 | 2 | 0 | 0 |
| Blackrock Depths | Lord Incendius | 9017 | 3 | 3 | 0 | 0 |
| Blackrock Depths | Lord Roccor | 9025 | 4 | 3 | 0 | 0 |
| Blackrock Depths | Magmus | 9938 | 5 | 1 | 1 | 0 |
| Blackrock Depths | Ok'thor the Breaker | 9030 | 0 | 4 | 0 | 0 |
| Blackrock Depths | Panzor the Invincible | 8923 | 1 | 3 | 0 | 0 |
| Blackrock Depths | Phalanx | 9502 | 7 | 2 | 5 | 0 |
| Blackrock Depths | Plans | — | 0 | 2 | 0 | 0 |
| Blackrock Depths | Princess Moira Bronzebeard  | 8929 | 0 | 4 | 0 | 0 |
| Blackrock Depths | Pyromancer Loregrain | 9024 | 9 | 0 | 4 | 0 |
| Blackrock Depths | Theldren | 16059 | 0 | 4 | 0 | 0 |
| Blackrock Depths | Verek | 9042 | 4 | 0 | 2 | 0 |
| Blackrock Depths | Warder Stilgiss | 9041 | 2 | 2 | 0 | 0 |
| Blackrock Depths | Watchman Doomgrip | 9476 | 0 | 4 | 0 | 0 |
| Blackwing Lair | Broodlord Lashlayer | 12017 | 0 | 16 | 0 | 0 |
| Blackwing Lair | Chromaggus | 14020 | 0 | 22 | 0 | 0 |
| Blackwing Lair | Ebonroc | 14601 | 0 | 21 | 0 | 0 |
| Blackwing Lair | Firemaw | 11983 | 0 | 23 | 0 | 0 |
| Blackwing Lair | Flamegor | 11981 | 0 | 21 | 0 | 0 |
| Blackwing Lair | Nefarian | 11583 | 0 | 28 | 0 | 0 |
| Blackwing Lair | Razorgore the Untamed | 12435 | 0 | 15 | 0 | 0 |
| Blackwing Lair | Vaelastrasz the Corrupt | 13020 | 0 | 15 | 0 | 0 |
| City of Dalaran | Arcane Anomaly | 245999 | 3 | 0 | 3 | 0 |
| City of Dalaran | Atrexis the Grave Knight | 247126 | 2 | 0 | 2 | 0 |
| City of Dalaran | Fel Ancient | 246003 | 3 | 0 | 3 | 0 |
| City of Dalaran | Lyn the Ignored | 247032 | 3 | 0 | 3 | 0 |
| City of Dalaran | Mana Devourer | 246008 | 3 | 0 | 3 | 0 |
| City of Dalaran | Mana Elemental | 14689 | 0 | 0 | 0 | 0 |
| City of Dalaran | Mana Wraith | 246931 | 0 | 0 | 0 | 0 |
| City of Dalaran | Shade of the Archmage | 246020 | 4 | 0 | 3 | 0 |
| City of Dalaran | Unstable Sentinel | 246017 | 3 | 0 | 2 | 0 |
| Dire Maul East | Alzzin the Wildshaper | 11492 | 7 | 5 | 2 | 0 |
| Dire Maul East | Dire Maul East | — | 0 | 0 | 0 | 2 |
| Dire Maul East | Hydrospawn | 13280 | 6 | 3 | 3 | 0 |
| Dire Maul East | Isalien | 16097 | 0 | 6 | 0 | 0 |
| Dire Maul East | Lethtendris | 14327 | 3 | 1 | 0 | 0 |
| Dire Maul East | Pusillin | 14354 | 6 | 0 | 4 | 0 |
| Dire Maul East | Zevrim Thornhoof | 11490 | 3 | 2 | 0 | 0 |
| Dire Maul North | Captain Kromcrush | 14325 | 0 | 4 | 0 | 0 |
| Dire Maul North | Cho'Rush the Observer | 14324 | 2 | 2 | 0 | 0 |
| Dire Maul North | Dire Maul North | — | 0 | 0 | 0 | 2 |
| Dire Maul North | Guard Fengus | 14321 | 4 | 6 | 0 | 0 |
| Dire Maul North | Guard Mol'dar | 14326 | 3 | 13 | 1 | 0 |
| Dire Maul North | Guard Slip'kik | 14323 | 3 | 12 | 1 | 0 |
| Dire Maul North | King Gordok | 11501 | 4 | 6 | 0 | 0 |
| Dire Maul North | Stomper Kreeg | 14322 | 1 | 5 | 0 | 0 |
| Dire Maul North | Tribute | — | 0 | 21 | 0 | 0 |
| Dire Maul West | Dire Maul West | — | 0 | 0 | 0 | 2 |
| Dire Maul West | Illyanna Ravenoak | 11488 | 5 | 0 | 1 | 0 |
| Dire Maul West | Immol'thar | 11496 | 10 | 1 | 1 | 0 |
| Dire Maul West | Lord Hel'nurath | 14506 | 1 | 3 | 0 | 0 |
| Dire Maul West | Magister Kalendris | 11487 | 6 | 1 | 0 | 0 |
| Dire Maul West | Prince Tortheldrin | 11486 | 8 | 2 | 0 | 0 |
| Dire Maul West | Revanchion | 14690 | 0 | 3 | 0 | 0 |
| Dire Maul West | Shen'dralar Provisioner | 14371 | 0 | 2 | 0 | 0 |
| Dire Maul West | Tendris Warpwood | 11489 | 5 | 0 | 1 | 0 |
| Dire Maul West | Tsu'zee | 11467 | 0 | 3 | 0 | 0 |
| Excavation Site: Wetlands | Relic Guardian | 260326 | 3 | 2 | 0 | 0 |
| Excavation Site: Wetlands | Saltspine | 260322 | 2 | 1 | 0 | 0 |
| Excavation Site: Wetlands | Shadetooth | 260325 | 3 | 1 | 1 | 0 |
| Gnomeregan | Crowd Pummeler 9-60 | 6229 | 7 | 0 | 5 | 0 |
| Gnomeregan | Dark Iron Ambassador | 6228 | 2 | 1 | 0 | 0 |
| Gnomeregan | Electrocutioner 6000 | 6235 | 8 | 0 | 5 | 0 |
| Gnomeregan | Grubbis | 7361 | 5 | 0 | 4 | 0 |
| Gnomeregan | Mekgineer Thermaplugg | 7800 | 13 | 0 | 9 | 0 |
| Gnomeregan | Viscous Fallout | 7079 | 7 | 0 | 4 | 0 |
| Hall of Thanes | Durgen Dirgehammer | 261319 | 2 | 2 | 0 | 0 |
| Hall of Thanes | Faldrim Anvilmar | 261306 | 3 | 0 | 0 | 0 |
| Hall of Thanes | Magmatus | 261316 | 3 | 0 | 0 | 0 |
| Hall of Thanes | Plunder | 261311 | 2 | 1 | 0 | 0 |
| Lower Blackrock Spire | Bannok Grimaxe | 9596 | 0 | 5 | 0 | 0 |
| Lower Blackrock Spire | Burning Felguard | 10263 | 0 | 2 | 0 | 1 |
| Lower Blackrock Spire | Crystal Fang | 10376 | 4 | 3 | 4 | 0 |
| Lower Blackrock Spire | Ghok Bashguud | 9718 | 1 | 2 | 0 | 0 |
| Lower Blackrock Spire | Gizrul the Slavener | 10268 | 8 | 0 | 4 | 0 |
| Lower Blackrock Spire | Halycon | 10220 | 10 | 0 | 6 | 0 |
| Lower Blackrock Spire | Highlord Omokk | 9196 | 7 | 2 | 1 | 0 |
| Lower Blackrock Spire | Lower Blackrock Spire | — | 0 | 0 | 0 | 3 |
| Lower Blackrock Spire | Mor Grayhoof | 16080 | 2 | 4 | 1 | 0 |
| Lower Blackrock Spire | Mother Smolderweb | 10596 | 10 | 0 | 6 | 0 |
| Lower Blackrock Spire | Overlord Wyrmthalak | 9568 | 16 | 5 | 11 | 0 |
| Lower Blackrock Spire | Quartermaster Zigris | 9736 | 11 | 3 | 9 | 0 |
| Lower Blackrock Spire | Shadow Hunter Vosh'gajin | 9236 | 9 | 2 | 4 | 0 |
| Lower Blackrock Spire | Spirestone Battle Lord | 9218 | 0 | 2 | 0 | 0 |
| Lower Blackrock Spire | Spirestone Butcher | 9219 | 2 | 0 | 0 | 0 |
| Lower Blackrock Spire | Spirestone Lord Magus | 9217 | 0 | 3 | 0 | 1 |
| Lower Blackrock Spire | Urok Doomhowl | 10584 | 7 | 3 | 5 | 0 |
| Lower Blackrock Spire | War Master Voone | 9237 | 6 | 1 | 0 | 0 |
| Maraudon | Celebras the Cursed | 12225 | 7 | 0 | 4 | 0 |
| Maraudon | Gelk | 13741 | 0 | 1 | 0 | 0 |
| Maraudon | Kolk | 13742 | 0 | 1 | 0 | 0 |
| Maraudon | Landslide | 12203 | 10 | 0 | 6 | 0 |
| Maraudon | Lord Vyletongue | 12236 | 6 | 0 | 3 | 0 |
| Maraudon | Magra | 13740 | 0 | 1 | 0 | 0 |
| Maraudon | Maraudos | 13739 | 0 | 1 | 0 | 0 |
| Maraudon | Meshlok the Harvester | 12237 | 0 | 3 | 0 | 0 |
| Maraudon | Noxxion | 13282 | 3 | 0 | 0 | 0 |
| Maraudon | Princess Theradras | 12201 | 10 | 2 | 4 | 0 |
| Maraudon | Razorlash | 12258 | 10 | 0 | 6 | 0 |
| Maraudon | Rotgrip | 13596 | 4 | 0 | 1 | 0 |
| Maraudon | The Nameless Prophet | 13718 | 3 | 1 | 3 | 0 |
| Maraudon | Tinkerer Gizlock | 13601 | 12 | 0 | 9 | 0 |
| Maraudon | Veng | 13738 | 0 | 1 | 0 | 0 |
| Molten Core | All bosses | — | 0 | 10 | 0 | 0 |
| Molten Core | Baron Geddon | 12056 | 0 | 18 | 0 | 0 |
| Molten Core | Garr | 12057 | 0 | 25 | 0 | 0 |
| Molten Core | Gehennas | 12259 | 0 | 16 | 0 | 0 |
| Molten Core | Golemagg the Incinerator | 11988 | 0 | 24 | 0 | 0 |
| Molten Core | Lucifron | 12118 | 0 | 18 | 0 | 0 |
| Molten Core | Magmadar | 11982 | 0 | 24 | 0 | 0 |
| Molten Core | Majordomo Executus | 12018 | 0 | 12 | 0 | 0 |
| Molten Core | Ragnaros | 11502 | 0 | 24 | 0 | 0 |
| Molten Core | Shazzrah | 12264 | 0 | 16 | 0 | 0 |
| Molten Core | Sulfuron Harbinger | 12098 | 0 | 15 | 0 | 0 |
| Naxxramas | Anub'Rekhan | 15956 | 0 | 10 | 0 | 0 |
| Naxxramas | Gluth | 15932 | 0 | 19 | 0 | 0 |
| Naxxramas | Gothik the Harvester | 16060 | 0 | 10 | 0 | 0 |
| Naxxramas | Grand Widow Faerlina | 15953 | 0 | 10 | 0 | 0 |
| Naxxramas | Grobbulus | 15931 | 0 | 10 | 0 | 0 |
| Naxxramas | Heigan the Unclean | 15936 | 0 | 10 | 0 | 0 |
| Naxxramas | Instructor Razuvious | 16061 | 0 | 11 | 0 | 0 |
| Naxxramas | Kel'Thuzad | 15990 | 0 | 22 | 0 | 0 |
| Naxxramas | Loatheb | 16011 | 0 | 10 | 0 | 0 |
| Naxxramas | Maexxna | 15952 | 0 | 10 | 0 | 0 |
| Naxxramas | Noth the Plaguebringer | 15954 | 0 | 12 | 0 | 0 |
| Naxxramas | Patchwerk | 16028 | 0 | 10 | 0 | 0 |
| Naxxramas | Sapphiron | 15989 | 0 | 14 | 0 | 0 |
| Naxxramas | Thaddius | 15928 | 0 | 10 | 0 | 0 |
| Naxxramas | The Four Horsemen | 16062 | 0 | 11 | 0 | 1 |
| Onyxia's Lair | Onyxia | 10184 | 0 | 26 | 0 | 0 |
| Ragefire Chasm | Bazzalan | 11519 | 5 | 4 | 2 | 0 |
| Ragefire Chasm | Jergosh the Invoker | 11518 | 4 | 2 | 1 | 0 |
| Ragefire Chasm | Oggleflint | 11517 | 9 | 2 | 6 | 0 |
| Ragefire Chasm | Taragaman the Hungerer | 11520 | 4 | 4 | 1 | 0 |
| Razorfen Downs | Amnennar the Coldbringer | 7358 | 6 | 0 | 1 | 0 |
| Razorfen Downs | Glutton | 8567 | 7 | 0 | 5 | 0 |
| Razorfen Downs | Henry Stern | 8696 | 0 | 2 | 0 | 0 |
| Razorfen Downs | Lady Falther'ess | 14686 | 0 | 2 | 0 | 0 |
| Razorfen Downs | Mordresh Fire Eye | 7357 | 7 | 0 | 4 | 0 |
| Razorfen Downs | Plaguemaw the Rotting | 7356 | 6 | 1 | 5 | 0 |
| Razorfen Downs | Ragglesnout | 7354 | 2 | 2 | 1 | 0 |
| Razorfen Downs | Tuten'kash | 7355 | 7 | 0 | 4 | 0 |
| Razorfen Kraul | Agathelos the Raging | 4422 | 9 | 1 | 6 | 0 |
| Razorfen Kraul | Aggem Thorncurse | 4424 | 7 | 1 | 5 | 0 |
| Razorfen Kraul | Blind Hunter | 4425 | 4 | 1 | 2 | 0 |
| Razorfen Kraul | Charlga Razorflank | 4421 | 10 | 0 | 6 | 0 |
| Razorfen Kraul | Death Speaker Jargba | 4428 | 6 | 1 | 4 | 0 |
| Razorfen Kraul | Earthcaller Halmgar | 4842 | 3 | 0 | 1 | 0 |
| Razorfen Kraul | Overlord Ramtusk | 4420 | 6 | 2 | 3 | 0 |
| Razorfen Kraul | Roogug | 6168 | 7 | 0 | 5 | 0 |
| Ruins of Ahn'Qiraj | Ayamiss the Hunter | 15369 | 0 | 14 | 0 | 0 |
| Ruins of Ahn'Qiraj | Buru the Gorger | 15370 | 0 | 13 | 0 | 0 |
| Ruins of Ahn'Qiraj | Class books | — | 0 | 27 | 0 | 0 |
| Ruins of Ahn'Qiraj | General Rajaxx | 15341 | 0 | 13 | 0 | 0 |
| Ruins of Ahn'Qiraj | Kurinnaxx | 15348 | 0 | 10 | 0 | 0 |
| Ruins of Ahn'Qiraj | Moam | 15340 | 0 | 19 | 0 | 0 |
| Ruins of Ahn'Qiraj | Ossirian the Unscarred | 15339 | 0 | 18 | 0 | 0 |
| Ruins of Lordaeron | Bjork | 256097 | 3 | 0 | 0 | 0 |
| Ruins of Lordaeron | Lordaeron Captain | 255699 | 1 | 1 | 0 | 0 |
| Ruins of Lordaeron | Rath'mael | 250657 | 4 | 1 | 0 | 0 |
| Ruins of Lordaeron | The Abandoned | 250631 | 3 | 0 | 0 | 0 |
| Ruins of Lordaeron | The Baron | 250660 | 4 | 0 | 1 | 0 |
| Ruins of Lordaeron | Viktor the Vile | 256035 | 3 | 0 | 0 | 0 |
| Ruins of Lordaeron | Witherfang | 250483 | 3 | 0 | 0 | 0 |
| Scarlet Monastery Armory | Herod | 3975 | 8 | 1 | 5 | 0 |
| Scarlet Monastery Cathedral | High Inquisitor Fairbanks | 4542 | 6 | 0 | 3 | 0 |
| Scarlet Monastery Cathedral | High Inquisitor Whitemane | 3977 | 8 | 0 | 5 | 0 |
| Scarlet Monastery Cathedral | Scarlet Commander Mograine | 3976 | 5 | 1 | 2 | 0 |
| Scarlet Monastery Graveyard | Azshir the Sleepless | 6490 | 1 | 2 | 0 | 0 |
| Scarlet Monastery Graveyard | Bloodmage Thalnos | 4543 | 7 | 1 | 4 | 0 |
| Scarlet Monastery Graveyard | Fallen Champion | 6488 | 2 | 3 | 1 | 0 |
| Scarlet Monastery Graveyard | Interrogator Vishas | 3983 | 12 | 1 | 9 | 0 |
| Scarlet Monastery Graveyard | Ironspine | 6489 | 1 | 2 | 0 | 0 |
| Scarlet Monastery Library | Arcanist Doan | 6487 | 12 | 0 | 8 | 1 |
| Scarlet Monastery Library | Doan's Strongbox | — | 0 | 1 | 0 | 0 |
| Scarlet Monastery Library | Houndmaster Loksey | 3974 | 13 | 0 | 10 | 0 |
| Scholomance | Blood Steward of Kirtonos | 14861 | 1 | 1 | 1 | 0 |
| Scholomance | Darkmaster Gandling | 1853 | 14 | 8 | 1 | 0 |
| Scholomance | Death Knight Darkreaver | 14516 | 2 | 2 | 0 | 0 |
| Scholomance | Doctor Theolen Krastinov | 11261 | 10 | 22 | 3 | 0 |
| Scholomance | Instructor Malicia | 10505 | 7 | 23 | 2 | 0 |
| Scholomance | Jandice Barov | 10503 | 11 | 5 | 7 | 0 |
| Scholomance | Kirtonos the Herald | 10506 | 9 | 1 | 1 | 0 |
| Scholomance | Kormok | 16118 | 1 | 4 | 0 | 0 |
| Scholomance | Lady Illucia Barov | 10502 | 6 | 24 | 3 | 0 |
| Scholomance | Lord Alexei Barov | 10504 | 11 | 19 | 2 | 0 |
| Scholomance | Lord Blackwood | 14695 | 0 | 3 | 0 | 0 |
| Scholomance | Lorekeeper Polkelt | 10901 | 7 | 26 | 5 | 0 |
| Scholomance | Marduk Blackpool | 10433 | 1 | 1 | 0 | 0 |
| Scholomance | Ras Frostwhisper | 10508 | 13 | 6 | 5 | 0 |
| Scholomance | Rattlegore | 11622 | 7 | 3 | 1 | 0 |
| Scholomance | The Ravenian | 10507 | 4 | 25 | 1 | 0 |
| Scholomance | Vectus | 10432 | 1 | 2 | 1 | 0 |
| Shadowfang Keep | Archmage Arugal | 4275 | 5 | 1 | 3 | 0 |
| Shadowfang Keep | Arugal's Voidwalker | 4627 | 2 | 1 | 2 | 0 |
| Shadowfang Keep | Baron Silverlaine | 3887 | 12 | 0 | 9 | 0 |
| Shadowfang Keep | Commander Springvale | 4278 | 7 | 1 | 4 | 0 |
| Shadowfang Keep | Deathsworn Captain | 3872 | 4 | 0 | 2 | 0 |
| Shadowfang Keep | Fel Steed / Shadow Charger | 3864 | 9 | 20 | 7 | 0 |
| Shadowfang Keep | Fenrus the Devourer | 4274 | 5 | 0 | 2 | 0 |
| Shadowfang Keep | Odo the Blindwatcher | 4279 | 6 | 0 | 3 | 0 |
| Shadowfang Keep | Razorclaw the Butcher | 3886 | 6 | 0 | 3 | 0 |
| Shadowfang Keep | Rethilgore | 3914 | 10 | 0 | 7 | 0 |
| Shadowfang Keep | Wolf Master Nandos | 3927 | 5 | 0 | 2 | 0 |
| Stratholme | Archivist Galford | 10811 | 8 | 1 | 2 | 0 |
| Stratholme | Atiesh | 16387 | 0 | 1 | 0 | 0 |
| Stratholme | Balnazzar | 10813 | 0 | 15 | 0 | 1 |
| Stratholme | Balzaphon | 14684 | 0 | 3 | 0 | 0 |
| Stratholme | Baron Rivendare | 10440 | 21 | 5 | 3 | 0 |
| Stratholme | Baroness Anastari | 10436 | 16 | 2 | 8 | 0 |
| Stratholme | Black Guard Swordsmith | 11121 | 5 | 5 | 5 | 1 |
| Stratholme | Cannon Master Willey | 10997 | 13 | 1 | 2 | 0 |
| Stratholme | Crimson Hammersmith | 11120 | 4 | 2 | 4 | 0 |
| Stratholme | Hearthsinger Forresten | 10558 | 6 | 0 | 1 | 0 |
| Stratholme | Magistrate Barthilas | 10435 | 9 | 1 | 3 | 0 |
| Stratholme | Maleki the Pallid | 10438 | 11 | 2 | 2 | 0 |
| Stratholme | Malor the Zealous | 11032 | 4 | 1 | 4 | 0 |
| Stratholme | Nerub'enkan | 10437 | 10 | 2 | 2 | 0 |
| Stratholme | Plans | — | 0 | 2 | 0 | 0 |
| Stratholme | Postmaster Malown | 11143 | 2 | 4 | 0 | 0 |
| Stratholme | Ramstein the Gorger | 10439 | 19 | 1 | 13 | 0 |
| Stratholme | Skul | 10393 | 0 | 3 | 0 | 0 |
| Stratholme | Sothos and Jarien's Heirlooms | — | 0 | 5 | 0 | 0 |
| Stratholme | Stonespine | 10809 | 2 | 1 | 0 | 0 |
| Stratholme | Stratholme Courier | 11082 | 6 | 2 | 2 | 0 |
| Stratholme | The Unforgiven | 10516 | 9 | 0 | 4 | 0 |
| Stratholme | Timmy the Cruel | 10808 | 8 | 0 | 3 | 0 |
| Temple of Ahn'Qiraj | Battleguard Sartura | 15516 | 0 | 15 | 0 | 0 |
| Temple of Ahn'Qiraj | Bug Trio | 15511 | 0 | 21 | 0 | 1 |
| Temple of Ahn'Qiraj | C'Thun | 15727 | 0 | 17 | 0 | 0 |
| Temple of Ahn'Qiraj | Fankriss the Unyielding | 15510 | 0 | 15 | 0 | 0 |
| Temple of Ahn'Qiraj | Ouro | 15517 | 0 | 10 | 0 | 0 |
| Temple of Ahn'Qiraj | Princess Huhuran | 15509 | 0 | 10 | 0 | 0 |
| Temple of Ahn'Qiraj | The Prophet Skeram | 15263 | 0 | 17 | 0 | 0 |
| Temple of Ahn'Qiraj | Twin Emperors | 15276 | 0 | 19 | 0 | 1 |
| Temple of Ahn'Qiraj | Viscidus | 15299 | 0 | 11 | 0 | 0 |
| The Deadmines | Captain Greenskin | 647 | 6 | 1 | 4 | 0 |
| The Deadmines | Cookie | 645 | 6 | 5 | 2 | 0 |
| The Deadmines | Edwin VanCleef | 639 | 8 | 7 | 4 | 0 |
| The Deadmines | Gilnid | 1763 | 7 | 6 | 3 | 0 |
| The Deadmines | Miner Johnson | 3586 | 0 | 2 | 0 | 0 |
| The Deadmines | Mr. Smite | 646 | 7 | 5 | 3 | 0 |
| The Deadmines | Rhahk'Zor | 644 | 8 | 3 | 5 | 0 |
| The Deadmines | Sneed | 643 | 2 | 6 | 1 | 0 |
| The Deadmines | Sneed's Shredder | 642 | 5 | 1 | 3 | 0 |
| The Stockade | Bazil Thredd | 1716 | 5 | 3 | 1 | 0 |
| The Stockade | Bruegal Ironknuckle | 1720 | 0 | 3 | 0 | 0 |
| The Stockade | Dextren Ward | 1663 | 5 | 4 | 2 | 0 |
| The Stockade | Hamhock | 1717 | 9 | 1 | 6 | 0 |
| The Stockade | Kam Deepfury | 1666 | 6 | 2 | 3 | 0 |
| The Stockade | Targorr the Dread | 1696 | 9 | 3 | 6 | 0 |
| Uldaman | Ancient Stone Keeper | 7206 | 11 | 0 | 9 | 0 |
| Uldaman | Archaedas | 2748 | 12 | 0 | 9 | 0 |
| Uldaman | Baelog | 6906 | 4 | 0 | 1 | 0 |
| Uldaman | Baelog's Chest | — | 0 | 1 | 0 | 0 |
| Uldaman | Conspicuous Urn | — | 0 | 1 | 0 | 0 |
| Uldaman | Galgann Firehammer | 7291 | 8 | 0 | 4 | 0 |
| Uldaman | Grimlok | 4854 | 11 | 1 | 8 | 0 |
| Uldaman | Ironaya | 7228 | 6 | 0 | 3 | 0 |
| Uldaman | Obsidian Sentinel | 7023 | 5 | 1 | 5 | 0 |
| Uldaman | Olaf | 6908 | 2 | 1 | 0 | 0 |
| Uldaman | Revelosh | 6910 | 4 | 1 | 0 | 0 |
| Uldaman | Tablet of Will | — | 0 | 1 | 0 | 0 |
| Upper Blackrock Spire | Darkstone Tablet | — | 0 | 1 | 0 | 0 |
| Upper Blackrock Spire | General Drakkisath | 10363 | 25 | 3 | 8 | 0 |
| Upper Blackrock Spire | Goraluk Anvilcrack  | 10899 | 5 | 5 | 1 | 0 |
| Upper Blackrock Spire | Gyth | 10339 | 6 | 2 | 1 | 0 |
| Upper Blackrock Spire | Jed Runewatcher | 10509 | 2 | 1 | 0 | 0 |
| Upper Blackrock Spire | Lord Valthalak | 16042 | 2 | 6 | 0 | 0 |
| Upper Blackrock Spire | Pyroguard Emberseer | 9816 | 8 | 1 | 3 | 0 |
| Upper Blackrock Spire | Solakar Flamewreath | 10264 | 3 | 3 | 0 | 0 |
| Upper Blackrock Spire | The Beast | 10430 | 12 | 4 | 3 | 0 |
| Upper Blackrock Spire | Upper Blackrock Spire | — | 0 | 0 | 0 | 3 |
| Upper Blackrock Spire | Warchief Rend Blackhand | 10429 | 10 | 3 | 0 | 0 |
| Wailing Caverns | Deviate Faerie Dragon | 5912 | 1 | 2 | 0 | 0 |
| Wailing Caverns | Kresh | 3653 | 14 | 0 | 11 | 0 |
| Wailing Caverns | Lady Anacondra | 3671 | 15 | 0 | 11 | 0 |
| Wailing Caverns | Lord Cobrahn | 3669 | 9 | 0 | 6 | 0 |
| Wailing Caverns | Lord Pythas | 3670 | 14 | 0 | 11 | 0 |
| Wailing Caverns | Lord Serpentis | 3673 | 12 | 0 | 8 | 0 |
| Wailing Caverns | Mutanus the Devourer | 3654 | 24 | 1 | 21 | 0 |
| Wailing Caverns | Skum | 3674 | 7 | 0 | 4 | 0 |
| Wailing Caverns | Verdan the Everliving | 5775 | 7 | 0 | 4 | 0 |
| Zul'Farrak | Antu'sul | 8127 | 8 | 2 | 6 | 0 |
| Zul'Farrak | Chief Ukorz Sandscalp | 7267 | 12 | 2 | 9 | 0 |
| Zul'Farrak | Dustwraith | 10081 | 1 | 1 | 1 | 0 |
| Zul'Farrak | Gahz'rilla | 7273 | 11 | 0 | 9 | 0 |
| Zul'Farrak | Hydromancer Velratha | 7795 | 7 | 2 | 7 | 0 |
| Zul'Farrak | Nekrum Gutchewer | 7796 | 11 | 1 | 11 | 1 |
| Zul'Farrak | Sandarr Dunereaver | 10080 | 1 | 1 | 1 | 0 |
| Zul'Farrak | Sandfury Executioner | 7274 | 5 | 0 | 4 | 0 |
| Zul'Farrak | Sergeant Bly | 7604 | 11 | 0 | 10 | 0 |
| Zul'Farrak | Shadowpriest Sezz'ziz | 7275 | 10 | 0 | 6 | 0 |
| Zul'Farrak | Theka the Martyr | 7272 | 8 | 1 | 8 | 1 |
| Zul'Farrak | Witch Doctor Zum'rah | 7271 | 10 | 0 | 8 | 0 |
| Zul'Farrak | Zerillis | 10082 | 6 | 0 | 5 | 0 |
| Zul'Gurub | Bloodlord Mandokir | 11382 | 0 | 23 | 0 | 0 |
| Zul'Gurub | Enchants | — | 0 | 13 | 0 | 0 |
| Zul'Gurub | Gahz'ranka | 15114 | 0 | 5 | 0 | 0 |
| Zul'Gurub | Gri'lek | 15082 | 0 | 3 | 0 | 0 |
| Zul'Gurub | Hakkar | 14834 | 0 | 16 | 0 | 0 |
| Zul'Gurub | Hazza'rah | 15083 | 0 | 3 | 0 | 0 |
| Zul'Gurub | High Priest Thekal | 14509 | 0 | 17 | 0 | 0 |
| Zul'Gurub | High Priest Venoxis | 14507 | 0 | 15 | 0 | 0 |
| Zul'Gurub | High Priestess Arlokk | 14515 | 0 | 15 | 0 | 0 |
| Zul'Gurub | High Priestess Jeklik | 14517 | 0 | 16 | 0 | 0 |
| Zul'Gurub | High Priestess Mar'li | 14510 | 0 | 15 | 0 | 0 |
| Zul'Gurub | Jin'do the Hexxer | 11380 | 0 | 22 | 0 | 0 |
| Zul'Gurub | Jinxed Hoodoo Pile | — | 0 | 10 | 0 | 0 |
| Zul'Gurub | Muddy Churning Waters | — | 0 | 1 | 0 | 0 |
| Zul'Gurub | Renataki | 15084 | 0 | 3 | 0 | 0 |
| Zul'Gurub | Wushoolay | 15085 | 0 | 3 | 0 | 0 |

## Required imported notices

### Blackthornes Farmer, harvested on the WoW Forever beta

MIT License

Copyright (c) 2026 Blackthornes

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

Source: https://github.com/Blackthornes/Blackthornes_Farmer/blob/43bc5ee7dada13896b358b33e6533182c36dbff0/Data/Data_Harvested.lua

### EG Link output, recorded by players on WoW Forever

Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0
(https://creativecommons.org/licenses/by/4.0/). Drop Tables changed it: only corpses looted solo and
corpses skinned without the Bountiful Harvest perk on the live servers, without quest items and items
the server doesn't show, summed over the builds and turned into Drop Tables counts.

Source: https://github.com/JIVESCORP/eg-link-output-wowf/tree/d74e924305bd6b602a99ee6973e0d3b0c6b6ea89/data/wowf

### Everloot's public corpus, recorded by players on WoW Forever

Data from Everloot (https://everloot.app), CC BY-SA 4.0. Drop Tables changed it: only the loot and
skinning windows of creatures, without quest items, counted per install and turned into Drop Tables
counts, with names, levels and places from the NPC sightings.

Source: https://everloot.app/database


All game content and artwork belong to Blizzard Entertainment.
