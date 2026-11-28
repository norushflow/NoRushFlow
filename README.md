# NoRushFlow

NoRushFlow combines the four Buddy addons in one World of Warcraft addon for Retail and Forever. It detects the client at startup. The Aurora palette is used in menus, while each client keeps its own HUD, unit frames, party frames, raid frames and Edit Mode layouts.

## Install the 0.1.0 test build

Extract the `NoRushFlow` folder into the client’s `Interface/AddOns` directory and enable it. The same ZIP works in both clients. Use `/ab` in Retail or `/fb` in Forever to open the main menu. In this test build those commands also remain compatible with the legacy addons during migration.

### Move your settings

1. Leave AzerothBuddy and AzerothBuddyUI enabled in Retail, or ForeverBuddy and ForeverBuddyUI in Forever. Enable NoRushFlow and log in with each character whose settings you want to move.
2. Log out or reload once to save the imported account and character settings. Disable the old pair in the AddOns list and enter `/reload`. While an old component is loaded, it retains control of its features.
3. Keep BuddyRotation active if you prefer its standalone editor. NoRushFlow yields rotation control to it in Forever.

WoW only exposes the SavedVariables for loaded addons. A character whose legacy addon was already disabled can still import its settings by re-enabling the legacy addon for its first migration login. Existing NoRushFlow settings have priority. The Edit Mode layouts retain the existing names `AzerothBuddyUI` and `ForeverBuddyUI`.

Disable the optional HUD with `/abui off` (Retail) or `/fbui off` (Forever). Use `/abui on` or `/fbui on` to open the original setup again. The Buddy tools stay active. Locally licensed Expressway files can be copied to the matching `Retail` or `Forever` component’s `Media/Expressway.ttf` path.

See [migration and test coverage](MIGRATION.md) and [development](DEVELOPMENT.md).
