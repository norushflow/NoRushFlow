# NoRushFlow 1.3.0-beta.5

Retail: one UI.

- The compact UI (formerly "Aurora Kompakt") is now the only Retail UI and is called "NoRushFlow". There is no switch, no design choice in /nrf setup and no "off" command any more. Colors: Aurora gold, font: Fira.
- The Edit Mode layout is named "NoRushFlow". Setup (or /nrf ui kompakt layout) builds it and asks to reload the UI. An older setup layout of the same name is replaced; a layout named "Aurora Kompakt" keeps working. Your other layouts are never modified.
- After login, a specialization switch and every loading screen, NoRushFlow offers to load the layout "NoRushFlow" if another one is active (one click switches the layout and reloads; never in combat; "Later" changes nothing).
- New texts are translated for all locales. Internal clean-up of unused code paths; looks and behavior are unchanged.

## Known limitations

- Beta, Retail only; Forever is unchanged.
- On the first login of a character or specialization that is not yet on the layout "NoRushFlow", Blizzard can report "MultiBarRight:SetScale(): Scale must be > 0" once, before the dialog appears. It does not come back after the layout has been loaded. The error is raised by Blizzard's own settings load, before add-ons can switch layouts.
- If you answer "Later", the error can still occur on that character until the layout is loaded.
