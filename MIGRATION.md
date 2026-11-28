# Migration aus den Buddy-Addons

| Bereich | Retail | Forever |
| --- | --- | --- |
| Buddy-Menü und Minimap | Zentrale, verschiebbarer Kompass | Zentrale, verschiebbarer Kompass, Sammel-Tracking und Hervorhebungsoptionen |
| Charakterübersicht | Charaktere, Spielzeit und Ruhe-EP | Zusätzlich Rasse, Fraktionsfilter und Ruhe-EP nach letztem bekannten Ruheort |
| Kampf und Sammlungen | Transmog, Schadens-/Heilungsanzeige, Valeera-Empfehlung und Omnium-Rollenvorlagen | Transmog, Schadens-/Heilungsanzeige |
| Aktionsleisten | Spezialisierungsvorlagen für Leisten 1–10, Charaktermakros | Klassen- und Rollenvorlagen, Klickzauber, UI-Sicherung pro Charakter |
| Weitere Werkzeuge | — | Berufspost, Verbrauchsgüterleisten mit Pfeiltasten, Rotationshilfe mit Vorrang für BuddyRotation |
| Benutzeroberfläche | Dunkles AzerothBuddyUI-HUD, Aktionsleisten, Minimap, Tooltip, Spieler-, Ziel-, Fokus-, Gruppen- und Raidframes, Auren, Castbars, Klassenressourcen, Fortschritt, Ausrüstung, Quest-Nameplates und Edit Mode | ForeverBuddyUI-HUD mit schwarzer Fußleiste, Golduhr und Bronzerändern, native Minimap/Tracking/Chat und Fortschritt, Tooltip, Ausrüstung, Quest-Nameplates, Gruppen-/Raid-Schalter und Edit Mode |

Die Aurora-Palette aus „Nordlicht am Lagerfeuer“ gilt für die Buddy-Zentralen, die Einstellungsfenster, das UI-Setup und den integrierten Rotationseditor. Die aktiven HUD-Elemente und Edit-Mode-Daten behalten ihre Retail- beziehungsweise Forever-Gestaltung. Die bisherige Vorlagenauswahl für 3440 × 1440, 2560 × 1440 und 1920 × 1080 bleibt in beiden Clients erhalten.

## Herkunft

Die Nutzdateien stammen aus dem lokalen Entwicklungsstand. Retail entspricht bei AzerothBuddy und AzerothBuddyUI den installierten Lua-Dateien 1.1.3 und 1.1.9. ForeverBuddy entspricht den Lua-Dateien aus dem lokalen Build 1.1.22. Für ForeverBuddyUI sind das lokale Norushflow-Setup und der zusätzlich in der installierten 1.0.25 vorhandene Gruppen-/Raid-Schalter kombiniert. BuddyRotation 0.1.2 bleibt eigenständig. Bestehende `/click ForeverBuddySequence…`-Makros und die bisherigen Slash-Befehle bleiben gültig. Für die spätere Umbenennung von BuddyRotation liegt die Kompatibilitätsstelle in `Bootstrap.lua`. Erst beim eigenständigen Rename-Auftrag dort die neue TOC-ID und deren gespeicherte Makros berücksichtigen.

## Tests

- LuaJIT lädt die vollständige TOC und führt die tatsächlichen Modul-Loader für Retail und Forever mit WoW-API-Stubs aus. Zusätzlich geprüft sind Reihenfolge, altes Addon aktiv oder inaktiv, verschachtelte SavedVariables, Vorrang vorhandener Einstellungen, getrennte Client-Speicher, UI-Aus, UI-Paletten und BuddyRotation-Vorrang.
- Python prüft Versionsangaben und die vollständige ZIP-Dateiliste. Der Build prüft Archivintegrität und Inhalt gegen die Quelldateien.
- Vor der Veröffentlichung stehen Spieltests in beiden Clients aus. Jeweils mit den alten Addons und einem vorhandenen Charakter starten, Einstellungen und Edit Mode prüfen und die alten Varianten nach dem Import deaktivieren. Danach Aurora-Menüs mit dem bisherigen HUD vergleichen. Unitframes, Gruppen-/Raidrahmen, Übergang in und aus dem Kampf und UI-Aus/An prüfen. In Forever zusätzlich den Gruppenrahmen-Schalter und je einen Login mit und ohne BuddyRotation testen. Bestehende Rotationsmakros, Mouseover und Leisten-Wiederherstellung gehören in den Spieltest.
