<p align="center"><img src="docs/logo.png" alt="NoRushFlow logo" width="420"></p>

One addon for **World of Warcraft Retail and Forever**. NoRushFlow detects your client at startup. Each client keeps its own interface and layout.

## Retail UI preview

The **NoRushFlow UI** in [v1.3.0-beta.5](https://github.com/norushflow/NoRushFlow/releases/tag/v1.3.0-beta.5) is the existing Aurora Compact layout under one name. The beta has one Retail layout rather than a theme picker. WoW Forever keeps its own interface. These screenshots show the **Retail beta**, not the stable download.

![Retail beta dungeon with the compact HUD and party frames](docs/retail-preview/retail-dungeon-hud.jpg)

| Radial shortcuts | Raid frames and settings |
| --- | --- |
| ![Open radial menu](docs/retail-preview/retail-radial-menu.jpg) | ![Raid frame preview and NoRushFlow settings](docs/retail-preview/retail-raid-and-settings.jpg) |

## What you can do

- **Both clients:** check your characters and rested XP, organize action bar templates, use radial shortcuts and edit spell sequences.
- **Retail:** compact HUD, party and raid frames, Delves companion recommendations and Omnium role presets.
- **Forever:** retains its client-specific HUD, profession mail and consumable bars.

[CurseForge](https://www.curseforge.com/wow/addons/norushflow) · [Wago](https://addons.wago.io/addons/norushflow) · [GitHub releases](https://github.com/norushflow/NoRushFlow/releases)

## Rotation

![Rotation editor next to the spellbook](docs/rotation-editor.jpg)

- Default sequences for all 40 Retail specializations and 27 Forever talent trees, with cooldown steps and healing sequences.
- Retail: Blizzard's Single-Button Assistant is its own step in the damage sequence when available.
- Defaults grow as you learn spells and follow talent changes. Edited sequences keep your settings.
- Searchable spell list, repeat counts, once per target, mouseover per spell, restart off, after combat or on target change.

Open your spellbook and click **Rotation**, or type `/nrf rotation` outside combat. Drag the character macro onto your action bar. Each press advances the sequence. Default sequences are starting points, not verified optimal priorities.

On Retail the default sequences are macro blocks and are cast with the keyboard key of the action bar slot that holds the macro. Clicking the macro with the mouse casts nothing. Blizzard's action bars are supported; Bartender4, Dominos and ElvUI are untested and other bar add-ons are not supported: use them at your own risk.

![Sequence list](docs/rotation-list.jpg)

The editor is also available as the standalone addon [BuddyRotation](https://github.com/norushflow/BuddyRotation) ([CurseForge](https://www.curseforge.com/wow/addons/buddyrotation) · [Wago](https://addons.wago.io/addons/buddyrotation)).

## NoRushFlow in WoW Forever

German client.

![Forever HUD in combat with consumable bars and damage meter](docs/forever-combat.jpg)

The guide window at the bottom left belongs to Zygor, a separate addon.

![Rotation window next to the Forever spellbook](docs/forever-rotation.jpg)

| One-button setup | Consumable bars below the player frame |
| --- | --- |
| ![Setup window](docs/forever-setup.png) | ![Consumable bars](docs/forever-consumables.png) |

## Install

Download the ZIP from [Releases](https://github.com/norushflow/NoRushFlow/releases), extract the `NoRushFlow` folder into your client's `Interface/AddOns` directory and enable it. The same ZIP works in both clients.

## Commands

`/nrf help` lists the commands for your client.

- Both clients: `/nrf setup`, `/nrf ui`, `/nrf chars`, `/nrf bars`, `/nrf meter`, `/nrf transmog`, `/nrf rotation`
- Retail: `/nrf delves`, `/nrf omnium`. Use `/nrf help` for the commands in your installed build.
- Forever: `/nrf mail`, `/nrf consumables`

## Fonts

The package ships Inter SemiBold (SIL Open Font License 1.1, see `Shared/Media/OFL-Inter.txt`) for both clients and, for the compact Retail layout, Fira Sans Condensed Medium (SIL Open Font License 1.1, see `Retail/Media/OFL-FiraSansCondensed.txt`).
