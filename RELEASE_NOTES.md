# NoRushFlow 1.0.4-beta.3

Retail and Forever:

- Rotation: ground spells no longer stop the sequence with the placement cursor. Healing ones (such as Surging Totem / Healing Rain) are placed at your feet, damage ones at the mouse cursor, once per target or fight.
- Rotation: default sequences use only two macros per character, one for damage and one for healing, shared by all specializations. A spec switch updates the same macro, so your action bars keep it. Unchanged default macros of other specializations are removed. Own and edited sequences keep their macros.
- Rotation: Brewmaster gets Tiger Palm as filler; the Restoration Druid healing sequence no longer channels Tranquility.
- Lower CPU use: Blizzard window skinning only runs while such a window is open, quest progress on nameplates refreshes once per burst of quest updates, and the font replacement at login does less work.
- Removed the debug commands /nrffont, /nrfmerchant and /nrf rotdiag.
- The package no longer ships the Barlow font; Inter is used everywhere.

Retail:

- Fixed blocked action bar updates in combat ("ADDON_ACTION_BLOCKED … MultiBarBottomLeftButton:SetShown()"). Restoring the NoRushFlow layout after a spec switch and applying the Main preset now reload the UI right away.
- Minimap button bar: an addon button's round border no longer reappears oversized when the addon recolours it (BuddyReport error indicator).
- Interface 12.1.7 only; 12.1.5 is no longer listed.
