# Boss-specific loot selection — 2026-12-13

This tightens the selection built by the earlier observation audit. A drop
recorded on a boss is not automatically part of its dedicated loot table.

## Rules

- Hide items recorded on other creatures outside the explicit boss/encounter.
- Hide items whose published source metadata lists other creature drops, or
  non-drop acquisition (vendors, containers, crafting or quest rewards).
- Hide ordinary materials, reagents, consumables, junk and common equipment.
- Do not approve a recipe merely because its name starts with Pattern/Plans.
  A recipe needs the same specific-source proof as equipment.
- Allow a matching dedicated NPC source or dedicated boss-table assignment,
  provided no conflicting source is recorded.
- New bind-on-pickup equipment/recipes recorded only on this boss may be
  retained as observed boss loot. Absence of other recordings is not proof
  that an undiscovered source cannot exist.
- Missing or unclear classifications are hidden instead of treated as exclusive.
- Explicit multi-NPC encounters are treated as one boss group.
- Native journal results go through the same filter. An unknown newly added
  item therefore requires a future reviewed filter update.
- Existing saved wagers and their agreed items are not silently rewritten.

Of 3,115 candidate relationships, 932
pass this conservative selection filter and
2183 are hidden.
23 recipe relationships remain: dedicated boss recipes are not blanket-deleted.
This is selection filtering, not deletion of source records.

Sources: [EverlookDB item metadata](https://everlookdb.com/downloads/items.json),
build 1.60.1.71346; [Forever Drop Tables observation graph](https://github.com/valcheffnet/DropTables),
snapshot 1797123864. See FOREVER_LOOT_SOURCES.md and
LICENSE-FOREVER-LOOT.txt for attribution and licensing. No other addon is queried.
These sources are incomplete; no claim of mathematically proven worldwide
exclusivity or complete current boss loot is made.

Reproduce using `tools/audit-gamble-exclusive-loot.py`.

## Example: Old Serra'kis

Allowed: Glowing Thresher Cape (6901), Bite of Serra'kis (6904),
Bands of Serra'kis (6902).

## Per-boss filter totals

| Instance | Entry | Allowed | Hidden |
| --- | --- | --- | --- |
| Blackfathom Deeps | Aku'mai | 3 | 13 |
| Blackfathom Deeps | Baron Aquanis | 0 | 4 |
| Blackfathom Deeps | Gelihast | 3 | 19 |
| Blackfathom Deeps | Ghamoo-ra | 3 | 9 |
| Blackfathom Deeps | Lady Sarevess | 3 | 9 |
| Blackfathom Deeps | Lorgus Jett | 2 | 7 |
| Blackfathom Deeps | Old Serra'kis | 3 | 11 |
| Blackfathom Deeps | Twilight Lord Kelris | 3 | 8 |
| Blackrock Depths | Ambassador Flamelash | 5 | 1 |
| Blackrock Depths | Anub'shiah | 4 | 0 |
| Blackrock Depths | Bael'Gar | 4 | 0 |
| Blackrock Depths | Chest of The Seven | 0 | 8 |
| Blackrock Depths | Coren Direbrew | 0 | 12 |
| Blackrock Depths | Dark Coffer | 0 | 11 |
| Blackrock Depths | Emperor Dagran Thaurissan | 11 | 3 |
| Blackrock Depths | Eviscerator | 4 | 0 |
| Blackrock Depths | Fineous Darkvire | 4 | 1 |
| Blackrock Depths | General Angerforge | 5 | 2 |
| Blackrock Depths | Golem Lord Argelmach | 4 | 3 |
| Blackrock Depths | Gorosh the Dervish | 4 | 0 |
| Blackrock Depths | Grizzle | 6 | 1 |
| Blackrock Depths | Guzzler | 0 | 16 |
| Blackrock Depths | Hedrum the Creeper | 4 | 0 |
| Blackrock Depths | High Interrogator Gerstahn  | 4 | 3 |
| Blackrock Depths | Houndmaster Grebmar | 4 | 0 |
| Blackrock Depths | Lord Incendius | 4 | 2 |
| Blackrock Depths | Lord Roccor | 5 | 2 |
| Blackrock Depths | Magmus | 5 | 1 |
| Blackrock Depths | Ok'thor the Breaker | 4 | 0 |
| Blackrock Depths | Panzor the Invincible | 1 | 3 |
| Blackrock Depths | Phalanx | 4 | 5 |
| Blackrock Depths | Plans | 0 | 2 |
| Blackrock Depths | Princess Moira Bronzebeard  | 4 | 0 |
| Blackrock Depths | Pyromancer Loregrain | 5 | 4 |
| Blackrock Depths | Theldren | 0 | 4 |
| Blackrock Depths | Verek | 0 | 4 |
| Blackrock Depths | Warder Stilgiss | 4 | 0 |
| Blackrock Depths | Watchman Doomgrip | 0 | 4 |
| Blackwing Lair | Broodlord Lashlayer | 3 | 13 |
| Blackwing Lair | Chromaggus | 1 | 21 |
| Blackwing Lair | Ebonroc | 3 | 18 |
| Blackwing Lair | Firemaw | 2 | 21 |
| Blackwing Lair | Flamegor | 2 | 19 |
| Blackwing Lair | Nefarian | 4 | 24 |
| Blackwing Lair | Razorgore the Untamed | 2 | 13 |
| Blackwing Lair | Vaelastrasz the Corrupt | 3 | 12 |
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
| Dire Maul East | Pusillin | 4 | 2 |
| Dire Maul East | Zevrim Thornhoof | 5 | 0 |
| Dire Maul North | Captain Kromcrush | 4 | 0 |
| Dire Maul North | Cho'Rush the Observer | 4 | 0 |
| Dire Maul North | Dire Maul North | 0 | 0 |
| Dire Maul North | Guard Fengus | 0 | 10 |
| Dire Maul North | Guard Mol'dar | 0 | 16 |
| Dire Maul North | Guard Slip'kik | 0 | 15 |
| Dire Maul North | King Gordok | 10 | 0 |
| Dire Maul North | Stomper Kreeg | 1 | 5 |
| Dire Maul North | Tribute | 0 | 21 |
| Dire Maul West | Dire Maul West | 0 | 0 |
| Dire Maul West | Illyanna Ravenoak | 4 | 1 |
| Dire Maul West | Immol'thar | 10 | 1 |
| Dire Maul West | Lord Hel'nurath | 4 | 0 |
| Dire Maul West | Magister Kalendris | 6 | 1 |
| Dire Maul West | Prince Tortheldrin | 10 | 0 |
| Dire Maul West | Revanchion | 0 | 3 |
| Dire Maul West | Shen'dralar Provisioner | 0 | 2 |
| Dire Maul West | Tendris Warpwood | 5 | 0 |
| Dire Maul West | Tsu'zee | 3 | 0 |
| Excavation Site: Wetlands | Relic Guardian | 4 | 1 |
| Excavation Site: Wetlands | Saltspine | 3 | 0 |
| Excavation Site: Wetlands | Shadetooth | 3 | 1 |
| Gnomeregan | Crowd Pummeler 9-60 | 4 | 3 |
| Gnomeregan | Dark Iron Ambassador | 3 | 0 |
| Gnomeregan | Electrocutioner 6000 | 3 | 5 |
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
| Lower Blackrock Spire | Halycon | 3 | 7 |
| Lower Blackrock Spire | Highlord Omokk | 8 | 1 |
| Lower Blackrock Spire | Lower Blackrock Spire | 0 | 0 |
| Lower Blackrock Spire | Mor Grayhoof | 5 | 1 |
| Lower Blackrock Spire | Mother Smolderweb | 5 | 5 |
| Lower Blackrock Spire | Overlord Wyrmthalak | 8 | 13 |
| Lower Blackrock Spire | Quartermaster Zigris | 4 | 10 |
| Lower Blackrock Spire | Shadow Hunter Vosh'gajin | 6 | 5 |
| Lower Blackrock Spire | Spirestone Battle Lord | 1 | 1 |
| Lower Blackrock Spire | Spirestone Butcher | 2 | 0 |
| Lower Blackrock Spire | Spirestone Lord Magus | 3 | 0 |
| Lower Blackrock Spire | Urok Doomhowl | 5 | 5 |
| Lower Blackrock Spire | War Master Voone | 7 | 0 |
| Maraudon | Celebras the Cursed | 0 | 7 |
| Maraudon | Gelk | 0 | 1 |
| Maraudon | Kolk | 0 | 1 |
| Maraudon | Landslide | 4 | 6 |
| Maraudon | Lord Vyletongue | 0 | 6 |
| Maraudon | Magra | 0 | 1 |
| Maraudon | Maraudos | 0 | 1 |
| Maraudon | Meshlok the Harvester | 3 | 0 |
| Maraudon | Noxxion | 0 | 3 |
| Maraudon | Princess Theradras | 1 | 11 |
| Maraudon | Razorlash | 0 | 10 |
| Maraudon | Rotgrip | 0 | 4 |
| Maraudon | The Nameless Prophet | 0 | 4 |
| Maraudon | Tinkerer Gizlock | 0 | 12 |
| Maraudon | Veng | 0 | 1 |
| Molten Core | All bosses | 0 | 10 |
| Molten Core | Baron Geddon | 0 | 18 |
| Molten Core | Garr | 0 | 25 |
| Molten Core | Gehennas | 0 | 16 |
| Molten Core | Golemagg the Incinerator | 0 | 24 |
| Molten Core | Lucifron | 0 | 18 |
| Molten Core | Magmadar | 1 | 23 |
| Molten Core | Majordomo Executus | 0 | 12 |
| Molten Core | Ragnaros | 4 | 20 |
| Molten Core | Shazzrah | 0 | 16 |
| Molten Core | Sulfuron Harbinger | 0 | 15 |
| Naxxramas | Anub'Rekhan | 2 | 8 |
| Naxxramas | Gluth | 1 | 18 |
| Naxxramas | Gothik the Harvester | 3 | 7 |
| Naxxramas | Grand Widow Faerlina | 3 | 7 |
| Naxxramas | Grobbulus | 2 | 8 |
| Naxxramas | Heigan the Unclean | 3 | 7 |
| Naxxramas | Instructor Razuvious | 2 | 9 |
| Naxxramas | Kel'Thuzad | 12 | 10 |
| Naxxramas | Loatheb | 3 | 7 |
| Naxxramas | Maexxna | 2 | 8 |
| Naxxramas | Noth the Plaguebringer | 4 | 8 |
| Naxxramas | Patchwerk | 1 | 9 |
| Naxxramas | Sapphiron | 8 | 6 |
| Naxxramas | Thaddius | 1 | 9 |
| Naxxramas | The Four Horsemen | 0 | 11 |
| Onyxia's Lair | Onyxia | 9 | 17 |
| Ragefire Chasm | Bazzalan | 3 | 6 |
| Ragefire Chasm | Jergosh the Invoker | 2 | 4 |
| Ragefire Chasm | Oggleflint | 3 | 8 |
| Ragefire Chasm | Taragaman the Hungerer | 3 | 5 |
| Razorfen Downs | Amnennar the Coldbringer | 6 | 0 |
| Razorfen Downs | Glutton | 3 | 4 |
| Razorfen Downs | Henry Stern | 0 | 2 |
| Razorfen Downs | Lady Falther'ess | 0 | 2 |
| Razorfen Downs | Mordresh Fire Eye | 3 | 4 |
| Razorfen Downs | Plaguemaw the Rotting | 3 | 4 |
| Razorfen Downs | Ragglesnout | 3 | 1 |
| Razorfen Downs | Tuten'kash | 3 | 4 |
| Razorfen Kraul | Agathelos the Raging | 3 | 7 |
| Razorfen Kraul | Aggem Thorncurse | 3 | 5 |
| Razorfen Kraul | Blind Hunter | 3 | 2 |
| Razorfen Kraul | Charlga Razorflank | 3 | 7 |
| Razorfen Kraul | Death Speaker Jargba | 3 | 4 |
| Razorfen Kraul | Earthcaller Halmgar | 2 | 1 |
| Razorfen Kraul | Overlord Ramtusk | 3 | 5 |
| Razorfen Kraul | Roogug | 3 | 4 |
| Ruins of Ahn'Qiraj | Ayamiss the Hunter | 1 | 13 |
| Ruins of Ahn'Qiraj | Buru the Gorger | 1 | 12 |
| Ruins of Ahn'Qiraj | Class books | 0 | 27 |
| Ruins of Ahn'Qiraj | General Rajaxx | 0 | 13 |
| Ruins of Ahn'Qiraj | Kurinnaxx | 0 | 10 |
| Ruins of Ahn'Qiraj | Moam | 3 | 16 |
| Ruins of Ahn'Qiraj | Ossirian the Unscarred | 0 | 18 |
| Ruins of Lordaeron | Bjork | 3 | 0 |
| Ruins of Lordaeron | Lordaeron Captain | 0 | 2 |
| Ruins of Lordaeron | Rath'mael | 3 | 2 |
| Ruins of Lordaeron | The Abandoned | 3 | 0 |
| Ruins of Lordaeron | The Baron | 3 | 1 |
| Ruins of Lordaeron | Viktor the Vile | 3 | 0 |
| Ruins of Lordaeron | Witherfang | 3 | 0 |
| Scarlet Monastery Armory | Herod | 0 | 9 |
| Scarlet Monastery Cathedral | High Inquisitor Fairbanks | 0 | 6 |
| Scarlet Monastery Cathedral | High Inquisitor Whitemane | 0 | 8 |
| Scarlet Monastery Cathedral | Scarlet Commander Mograine | 0 | 6 |
| Scarlet Monastery Graveyard | Azshir the Sleepless | 3 | 0 |
| Scarlet Monastery Graveyard | Bloodmage Thalnos | 3 | 5 |
| Scarlet Monastery Graveyard | Fallen Champion | 3 | 2 |
| Scarlet Monastery Graveyard | Interrogator Vishas | 3 | 10 |
| Scarlet Monastery Graveyard | Ironspine | 3 | 0 |
| Scarlet Monastery Library | Arcanist Doan | 6 | 6 |
| Scarlet Monastery Library | Doan's Strongbox | 0 | 1 |
| Scarlet Monastery Library | Houndmaster Loksey | 0 | 13 |
| Scholomance | Blood Steward of Kirtonos | 0 | 2 |
| Scholomance | Darkmaster Gandling | 19 | 3 |
| Scholomance | Death Knight Darkreaver | 4 | 0 |
| Scholomance | Doctor Theolen Krastinov | 0 | 32 |
| Scholomance | Instructor Malicia | 0 | 30 |
| Scholomance | Jandice Barov | 7 | 9 |
| Scholomance | Kirtonos the Herald | 9 | 1 |
| Scholomance | Kormok | 5 | 0 |
| Scholomance | Lady Illucia Barov | 0 | 30 |
| Scholomance | Lord Alexei Barov | 0 | 30 |
| Scholomance | Lord Blackwood | 0 | 3 |
| Scholomance | Lorekeeper Polkelt | 0 | 33 |
| Scholomance | Marduk Blackpool | 2 | 0 |
| Scholomance | Ras Frostwhisper | 14 | 5 |
| Scholomance | Rattlegore | 8 | 2 |
| Scholomance | The Ravenian | 0 | 29 |
| Scholomance | Vectus | 2 | 1 |
| Shadowfang Keep | Archmage Arugal | 3 | 3 |
| Shadowfang Keep | Arugal's Voidwalker | 0 | 3 |
| Shadowfang Keep | Baron Silverlaine | 3 | 9 |
| Shadowfang Keep | Commander Springvale | 3 | 5 |
| Shadowfang Keep | Deathsworn Captain | 0 | 4 |
| Shadowfang Keep | Fel Steed / Shadow Charger | 2 | 27 |
| Shadowfang Keep | Fenrus the Devourer | 3 | 2 |
| Shadowfang Keep | Odo the Blindwatcher | 3 | 3 |
| Shadowfang Keep | Razorclaw the Butcher | 3 | 3 |
| Shadowfang Keep | Rethilgore | 3 | 7 |
| Shadowfang Keep | Wolf Master Nandos | 3 | 2 |
| Stratholme | Archivist Galford | 1 | 8 |
| Stratholme | Atiesh | 0 | 1 |
| Stratholme | Balnazzar | 0 | 15 |
| Stratholme | Balzaphon | 1 | 2 |
| Stratholme | Baron Rivendare | 1 | 25 |
| Stratholme | Baroness Anastari | 0 | 18 |
| Stratholme | Black Guard Swordsmith | 4 | 6 |
| Stratholme | Cannon Master Willey | 1 | 13 |
| Stratholme | Crimson Hammersmith | 3 | 3 |
| Stratholme | Hearthsinger Forresten | 0 | 6 |
| Stratholme | Magistrate Barthilas | 0 | 10 |
| Stratholme | Maleki the Pallid | 0 | 13 |
| Stratholme | Malor the Zealous | 0 | 5 |
| Stratholme | Nerub'enkan | 0 | 12 |
| Stratholme | Plans | 0 | 2 |
| Stratholme | Postmaster Malown | 6 | 0 |
| Stratholme | Ramstein the Gorger | 0 | 20 |
| Stratholme | Skul | 3 | 0 |
| Stratholme | Sothos and Jarien's Heirlooms | 0 | 5 |
| Stratholme | Stonespine | 3 | 0 |
| Stratholme | Stratholme Courier | 0 | 8 |
| Stratholme | The Unforgiven | 0 | 9 |
| Stratholme | Timmy the Cruel | 0 | 8 |
| Temple of Ahn'Qiraj | Battleguard Sartura | 7 | 8 |
| Temple of Ahn'Qiraj | Bug Trio | 7 | 14 |
| Temple of Ahn'Qiraj | C'Thun | 14 | 3 |
| Temple of Ahn'Qiraj | Fankriss the Unyielding | 8 | 7 |
| Temple of Ahn'Qiraj | Ouro | 8 | 2 |
| Temple of Ahn'Qiraj | Princess Huhuran | 4 | 6 |
| Temple of Ahn'Qiraj | The Prophet Skeram | 4 | 13 |
| Temple of Ahn'Qiraj | Twin Emperors | 15 | 4 |
| Temple of Ahn'Qiraj | Viscidus | 6 | 5 |
| The Deadmines | Captain Greenskin | 2 | 5 |
| The Deadmines | Cookie | 3 | 8 |
| The Deadmines | Edwin VanCleef | 4 | 11 |
| The Deadmines | Gilnid | 3 | 10 |
| The Deadmines | Miner Johnson | 2 | 0 |
| The Deadmines | Mr. Smite | 4 | 8 |
| The Deadmines | Rhahk'Zor | 3 | 8 |
| The Deadmines | Sneed | 3 | 5 |
| The Deadmines | Sneed's Shredder | 0 | 6 |
| The Stockade | Bazil Thredd | 4 | 4 |
| The Stockade | Bruegal Ironknuckle | 3 | 0 |
| The Stockade | Dextren Ward | 3 | 6 |
| The Stockade | Hamhock | 3 | 7 |
| The Stockade | Kam Deepfury | 2 | 6 |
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
| Uldaman | Olaf | 0 | 3 |
| Uldaman | Revelosh | 5 | 0 |
| Uldaman | Tablet of Will | 0 | 1 |
| Upper Blackrock Spire | Darkstone Tablet | 0 | 1 |
| Upper Blackrock Spire | General Drakkisath | 20 | 8 |
| Upper Blackrock Spire | Goraluk Anvilcrack  | 4 | 6 |
| Upper Blackrock Spire | Gyth | 0 | 8 |
| Upper Blackrock Spire | Jed Runewatcher | 3 | 0 |
| Upper Blackrock Spire | Lord Valthalak | 8 | 0 |
| Upper Blackrock Spire | Pyroguard Emberseer | 7 | 2 |
| Upper Blackrock Spire | Solakar Flamewreath | 6 | 0 |
| Upper Blackrock Spire | The Beast | 12 | 4 |
| Upper Blackrock Spire | Upper Blackrock Spire | 0 | 0 |
| Upper Blackrock Spire | Warchief Rend Blackhand | 12 | 1 |
| Wailing Caverns | Deviate Faerie Dragon | 2 | 1 |
| Wailing Caverns | Kresh | 3 | 11 |
| Wailing Caverns | Lady Anacondra | 4 | 11 |
| Wailing Caverns | Lord Cobrahn | 3 | 6 |
| Wailing Caverns | Lord Pythas | 2 | 12 |
| Wailing Caverns | Lord Serpentis | 3 | 9 |
| Wailing Caverns | Mutanus the Devourer | 3 | 22 |
| Wailing Caverns | Skum | 3 | 4 |
| Wailing Caverns | Verdan the Everliving | 3 | 4 |
| Zul'Farrak | Antu'sul | 4 | 6 |
| Zul'Farrak | Chief Ukorz Sandscalp | 4 | 10 |
| Zul'Farrak | Dustwraith | 1 | 1 |
| Zul'Farrak | Gahz'rilla | 3 | 8 |
| Zul'Farrak | Hydromancer Velratha | 5 | 4 |
| Zul'Farrak | Nekrum Gutchewer | 0 | 12 |
| Zul'Farrak | Sandarr Dunereaver | 0 | 2 |
| Zul'Farrak | Sandfury Executioner | 0 | 5 |
| Zul'Farrak | Sergeant Bly | 0 | 11 |
| Zul'Farrak | Shadowpriest Sezz'ziz | 0 | 10 |
| Zul'Farrak | Theka the Martyr | 3 | 6 |
| Zul'Farrak | Witch Doctor Zum'rah | 3 | 7 |
| Zul'Farrak | Zerillis | 2 | 4 |
| Zul'Gurub | Bloodlord Mandokir | 0 | 23 |
| Zul'Gurub | Enchants | 0 | 13 |
| Zul'Gurub | Gahz'ranka | 1 | 4 |
| Zul'Gurub | Gri'lek | 1 | 2 |
| Zul'Gurub | Hakkar | 0 | 16 |
| Zul'Gurub | Hazza'rah | 1 | 2 |
| Zul'Gurub | High Priest Thekal | 0 | 17 |
| Zul'Gurub | High Priest Venoxis | 0 | 15 |
| Zul'Gurub | High Priestess Arlokk | 1 | 14 |
| Zul'Gurub | High Priestess Jeklik | 0 | 16 |
| Zul'Gurub | High Priestess Mar'li | 0 | 15 |
| Zul'Gurub | Jin'do the Hexxer | 1 | 21 |
| Zul'Gurub | Jinxed Hoodoo Pile | 0 | 10 |
| Zul'Gurub | Muddy Churning Waters | 0 | 1 |
| Zul'Gurub | Renataki | 1 | 2 |
| Zul'Gurub | Wushoolay | 1 | 2 |
