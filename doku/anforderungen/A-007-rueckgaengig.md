# A-007: Änderungen an der Tour rückgängig machen (Web-App)

| Feld | Wert |
|---|---|
| ID | A-007 |
| Titel | Rückgängig-Knopf und sicheres Neuladen beim Planen |
| Priorität | hoch |
| Status | umgesetzt |

## Nutzen

Ein falscher Tipp oder ein Neuladen darf eine lange berechnete Tour nicht kosten.

## Akzeptanzkriterien

- [x] Nach jeder Änderung an der Tour (Start, Ziel, Zwischenhalt setzen, verschieben, ersetzen, löschen, Tauschen,
      GPX laden, Tour löschen) gibt es unter dem Menü ☰ einen Knopf „Rückgängig“.
- [x] Er stellt die vorige Tour samt berechneter Route ohne neue Anfrage wieder her, mehrere Schritte nacheinander
      (höchstens 20, bis die Seite geschlossen oder neu geladen wird).
- [x] Wird die Seite während einer Berechnung neu geladen, dreht sich die Anzeige nicht endlos: Kurze Touren werden
      neu berechnet, lange öffnen sich in der Grobplanung.

## Verweise

- Karte: [Issue #11](https://github.com/ahojsenn/iphone_tacho/issues/11)
- Änderungen: [2026-12-25](../aenderungen.md#2026-12-25)
