<p align="center"><img src="docs/logo.png" alt="NoRushFlow logo" width="420"></p>

One addon for **World of Warcraft Retail and Forever**. NoRushFlow detects your client at startup. Each client keeps its own interface and layout.

## The NoRushFlow UI for Retail

The **NoRushFlow UI** in [v1.3.0](https://github.com/norushflow/NoRushFlow/releases/tag/v1.3.0) is the existing Aurora Compact layout under one name. Retail now has one layout rather than a theme picker. WoW Forever keeps its own interface.

![Retail dungeon with the compact HUD and party frames](docs/retail-preview/retail-dungeon-hud.jpg)

| Radial shortcuts | Raid frames and settings |
| --- | --- |
| ![Open radial menu](docs/retail-preview/retail-radial-menu.jpg) | ![Raid frame preview and NoRushFlow settings](docs/retail-preview/retail-raid-and-settings.jpg) |

## What you can do

- **Both clients:** check your characters and rested XP, organize action bar templates, use radial shortcuts and edit spell sequences.
- **Retail:** compact HUD, party and raid frames, Delves companion recommendations and Omnium role presets.
- **Forever:** retains its client-specific HUD, profession mail and consumable bars.

[CurseForge](https://www.curseforge.com/wow/addons/norushflow) · [Wago](https://addons.wago.io/addons/norushflow) · [GitHub releases](https://github.com/norushflow/NoRushFlow/releases)

## Rotation

![New NoRushFlow rotation editor alongside the Death Knight spellbook in WoW Retail](docs/retail-preview/retail-rotation-editor.jpg)

- Default sequences for all 40 Retail specializations and 27 Forever talent trees, with cooldown steps and healing sequences.
- Retail: Blizzard's Single-Button Assistant is its own step in the damage sequence when available.
- Defaults grow as you learn spells and follow talent changes. Edited sequences keep your settings.
- Searchable spell list, repeat counts, once per target, mouseover per spell, restart off, after combat or on target change.

Open your spellbook and click **Rotation**, or type `/nrf rotation` outside combat. Drag the character macro onto your action bar. Each press advances the sequence. Default sequences are starting points, not verified optimal priorities.

On Retail the default sequences are macro blocks and are cast with the keyboard key of the action bar slot that holds the macro. Clicking the macro with the mouse casts nothing. Blizzard's action bars are supported; Bartender4, Dominos and ElvUI are untested and other bar add-ons are not supported: use them at your own risk.

The editor is also available as the standalone addon [BuddyRotation](https://github.com/norushflow/BuddyRotation) ([CurseForge](https://www.curseforge.com/wow/addons/buddyrotation) · [Wago](https://addons.wago.io/addons/buddyrotation)).

## NoRushFlow in WoW Forever

**Forever UI preview (English client).** These screenshots are from a development build. The layout and features available in the current download may differ.

![Forever gameplay HUD with health, mana, and ability icons](docs/forever-preview/forever-hud.jpg)

| Ring Menu | Rotation editor |
| --- | --- |
| [![Ring Menu open over the gameplay HUD](docs/forever-preview/forever-ring-menu.jpg)](docs/forever-preview/forever-ring-menu.jpg) | [![Rotation editor beside the spellbook](docs/forever-preview/forever-rotation.jpg)](docs/forever-preview/forever-rotation.jpg) |

| Character overview | Backpack |
| --- | --- |
| [![Character overview with classes, professions and rested XP](docs/forever-preview/forever-characters.jpg)](docs/forever-preview/forever-characters.jpg) | [![Backpack with items grouped by category](docs/forever-preview/forever-bags.jpg)](docs/forever-preview/forever-bags.jpg) |


## Install

Download the ZIP from [Releases](https://github.com/norushflow/NoRushFlow/releases), extract the `NoRushFlow` folder into your client's `Interface/AddOns` directory and enable it. The same ZIP works in both clients.

## Commands

`/nrf help` lists the commands for your client.

- Both clients: `/nrf setup`, `/nrf ui`, `/nrf chars`, `/nrf bars`, `/nrf meter`, `/nrf transmog`, `/nrf rotation`
- Retail: `/nrf delves`, `/nrf omnium`. Use `/nrf help` for the commands in your installed build.
- Forever: `/nrf mail`, `/nrf consumables`

## Fonts

The package ships Inter SemiBold (SIL Open Font License 1.1, see `Shared/Media/OFL-Inter.txt`) for both clients and, for the compact Retail layout, Fira Sans Condensed Medium (SIL Open Font License 1.1, see `Retail/Media/OFL-FiraSansCondensed.txt`).
