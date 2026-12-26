# Tacho – Fahrrad-Tacho für iOS

**▶ Web-App öffnen: https://ahojsenn.github.io/iphone_tacho/**
(ohne GPS ausprobieren: [Demo-Fahrt](https://ahojsenn.github.io/iphone_tacho/?demo))

<p>
  <img src="docs/img/screenshot.png" height="360" alt="Web-App im Querformat während der Demo-Fahrt: 31 km/h über einer OpenStreetMap-Karte">
  <img src="docs/img/screenshot-portrait.png" height="360" alt="Web-App im Hochformat während der Demo-Fahrt: 31 km/h über einer OpenStreetMap-Karte">
</p>

Fahrrad-Tacho mit Karte, Track-Aufzeichnung und Routenplanung. SwiftUI, iOS 17+, keine Abhängigkeiten.

- **Fahren:** große km/h-Anzeige oben links, eigene Position im unteren Drittel, Karte eingenordet oder
  in Fahrtrichtung. Aktuelle Höhe, gefahrene Höhenmeter; mit Route zusätzlich Restkilometer,
  Rest-Höhenmeter, Belag und Verkehr an der aktuellen Stelle.
- **Planen:** Start und Ziel per Adresssuche oder langem Druck auf die Karte. Die Route berechnet
  [BRouter](https://brouter.de) (Profile Trekking, Rennrad, Rennrad autoarm, Ruhig & sicher, Gravel)
  mit Länge, Höhenmetern, Fahrzeit, Höhenprofil, Belag und grober Verkehrsprognose (Kfz/min).
- **Track:** wird aufgezeichnet (in der App auch im Hintergrund) und lässt sich als GPX sichern.
- **Karten:** OpenStreetMap, OpenStreetMap.de, CyclOSM, OpenTopoMap; Zoomen und Verschieben.

## Dateien

```
Tacho.xcodeproj/          Xcode-Projekt
Config/Info.plist         Ergänzungen zur erzeugten Info.plist (Hintergrund-Ortung, Dateifreigabe)
Tacho/
├── TachoApp.swift        App-Einstieg, Display an, Hintergrund
├── ContentView.swift     Hauptansicht: Fahren/Planen, Tacho, Track-Knöpfe
├── PlanViews.swift       Adresssuche, Routen-Übersicht, Höhenprofil, Belag/Verkehr, Fahranzeige
├── SpeedModel.swift      CLLocationManager: Geschwindigkeit, Position, Fahrtrichtung
├── TrackRecorder.swift   Track-Aufzeichnung, Höhenmeter, GPX-Export
├── Route.swift           Route, Belag, Verkehrsprognose, BRouter-Abfrage
├── RoutePlanner.swift    Start/Ziel/Profil, Berechnung, Profilvergleich
├── OSMMapView.swift      MKMapView: Folgen, Drehen, Track, Route, Wegpunkte
├── TileRenderer.swift    eigener Kachel-Renderer mit Cache, Vorladen und Ersatzkacheln
├── MapStyle.swift        Kartenstile
└── Assets.xcassets       App-Icon (1024 × 1024)
tools/
├── make_icon.swift       erzeugt das App-Icon neu
├── setup-signing.sh      einmalig: eigener Schlüsselbund zum Signieren (für Builds per SSH)
└── deploy.sh             bauen, signieren, auf iPhone/iPad installieren und starten
docs/
├── index.html            Web-App (GitHub Pages)
└── img/                  Icon und Screenshots
```

Icon neu erzeugen (läuft auf macOS, auch ohne Xcode):

```sh
swift tools/make_icon.swift "$PWD/Tacho/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
```

## Web-App (ohne Xcode, ohne Gebühr)

Dieselben Funktionen gibt es als Web-App in `docs/index.html`. GitHub Pages veröffentlicht sie unter
**https://ahojsenn.github.io/iphone_tacho/**.

- Auf dem iPhone in Safari öffnen, **Start** tippen und den Standort erlauben.
- Über *Teilen → Zum Home-Bildschirm* wird daraus eine Vollbild-App.
- Ohne GPS ausprobieren: https://ahojsenn.github.io/iphone_tacho/?demo
- Fahren und Planen wie in der App. Punkte setzen: lange auf die Karte drücken (am Rechner: Rechtsklick).
- Karte: [MapLibre GL](https://maplibre.org) 5 vom CDN jsDelivr, mit Prüfsumme eingebunden.
  Adresssuche: [Photon](https://photon.komoot.io) (OSM-Daten). Highlights: [Wikipedia](https://de.wikipedia.org) (CC BY-SA). Küstenlinien: [Natural Earth](https://www.naturalearthdata.com) (gemeinfrei, über world-atlas). Routen: brouter.de.
- **Grenze:** Webseiten bekommen im Hintergrund keinen Standort. Aufgezeichnet wird nur, solange die
  Seite sichtbar ist; der Bildschirm bleibt dafür über die Screen Wake Lock API an.
- Track, Route und Einstellungen liegen im `localStorage` des Browsers.
- **Grobplanung:** Ab etwa 75 km Luftlinie zeigt Tacho erst Luftlinien und fragt bei langen Abschnitten nach
  Zwischenhalten (Tipp auf die Karte oder Suche; jederzeit löschbar), dann wird Abschnitt für Abschnitt gerechnet.
- **Planen mit einem Bedienfeld (Web):** unten, in drei Stufen. *Klein* zeigt Strecke, Höhenmeter, Fahrzeit und
  einen Farbpunkt für den Verkehr, *Mittel* dazu Punkte und Profil, *Groß* dazu Höhenprofil, Belag, Verkehr,
  Profilvergleich und Etappen. Umschalten durch Tippen auf den Griff oder Wischen.
- **Zwischenhalte (Web):** Steht ein Ziel fest, setzt langes Drücken auf die Karte einen Zwischenhalt. Beim Ziehen zeigt
  eine Nadel über dem Finger die genaue Stelle. Fähnchen („Tag 1“) sind Etappenenden; verschoben werden sie zum
  Zwischenhalt, die übrigen Etappen verteilen sich neu.
- **Rückgängig (Web):** Der Knopf unter dem Menü ☰ holt beim Planen die vorige Tour samt Route zurück.
- **GPX:** Web: Menü ☰, App: Planen-Feld „GPX“. Track laden (wird zur Route) oder Punkte laden (werden zur Grobplanung);
  geplante Route bzw. Punkte als GPX speichern/teilen.
- **Höhenprofil ↔ Karte:** Profil oder Balken antippen/überstreichen zeigt die Stelle auf der Karte;
  Tipp auf die Route zeigt die Stelle im Profil, mit Höhe, Steigung, Belag und Kfz/min.
  „Tour zeigen“ holt die ganze Tour bildschirmfüllend in den freien Teil der Karte.
- **Steigungen:** im Höhenprofil farbig markiert (gelb 4–7 %, rot 7–10 %, lila über 10 %).
- Beim Ändern von Zwischenhalten werden nur die betroffenen Abschnitte neu berechnet; der Kartenausschnitt bleibt.
- **App:** Zwei-Finger-Scrollen auf dem Trackpad zoomt die Karte (wie im Web).
- **Tour als Link (Web):** Menü ☰ → „Tour als Link teilen“; der Link enthält Start, Zwischenhalte, Ziel und Profil
  (`?s=lat,lon,Name&v=…&z=…&p=Profil`), beim Öffnen wird die Route neu berechnet.
- **Fahren:** eigener Zoom (Start: etwa 2 km Kartenbreite, eigenes Zoomen wird gemerkt);
  „Fahrtrichtung oben“ nutzt im Stand den Kompass.
- **Geteilte Ansicht (Web):** Berühren des Höhenprofils in der großen Ansicht zeigt nach dem Loslassen unten nur noch
  das Profil und oben viel Karte. Wischen fährt die Strecke ab, die Karte wandert mit; der Griff führt zurück.
- **Teilstrecken:** im Höhenprofil ziehen (Web mit dem Finger: erst kurz halten) markiert ein Stück (auch auf der Karte),
  mit Länge, Höhenmetern, mittlerer Steigung und Fahrzeit; 🔍 zoomt hin, ✕ bzw. Tippen hebt auf.
- **Kartenkacheln** bleiben auf dem Gerät gespeichert (App: bis 500 MB, Web: Service Worker `sw.js`,
  etwa 6000 Kacheln), älter als 30 Tage werden im Hintergrund erneuert; ohne Netz zeigt die Karte das
  Gespeicherte. Beim Fahren werden die Kacheln der nächsten ~3 km vorausgeladen (entlang der Route,
  sonst geradeaus), bewusst wenige wegen der OSM-Nutzungsregeln. Die Web-App öffnet sich auch offline.
- **Aufzeichnen (Web):** Der rote Knopf beim Fahren startet und hält die Aufzeichnung an; von selbst startet sie nicht.
  Nach mehr als drei Stunden Pause fragt Tacho, ob eine neue Fahrt beginnt.
- **Menü ☰** (oben rechts): Fahren/Planen, Kartenstil, geplante Tour (zeigen, laden, sichern, teilen, löschen) und
  aufgezeichnete Fahrt. In der App klappen Start/Ziel auf eine Zeile zusammen, sobald ein Ziel feststeht.
- **Grobplanungsseite:** https://ahojsenn.github.io/iphone_tacho/grob.html – Start, Ziel und
  Zwischenpunkte von Hand setzen, nur Luftlinien; mit geschätzter Wegstrecke, Tagen und GPX-Export.
- **Lange Strecken:** Was der öffentliche BRouter-Server nicht in 7 s schafft, rechnet Tacho in Teilstücken
  von etwa 80 km und setzt sie zusammen. Mit einem eigenen, kostenlosen Schlüssel von openrouteservice
  (Web: Menü ☰, App: Profil-Menü) folgen die Zwischenpunkte einem Weg über Land (Fähren gemieden). Etappen: Halbtag ≈ 75 km, Tag ≈ 150 km.

## App bauen und aufs Gerät spielen

Es braucht **Xcode 16 oder neuer** und eine Apple-ID (kostenlos genügt; dann läuft die App
7 Tage und muss danach neu aufgespielt werden). Der Ordner `Tacho/` ist als synchronisierte
Gruppe eingebunden: Neue Dateien darin landen automatisch im Target.

Einmalig:

1. Apple-ID in Xcode hinterlegen (*Einstellungen → Accounts*) und im Projekt das eigene Team
   eintragen (`DEVELOPMENT_TEAM`). Ist die Bundle-ID `com.ahojsenn.Tacho` vergeben, eine eigene wählen.
2. Gerät per Kabel verbinden, *Diesem Computer vertrauen*, **Entwicklermodus** einschalten
   (*Einstellungen → Datenschutz & Sicherheit*).
3. Wer per SSH bauen will: einmal `tools/setup-signing.sh` in einem Terminal **am Mac** ausführen
   (der Export des Schlüssels braucht eine Bestätigung im Fenster).

Danach:

```sh
tools/deploy.sh            # erstes verbundenes iPhone/iPad
tools/deploy.sh <Geräte-ID> # bestimmtes Gerät (xcrun devicectl list devices)
```

Beim ersten Start dem Entwickler vertrauen (*Einstellungen → Allgemein → VPN & Geräteverwaltung*).
Auf Geräten mit Firmenprofil (MDM) kann iOS den Start selbst signierter Apps verweigern.

## Hinweise

- **Hintergrund:** Solange „Aufnahme“ an ist, ortet die App mit „Beim Verwenden“ weiter, auch bei
  gesperrtem Bildschirm (blaue Anzeige in der Statusleiste). Bei „Pausiert“ endet die Ortung im Hintergrund.
- **GPX-Dateien** liegen in der Dateien-App unter *Auf meinem iPhone/iPad → Tacho*.
- **Kacheln:** Arbeitsspeicher plus bis zu 300 MB auf dem Gerät. Vorgeladen wird nur ein schmaler Rand
  um den sichtbaren Ausschnitt; massenhaftes Vorladen verbietet die
  [Tile Usage Policy](https://operations.osmfoundation.org/policies/tiles/). Für eine veröffentlichte
  App mit vielen Nutzern braucht es einen eigenen oder kommerziellen Kachelanbieter.
- **Routen:** öffentlicher Server `brouter.de`, der bei vielen Anfragen kurz bremst. Unterwegs wird
  die Route nicht neu berechnet.
- **Verkehrsprognose:** aus BRouters geschätzter Verkehrsklasse (1–7) bzw. der Straßenart, grob in
  Kfz pro Minute tagsüber umgerechnet. Radwege zählen als autofrei, auch neben Hauptstraßen.
  Zum Vergleichen von Routen gedacht, keine Zählung.
- **Belag:** aus den OSM-Angaben `surface`, `highway` und `tracktype` der Route. Ohne Route keine Anzeige.
- **Höhenmeter:** geglättet (Schwelle 3 m bei Routen, 5 m bei der GPS-Höhe des Tracks).

## Projektdokumentation

Vision, Anforderungen, Entscheidungen, Änderungsprotokoll und offene Fragen: siehe
[doku/README.md](doku/README.md).

## Lizenz

MIT, siehe [LICENSE](LICENSE). Die Kartendaten stammen von OpenStreetMap und stehen unter der
[ODbL](https://www.openstreetmap.org/copyright).
