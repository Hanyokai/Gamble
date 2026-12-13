# Dungeon Journal loot import

Version 0.19.36 adds missing Forever dungeon rosters, their dedicated loot and split Stratholme wings in `Gamble_ForeverInstances.lua`. See `FOREVER_INSTANCES.md`. Counts and unmatched lists below describe the initial 0.19.35 import.

Snapshot: installed ForeverDungeonJournal 3.0.8. Factual item IDs and names are imported offline; no runtime dependency or artwork is copied. Credit: Exehn / ForeverDungeonJournal.

229 of 336 existing entries matched uniquely by instance and NPC ID or normalized boss name; 1188 dedicated item relationships imported. A matching list replaces the statistical list, including items previously removed by that filter. Empty or ambiguous matches never overwrite existing data. The separate SharedLoot table is applied before extraction. Trash, recipe/blueprint pools and probableLoot are excluded, matching the dedicated equipment view rather than expanded recipe tabs. This intentionally does not import recipes, even boss recipes.

The installed journal has no raid tables. Existing unmatched data remains in place and is NOT claimed to be verified against this journal. Existing wagers retain their stored choices.

Source SHA-256:
- Data/Dungeons.lua: `529a9b4744ce595af070ce284011e19a8c3a99dee1cfcccea7fd88557487699a`
- Data/SharedLoot.lua: `5661e2c0d2b686d30905c1cd985640481257599d581d5011ed93c61e307036bc`

Unmatched entries (includes containers, vendors and non-boss aggregates):

- Razorfen Downs / Lady Falther'ess — no unique boss match
- Razorfen Downs / Henry Stern — no unique boss match
- Naxxramas / Anub'Rekhan — not in installed journal
- Naxxramas / Grand Widow Faerlina — not in installed journal
- Naxxramas / Maexxna — not in installed journal
- Naxxramas / Noth the Plaguebringer — not in installed journal
- Naxxramas / Heigan the Unclean — not in installed journal
- Naxxramas / Loatheb — not in installed journal
- Naxxramas / Instructor Razuvious — not in installed journal
- Naxxramas / Gothik the Harvester — not in installed journal
- Naxxramas / The Four Horsemen — not in installed journal
- Naxxramas / Patchwerk — not in installed journal
- Naxxramas / Grobbulus — not in installed journal
- Naxxramas / Gluth — not in installed journal
- Naxxramas / Thaddius — not in installed journal
- Naxxramas / Sapphiron — not in installed journal
- Naxxramas / Kel'Thuzad — not in installed journal
- Zul'Gurub / High Priestess Jeklik — not in installed journal
- Zul'Gurub / High Priest Venoxis — not in installed journal
- Zul'Gurub / High Priestess Mar'li — not in installed journal
- Zul'Gurub / Bloodlord Mandokir — not in installed journal
- Zul'Gurub / Gri'lek — not in installed journal
- Zul'Gurub / Hazza'rah — not in installed journal
- Zul'Gurub / Renataki — not in installed journal
- Zul'Gurub / Wushoolay — not in installed journal
- Zul'Gurub / Gahz'ranka — not in installed journal
- Zul'Gurub / High Priest Thekal — not in installed journal
- Zul'Gurub / High Priestess Arlokk — not in installed journal
- Zul'Gurub / Jin'do the Hexxer — not in installed journal
- Zul'Gurub / Hakkar — not in installed journal
- Zul'Gurub / Enchants — not in installed journal
- Zul'Gurub / Muddy Churning Waters — not in installed journal
- Zul'Gurub / Jinxed Hoodoo Pile — not in installed journal
- Maraudon / Veng — no unique boss match
- Maraudon / Maraudos — no unique boss match
- Maraudon / The Nameless Prophet — no unique boss match
- Maraudon / Kolk — no unique boss match
- Maraudon / Gelk — no unique boss match
- Maraudon / Magra — no unique boss match
- Stratholme / Stratholme Courier — no unique boss match
- Stratholme / Plans — no unique boss match
- Stratholme / Atiesh — no unique boss match
- Stratholme / Balzaphon — no unique boss match
- Stratholme / Sothos and Jarien's Heirlooms — no unique boss match
- Onyxia's Lair / Onyxia — not in installed journal
- Lower Blackrock Spire / Lower Blackrock Spire — no unique boss match
- Dire Maul North / Dire Maul North — no unique boss match
- Dire Maul North / Tribute — no unique boss match
- Molten Core / Lucifron — not in installed journal
- Molten Core / Magmadar — not in installed journal
- Molten Core / Gehennas — not in installed journal
- Molten Core / Garr — not in installed journal
- Molten Core / Shazzrah — not in installed journal
- Molten Core / Baron Geddon — not in installed journal
- Molten Core / Golemagg the Incinerator — not in installed journal
- Molten Core / Sulfuron Harbinger — not in installed journal
- Molten Core / Majordomo Executus — not in installed journal
- Molten Core / Ragnaros — not in installed journal
- Molten Core / All bosses — not in installed journal
- Ruins of Ahn'Qiraj / Kurinnaxx — not in installed journal
- Ruins of Ahn'Qiraj / General Rajaxx — not in installed journal
- Ruins of Ahn'Qiraj / Moam — not in installed journal
- Ruins of Ahn'Qiraj / Buru the Gorger — not in installed journal
- Ruins of Ahn'Qiraj / Ayamiss the Hunter — not in installed journal
- Ruins of Ahn'Qiraj / Ossirian the Unscarred — not in installed journal
- Ruins of Ahn'Qiraj / Class books — not in installed journal
- Uldaman / Olaf — no unique boss match
- Uldaman / Baelog's Chest — no unique boss match
- Uldaman / Conspicuous Urn — no unique boss match
- Uldaman / Tablet of Will — no unique boss match
- Blackwing Lair / Razorgore the Untamed — not in installed journal
- Blackwing Lair / Vaelastrasz the Corrupt — not in installed journal
- Blackwing Lair / Broodlord Lashlayer — not in installed journal
- Blackwing Lair / Firemaw — not in installed journal
- Blackwing Lair / Ebonroc — not in installed journal
- Blackwing Lair / Flamegor — not in installed journal
- Blackwing Lair / Chromaggus — not in installed journal
- Blackwing Lair / Nefarian — not in installed journal
- Scholomance / Blood Steward of Kirtonos — no unique boss match
- Scholomance / Lord Blackwood — no unique boss match
- Blackfathom Deeps / Baron Aquanis — no unique boss match
- Dire Maul West / Dire Maul West — no unique boss match
- Dire Maul West / Revanchion — no unique boss match
- Dire Maul West / Shen'dralar Provisioner — no unique boss match
- City of Dalaran / Mana Wraith — no unique boss match
- City of Dalaran / Mana Elemental — no unique boss match
- Zul'Farrak / Sandfury Executioner — no unique boss match
- Temple of Ahn'Qiraj / The Prophet Skeram — not in installed journal
- Temple of Ahn'Qiraj / Bug Trio — not in installed journal
- Temple of Ahn'Qiraj / Battleguard Sartura — not in installed journal
- Temple of Ahn'Qiraj / Fankriss the Unyielding — not in installed journal
- Temple of Ahn'Qiraj / Viscidus — not in installed journal
- Temple of Ahn'Qiraj / Princess Huhuran — not in installed journal
- Temple of Ahn'Qiraj / Twin Emperors — not in installed journal
- Temple of Ahn'Qiraj / Ouro — not in installed journal
- Temple of Ahn'Qiraj / C'Thun — not in installed journal
- Scarlet Monastery Library / Doan's Strongbox — no unique boss match
- Blackrock Depths / Dark Coffer — no unique boss match
- Blackrock Depths / Verek — no unique boss match
- Blackrock Depths / Watchman Doomgrip — no unique boss match
- Blackrock Depths / Guzzler — no unique boss match
- Blackrock Depths / Chest of The Seven — no unique boss match
- Blackrock Depths / Plans — no unique boss match
- Blackrock Depths / Coren Direbrew — no unique boss match
- Dire Maul East / Dire Maul East — no unique boss match
- Upper Blackrock Spire / Upper Blackrock Spire — no unique boss match
- Upper Blackrock Spire / Darkstone Tablet — no unique boss match

