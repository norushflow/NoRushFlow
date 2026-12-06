# NoRushFlow 1.2.0

Rotation (Retail):

- New default rotations for all 40 specs as macro blocks (damage, tank, healing): one key press on the action bar slot holding the rotation macro casts the next block. The key binding is set up automatically.
- Some presets use the one-button assistant where it is stronger (for example Shadow, Fire, Demonology).
- The rotation editor shows every spell of each block and keeps your own sequences when you switch presets.
- Evoker: empower spells are included.

Ring menu:

- New **Teleport home** entry (Retail); inside the housing zone the same entry returns you.
- New **Macros** entry opens the macro window.
- New cooldown swirls with remaining time on the ring icons (spells, items, toys, housing teleport), Retail and Forever.

Languages:

- All WoW languages: French, Spanish (Spain and Mexico), Italian, Brazilian Portuguese, Russian, Korean, Simplified and Traditional Chinese. The translations were reviewed with ChatGPT.

Menus and windows:

- Windows and buttons adapt to long texts (smaller button font, wider labels, wrapped checkboxes).
- The bag bar at the bottom right can be hidden (Retail, menu › UI options, on by default). Bags still open with B.

Talking head (Retail):

- Only the spoken text line with a shadow, without box, frame or portrait; the voice-over keeps playing. `/nrfkopf` shows a test line.

Characters:

- The item level in the character list is recorded and kept correctly.

Other:

- The old add-on commands (`/ab`, `/fb` and so on) are gone; only `/nrf` remains. Data of the old add-ons is still imported.
- New: `/nrf taint` switches Blizzard's taint log on for developers, `/nrf taint off` switches it off.
- Outdated rotation macros are rewritten once on load.

## Known limitations

- Not all level-90 classes (Rogue, Monk, Evoker, Demon Hunter) are tested yet.
- Demon Hunter Havoc and Vengeance are still in progress.
- Casting works by key press only; a mouse click on the macro casts nothing.
- Action bar add-ons other than Blizzard's are used at your own risk: Bartender4, Dominos and ElvUI are untested, Ellesmere UI is not supported.
- Evoker empower spells and shapeshifting in combat are untested; some spell IDs are not yet verified against the client.
