# NoRushFlow

WoW Retail und Forever in einem Addon. TOC und `Bootstrap.lua` bestimmen Ladefolge und Client-Aufteilung. Aurora gilt für Menüs und (nur Retail, abschaltbar mit `blizzardSkin=false`) für die Blizzard-Frames, Varianten „Aurora“ und „Aurora Dark“ (`auroraVariant`). HUD-Designs, Unitframes, Gruppen-/Raidframes und Edit-Mode-Layouts bleiben client-spezifisch.

- Änderungen in `Retail/`, `Forever/` und `Shared/` in beiden betroffenen Clients prüfen. Legacy-Import, deaktivierbares HUD und Vorrang von NRFRotation vor dem eigenständigen BuddyRotation erhalten (BuddyRotation bleibt dann ruhend). Die Addon-ID `BuddyRotation` sichert den Zugriff auf bestehende SavedVariables.
- Lokale Prüfungen, Spieltest und Release-Ziele stehen in `DEVELOPMENT.md`. Gesicherte WTF- und Addon-Dateien bleiben lokal.
- Veröffentlichen nur bei einem ausdrücklichen Auftrag. Bei lokalem Testauftrag ausschließlich Build und Spielinstallation prüfen.
