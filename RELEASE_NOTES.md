# NoRushFlow 1.5.0-beta.2

## Forever update

Setup opens once per character after this update. **Close it with X to keep your current positions.** Confirming a fresh setup backs up the shared positions and replaces the NoRushFlow layout. Both consumable bars return below the current character’s player frame. Other layouts stay intact. If another character already applied the same layout, the automatic setup only resets this character’s consumable bars.

## Cooldown Manager

- Choose **Cooldowns** in setup or UI options to put cooldowns between the player and target frames. The three action bars move above chat and stay dim during combat. Swing timers sit above the clock.
- **Automatic** sorts abilities already assigned by Blizzard. **My layout** follows your own assignments. Use **Show abilities** or `/nrf ui cdm` to see what the manager found.
- At low levels, the manager may have no core or utility abilities. Action bars stay in the centre until suitable abilities are available. Use `/nrf ui cdm off` to switch back at any time.

## Party, friends and navigation

- Party health now fills the area behind each name. The fill turns yellow below 60% and red at 40% or less. The lower bar keeps your chosen colour style. Preview with `/nrf ui raidtest 5` and close with `/nrf ui raidtest off`.
- Quiet mode adds a Friends button with an online count next to chat. Battle.net pop-ups are off by default. Turn them back on in **UI options**.
- The tracking button and mail indicator sit beside the minimap. Click the magnifying glass to open tracking.
- When Zygor supplies the matching item button, its action bar appears beside the compact instruction. The full guide remains available for steps that require other controls.

## Beta testing

Combat transitions, live parties, character switching and Zygor item steps still need in-game testing. A blocked action involving the pet or action bar was previously reported in combat. Please include your class, level and combat layout when reporting issues.
