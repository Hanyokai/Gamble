# Boss-specific loot selection — 2026-12-13

## Corrected rules (0.19.34)

A boss drop is not a world drop merely because another database lists a secondary
NPC ID. Missing client metadata, especially for hidden raid gear, also does not
mean an item is junk.

- Preserve items from the established per-boss list when metadata is missing.
  This fallback does not include generic Pattern/Plans/Recipe/Schematic/Formula/Design entries.
- Preserve established bind-on-pickup boss gear/quest drops when source records
  only overlap other known bosses, rather than ordinary world creatures.
- Respect an explicit named-boss assignment for bound loot even if a legacy
  secondary source ID is noisy. Such items retain their original evidence label;
  this does not promote legacy loot to newly confirmed Forever observations.
- Keep World-Drop materials, reagents, common random equipment, general recipes
  and uncertain newly observed random drops hidden.
- Keep recipe filtering strict: a recipe requires its specific source evidence.
- Explicit multi-NPC encounters are treated as one boss group.
- Native journal results go through the selection filter. Unknown newly added
  items still require a future reviewed filter update.
- Existing saved wagers and their agreed items are not silently rewritten.

Of 3,115 candidate relationships, 2008
are retained and 1107 are hidden.
This is selection filtering, not deletion of source records.

Sources: [EverlookDB item metadata](https://everlookdb.com/downloads/items.json),
build 1.60.1.71346; [Forever Drop Tables observation graph](https://github.com/valcheffnet/DropTables),
snapshot 1797123864. See FOREVER_LOOT_SOURCES.md and
LICENSE-FOREVER-LOOT.txt for attribution and licensing. No other addon is queried.
These sources are incomplete; legacy uncertainty remains visibly marked.

Reproduce using `tools/audit-gamble-exclusive-loot.py`.

## Regression examples

- Baroness Anastari: 10 dedicated drops restored; runecloth, generic blueprints,
  random greens and materials remain hidden.
- Old Serra'kis: Glowing Thresher Cape (6901), Bite of Serra'kis (6904),
  Bands of Serra'kis (6902), without generic patterns or fish scales.
- Garr: existing raid gear is retained even when client metadata is unavailable.

## Per-boss filter totals

| Instance | Entry | Allowed | Hidden |
| --- | --- | --- | --- |
| Blackfathom Deeps | Aku'mai | 3 | 13 |
| Blackfathom Deeps | Baron Aquanis | 1 | 3 |
| Blackfathom Deeps | Gelihast | 3 | 19 |
| Blackfathom Deeps | Ghamoo-ra | 3 | 9 |
| Blackfathom Deeps | Lady Sarevess | 3 | 9 |
| Blackfathom Deeps | Lorgus Jett | 3 | 6 |
| Blackfathom Deeps | Old Serra'kis | 3 | 11 |
| Blackfathom Deeps | Twilight Lord Kelris | 3 | 8 |
| Blackrock Depths | Ambassador Flamelash | 5 | 1 |
| Blackrock Depths | Anub'shiah | 4 | 0 |
| Blackrock Depths | Bael'Gar | 4 | 0 |
| Blackrock Depths | Chest of The Seven | 0 | 8 |
| Blackrock Depths | Coren Direbrew | 12 | 0 |
| Blackrock Depths | Dark Coffer | 0 | 11 |
| Blackrock Depths | Emperor Dagran Thaurissan | 11 | 3 |
| Blackrock Depths | Eviscerator | 4 | 0 |
| Blackrock Depths | Fineous Darkvire | 5 | 0 |
| Blackrock Depths | General Angerforge | 6 | 1 |
| Blackrock Depths | Golem Lord Argelmach | 4 | 3 |
| Blackrock Depths | Gorosh the Dervish | 4 | 0 |
| Blackrock Depths | Grizzle | 6 | 1 |
| Blackrock Depths | Guzzler | 0 | 16 |
| Blackrock Depths | Hedrum the Creeper | 4 | 0 |
| Blackrock Depths | High Interrogator Gerstahn  | 5 | 2 |
| Blackrock Depths | Houndmaster Grebmar | 4 | 0 |
| Blackrock Depths | Lord Incendius | 5 | 1 |
| Blackrock Depths | Lord Roccor | 6 | 1 |
| Blackrock Depths | Magmus | 5 | 1 |
| Blackrock Depths | Ok'thor the Breaker | 4 | 0 |
| Blackrock Depths | Panzor the Invincible | 4 | 0 |
| Blackrock Depths | Phalanx | 5 | 4 |
| Blackrock Depths | Plans | 0 | 2 |
| Blackrock Depths | Princess Moira Bronzebeard  | 4 | 0 |
| Blackrock Depths | Pyromancer Loregrain | 5 | 4 |
| Blackrock Depths | Theldren | 3 | 1 |
| Blackrock Depths | Verek | 2 | 2 |
| Blackrock Depths | Warder Stilgiss | 4 | 0 |
| Blackrock Depths | Watchman Doomgrip | 1 | 3 |
| Blackwing Lair | Broodlord Lashlayer | 16 | 0 |
| Blackwing Lair | Chromaggus | 22 | 0 |
| Blackwing Lair | Ebonroc | 21 | 0 |
| Blackwing Lair | Firemaw | 23 | 0 |
| Blackwing Lair | Flamegor | 21 | 0 |
| Blackwing Lair | Nefarian | 22 | 6 |
| Blackwing Lair | Razorgore the Untamed | 15 | 0 |
| Blackwing Lair | Vaelastrasz the Corrupt | 15 | 0 |
| City of Dalaran | Arcane Anomaly | 3 | 0 |
| City of Dalaran | Atrexis the Grave Knight | 2 | 0 |
| City of Dalaran | Fel Ancient | 3 | 0 |
| City of Dalaran | Lyn the Ignored | 3 | 0 |
| City of Dalaran | Mana Devourer | 3 | 0 |
| City of Dalaran | Mana Elemental | 0 | 0 |
| City of Dalaran | Mana Wraith | 0 | 0 |
| City of Dalaran | Shade of the Archmage | 3 | 1 |
| City of Dalaran | Unstable Sentinel | 3 | 0 |
| Dire Maul East | Alzzin the Wildshaper | 10 | 2 |
| Dire Maul East | Dire Maul East | 0 | 0 |
| Dire Maul East | Hydrospawn | 5 | 4 |
| Dire Maul East | Isalien | 6 | 0 |
| Dire Maul East | Lethtendris | 4 | 0 |
| Dire Maul East | Pusillin | 5 | 1 |
| Dire Maul East | Zevrim Thornhoof | 5 | 0 |
| Dire Maul North | Captain Kromcrush | 4 | 0 |
| Dire Maul North | Cho'Rush the Observer | 4 | 0 |
| Dire Maul North | Dire Maul North | 0 | 0 |
| Dire Maul North | Guard Fengus | 9 | 1 |
| Dire Maul North | Guard Mol'dar | 14 | 2 |
| Dire Maul North | Guard Slip'kik | 13 | 2 |
| Dire Maul North | King Gordok | 10 | 0 |
| Dire Maul North | Stomper Kreeg | 1 | 5 |
| Dire Maul North | Tribute | 0 | 21 |
| Dire Maul West | Dire Maul West | 0 | 0 |
| Dire Maul West | Illyanna Ravenoak | 4 | 1 |
| Dire Maul West | Immol'thar | 10 | 1 |
| Dire Maul West | Lord Hel'nurath | 4 | 0 |
| Dire Maul West | Magister Kalendris | 6 | 1 |
| Dire Maul West | Prince Tortheldrin | 10 | 0 |
| Dire Maul West | Revanchion | 3 | 0 |
| Dire Maul West | Shen'dralar Provisioner | 0 | 2 |
| Dire Maul West | Tendris Warpwood | 5 | 0 |
| Dire Maul West | Tsu'zee | 3 | 0 |
| Excavation Site: Wetlands | Relic Guardian | 4 | 1 |
| Excavation Site: Wetlands | Saltspine | 3 | 0 |
| Excavation Site: Wetlands | Shadetooth | 3 | 1 |
| Gnomeregan | Crowd Pummeler 9-60 | 4 | 3 |
| Gnomeregan | Dark Iron Ambassador | 3 | 0 |
| Gnomeregan | Electrocutioner 6000 | 4 | 4 |
| Gnomeregan | Grubbis | 3 | 2 |
| Gnomeregan | Mekgineer Thermaplugg | 4 | 9 |
| Gnomeregan | Viscous Fallout | 3 | 4 |
| Hall of Thanes | Durgen Dirgehammer | 4 | 0 |
| Hall of Thanes | Faldrim Anvilmar | 3 | 0 |
| Hall of Thanes | Magmatus | 3 | 0 |
| Hall of Thanes | Plunder | 3 | 0 |
| Lower Blackrock Spire | Bannok Grimaxe | 4 | 1 |
| Lower Blackrock Spire | Burning Felguard | 2 | 0 |
| Lower Blackrock Spire | Crystal Fang | 3 | 4 |
| Lower Blackrock Spire | Ghok Bashguud | 3 | 0 |
| Lower Blackrock Spire | Gizrul the Slavener | 4 | 4 |
| Lower Blackrock Spire | Halycon | 4 | 6 |
| Lower Blackrock Spire | Highlord Omokk | 8 | 1 |
| Lower Blackrock Spire | Lower Blackrock Spire | 0 | 0 |
| Lower Blackrock Spire | Mor Grayhoof | 6 | 0 |
| Lower Blackrock Spire | Mother Smolderweb | 5 | 5 |
| Lower Blackrock Spire | Overlord Wyrmthalak | 10 | 11 |
| Lower Blackrock Spire | Quartermaster Zigris | 5 | 9 |
| Lower Blackrock Spire | Shadow Hunter Vosh'gajin | 7 | 4 |
| Lower Blackrock Spire | Spirestone Battle Lord | 2 | 0 |
| Lower Blackrock Spire | Spirestone Butcher | 2 | 0 |
| Lower Blackrock Spire | Spirestone Lord Magus | 3 | 0 |
| Lower Blackrock Spire | Urok Doomhowl | 5 | 5 |
| Lower Blackrock Spire | War Master Voone | 7 | 0 |
| Maraudon | Celebras the Cursed | 3 | 4 |
| Maraudon | Gelk | 0 | 1 |
| Maraudon | Kolk | 0 | 1 |
| Maraudon | Landslide | 4 | 6 |
| Maraudon | Lord Vyletongue | 4 | 2 |
| Maraudon | Magra | 0 | 1 |
| Maraudon | Maraudos | 0 | 1 |
| Maraudon | Meshlok the Harvester | 3 | 0 |
| Maraudon | Noxxion | 3 | 0 |
| Maraudon | Princess Theradras | 8 | 4 |
| Maraudon | Razorlash | 4 | 6 |
| Maraudon | Rotgrip | 3 | 1 |
| Maraudon | The Nameless Prophet | 0 | 4 |
| Maraudon | Tinkerer Gizlock | 3 | 9 |
| Maraudon | Veng | 0 | 1 |
| Molten Core | All bosses | 0 | 10 |
| Molten Core | Baron Geddon | 17 | 1 |
| Molten Core | Garr | 24 | 1 |
| Molten Core | Gehennas | 16 | 0 |
| Molten Core | Golemagg the Incinerator | 23 | 1 |
| Molten Core | Lucifron | 17 | 1 |
| Molten Core | Magmadar | 23 | 1 |
| Molten Core | Majordomo Executus | 10 | 2 |
| Molten Core | Ragnaros | 23 | 1 |
| Molten Core | Shazzrah | 16 | 0 |
| Molten Core | Sulfuron Harbinger | 15 | 0 |
| Naxxramas | Anub'Rekhan | 5 | 5 |
| Naxxramas | Gluth | 5 | 14 |
| Naxxramas | Gothik the Harvester | 5 | 5 |
| Naxxramas | Grand Widow Faerlina | 5 | 5 |
| Naxxramas | Grobbulus | 5 | 5 |
| Naxxramas | Heigan the Unclean | 5 | 5 |
| Naxxramas | Instructor Razuvious | 6 | 5 |
| Naxxramas | Kel'Thuzad | 21 | 1 |
| Naxxramas | Loatheb | 5 | 5 |
| Naxxramas | Maexxna | 5 | 5 |
| Naxxramas | Noth the Plaguebringer | 7 | 5 |
| Naxxramas | Patchwerk | 5 | 5 |
| Naxxramas | Sapphiron | 14 | 0 |
| Naxxramas | Thaddius | 5 | 5 |
| Naxxramas | The Four Horsemen | 6 | 5 |
| Onyxia's Lair | Onyxia | 19 | 7 |
| Ragefire Chasm | Bazzalan | 3 | 6 |
| Ragefire Chasm | Jergosh the Invoker | 3 | 3 |
| Ragefire Chasm | Oggleflint | 3 | 8 |
| Ragefire Chasm | Taragaman the Hungerer | 3 | 5 |
| Razorfen Downs | Amnennar the Coldbringer | 6 | 0 |
| Razorfen Downs | Glutton | 3 | 4 |
| Razorfen Downs | Henry Stern | 0 | 2 |
| Razorfen Downs | Lady Falther'ess | 2 | 0 |
| Razorfen Downs | Mordresh Fire Eye | 3 | 4 |
| Razorfen Downs | Plaguemaw the Rotting | 3 | 4 |
| Razorfen Downs | Ragglesnout | 3 | 1 |
| Razorfen Downs | Tuten'kash | 3 | 4 |
| Razorfen Kraul | Agathelos the Raging | 3 | 7 |
| Razorfen Kraul | Aggem Thorncurse | 3 | 5 |
| Razorfen Kraul | Blind Hunter | 3 | 2 |
| Razorfen Kraul | Charlga Razorflank | 4 | 6 |
| Razorfen Kraul | Death Speaker Jargba | 3 | 4 |
| Razorfen Kraul | Earthcaller Halmgar | 2 | 1 |
| Razorfen Kraul | Overlord Ramtusk | 3 | 5 |
| Razorfen Kraul | Roogug | 3 | 4 |
| Ruins of Ahn'Qiraj | Ayamiss the Hunter | 14 | 0 |
| Ruins of Ahn'Qiraj | Buru the Gorger | 13 | 0 |
| Ruins of Ahn'Qiraj | Class books | 0 | 27 |
| Ruins of Ahn'Qiraj | General Rajaxx | 12 | 1 |
| Ruins of Ahn'Qiraj | Kurinnaxx | 10 | 0 |
| Ruins of Ahn'Qiraj | Moam | 18 | 1 |
| Ruins of Ahn'Qiraj | Ossirian the Unscarred | 18 | 0 |
| Ruins of Lordaeron | Bjork | 3 | 0 |
| Ruins of Lordaeron | Lordaeron Captain | 0 | 2 |
| Ruins of Lordaeron | Rath'mael | 3 | 2 |
| Ruins of Lordaeron | The Abandoned | 3 | 0 |
| Ruins of Lordaeron | The Baron | 4 | 0 |
| Ruins of Lordaeron | Viktor the Vile | 3 | 0 |
| Ruins of Lordaeron | Witherfang | 3 | 0 |
| Scarlet Monastery Armory | Herod | 5 | 4 |
| Scarlet Monastery Cathedral | High Inquisitor Fairbanks | 3 | 3 |
| Scarlet Monastery Cathedral | High Inquisitor Whitemane | 3 | 5 |
| Scarlet Monastery Cathedral | Scarlet Commander Mograine | 4 | 2 |
| Scarlet Monastery Graveyard | Azshir the Sleepless | 3 | 0 |
| Scarlet Monastery Graveyard | Bloodmage Thalnos | 3 | 5 |
| Scarlet Monastery Graveyard | Fallen Champion | 3 | 2 |
| Scarlet Monastery Graveyard | Interrogator Vishas | 3 | 10 |
| Scarlet Monastery Graveyard | Ironspine | 3 | 0 |
| Scarlet Monastery Library | Arcanist Doan | 6 | 6 |
| Scarlet Monastery Library | Doan's Strongbox | 0 | 1 |
| Scarlet Monastery Library | Houndmaster Loksey | 4 | 9 |
| Scholomance | Blood Steward of Kirtonos | 1 | 1 |
| Scholomance | Darkmaster Gandling | 20 | 2 |
| Scholomance | Death Knight Darkreaver | 4 | 0 |
| Scholomance | Doctor Theolen Krastinov | 28 | 4 |
| Scholomance | Instructor Malicia | 27 | 3 |
| Scholomance | Jandice Barov | 9 | 7 |
| Scholomance | Kirtonos the Herald | 9 | 1 |
| Scholomance | Kormok | 5 | 0 |
| Scholomance | Lady Illucia Barov | 27 | 3 |
| Scholomance | Lord Alexei Barov | 27 | 3 |
| Scholomance | Lord Blackwood | 3 | 0 |
| Scholomance | Lorekeeper Polkelt | 27 | 6 |
| Scholomance | Marduk Blackpool | 2 | 0 |
| Scholomance | Ras Frostwhisper | 14 | 5 |
| Scholomance | Rattlegore | 9 | 1 |
| Scholomance | The Ravenian | 27 | 2 |
| Scholomance | Vectus | 2 | 1 |
| Shadowfang Keep | Archmage Arugal | 3 | 3 |
| Shadowfang Keep | Arugal's Voidwalker | 1 | 2 |
| Shadowfang Keep | Baron Silverlaine | 3 | 9 |
| Shadowfang Keep | Commander Springvale | 3 | 5 |
| Shadowfang Keep | Deathsworn Captain | 2 | 2 |
| Shadowfang Keep | Fel Steed / Shadow Charger | 2 | 27 |
| Shadowfang Keep | Fenrus the Devourer | 3 | 2 |
| Shadowfang Keep | Odo the Blindwatcher | 3 | 3 |
| Shadowfang Keep | Razorclaw the Butcher | 3 | 3 |
| Shadowfang Keep | Rethilgore | 3 | 7 |
| Shadowfang Keep | Wolf Master Nandos | 3 | 2 |
| Stratholme | Archivist Galford | 5 | 4 |
| Stratholme | Atiesh | 1 | 0 |
| Stratholme | Balnazzar | 1 | 14 |
| Stratholme | Balzaphon | 3 | 0 |
| Stratholme | Baron Rivendare | 23 | 3 |
| Stratholme | Baroness Anastari | 10 | 8 |
| Stratholme | Black Guard Swordsmith | 4 | 6 |
| Stratholme | Cannon Master Willey | 12 | 2 |
| Stratholme | Crimson Hammersmith | 3 | 3 |
| Stratholme | Hearthsinger Forresten | 4 | 2 |
| Stratholme | Magistrate Barthilas | 6 | 4 |
| Stratholme | Maleki the Pallid | 10 | 3 |
| Stratholme | Malor the Zealous | 3 | 2 |
| Stratholme | Nerub'enkan | 10 | 2 |
| Stratholme | Plans | 0 | 2 |
| Stratholme | Postmaster Malown | 6 | 0 |
| Stratholme | Ramstein the Gorger | 6 | 14 |
| Stratholme | Skul | 3 | 0 |
| Stratholme | Sothos and Jarien's Heirlooms | 0 | 5 |
| Stratholme | Stonespine | 3 | 0 |
| Stratholme | Stratholme Courier | 0 | 8 |
| Stratholme | The Unforgiven | 4 | 5 |
| Stratholme | Timmy the Cruel | 4 | 4 |
| Temple of Ahn'Qiraj | Battleguard Sartura | 13 | 2 |
| Temple of Ahn'Qiraj | Bug Trio | 19 | 2 |
| Temple of Ahn'Qiraj | C'Thun | 17 | 0 |
| Temple of Ahn'Qiraj | Fankriss the Unyielding | 13 | 2 |
| Temple of Ahn'Qiraj | Ouro | 8 | 2 |
| Temple of Ahn'Qiraj | Princess Huhuran | 8 | 2 |
| Temple of Ahn'Qiraj | The Prophet Skeram | 14 | 3 |
| Temple of Ahn'Qiraj | Twin Emperors | 17 | 2 |
| Temple of Ahn'Qiraj | Viscidus | 9 | 2 |
| The Deadmines | Captain Greenskin | 3 | 4 |
| The Deadmines | Cookie | 3 | 8 |
| The Deadmines | Edwin VanCleef | 5 | 10 |
| The Deadmines | Gilnid | 3 | 10 |
| The Deadmines | Miner Johnson | 2 | 0 |
| The Deadmines | Mr. Smite | 4 | 8 |
| The Deadmines | Rhahk'Zor | 3 | 8 |
| The Deadmines | Sneed | 3 | 5 |
| The Deadmines | Sneed's Shredder | 2 | 4 |
| The Stockade | Bazil Thredd | 4 | 4 |
| The Stockade | Bruegal Ironknuckle | 3 | 0 |
| The Stockade | Dextren Ward | 3 | 6 |
| The Stockade | Hamhock | 3 | 7 |
| The Stockade | Kam Deepfury | 3 | 5 |
| The Stockade | Targorr the Dread | 3 | 9 |
| Uldaman | Ancient Stone Keeper | 3 | 8 |
| Uldaman | Archaedas | 4 | 8 |
| Uldaman | Baelog | 2 | 2 |
| Uldaman | Baelog's Chest | 0 | 1 |
| Uldaman | Conspicuous Urn | 0 | 1 |
| Uldaman | Galgann Firehammer | 4 | 4 |
| Uldaman | Grimlok | 4 | 8 |
| Uldaman | Ironaya | 3 | 3 |
| Uldaman | Obsidian Sentinel | 5 | 1 |
| Uldaman | Olaf | 2 | 1 |
| Uldaman | Revelosh | 5 | 0 |
| Uldaman | Tablet of Will | 0 | 1 |
| Upper Blackrock Spire | Darkstone Tablet | 0 | 1 |
| Upper Blackrock Spire | General Drakkisath | 20 | 8 |
| Upper Blackrock Spire | Goraluk Anvilcrack  | 6 | 4 |
| Upper Blackrock Spire | Gyth | 5 | 3 |
| Upper Blackrock Spire | Jed Runewatcher | 3 | 0 |
| Upper Blackrock Spire | Lord Valthalak | 8 | 0 |
| Upper Blackrock Spire | Pyroguard Emberseer | 7 | 2 |
| Upper Blackrock Spire | Solakar Flamewreath | 6 | 0 |
| Upper Blackrock Spire | The Beast | 12 | 4 |
| Upper Blackrock Spire | Upper Blackrock Spire | 0 | 0 |
| Upper Blackrock Spire | Warchief Rend Blackhand | 13 | 0 |
| Wailing Caverns | Deviate Faerie Dragon | 2 | 1 |
| Wailing Caverns | Kresh | 3 | 11 |
| Wailing Caverns | Lady Anacondra | 4 | 11 |
| Wailing Caverns | Lord Cobrahn | 3 | 6 |
| Wailing Caverns | Lord Pythas | 3 | 11 |
| Wailing Caverns | Lord Serpentis | 4 | 8 |
| Wailing Caverns | Mutanus the Devourer | 4 | 21 |
| Wailing Caverns | Skum | 3 | 4 |
| Wailing Caverns | Verdan the Everliving | 3 | 4 |
| Zul'Farrak | Antu'sul | 4 | 6 |
| Zul'Farrak | Chief Ukorz Sandscalp | 4 | 10 |
| Zul'Farrak | Dustwraith | 1 | 1 |
| Zul'Farrak | Gahz'rilla | 3 | 8 |
| Zul'Farrak | Hydromancer Velratha | 5 | 4 |
| Zul'Farrak | Nekrum Gutchewer | 3 | 9 |
| Zul'Farrak | Sandarr Dunereaver | 0 | 2 |
| Zul'Farrak | Sandfury Executioner | 0 | 5 |
| Zul'Farrak | Sergeant Bly | 0 | 11 |
| Zul'Farrak | Shadowpriest Sezz'ziz | 4 | 6 |
| Zul'Farrak | Theka the Martyr | 3 | 6 |
| Zul'Farrak | Witch Doctor Zum'rah | 3 | 7 |
| Zul'Farrak | Zerillis | 2 | 4 |
| Zul'Gurub | Bloodlord Mandokir | 21 | 2 |
| Zul'Gurub | Enchants | 0 | 13 |
| Zul'Gurub | Gahz'ranka | 5 | 0 |
| Zul'Gurub | Gri'lek | 3 | 0 |
| Zul'Gurub | Hakkar | 16 | 0 |
| Zul'Gurub | Hazza'rah | 3 | 0 |
| Zul'Gurub | High Priest Thekal | 16 | 1 |
| Zul'Gurub | High Priest Venoxis | 15 | 0 |
| Zul'Gurub | High Priestess Arlokk | 15 | 0 |
| Zul'Gurub | High Priestess Jeklik | 16 | 0 |
| Zul'Gurub | High Priestess Mar'li | 15 | 0 |
| Zul'Gurub | Jin'do the Hexxer | 21 | 1 |
| Zul'Gurub | Jinxed Hoodoo Pile | 0 | 10 |
| Zul'Gurub | Muddy Churning Waters | 0 | 1 |
| Zul'Gurub | Renataki | 3 | 0 |
| Zul'Gurub | Wushoolay | 3 | 0 |

## Journal reference takes priority (0.19.35)

For uniquely matched dungeon bosses, `Gamble_JournalLoot.lua` now replaces the statistical list. Its exact item IDs take priority over the older rules above. See `JOURNAL_LOOT_IMPORT.md` for source hashes, exclusions and the full unmatched list. The earlier totals describe only the older fallback dataset.
