# A-021: Fähren (Web-App)

| Feld | Wert |
|---|---|
| ID | A-021 |
| Titel | Fähren (Web-App) |
| Priorität | mittel |
| Status | umgesetzt |

## Nutzen

Auf Touren mit Fähren will ich eine einzige Tour planen. Strecke, Zeit und Etappen sollen nur zählen, was ich fahre oder laufe.

## Akzeptanzkriterien

- [x] Kurze Fähren, die der Routenserver einplant, sind auf der Karte gestrichelt und stehen im Bedienfeld mit Anzahl und Länge.
- [x] Kilometer, Zeit, Verkehr und Etappen zählen ohne Fähre.
- [x] Ein Tipp auf einen Abschnitt in der Punkteliste lässt „Fähre“ statt eines Wegs wählen. Dafür gibt es eine gerade Linie und keine Anfrage.
- [x] Liegt zwischen zwei Punkten Meer, steht das am Abschnitt, mit dem Knopf „Fähre?“. Vor dem Berechnen fragt die App noch einmal.
- [x] Vor einer Fähre über 20 km endet eine Etappe, danach beginnt die nächste.
- [x] Link, GPX, Umdrehen und Rückgängig behalten die gewählten Fähren.

## Grenzen

- Ob dort wirklich eine Fähre fährt, weiß die App nicht. Sie erkennt nur das Meer, mit einer groben Landkarte und ab 15 km. Seen gehören nicht dazu.
- Fahrpläne und Überfahrtzeiten sind nicht enthalten.
- Das Höhenprofil zeigt die Überfahrt mit, bei langen Fähren wird der Rest entsprechend schmal.
- Fähren, die der Routenserver selbst einplant, stehen nicht in der GPX-Datei. Nach dem Laden zählen sie bis zur nächsten Berechnung als Strecke.
- Rundtouren mit gewählter Fähre bieten das Sortieren ohne Kreuzung nicht an.


## Verweise

- Karte: [Issue #40](https://github.com/ahojsenn/iphone_tacho/issues/40)
- Änderungen: [2026-12-26](../aenderungen.md#2026-12-26)
