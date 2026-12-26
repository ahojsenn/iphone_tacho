# A-018: Rundtour ohne Kreuzung sortieren (Web-App)

| Feld | Wert |
|---|---|
| ID | A-018 |
| Titel | Rundtour ohne Kreuzung sortieren (Web-App) |
| Priorität | niedrig |
| Status | umgesetzt |

## Nutzen

Setze ich viele Wendepunkte, kreuzt sich die Runde manchmal. Ich will sie mit einem Tippen entwirren, ohne Punkte neu zu setzen.

## Akzeptanzkriterien

- [x] Kreuzen sich die Verbindungen der Wendepunkte, erscheint der Knopf „Ohne Kreuzung sortieren“, sonst nicht.
- [x] Der Knopf ändert nur die Reihenfolge, so wenig wie nötig; alle Punkte bleiben.
- [x] Rückgängig stellt die alte Reihenfolge wieder her.

## Grenzen

Geprüft werden die geraden Verbindungen der Punkte. Die Wege selbst können sich trotzdem noch kreuzen, etwa an einer Brücke.


## Verweise

- Karte: [Issue #34](https://github.com/ahojsenn/iphone_tacho/issues/34)
- Änderungen: [2026-12-26](../aenderungen.md#2026-12-26)
