# Entwicklung und Paketierung

- `Bootstrap.lua` wählt den Client und initialisiert die SavedVariables. `Shared/` enthält die Aurora-Menügestaltung und identische UI-Hilfen. `Retail/` und `Forever/` gliedern ihre Funktionen unter `Modules/`, ihre Texte unter `Locales/` und die Grafiken unter `Media/`. Die TOC erhält die Modul-Ladefolge.
- Die TOC enthält beide Interface-Nummern. Die verwalteten Lua-Dateien registrieren ihre verzögerten Loader. Die UI bleibt bei abgeschaltetem HUD dormant, bis der Spieler das Setup ausdrücklich aufruft. Account- und Charakterdaten liegen in `NoRushFlowDB` und `NoRushFlowCharDB`, jeweils unter `Retail` und `Forever` in `buddy` und `ui`.
- Aus dem Projektstamm `./tools/check.sh --quick NoRushFlow`, `./tools/release.sh NoRushFlow` und `./tools/snapshot.sh` nutzen. Die Testinstallation erfolgt mit `./tools/spieltest.sh NoRushFlow-Retail` oder `./tools/spieltest.sh NoRushFlow-Forever`.

## Künftige Veröffentlichungen

Das GitHub-Repository ist für die Testphase privat. GitHub Actions erstellt und prüft das gemeinsame ZIP als Workflow-Artefakt. Ein Veröffentlichungsauftrag muss Tag, ZIP und Zielprojekte gesondert bestätigen.

- CurseForge-Projekt **1836977**, aktuell neu ohne erste Datei. Für das gemeinsame ZIP Retail 12.1.5 und 12.1.7 sowie Forever 1.60.1 auswählen. Das gleiche Format ist im vorhandenen Zygor-Skin-Projekt für beide Clients veröffentlicht. Ersten Upload, Freigabe und Webhook erst im Veröffentlichungsauftrag prüfen. [CurseForge-Projekt](https://authors.curseforge.com/#/projects/1836977/files)
- Wago unterstützt mehrere Clientversionen in einer Projektdatei. Der manuelle Workflow wertet beide Interface-Nummern aus und nutzt standardmäßig einen Trockenlauf. Für eine spätere Veröffentlichung ein NoRushFlow-Wago-Projekt zuordnen und dessen ID als `X-Wago-ID` und Repository-Variable `WAGO_PROJECT_ID` sowie das Secret `WAGO_API_TOKEN` hinterlegen. [Wago-API](https://docs.wago.io/)
