# A-004: Planungsmodus mit einem Bedienfeld (Web-App)

| Feld | Wert |
|---|---|
| ID | A-004 |
| Titel | Planungsmodus mit einem gemeinsamen Bedienfeld in der Web-App |
| Priorität | mittel |
| Status | umgesetzt |

## Nutzen

Beim Planen sehe ich mehr Karte und finde alles zur Tour an einer Stelle, statt oben und unten auf zwei Felder verteilt.

## Entwurf

Vom Inhaber freigegeben am 2026-12-25: [klickbarer Prototyp](../entwuerfe/A-004-planungsmodus.html)
(Datei herunterladen und im Browser öffnen; Karte und Werte sind Beispieldaten). Aussehen und Bedienung folgen
dem Prototyp. Wo er vom Text abweicht, gelten die Kriterien.

## Akzeptanzkriterien

**Ein Bedienfeld**

- [x] Im Planungsmodus gibt es nur noch ein Bedienfeld am unteren Rand; das Feld oben entfällt. Oben bleibt nur das Menü ☰.
- [x] Start, Zwischenhalte und Ziel stehen in einer gemeinsamen Liste, jeder Punkt genau einmal. Antippen von Start oder Ziel öffnet die Ortssuche als eigenes Fenster wie bisher.
- [x] Grobplanung und berechnete Route nutzen dasselbe Bedienfeld. Beim Wechsel bleiben Start, Zwischenhalte, Ziel, Profil und Etappen erhalten.

**Drei Stufen**

- [x] Klein: Start → Ziel, Strecke, Höhenmeter, Fahrzeit und ein Farbpunkt für den Verkehr. In der Grobplanung stattdessen die geschätzte Strecke mit „≈“.
- [x] Mittel: zusätzlich Punkteliste, „Zwischenhalt hinzufügen“, Tauschen, Profil und das Wort zum Verkehr. In der Grobplanung steht hier „Route berechnen“, bei einem Fehler „Erneut versuchen“, bei einer berechneten Tour mit Zwischenhalten oder über 75 km „Grob weiterplanen“.
- [x] Groß: zusätzlich Höhenprofil, Belag, Verkehr, Profilvergleich und Etappen.
- [x] Die Stufe wechselt durch Antippen des Griffs und durch Wischen nach oben oder unten; das Bedienfeld folgt dabei dem Finger. In „Klein“ öffnet auch Antippen der Werte die Stufe „Mittel“.
- [x] Ohne Ziel, in der Grobplanung und bei einem Fehler öffnet sich „Mittel“. Nach einer erfolgreichen Berechnung öffnet sich „Klein“, außer das Bedienfeld stand auf „Groß“; dann bleibt es groß.

**Verhalten**

- [x] Bis 75 km Luftlinie rechnet die App sofort. Darüber zeigt sie ohne Zwischenhalte zuerst die Grobplanung (wie bisher). Dort setzt Tippen auf die Karte weiterhin einen Zwischenhalt; Abschnitte über 75 km sind hervorgehoben und bieten „Zwischenhalt?“ an.
- [x] GPX laden und speichern, „Tour als Link teilen“, der Schlüssel für lange Strecken und „Tour löschen“ stehen im Menü ☰. „Tour löschen“ fragt vorher nach.
- [x] Die Route wird in den freien Kartenbereich über dem Bedienfeld eingepasst. In „Groß“ bleiben mindestens 25 % der Bildschirmhöhe für die Karte frei.
- [x] Im Querformat bleibt das Bedienfeld unten, höchstens 520 px breit, und alle Funktionen sind erreichbar. Die eigene Anordnung folgt mit A-006.
- [x] Markieren einer Stelle und Auswahl einer Teilstrecke im Höhenprofil, Etappen auf der Karte und der Hinweis bei importierten GPX-Touren funktionieren wie bisher.
- [ ] Alle Bedienelemente sind mindestens 44 × 44 px groß und haben eine Beschriftung für VoiceOver.

## Tests

Die Regeln, welche Stufe sich wann öffnet, welche Angaben und Knöpfe sie zeigt und wie viel Platz der Karte bleibt,
stehen in reinen Funktionen ohne DOM und werden in `tests/web/` geprüft. Wischen, Aussehen und VoiceOver prüft der
Inhaber auf dem iPhone, bevor er den Pull Request freigibt.

## Nicht enthalten

- Eigene Anordnung für Querformat und breite Bildschirme, siehe [A-006](A-006-planungsmodus-querformat.md)
- Punkte in der Liste durch Ziehen umsortieren
- iOS-App, siehe [A-005](A-005-planungsmodus-ios.md)

## Verweise

- Karte: [Issue #5](https://github.com/ahojsenn/iphone_tacho/issues/5)
- Änderungen: [2026-12-25](../aenderungen.md#2026-12-25)
