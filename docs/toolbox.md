# Level equipment selection

The work truck opens after hero and difficulty selection, before the loading card. Direct City entry also opens it.
Checkpoint retries keep the selection. Starting a fresh campaign offers the toolbox again.

Use arrows, WASD, the D-pad or left stick to highlight an item. Click OK to equip the highlighted item, or click
a card directly. OK shows the active dialogue confirmation symbol. Enter, Space, the south face button and Start
also confirm. Escape or B returns to the preceding menu. A direct launch returns to the title.

## Add a level

Map its direct initializer to its number in `entries` and offer the same choice at the campaign boundary.
Odd levels default to selection. Even levels skip it. Set a numbered boolean in
[the catalog](../data/toolbox.json) under `level_overrides` to change that policy.
Level 2 keeps the shared BFP sequence. Diagnostic checkpoints and automated launch verification bypass the menu.

## Add an item

1. Register supported gameplay and ownership in the combat bundle and its generator first.
2. Add an ordered catalog row with the combat ID, hero ID, short label and aim pose prefix.
   Optional `levels` restricts eligibility. The first eligible row is highlighted by default.
3. Supply a transparent 256-pixel square portrait named after the ID in `assets/ui/toolbox`.
   Register matching standing, planted and airborne poses for every costume. Keep body animation keyed to the hero.
4. Check special compatibility, sound and HUD bindings. Current starter sounds follow the hero.
   Add distinct bindings before introducing an item that requires different sounds or mechanics.
5. Run the toolbox, difficulty, title and City launch tests. Verify both input paths, checkpoint retention,
   muzzle registration and the packaged artwork. The test catalog exercises additional slots only in memory.

Only the two existing hero-specific starters are currently selectable.
