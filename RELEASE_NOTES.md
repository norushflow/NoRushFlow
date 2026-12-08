# NoRushFlow 1.3.0-beta.3

Aurora Kompakt, continued (Retail, optional preset):

- New look language: flat dark plates with cut corners, thin rims and Aurora Gold as the only accent, Fira Sans Condensed across the HUD, the menus and the bag window (Latin and Cyrillic; Korean and Chinese keep the game font).
- Bag window redesigned: cut-corner frame and tabs, octagonal item icons with a thin quality ring, gold category lines, a gold tooltip listing every character's gold and the warband bank.
- Chat: own plates for the window, tabs and input line (the first tab starts where the slanted corner ends, the input line is as wide as the window), smooth drawn symbols for menu, channels, contacts, voice and scrolling, a larger friends count.
- Action bars: flat dark slots with a neutral hairline, square cooldown swipe, quiet highlights (no gold frame). The extra action button and zone ability buttons wear the same look. Blizzard's round assisted-combat glow is unchanged.
- Group cards without a frame line, with the name always below the class colour strip. The raid grid hangs from the same anchor. Fine-tune it with `/nrf ui kompakt group` (`left`, `right`, `up`, `down` plus a number, `reset`); without a number it shows the offset and the position.
- Quest tracker: right edge in line with the minimap, drawn minus/plus symbols for the fold buttons.
- Minimap area: the dungeon transmog field is as wide as the minimap, the button bar and its buttons are plates, the FPS text sits in the top left corner, the default tooltip place comes from the layout, a thin life line on unit tooltips.
- Setup window: only "Aurora" and "Aurora Kompakt" remain; Gold is the accent colour of Aurora Kompakt.
- `/nrf ui kompakt debug buttons` lists the skin state of the action buttons for bug reports.

Fixes:

- Blizzard alerts no longer raise "Cannot anchor to a region dependent on it" (AlertFrames).
- "MultiBarRight:SetScale(): Scale must be > 0" came from older "Aurora Kompakt" layout copies; the game now tells you at login ("Layout veraltet") and `/nrf ui kompakt on` rebuilds the layout.
- Bag window: follow-up errors from the new look (sublevel, free slots text) are gone; a failing decoration no longer stops the bag window.
- Switching specialization: the Edit Mode layout of the new specialization is checked again when it arrives late. If it is not set up, a "Reload UI" dialog (click only) appears, in combat only a hint, the question after combat.

## Known limitations

- Beta, Retail only; Forever is unchanged. Parts of Aurora Kompakt are tested only in a stand-in test setup, not in every game situation (extra action button, spec switch with a real layout change); feedback is welcome.
- After updating, run `/nrf ui kompakt on` once and click "Reload UI" so the layout is rebuilt with the current positions.
- The Aurora Kompakt layout is built from the layout of your screen; on an unknown screen resolution the preset loads without its own layout.
- The group column default is tuned for one screen; use `/nrf ui kompakt group` to move it.
- No enemy nameplate or diamond bullets in the quest tracker as in the reference picture.
- Translations of the new texts are machine-assisted.
