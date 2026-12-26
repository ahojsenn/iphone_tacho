# A-019: Wegpunkte im GPX mitspeichern (Web-App)

| Feld | Wert |
|---|---|
| ID | A-019 |
| Titel | Wegpunkte im GPX mitspeichern (Web-App) |
| Priorität | mittel |
| Status | umgesetzt |

## Nutzen

Ich sichere eine Tour als GPX und will sie später weiterplanen. Dafür brauche ich meine Punkte, nicht nur die Linie.

## Akzeptanzkriterien

- [x] Die GPX-Datei enthält neben dem Track Start, Zwischenhalte oder Wendepunkte und Ziel als Wegpunkte (`wpt`) mit Namen.
- [x] Beim Laden einer solchen Datei sind Punkte, Etappenenden, Rundtour und Profil wieder da; die Linie bleibt unverändert.
- [x] Fremde GPX-Dateien werden geladen wie bisher: Ihre Wegpunkte werden neben einem Track nicht zu Zwischenhalten.

## Grenzen

Belag und Verkehr stehen nicht im GPX. Sie sind nach dem nächsten Berechnen wieder da.


## Verweise

- Karte: [Issue #36](https://github.com/ahojsenn/iphone_tacho/issues/36)
- Änderungen: [2026-12-26](../aenderungen.md#2026-12-26)
