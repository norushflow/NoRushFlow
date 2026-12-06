<p align="center"><img src="docs/logo.png" alt="NoRushFlow logo" width="420"></p>

One addon for **World of Warcraft Retail and Forever**. NoRushFlow combines the four Buddy addons and detects your client at startup. Menus use the Aurora design. Each client keeps its own HUD, unit frames, party and raid frames and Edit Mode layouts.

## Features

- **Aurora everywhere (Retail):** Blizzard windows, tooltips, Baganator and Zygor (with ZygorRetailSkin) use the Aurora design. "Aurora Dark" is selectable in `/nrf setup`. Vendor windows show two pages side by side.
- **Aurora menus:** gradient windows with matching buttons, check boxes, input fields and tooltips. Open the main menu with `/nrf`.
- **Client HUD:** can be disabled with `/nrf ui off`. The other tools stay active.
- **Tools in both clients:** character overview, action bar templates, damage and healing meter, transmog.
- **Retail:** Delves companion and Omnium role presets.
- **Forever:** profession mail and consumable bars.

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

## NoRushFlow in WoW Retail

German client.

![HUD in a dungeon with party frames and damage and healing meter](docs/retail-hud.jpg)

| Main menu | Omnium role presets |
| --- | --- |
| ![Main menu with action bar templates](docs/retail-menu.png) | ![Omnium role presets](docs/retail-omnium.png) |

![Damage and healing meter](docs/retail-meter.png)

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
- Retail: `/nrf delves`, `/nrf omnium`
- Forever: `/nrf mail`, `/nrf consumables`

The previous Buddy slash commands still work as aliases.

## Moving from the Buddy addons

1. Keep AzerothBuddy and AzerothBuddyUI (Retail) or ForeverBuddy and ForeverBuddyUI (Forever) enabled. Enable NoRushFlow and log in with each character whose settings you want to move.
2. Log out or `/reload` once to save the imported settings. Then disable the old pair and `/reload` again. An old addon keeps control of its features while it is loaded.

WoW only exposes saved settings of loaded addons. For a character whose old addon is already disabled, enable it again for the first login. Existing NoRushFlow settings take priority. The Edit Mode layout is called `NoRushFlow`. Layouts still named `AzerothBuddyUI` or `ForeverBuddyUI` keep working and are renamed the next time you run `/nrf setup`.

## Fonts

The package ships Inter SemiBold (SIL Open Font License 1.1, see `Shared/Media/OFL-Inter.txt`) for both clients.
