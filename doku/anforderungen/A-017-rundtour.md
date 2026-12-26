# A-017: Rundtour (Web-App)

| Feld | Wert |
|---|---|
| ID | A-017 |
| Titel | Rundtour (Web-App) |
| Priorität | mittel |
| Status | umgesetzt |

## Nutzen

Ich plane eine Runde, die dort endet, wo sie beginnt, zum Laufen oder Radfahren.

## Akzeptanzkriterien

- [x] Ohne Ziel gibt es den Knopf „Rundtour“. Der Start ist auch das Ziel; ein Tipp auf die Karte setzt den ersten Wendepunkt.
- [x] Hin- und Rückweg unterscheiden sich, soweit es Wege gibt: Schon benutzte Wege zählen für die Berechnung mehrfach, sind aber nicht verboten.
- [x] Weitere Wendepunkte per langem Drücken; verschieben, ersetzen und löschen wie Zwischenhalte.
- [x] Bei mehreren Wendepunkten lässt sich die Runde umdrehen.
- [x] Aus einer Tour mit Ziel wird mit einem Tippen eine Rundtour; das Ziel wird zum Wendepunkt. Das lässt sich aufheben.
- [x] Fehlt die eigene Position, fragt die App nach dem Start.
- [x] Link, GPX, Startseite und Rückgängig kennen die Rundtour.
- [x] Beim Fahren stimmt die Reststrecke auch am Start, wo Anfang und Ende zusammenliegen.

## Grenzen

- Nicht enthalten: eine Runde nach Wunschlänge vorschlagen.
- Lehnt der Routenserver das Meiden ab, wird der Rückweg ohne Meiden berechnet.
- Abschnitte über der Länge einer einzelnen Anfrage meiden den Hinweg nicht.


## Verweise

- Karte: [Issue #31](https://github.com/ahojsenn/iphone_tacho/issues/31)
- Änderungen: [2026-12-26](../aenderungen.md#2026-12-26)
