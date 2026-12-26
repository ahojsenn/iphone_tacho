# A-020: Schneller berechnen (Web-App)

| Feld | Wert |
|---|---|
| ID | A-020 |
| Titel | Schneller berechnen (Web-App) |
| Priorität | hoch |
| Status | umgesetzt |

## Nutzen

Auch kurze Touren mit wenigen Punkten brauchten lange zum Berechnen. Beim Planen will ich das Ergebnis nach wenigen Sekunden sehen.

## Akzeptanzkriterien

- [x] Mehrere Abschnitte kommen mit einer Anfrage, solange sie zusammen höchstens 100 km Luftlinie haben. Klappt das nicht, wird jeder für sich angefragt.
- [x] Rundtour: Nur Abschnitte, die auf schon benutzten Wegen laufen, werden noch einmal mit Meiden angefragt.
- [x] Kurze Strecken werden bei Überlast wiederholt statt zerlegt; die App sagt, dass der Server ausgelastet ist.
- [x] Eine überholte Berechnung stellt keine Anfragen mehr.

## Grenzen

Zwischen zwei Anfragen liegen weiterhin mindestens 2 Sekunden, aus Rücksicht auf den öffentlichen Server.


## Verweise

- Karte: [Issue #38](https://github.com/ahojsenn/iphone_tacho/issues/38)
- Änderungen: [2026-12-26](../aenderungen.md#2026-12-26)
