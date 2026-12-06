# NoRushFlow 1.3.0-beta.1

Bags (Retail):

- New own bag window that replaces Baganator and Syndicator: backpack, bank, warband bank and guild bank in one window, sorted by category (new, armor, weapons, consumables, materials, recipes, quest, junk, other), with search.
- Item level shown on wearable gear only, large and easy to read.
- Characters tab: look at the bags and banks of your other characters; item tooltips show how many you own on each character, in the warband bank and in the guild bank.
- The window grows to the left and sits above the damage meter; item tooltips appear above the window.
- Can be switched off under menu › UI options (needs /reload). Baganator and Syndicator stay in charge when they are loaded. Blizzard's bags remain the fallback.
- `/nrfbags` toggles the window, `/nrfbags debug` writes a log for bug reports.

## Known limitations

- Beta: Retail only; Forever follows later.
- In combat the window cannot be built or opened; Blizzard's bags stay open and a hint line appears.
- Moving items between categories is not possible; categories are fixed.
- Guild bank and other characters are shown as read-only views of the last visit.
- Translations of the new menu entry are machine-assisted.
