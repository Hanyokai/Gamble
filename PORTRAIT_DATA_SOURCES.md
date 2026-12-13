# Boss portrait data

All portrait artwork is rendered by the installed World of Warcraft client.
No image files or runtime data are loaded from another addon. No in-game HTTP
requests are made.

## Sources

- Classic identifiers and model IDs: [CMaNGOS classic-db](https://github.com/cmangos/classic-db),
  `Full_DB/ClassicDB_1_12_1_z2815.sql.gz`, licensed GPL-3.0.
  [License text](https://www.gnu.org/licenses/gpl-3.0.html).
  This is legacy client/world data, not a guarantee of current Forever appearance.
- Forever NPC identifiers and available display IDs:
  [EverlookDB NPC export](https://everlookdb.com/downloads/npcs.json),
  build 1.60.1.71346. [Credits and licenses](https://everlookdb.com/credits.html).
  Custom creature names/IDs can include EG Link observations (CC BY 4.0).
  Only matching names and IDs were selected; ambiguous names are not guessed.
  Attribution: EverlookDB / Efficient Games EG Link. Records were filtered and
  converted into a per-instance Lua lookup.
- Native WoW encounter journal and NPC models remain runtime fallback sources.

Reproduce the read-only source audit using `tools/audit-gamble-portraits.py`.
The addon includes only identifiers for its own listed bosses, not source dumps.

## Coverage

336 entries across 35 instance lists: 291 fixed display IDs, 22 non-creature
loot groups/containers (shown with a chest icon), 23 unresolved creature entries.
Grouped encounters use the first explicitly named member's verified appearance.
No boss list, combat tracking, loot table or payment logic was changed.

The unresolved rows below have no fixed verified display ID in these sources.
They use native WoW lookup, at most three model attempts per request, and can
learn the appearance when the corresponding NPC is targeted or moused over.
This does not guarantee that the current client will expose every model.
`/gamble portraits` reports recorded lookup/render failures without login spam.

| Instance | Entry | NPC ID | Status |
| --- | --- | --- | --- |
| Blackrock Depths | Coren Direbrew | 23872 | missing |
| City of Dalaran | Arcane Anomaly | 245999 | missing |
| City of Dalaran | Atrexis the Grave Knight | 247126 | missing |
| City of Dalaran | Fel Ancient | 246003 | missing |
| City of Dalaran | Lyn the Ignored | 247032 | missing |
| City of Dalaran | Mana Devourer | 246008 | missing |
| City of Dalaran | Mana Wraith | 246931 | missing |
| City of Dalaran | Shade of the Archmage | 246020 | missing |
| City of Dalaran | Unstable Sentinel | 246017 | missing |
| Excavation Site: Wetlands | Relic Guardian | 260326 | missing |
| Excavation Site: Wetlands | Saltspine | 260322 | missing |
| Excavation Site: Wetlands | Shadetooth | 260325 | missing |
| Hall of Thanes | Durgen Dirgehammer | 261319 | missing |
| Hall of Thanes | Faldrim Anvilmar | 261306 | missing |
| Hall of Thanes | Magmatus | 261316 | missing |
| Hall of Thanes | Plunder | 261311 | missing |
| Ruins of Lordaeron | Bjork | 256097 | missing |
| Ruins of Lordaeron | Lordaeron Captain | 255699 | missing |
| Ruins of Lordaeron | Rath'mael | 250657 | missing |
| Ruins of Lordaeron | The Abandoned | 250631 | missing |
| Ruins of Lordaeron | The Baron | 250660 | missing |
| Ruins of Lordaeron | Viktor the Vile | 256035 | missing |
| Ruins of Lordaeron | Witherfang | 250483 | missing |

These remaining IDs must be confirmed from the installed client or another
verifiable source before claiming complete static coverage. Do not substitute
similar-looking creatures.

Game artwork, names and identifiers belong to Blizzard Entertainment.
