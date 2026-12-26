# Änderungsprotokoll

Neueste Einträge oben. Jeder Eintrag nennt Datum, Kurzbeschreibung und, falls vorhanden, betroffene
Anforderungen und Entscheidungen. Einträge vor dem 2026-12-13 sind aus der Git-Historie übernommen.

## 2026-12-26

- Web-App: Sehenswürdigkeiten aus Wikipedia auf der Karte
  ([A-023](anforderungen/A-023-highlights.md)).
- Web-App: Tour ab dem Ziel verlängern
  ([A-022](anforderungen/A-022-weiter-ab-ziel.md)).
- Web-App: Fähren erkennen und Abschnitte als Fähre festlegen
  ([A-021](anforderungen/A-021-faehren.md)).
- Web-App: Touren mit mehreren Punkten mit einer Anfrage statt vieler berechnen
  ([A-020](anforderungen/A-020-schneller-berechnen.md)).
- Web-App: GPX-Dateien enthalten die Punkte der Tour und stellen sie beim Laden wieder her
  ([A-019](anforderungen/A-019-gpx-wegpunkte.md)).
- Web-App: Rundtour ohne Kreuzung sortieren
  ([A-018](anforderungen/A-018-rundtour-ohne-kreuzung.md)).
- Web-App: Rundtour mit Wendepunkten, zurück möglichst auf anderem Weg
  ([A-017](anforderungen/A-017-rundtour.md)).
- Web-App: Ziel, Start und Zwischenhalte durch Tippen auf die Karte wählen
  ([A-016](anforderungen/A-016-ziel-auf-der-karte.md)).
- Web-App: Beim Planen startet die Karte an der eigenen Position; fehlt der Standort, steht dort warum
  ([A-015](anforderungen/A-015-standort-beim-planen.md)).
- Web-App: Verglichene Routen deutlicher, nebeneinander versetzt und mit Namen auf der Karte
  ([A-014](anforderungen/A-014-routen-vergleichen.md)).
- Web-App: Startbildschirm mit den Knöpfen „Fahren“ und „Planen“ ([A-013](anforderungen/A-013-startbildschirm.md)).
- Web-App: Profil „Hiking“ für Fußwege, ganz unten in der Auswahl ([A-012](anforderungen/A-012-profil-hiking.md)).
- Web-App, geteilte Ansicht mit der Maus: Die markierte Stelle bleibt nach dem Klick sichtbar.
- Web-App, geteilte Ansicht ([A-011](anforderungen/A-011-geteilte-ansicht.md)): Höhenprofil unten, große Karte oben, die
  Karte folgt dem Finger. Teilstrecke wählen: mit dem Finger jetzt erst kurz halten, dann ziehen.

## 2026-12-25

- Web-App, Punkte auf der Karte ([A-010](anforderungen/A-010-punkte-auf-der-karte.md)): langes Drücken setzt
  Zwischenhalte, Nadel über dem Finger beim Ziehen, Etappenenden als verschiebbare Fähnchen.
- Web-App, Aufnahme und Menü ([A-009](anforderungen/A-009-aufnahme-und-menue.md)): Die Aufzeichnung startet nicht mehr von
  selbst, sondern über einen roten Knopf beim Fahren; Nachfrage nach langer Pause; kürzeres Menü mit Untermenüs.
- Web-App, lange Touren ([A-008](anforderungen/A-008-lange-touren.md)): Grobplanung benannt, Nachfrage über 200 km ohne
  Zwischenhalt, Berechnung abbrechen; kleine Ansicht mit Profil und beschriftetem Verkehrspunkt.
- Web-App: Knopf „Rückgängig“ beim Planen; Neuladen während einer Berechnung führt nicht mehr zu einer endlosen
  Anzeige ([A-007](anforderungen/A-007-rueckgaengig.md)).
- Web-App: Planungsmodus mit einem Bedienfeld in drei Stufen statt zwei Feldern
  ([A-004](anforderungen/A-004-planungsmodus-web.md)). GPX, Link teilen, Schlüssel und „Tour löschen“ (mit
  Rückfrage) stehen jetzt im Menü ☰. Regeln des Bedienfelds mit Tests in `tests/web/planpanel.test.mjs`.
- Anforderungen [A-004](anforderungen/A-004-planungsmodus-web.md) (Planungsmodus mit einem Bedienfeld,
  Web-App) und [A-005](anforderungen/A-005-planungsmodus-ios.md) (dasselbe für iOS) angelegt.
- Entwurf für A-004 freigegeben und als [Prototyp](entwuerfe/A-004-planungsmodus.html) abgelegt; Querformat als
  [A-006](anforderungen/A-006-planungsmodus-querformat.md) abgetrennt.
- Karten auf dem GitHub-Projekt lassen sich über Labels `status:…` am Issue verschieben, siehe
  [arbeitsweise.md](arbeitsweise.md#karten-per-label-verschieben).

## 2026-12-14

- Arbeitsweise festgelegt: [arbeitsweise.md](arbeitsweise.md) mit Ablauf (Backlog bis Fertig),
  Definition of Ready und Definition of Done.
- Issue-Vorlagen „Anforderung“ und „Fehler“, Vorlage für Pull Requests, leere Issues abgeschaltet.
- Test-Pipeline in GitHub Actions: Job `web` (Logik der Web-App mit `node:test`, ohne Build von `docs/`)
  und Job `ios` (Test-Target `TachoTests` mit Swift Testing, Code Coverage, nur bei Änderungen am
  Swift-Code oder Xcode-Projekt); Schwellenwerte für die Testabdeckung in arbeitsweise.md.
- iOS-Tests auf eigenem Runner (`macbook-tacho`) statt auf gehosteten macOS-Runnern, nur für eigene
  Änderungen aus diesem Repository; Ausweichweg über gehostete Runner per `workflow_dispatch`;
  Workflows aus Forks laufen erst nach Freigabe. Siehe [arbeitsweise.md](arbeitsweise.md#eigener-runner).

## 2026-12-13

- Lizenz von BRouter geklärt: [E-002](entscheidungen/E-002-lizenz-brouter.md) entschieden
  (MIT ab Version 1.5.0, nur solche Versionen verwenden); offene Frage als geklärt markiert.
- [A-001](anforderungen/A-001-eigenes-profil.md) präzisiert: Profilwerte werden lokal gespeichert,
  aber bei jeder Routenberechnung an den gewählten BRouter-Server übertragen; die App weist darauf hin.
- [A-002](anforderungen/A-002-eigener-server.md) präzisiert: Freigabe für andere Nutzer erst mit
  [A-003](anforderungen/A-003-zugriffsschutz.md).
- Projektdokumentation unter `doku/` angelegt: Vision, Vorlagen, Anforderungen
  [A-001](anforderungen/A-001-eigenes-profil.md) bis [A-003](anforderungen/A-003-zugriffsschutz.md),
  Entscheidungen [E-001](entscheidungen/E-001-eigener-brouter-server.md) und
  [E-002](entscheidungen/E-002-lizenz-brouter.md), offene Fragen.

## 2026-12-08

- Kartenkacheln dauerhaft speichern, offline nutzbar, beim Fahren vorausladen.
- Fahrtrichtung bei ungenauem GPS (etwa im Zug); Kompass-Knopf folgt wieder der Position.

## 2026-12-07

- Planung: Route bildschirmfüllend, Steigungen im Höhenprofil, Werte an der markierten Stelle.
- Tour als Link teilen, Fahr-Zoom etwa 2 km, Kompass für „Fahrtrichtung oben“.
- Teilstrecken im Höhenprofil, Menü ☰, Start/Ziel einklappbar.
- GPX laden und speichern, „Tour zeigen“, abschnittsweise Neuberechnung, Höhenprofil ↔ Karte.

## 2026-12-06

- Native App: Fahren/Planen, Track, Routen mit BRouter, Verkehrsprognose.
- Web-App auf den Stand der App gebracht; Deploy-Skripte für iOS.
- Lange Strecken: Teilstücke, Etappen, Vergleichsrouten, Grobplanung mit Zwischenhalten.

## 2026-12-05

- Erste Fassung: SwiftUI-App mit OSM-Karte, Xcode-Projekt, App-Icon, MIT-Lizenz.
- Web-App über GitHub Pages veröffentlicht; Screenshots im README.
