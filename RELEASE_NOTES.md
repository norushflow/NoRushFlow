# NoRushFlow 1.3.0

New (Retail):

- **NoRushFlow UI**: one compact HUD, always on, with its own Edit Mode layout "NoRushFlow". Flat dark plates with cut corners, thin rims, Aurora Gold as the only accent and Fira Sans Condensed (SIL Open Font License 1.1; Korean and Chinese keep the game font). Flat player, target, group and raid frames (group cards in one column of five, raid grows to the left; fine-tune with `/nrf ui kompakt group`), own cast bars, quieter action bars, compact chat, quest tracker and minimap area. The minimap button bar sits above the map with an Omniumfoliant button. There is no switch and no design choice any more.
- **Layout**: `/nrf setup` (or `/nrf ui kompakt layout`) builds the layout "NoRushFlow" for your screen and asks to reload the UI. An older setup layout of the same name is replaced; a layout called "Aurora Kompakt" keeps working. Your other layouts are never modified.
- **Layout check**: after login, a specialization switch and every loading screen (dungeon, portal) NoRushFlow offers to load the layout "NoRushFlow" if another one is active. One click switches the layout and reloads; never in combat; "Later" changes nothing.
- **Bags**: own bag window that replaces Baganator and Syndicator: backpack, bank, warband bank and guild bank sorted by category, with search, item level on gear, a Characters tab and per-character counts in tooltips. Baganator and Syndicator stay in charge when loaded; Blizzard's bags remain the fallback. `/nrfbags` toggles the window.

Fixes (Retail):

- "MultiBarRight:SetScale(): Scale must be > 0" on characters or specializations whose active layout is not "NoRushFlow" (see the layout check above).
- Blizzard alerts no longer raise "Cannot anchor to a region dependent on it".
- Bag window: follow-up errors from the new look are gone.
- New texts are translated for all locales. Internal clean-up of unused code paths; looks and behavior are unchanged.

## Known limitations

- Retail only; Forever is unchanged.
- On the first login of a character or specialization that is not yet on the layout "NoRushFlow", Blizzard can report "MultiBarRight:SetScale(): Scale must be > 0" once, before the dialog appears. It does not come back after the layout has been loaded. The error is raised by Blizzard's own settings load, before add-ons can switch layouts. If you answer "Later", it can still occur on that character until the layout is loaded.
- Not yet tested with real players: group play beyond the test raid, and level-90 follow-up tests of the rotations.
- Translations of the new texts are machine-assisted.
