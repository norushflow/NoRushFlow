# NoRushFlow 1.3.0-beta.4

Fixes (Retail, Aurora Kompakt):

- "MultiBarRight:SetScale(): Scale must be > 0" is fixed for characters whose active Edit Mode layout is not "Aurora Kompakt". With the preset on, NoRushFlow now checks the layout after login, after a specialization switch and after every loading screen (dungeon, portal). If another layout is active, a dialog asks to load "Aurora Kompakt"; the layout switch and the reload happen only on your click, never in combat. "Later" changes nothing. Your other layouts are never modified.
- The chat hint "layout not active" no longer appears when the dialog is offered anyway.

## Known limitations

- Beta, Retail only; Forever is unchanged.
- If you answer "Later", the error can still occur on that character until the layout is loaded.
