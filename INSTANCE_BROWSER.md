# Dungeon and raid selection — 0.19.42

Boss selection no longer locks a rectangular highlight. The selected single portrait has no rectangular hover texture; its rare dragon decoration is preserved. The blue viewport anchors 18 pixels from both main-window sides, with column and single-portrait positions computed from the available width.

Bank Security dismisses on navigation and on mouse, wheel or user text-input interactions in addon-owned widgets, including native dropdown children. Its own controls and toggle are excluded. Background refreshes and programmatic input updates do not dismiss it. This affects panel visibility only, not bank accounting or ledger data.

Wager-card hover uses a low-opacity highlight over the blue card rather than a strong gold fill. Card titles are centered. Item-drop titles and invitations use the agreed boss name (for example, `Item Drop: What will Shadow Hunter Vosh'gajin drop?`). Once a boss is selected in an item-drop wager, its detail view displays only that boss, with a centered full name and the native rare border when applicable. The creation browser still offers the full instance roster. Participant name, payment and readiness columns are centered on the same row baseline.

Active Bets is the home view, including when no bets exist. A single dice/plus tab on the left opens New Bet. The slim brown Favorites-style header shows live/total counts and collapses/expands the overview; from another page it returns to the overview. Normal minimap/slash opening returns home, while explicit wager-detail actions keep opening their intended details. The main canvas is black. Empty/finished overview cards use offline gray, and open wagers use friends-list blue. Cards highlight on mouseover and open details when clicked anywhere; there is no separate Details button. Completion/cancellation routes also return to the overview.

Only the boss portrait scroll viewport has a blue background; the surrounding window stays black. Instance-name headings and known non-creature loot containers are filtered both when boss lists are loaded and when an older cached list is displayed. Existing wager agreements are not rewritten. The obsolete standalone Solo Test Mode and its settings entry have been removed.

Related wings stay together: Lower/Upper Blackrock Spire, Living/Undead Stratholme, all Dire Maul wings and all Scarlet Monastery wings. Each family is positioned by its best level match, so grouping takes priority over sorting individual wings by level. The rule and result text is hidden while the instance-card selection is open.

Instance-based bets now begin with Dungeons or Raids, then a scrollable two-column card list. Selecting a card opens that instance's boss/prediction view. The header allows changing the instance or clearing its saved boss progress. Other bet types and Active Bets hide this browser.

The catalog check also found that Sunken Temple had aliases but no actual roster. Its named encounters and dedicated loot are now imported from the same journal snapshot, so it remains selectable rather than silently disappearing from the card list. The aggregate Altar Bosses heading is not imported as a creature.

Level ranges are an offline factual snapshot of the installed ForeverDungeonJournal 3.0.8. No other addon is queried. Dungeons whose ranges include the player's level come first, followed by lower-level dungeons nearest that level, then higher-level ones. Within matching ranges, higher minimum levels come first. At level 60, endgame dungeons lead the list. All dungeons remain accessible. The current raid list is Hyjal Summit, Barrow Deeps, Onyxia's Lair.

## Stratholme and saved kills

The source lists contain 12 Living and 8 Undead encounters. The user's saved variables contained kills for every Undead encounter; Living had a later explicit progress reset. This explained the empty Undead view. Loot browsing now retains all encounters in each wing and labels old kills DOWN. Their loot remains viewable; creating a bet for a DOWN boss requires explicitly clearing progress for a fresh run. Series/readiness still use only remaining encounters. No saved data is silently erased.

## Rare portraits

Rare bosses use the native Blizzard silver dragon atlas `UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver`. A native legacy rare-frame texture is the fallback. The overlay follows the existing rare metadata and is cleared when pooled buttons are reused for ordinary bosses. There is no dependency on the journal's custom dragon image.

## Card images

Where a matching native LFG illustration exists in the client, the browser uses it. It probes the native path before use. Other cards have a native stone background and a boss portrait. Images from other addons are not copied.

For new Forever instances, own in-game screenshots can be used as card art:

1. Capture the dungeon/raid entrance or a representative room, preferably with the interface hidden.
2. Crop to a landscape image, for example 512 × 256 pixels. Export as an uncompressed 24-bit RGB or 32-bit RGBA TGA.
3. Store the file inside `Gamble/Media/Instances/`, for example `ShapersTerrace.tga`.
4. Add its mapping after `GambleInstanceCatalog` is declared in `InstanceCatalog.lua`, or use the `customArt` table in its opening declaration:

```lua
GambleInstanceCatalog.customArt["Shaper's Terrace"] = "Interface\\AddOns\\Gamble\\Media\\Instances\\ShapersTerrace.tga"
GambleInstanceCatalog.customArt["Hyjal Summit"] = "Interface\\AddOns\\Gamble\\Media\\Instances\\HyjalSummit.tga"
```

Only add mappings for files actually present. Use the actual addon folder name if it differs from Gamble. Custom art takes priority over native illustrations. Ship the images with the addon. Newly added image files may require a full game restart; editing Lua mappings requires a reload.
