# A-022: Tour ab dem Ziel weiterplanen (Web-App)

| Feld | Wert |
|---|---|
| ID | A-022 |
| Titel | Tour ab dem Ziel weiterplanen (Web-App) |
| Priorität | mittel |
| Status | umgesetzt |

## Nutzen

Eine geplante Tour will ich am Ende verlängern, etwa Mailand–Ancona bis Split, ohne das alte Ziel neu als Zwischenhalt einzugeben.

## Akzeptanzkriterien

- [x] Bei einer Tour mit Ziel gibt es „Weiter ab Ziel“. Danach wähle ich nur das nächste Ziel, per Suche oder auf der Karte.
- [x] Das alte Ziel wird zum letzten Zwischenhalt. Die bisherige Linie bleibt, auch eine aus einer GPX-Datei; nur das neue Stück wird angefragt.
- [x] Liegt zum neuen Ziel Meer dazwischen, bietet die App gleich eine Fähre an. Ist das neue Stück sonst über 75 km lang, geht es in der Grobplanung weiter.
- [x] Abbrechen der Suche ändert nichts, Rückgängig stellt die alte Tour wieder her.
- [x] Bei einer Rundtour gibt es den Knopf nicht.

## Verweise

- Karte: [Issue #42](https://github.com/ahojsenn/iphone_tacho/issues/42)
- Änderungen: [2026-12-26](../aenderungen.md#2026-12-26)
