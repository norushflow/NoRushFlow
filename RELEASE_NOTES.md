# NoRushFlow 1.2.0-beta.3

All of the following is new since beta.2; everything from beta.2 stays.

Retail and Forever:

- Rotation: the macro compiler and the sequence store are separate modules, outdated add-on macros (NRFRot/BuddyRot only) are rewritten once on load. Behavior stays the same.
- Shared modules for Transmog, Characters (filter, sort, item level), the setup display rules, the start-up detection and the ring menu. Fewer copies between the two clients.
- Old add-on commands are gone: only `/nrf` remains. Data of the old add-ons is still imported.
- Ring menu: the **Macros** entry opens the macro window; cooldown swirls with remaining time on the ring icons (spells, items, toys, housing teleport).
- Item level of the characters is recorded and kept correctly.

Retail:

- The bag bar at the bottom right can be hidden (menu › UI options, on by default). The bags still open with B.
- Ring menu: a **Teleport home** entry; inside the housing zone the same entry returns you.

## Known limitations

- Beta: Demon Hunter Havoc and Vengeance are still in progress; level-90 retests (Rogue, Monk, Evoker, Demon Hunter) are pending.
- Some Forever functions are not yet tested in game: Transmog, the menu after the command cleanup, setup, ring (including cooldowns), start-up and the rotation brand values.
- Translations are machine-assisted and under review; wording may still change.
- Casting works by key press only; a mouse click on the macro casts nothing.
- Action bar add-ons other than Blizzard's are used at your own risk: Bartender4, Dominos and ElvUI are untested, Ellesmere UI is not supported.
- Evoker empower spells are untested; some spell IDs are not yet verified against the client.
