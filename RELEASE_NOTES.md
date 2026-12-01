# NoRushFlow 1.0.3

Retail and Forever:

- New font: Inter SemiBold for the menus, the HUD and the replaced default fonts. It includes Cyrillic, so Russian names and chat text can be shown, and Russian clients now use it too. Inter is wider than the previous font.
- Raid frames: every raid slot now has a fixed place, in rows of five. Members who join during combat appear at once in their place; only the size adjusts after combat.

Retail:

- Minimap button bar: map pins and waypoints (for example from Zygor) are no longer collected as addon buttons.
- NoRushFlow preset: the extended name and nameplate options from 1.0.2 are removed again; the preset sets the same nameplate options as before.

# NoRushFlow 1.0.2

Retail and Forever:

- Rotation editor: spells under "Extra for your action bar" can now be dragged onto an action bar (not in combat).
- While editing a saved sequence, drag the new icon next to its name straight onto an action bar. Unsaved sequences show "Save first".
- While you drag, the editor and the open spellbook turn see-through and step behind the action bars, then return to normal.
- `/nrf rotation vorlage check` no longer reports healing spells borrowed from the healer specialization as missing. Spells learned at a higher level are listed as coming later, and unknown spell IDs are listed separately.
- BuddyReport can now follow the look of the NoRushFlow menus.

Retail, NoRushFlow preset:

- "Apply NoRushFlow preset" in the setup now also sets the name display and many more nameplate options. This is new and not fully verified in game yet, including the threat display and the effects shown on enemies and friendly players. Check your nameplate options after applying the preset.

Retail, Blizzard window skin:

- Settings window: the labelled "Close" button is a normal button at the bottom again, instead of being turned into an X at the top right.

# NoRushFlow 1.0.1

Retail:

- New design "Gold" next to Aurora and Aurora Dark: flat charcoal surfaces with a single gold accent (the swing-timer yellow), a slim gold edge under buttons and a gold line on top of windows. Choose it in `/nrf setup`, then /reload. Applies to menus and, unless the Blizzard skin is off, to Blizzard windows.

# NoRushFlow 1.0.1-beta.3

Retail, Blizzard window skin (Aurora and Aurora Dark):

- Confirmation dialogs: the text no longer runs into the title band, and the buttons use the Aurora style.
- Maximise and minimise buttons (spellbook and other windows) have an Aurora arrow instead of the red template.
- Guild side tabs and profession buttons no longer show a small square on their icons, and their selection and hover frames fit the button.
- Warband campsites: the preview pictures no longer disappear shortly after opening.

Retail and Forever:

- The setup now disables an active standalone BuddyRotation, because NoRushFlow includes the rotation. A chat message says so; the change applies after /reload.

# NoRushFlow 1.0.1-beta.2

- Forever: extended default rotations for most classes with more learned damage spells, for example Slice and Dice for Rogues and Execute for Warriors.
- Retail: fixed Fire Blast in the Mage starter rotation and Unstable Affliction in the Affliction rotation.
- New in the rotation editor: "Extra for your action bar" lists up to six learned spells worth their own key, such as interrupts, defensives and crowd control.
- The open rotation editor now follows level ups and talent changes.
- Retail: the NoRushFlow Edit Mode layout is selected again after a specialization change (can be turned off in the UI options).
- Retail: removed the shaded boxes around the talent and spellbook window.
- Tooltips now use the bundled Barlow font.

# NoRushFlow 1.0.1-beta.1

- Restored the UI options in the /nrf menu: raid preview and a switch for NoRushFlow group and raid frames (new on Retail).
- New logo in the menu and setup window.
- The rotation editor now lists only upcoming spells of the sequence you are editing.
- Fixed: the bundled Barlow font was missing from the GitHub download.
- Removed unused graphics.
