# NoRushFlow 1.0.4

Retail and Forever:

- New ring menu: hold a key and a ring of spells, items, macros or game windows opens around the cursor; release the key over an entry to use it. Works in combat. Retail also offers toys and mounts (including a random favorite mount).
- Eight rings. Set their keys in Options › Keybindings, category "NoRushFlow" (section "Ring menu"). Edit the rings with `/nrf ring`: drag entries from the spellbook, bags, toy box, mount journal or macro window, add them by name or ID, or pick game windows under "+ System" (only windows the client can open). Own macro text is possible too. The ring menu can be switched off in `/nrf` like the other modules.
- Blizzard alerts (loot, achievements, new mounts and toys, finished quests) appear at the top centre and stack downwards. Loot roll frames move with them; frames moved in Edit Mode keep their place.
- Rotation: ground spells no longer stop the sequence with the placement cursor. Healing ones (such as Surging Totem / Healing Rain) are placed at your feet, damage ones at the mouse cursor, once per target or fight.
- Rotation: default sequences use only two macros per character, one for damage and one for healing, shared by all specializations. A spec switch updates the same macro, so your action bars keep it. Unchanged default macros of other specializations are removed. Own and edited sequences keep their macros.
- Rotation: Brewmaster gets Tiger Palm as filler; the Restoration Druid healing sequence no longer channels Tranquility.
- The Edit Mode layout is now called "NoRushFlow". Layouts still named "AzerothBuddyUI" or "ForeverBuddyUI" keep working and are renamed the next time you run `/nrf setup`.
- Lower CPU use: Blizzard window skinning only runs while such a window is open, quest progress on nameplates refreshes once per burst of quest updates, and the font replacement at login does less work.
- Removed the debug commands /nrffont, /nrfmerchant and /nrf rotdiag. The package no longer ships the Barlow font; Inter is used everywhere.

Retail:

- Ring menu: mounts and the random favorite mount are summoned reliably.
- Fixed blocked action bar updates in combat ("ADDON_ACTION_BLOCKED … MultiBarBottomLeftButton:SetShown()"). Restoring the NoRushFlow layout after a spec switch and applying the NoRushFlow preset now reload the UI right away.
- NoRushFlow preset: rebuilt from current main settings (graphics for steadier frame rates, sound, camera, auto loot, cooldown numbers, nameplates, encounter timeline and more). Floating combat text for damage and healing is off. Check your options after applying the preset.
- Minimap button bar: an addon button's round border no longer reappears oversized when the addon recolours it (BuddyReport error indicator).
- Blizzard window skin: the close button of the "What's new" window works again and uses the Aurora style.
- Interface 12.1.7 only; 12.1.5 is no longer listed.

Forever:

- Ring menu: "+ System" follows the Forever micro menu (Character, Professions, Spellbook, Talents, Legacy, Quest log, Housing, Guild and Communities, Group finder, Collections, Shop and Game menu). Larger move buttons in the ring editor.
