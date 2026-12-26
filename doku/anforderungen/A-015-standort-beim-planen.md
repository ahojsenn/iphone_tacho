# A-015: Eigener Standort beim Planen (Web-App)

| Feld | Wert |
|---|---|
| ID | A-015 |
| Titel | Eigener Standort beim Planen (Web-App) |
| Priorität | hoch |
| Status | umgesetzt |

## Nutzen

„Meine Position“ stimmt beim Planen, und ich erfahre, wenn der Standort fehlt und warum.

## Akzeptanzkriterien

- [x] Beim Planen ohne Tour zeigt die Karte meine Position, sobald sie bekannt ist. War sie noch nie bekannt, zeigt sie
      Deutschland statt Berlin.
- [x] Fehlt der Standort, steht unter „Meine Position“ der Grund und ein Knopf, der ihn neu abfragt.
- [x] Drinnen genügt zunächst eine grobe Position aus WLAN und Mobilfunk.
- [x] Kommt die Position erst später, rechnet eine Tour ab „Meine Position“ von selbst weiter.
- [x] Ein Knopf auf der Karte springt beim Planen zu meiner Position.

## Verweise

- Karte: [Issue #28](https://github.com/ahojsenn/iphone_tacho/issues/28)
- Änderungen: [2026-12-26](../aenderungen.md#2026-12-26)
