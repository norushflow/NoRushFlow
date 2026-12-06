# NoRushFlow

WoW Retail und Forever in einem Addon. `NoRushFlow.toc` und `Bootstrap.lua` bestimmen Ladefolge und Client-Aufteilung. `Shared/` enthält gemeinsamen Code, `Retail/` und `Forever/` den clientspezifischen (`Modules/`, `Locales/`, `Media/`).

- Änderungen in beiden betroffenen Clients prüfen. Aurora gilt für Menüs und (nur Retail, abschaltbar mit `blizzardSkin=false`) für Blizzard-Frames, Varianten „Aurora“ und „Aurora Dark“. HUD, Unitframes, Gruppen-/Raidframes und Edit-Mode-Layouts bleiben clientspezifisch.
- SavedVariables: `NoRushFlowDB` und `NoRushFlowCharDB`, je Client unter `Retail`/`Forever`. Legacy-Import und deaktivierbares HUD erhalten.
- Prüfen: `./tools/check.sh --quick`. Paket: `./tools/release.sh --output-dir VERZEICHNIS`.
- CurseForge 1836977, Wago O67b2yN3. Release (nur nach Freigabe): TOC-Version und `RELEASE_NOTES.md` (erste Zeile `# NoRushFlow VERSION`) auf `main`, dann Tag `vVERSION` pushen. `-beta.N` in Version und Tag veröffentlicht im Beta-Kanal. Der Workflow „Release“ lädt mit dem BigWigs-Packager zu CurseForge, Wago und GitHub; „Run workflow“ baut und prüft nur. Läufe nie wiederholen, ohne die drei Plattformen zu prüfen. Nach dem ersten Upload die CurseForge-Spielversionen (Retail 12.1.7, Forever 1.60.1) kontrollieren. Der alte CurseForge-Webhook muss aus bleiben.

## Rotation

- NRFRotation hat Vorrang vor dem eigenständigen BuddyRotation. Dessen Folgen werden einmal je Makroschlüssel kopiert, seine Daten nur gelesen. Die Addon-ID `BuddyRotation` sichert den Zugriff darauf.
- NRFRotation ist in drei Module geteilt: `NRFRotationCompiler.lua` (Makro-Erzeuger, rein, ohne Spiel-API; `NRF.RotationCompiler.Compile`), `NRFRotationStore.lua` (Speicher, Migration) und `NRFRotation.lua` (Editor, Spiel-Adapter, Ausführung). Neue Makrologik gehört in den Erzeuger, mit Test in `tests/test_rotation_presets.lua`.
- NRFRotation und `../BuddyRotation` sind bis auf die Namen gleich. Nach Änderungen an `NRFRotation*.lua`, `Shared/Aurora.lua` oder den Menü-`Style.lua` dort `python3 tools/sync.py` ausführen, Tests angleichen und beide prüfen.
- Vorlagen (`Shared/Modules/NRFRotationPresets.lua`): kurze, mitlernende Standardfolgen. Wiederholbare Zauber, aktive Cooldowns und der Retail-Assistent sind eigene Schritte (der Assistent als zusätzliche `/cast`-Zeile nach `/click` löste im Spieltest nicht aus). Ziel-Opener und gespeicherte eigene Folgen erhalten.
- Talentwechsel und neue Zauber aktualisieren nur verknüpfte Standardfolgen, im Kampf erst danach. Aktive Ersatzzauber anzeigen, den Grundzauber zum Auslösen behalten, passive Ersetzungen filtern. Heilfolge: freundliches Mouseover, dann freundliches Ziel, dann Spieler.
- Zauber-IDs und Talentvarianten je Client abgleichen (Forever-Trainerdaten: Zygor `Data-Forever/Skill_Training.lua`, nur lesen). Retail-Quelle: method.gg mit Wowhead-IDs. GSE-Sequenzen anderer nicht übernehmen (Lizenz). `tests/test_rotation_presets.lua` prüft den Aufbau, die Zauberauslösung nur der Spieltest.
- Im Spiel: `/nrf rotation`. `/nrfrotation vorlage check` zeigt fehlende Zauber; `vorlage reset` setzt auch bearbeitete Standardfolgen zurück.

## Arbeitsweise

Gilt wie im Projektstamm (`/mnt/UserData/NoRushFlow/CLAUDE.md`): Zustimmung in beliebigen Worten ist Freigabe; bestätigter Spieltest = lokaler Commit (ein Commit je Thema); Push, Tag und Release nur nach Release-Freigabe, Beta bei großflächigen oder ungetesteten Änderungen; Zauber-IDs und -namen gegen den Client prüfen (`C_Spell`); Testanweisungen kurz (ein Schritt, eine Frage); Ergebnis zuerst.
