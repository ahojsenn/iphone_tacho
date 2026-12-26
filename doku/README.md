# Projektdokumentation Tacho

Tacho ist ein Fahrrad-Tacho für iPhone und Browser: Er zeigt die Geschwindigkeit auf einer
OpenStreetMap-Karte, zeichnet Tracks auf und plant Radrouten mit BRouter. Diese Dokumentation hält fest,
wofür die App da ist, was sie können soll, welche Entscheidungen getroffen wurden und was noch offen ist.

Die Bedienung und den Aufbau des Codes beschreibt das [README im Hauptverzeichnis](../README.md).
Die veröffentlichte Web-App liegt in [`docs/`](../docs/) und ist nicht Teil dieser Dokumentation.

## Inhalt

| Datei / Ordner | Inhalt |
|---|---|
| [vision.md](vision.md) | Zweck der App, Zielgruppe, Abgrenzung |
| [arbeitsweise.md](arbeitsweise.md) | Ablauf vom Backlog bis Fertig, Definition of Ready und Done, Tests |
| [anforderungen/](anforderungen/) | Anforderungen, je eine Datei (A-NNN) |
| [entwuerfe/](entwuerfe/) | Freigegebene Entwürfe zu Anforderungen, als klickbare HTML-Seiten |
| [entscheidungen/](entscheidungen/) | Entscheidungen, je eine Datei (E-NNN) |
| [aenderungen.md](aenderungen.md) | Änderungsprotokoll, neueste Einträge oben |
| [offene-fragen.md](offene-fragen.md) | Offene Fragen und Risiken |

## Anforderungen

| ID | Titel | Priorität | Status |
|---|---|---|---|
| [A-001](anforderungen/A-001-eigenes-profil.md) | Eigenes BRouter-Profil | mittel | offen |
| [A-002](anforderungen/A-002-eigener-server.md) | Eigener BRouter-Server | mittel | offen |
| [A-003](anforderungen/A-003-zugriffsschutz.md) | Zugriffsschutz für den eigenen Server | hoch | offen |
| [A-004](anforderungen/A-004-planungsmodus-web.md) | Planungsmodus mit einem Bedienfeld (Web-App) | mittel | umgesetzt |
| [A-005](anforderungen/A-005-planungsmodus-ios.md) | Planungsmodus mit einem Bedienfeld (iOS) | niedrig | offen |
| [A-006](anforderungen/A-006-planungsmodus-querformat.md) | Planungsmodus im Querformat (Web-App) | niedrig | offen |
| [A-007](anforderungen/A-007-rueckgaengig.md) | Änderungen an der Tour rückgängig machen (Web-App) | hoch | umgesetzt |
| [A-008](anforderungen/A-008-lange-touren.md) | Lange Touren und klarere kleine Ansicht (Web-App) | mittel | umgesetzt |
| [A-009](anforderungen/A-009-aufnahme-und-menue.md) | Aufnahme und Menü verständlicher (Web-App) | mittel | umgesetzt |
| [A-010](anforderungen/A-010-punkte-auf-der-karte.md) | Zwischenhalte und Etappenenden auf der Karte (Web-App) | mittel | umgesetzt |
| [A-011](anforderungen/A-011-geteilte-ansicht.md) | Geteilte Ansicht mit Höhenprofil und großer Karte (Web-App) | mittel | umgesetzt |
| [A-012](anforderungen/A-012-profil-hiking.md) | Profil „Hiking“ für Fußwege (Web-App) | mittel | umgesetzt |
| [A-013](anforderungen/A-013-startbildschirm.md) | Startbildschirm mit „Fahren“ und „Planen“ (Web-App) | mittel | umgesetzt |
| [A-014](anforderungen/A-014-routen-vergleichen.md) | Verglichene Routen auf der Karte deutlich zeigen (Web-App) | mittel | umgesetzt |
| [A-015](anforderungen/A-015-standort-beim-planen.md) | Eigener Standort beim Planen (Web-App) | hoch | umgesetzt |
| [A-016](anforderungen/A-016-ziel-auf-der-karte.md) | Ziel auf der Karte wählen (Web-App) | mittel | umgesetzt |
| [A-017](anforderungen/A-017-rundtour.md) | Rundtour (Web-App) | mittel | umgesetzt |
| [A-018](anforderungen/A-018-rundtour-ohne-kreuzung.md) | Rundtour ohne Kreuzung sortieren (Web-App) | niedrig | umgesetzt |
| [A-019](anforderungen/A-019-gpx-wegpunkte.md) | Wegpunkte im GPX mitspeichern (Web-App) | mittel | umgesetzt |
| [A-020](anforderungen/A-020-schneller-berechnen.md) | Schneller berechnen (Web-App) | hoch | umgesetzt |
| [A-021](anforderungen/A-021-faehren.md) | Fähren (Web-App) | mittel | umgesetzt |
| [A-022](anforderungen/A-022-weiter-ab-ziel.md) | Tour ab dem Ziel weiterplanen (Web-App) | mittel | umgesetzt |
| [A-023](anforderungen/A-023-highlights.md) | Highlights auf der Karte (Web-App) | mittel | umgesetzt |

Neue Anforderungen entstehen aus der [Vorlage](anforderungen/_vorlage.md).

## Entscheidungen

| ID | Titel | Status |
|---|---|---|
| [E-001](entscheidungen/E-001-eigener-brouter-server.md) | Eigener BRouter-Server ja oder nein | offen |
| [E-002](entscheidungen/E-002-lizenz-brouter.md) | Lizenz des BRouter-Codes | entschieden: MIT ab Version 1.5.0 |

Neue Entscheidungen entstehen aus der [Vorlage](entscheidungen/_vorlage.md).

## Regeln für diese Dokumentation

- Das Repository ist öffentlich. Keine Serveradressen eigener Server, keine API-Schlüssel,
  keine Zugangsdaten und keine persönlichen Gesundheitsdaten (etwa Körpergewicht, Puls, Leistungswerte
  einer bestimmten Person) eintragen.
- Dateien sind Markdown auf Deutsch und verlinken einander mit relativen Pfaden.
- IDs werden fortlaufend vergeben und nicht wiederverwendet, auch nicht für verworfene Einträge.
