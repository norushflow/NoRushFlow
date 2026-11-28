# NoRushFlow 0.1.1

- Updated default rotations for 40 Retail specializations and 27 Forever talent trees. Learned cooldowns appear as individual steps, and Retail damage rotations include Blizzard's Single-Button Assistant when available.
- Default rotations refresh when talents or loadouts change. They display active replacement spells and skip attacks replaced by passive talents.
- Added more talent choices to the default sequences, including Boomstick for Survival Hunters in Retail and Death Mark for Subtlety Rogues in Forever.
- Default healing rotations use friendly mouseover, then a friendly target, then the player. Edited rotations keep their saved settings.

# NoRushFlow 0.1.0

- Combined the four Buddy addons in one package with automatic Retail and Forever selection.
- Retained the client-specific in-game HUDs and Edit Mode layouts. Addon menus use the NoRushFlow Aurora palette.
- Refined the Aurora menu design: gradient windows with an aurora line, flat Aurora buttons, and matching close buttons, check boxes, icons, input fields, tooltips and minimap ring without bronze or gold leftovers.
- Imported account and character settings from loaded legacy counterparts. Existing legacy addons retain ownership until disabled.
- Added the rotation editor to Retail and kept it in Forever. Retail can use Blizzard's Single-Button Assistant as a rotation step. The standalone BuddyRotation takes priority when loaded.
- Open setup with `/nrf setup` and the rotation editor with `/nrf rotation` in either client.
- Added standard rotations for every class and specialization. They fill in as spells are learned, follow specialization changes, cast ready cooldowns first and, in Retail, fall back to the Single-Button Assistant.
- Redesigned the rotation window in the Aurora style with a searchable spell list, mouse-wheel scrolling and compact step controls. It docks to the spellbook or covers its right page when space is short. The `/nrf` menu has a new Open rotation button.
- Forever consumable bars now start directly below the player frame unless a position is saved.
- Setup no longer lists screen resolutions and only warns on an unsupported screen. Forever now stops on unknown resolutions instead of applying the ultrawide layout.
- Flattened the character overview column headers and matched the Retail transmog badge to the footer bar.
