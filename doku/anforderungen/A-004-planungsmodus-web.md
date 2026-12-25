# A-004: Planungsmodus mit einem Bedienfeld (Web-App)

| Feld | Wert |
|---|---|
| ID | A-004 |
| Titel | Planungsmodus mit einem gemeinsamen Bedienfeld in der Web-App |
| Priorität | mittel |
| Status | offen |

## Nutzen

Beim Planen sehe ich mehr Karte und finde alles zur Tour an einer Stelle, statt oben und unten auf zwei Felder verteilt.

## Akzeptanzkriterien

**Ein Bedienfeld**

- [ ] Im Planungsmodus gibt es nur noch ein Bedienfeld am unteren Rand; das Feld oben entfällt. Oben bleibt nur das Menü ☰.
- [ ] Start, Zwischenhalte und Ziel stehen in einer gemeinsamen Liste, jeder Punkt genau einmal. Antippen von Start oder Ziel öffnet die Ortssuche als eigenes Fenster wie bisher.
- [ ] Grobplanung und berechnete Route nutzen dasselbe Bedienfeld. Beim Wechsel bleiben Start, Zwischenhalte, Ziel, Profil und Etappen erhalten.

**Drei Stufen**

- [ ] Klein: Start → Ziel, Strecke, Höhenmeter, Fahrzeit und ein Farbpunkt für den Verkehr. In der Grobplanung stattdessen die geschätzte Strecke mit „≈“.
- [ ] Mittel: zusätzlich Punkteliste, „Zwischenhalt hinzufügen“, Tauschen, Profil und in der Grobplanung der Knopf „Route berechnen“.
- [ ] Groß: zusätzlich Höhenprofil, Belag, Verkehr, Profilvergleich und Etappen.
- [ ] Die Stufe wechselt durch Antippen des Griffs und durch Wischen nach oben oder unten.
- [ ] Ohne Ziel, in der Grobplanung und bei einem Fehler öffnet sich „Mittel“. Nach einer erfolgreichen Berechnung öffnet sich „Klein“, außer das Bedienfeld stand auf „Groß“; dann bleibt es groß.

**Verhalten**

- [ ] Bis 75 km Luftlinie rechnet die App sofort. Darüber zeigt sie ohne Zwischenhalte zuerst die Grobplanung (wie bisher).
- [ ] GPX laden und speichern, „Tour als Link teilen“, der Schlüssel für lange Strecken und „Tour löschen“ stehen im Menü ☰. „Tour löschen“ fragt vorher nach.
- [ ] Die Route wird in den freien Kartenbereich über dem Bedienfeld eingepasst. In „Groß“ bleiben mindestens 25 % der Bildschirmhöhe für die Karte frei.
- [ ] Im Querformat und ab 700 px Breite steht das Bedienfeld links statt unten, die Route wird rechts daneben eingepasst.
- [ ] Alle Bedienelemente sind mindestens 44 × 44 px groß und haben eine Beschriftung für VoiceOver.

## Nicht enthalten

- Punkte in der Liste durch Ziehen umsortieren
- iOS-App, siehe [A-005](A-005-planungsmodus-ios.md)

## Verweise

- Karte: [Issue #5](https://github.com/ahojsenn/iphone_tacho/issues/5)
- Änderungen: [2026-12-25](../aenderungen.md#2026-12-25)
