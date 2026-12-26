# A-023: Highlights auf der Karte (Web-App)

| Feld | Wert |
|---|---|
| ID | A-023 |
| Titel | Highlights auf der Karte (Web-App) |
| Priorität | mittel |
| Status | umgesetzt |

## Nutzen

Unterwegs und beim Planen will ich sehen, was es in der Nähe Sehenswertes gibt, und es mit einem Tippen in die Tour nehmen.

## Akzeptanzkriterien

- [x] Im Kartenmenü gibt es den Schalter „Highlights“, unabhängig vom Kartenstil. Er bleibt gespeichert.
- [x] Die Karte zeigt Sehenswürdigkeiten aus der deutschen Wikipedia im sichtbaren Ausschnitt, die mit den längsten Artikeln zuerst, höchstens 25 und ohne sich zu überlappen.
- [x] Orte, Behörden, Firmen, Bahnhöfe und Ähnliches werden ausgeblendet.
- [x] Ein Tipp zeigt Bild, Kurztext und einen Link zum Artikel. Beim Planen lässt sich der Ort als Ziel, Zwischenhalt oder Wendepunkt übernehmen.
- [x] Die Quelle ist genannt. Ohne eingeschalteten Schalter gibt es keine Anfragen an Wikipedia.

## Grenzen

- Was eine Sehenswürdigkeit ist, entscheidet die App nach der Kurzbeschreibung. Einzelne Treffer fehlen oder passen nicht.
- Im Ausland kennt die deutsche Wikipedia weniger Orte.
- In der Übersicht über große Gebiete erscheinen keine Highlights, erst nach dem Heranzoomen.
- Bei eingeschaltetem Schalter erfährt Wikipedia den ungefähren Kartenausschnitt.


## Verweise

- Karte: [Issue #44](https://github.com/ahojsenn/iphone_tacho/issues/44)
- Änderungen: [2026-12-26](../aenderungen.md#2026-12-26)
