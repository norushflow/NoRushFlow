# NoRushFlow

NoRushFlow combines the four Buddy addons in one World of Warcraft addon for Retail and Forever. It detects the client at startup. The Aurora palette is used in menus, while each client keeps its own HUD, unit frames, party frames, raid frames and Edit Mode layouts.

## Install the 0.1.0 test build

Extract the `NoRushFlow` folder into the client’s `Interface/AddOns` directory and enable it. The same ZIP works in both clients. Use `/nrf` to open the main menu in either client. `/nrf help` lists the commands for your client.

- Both clients: `/nrf setup`, `/nrf ui`, `/nrf chars`, `/nrf bars`, `/nrf meter`, `/nrf transmog`, `/nrf rotation`.
- Retail: `/nrf delves`, `/nrf omnium`.
- Forever: `/nrf mail`, `/nrf consumables`.

Open the rotation editor from the spellbook or with `/nrf rotation`. It stores sequences per character and creates character macros for the action bar.

The previous slash commands still work as aliases.

### Move your settings

1. Leave AzerothBuddy and AzerothBuddyUI enabled in Retail, or ForeverBuddy and ForeverBuddyUI in Forever. Enable NoRushFlow and log in with each character whose settings you want to move.
2. Log out or reload once to save the imported account and character settings. Disable the old pair in the AddOns list and enter `/reload`. While an old component is loaded, it retains control of its features.
3. Keep NRFRotation active if you prefer its standalone editor. NoRushFlow yields rotation control to it in Forever. The old addon ID and SavedVariables are retained for upgrades.

WoW only exposes the SavedVariables for loaded addons. A character whose legacy addon was already disabled can still import its settings by re-enabling the legacy addon for its first migration login. Existing NoRushFlow settings have priority. The Edit Mode layouts retain the existing names `AzerothBuddyUI` and `ForeverBuddyUI`.

Disable the optional HUD with `/nrf ui off`. Use `/nrf setup` to open the setup window again. The Buddy tools stay active. For each client, use `Media/Expressway.ttf` for the HUD font and `Media/Menu/Expressway.ttf` for the menu font.

See [migration and test coverage](MIGRATION.md) and [development](DEVELOPMENT.md).
