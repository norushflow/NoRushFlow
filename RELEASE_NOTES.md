# NoRushFlow 1.3.1

Fixes (Retail):

- "MultiBarRight:SetScale(): Scale must be > 0" at the first login on a new account (or any character whose active Edit Mode layout is a Blizzard preset such as "Modern") is fixed. The HUD no longer moves the minimap while the active layout flags it as "default position": Blizzard sizes the right action bars from the minimap's bottom edge, and the free space dropped to zero. The minimap stays at Blizzard's place until the layout "NoRushFlow" is active (`/nrf setup`, then "Reload UI").

## Known limitations

- Retail only; Forever is unchanged.
- Until the layout "NoRushFlow" is loaded, the minimap button bar, the meters and the bag window follow the minimap at Blizzard's place and therefore look different from the finished NoRushFlow UI.
- Not yet tested with real players beyond the test raid, and the level-90 follow-up tests of the rotations are still open.
