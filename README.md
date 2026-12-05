# Tacho – Fahrrad-Tacho für iOS

**▶ Web-App öffnen: https://ahojsenn.github.io/iphone_tacho/**
(ohne GPS ausprobieren: [Demo-Fahrt](https://ahojsenn.github.io/iphone_tacho/?demo))

<p>
  <img src="docs/img/screenshot.png" height="360" alt="Web-App im Querformat während der Demo-Fahrt: 31 km/h über einer OpenStreetMap-Karte">
  <img src="docs/img/screenshot-portrait.png" height="360" alt="Web-App im Hochformat während der Demo-Fahrt: 31 km/h über einer OpenStreetMap-Karte">
</p>

Große km/h-Anzeige über einer OpenStreetMap-Karte. SwiftUI, iOS 17+, keine Abhängigkeiten.

## Dateien

```
Tacho.xcodeproj/       Xcode-Projekt
Tacho/
├── TachoApp.swift     App-Einstieg, Display-an über scenePhase
├── ContentView.swift  Karte + Geschwindigkeitsanzeige + Attribution
├── SpeedModel.swift   CLLocationManager-Delegate, liefert km/h
├── OSMMapView.swift   MKMapView mit OSM-Kacheln (UIViewRepresentable)
└── Assets.xcassets    App-Icon (1024 × 1024)
tools/
└── make_icon.swift    erzeugt das App-Icon neu
docs/
├── index.html         Web-App (GitHub Pages)
└── img/tacho-icon.png Icon für den Home-Bildschirm
```

Icon neu erzeugen (läuft auf macOS, auch ohne Xcode):

```sh
swift tools/make_icon.swift "$PWD/Tacho/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
```

## Web-App (ohne Xcode, ohne Gebühr)

Dieselbe Anzeige gibt es als Web-App in `docs/index.html`. GitHub Pages veröffentlicht sie unter
**https://ahojsenn.github.io/iphone_tacho/**.

- Auf dem iPhone in Safari öffnen, **Start** tippen und den Standort erlauben.
- Über *Teilen → Zum Home-Bildschirm* wird daraus eine Vollbild-App.
- Ohne GPS ausprobieren: https://ahojsenn.github.io/iphone_tacho/?demo
- Querformat lässt sich im Web nicht erzwingen. Dafür die Ausrichtungssperre im Kontrollzentrum
  lösen und das iPhone drehen.
- Der Bildschirm bleibt über die Screen Wake Lock API an. Als Home-Bildschirm-App ist das meines Wissens
  erst ab iOS 18.4 zuverlässig.
- Liefert der Browser keine Geschwindigkeit, wird sie aus Strecke und Zeit berechnet.

## In Xcode öffnen

Das Projekt `Tacho.xcodeproj` liegt bei. Es braucht **Xcode 16 oder neuer**. Der Ordner `Tacho/`
ist als synchronisierte Gruppe eingebunden: Neue Dateien darin landen automatisch im Target.

Schon gesetzt sind:
- iOS 17.0 als Deployment Target, nur iPhone
- nur Querformat (Landscape Left und Right)
- `NSLocationWhenInUseUsageDescription`: „Die Geschwindigkeit wird über GPS ermittelt.“
- Bundle-ID `com.ahojsenn.Tacho`, automatisches Signing

Selbst erledigen musst du nur:

1. `Tacho.xcodeproj` doppelklicken.
2. **Signing:** Target *Tacho* → *Signing & Capabilities* → *Team*: eigene Apple-ID wählen
   (ggf. über *Add an Account…* in Xcode anmelden). Ist die Bundle-ID schon vergeben, eine
   eigene eintragen.
3. **Auf dem iPhone starten:** iPhone per Kabel verbinden, als Ziel wählen und ▶ drücken.
   - Beim ersten Mal auf dem iPhone den **Entwicklermodus** aktivieren
     (*Einstellungen → Datenschutz & Sicherheit → Entwicklermodus*).
   - Dem Entwicklerzertifikat vertrauen
     (*Einstellungen → Allgemein → VPN & Geräteverwaltung*).

Das gewählte Team speichert Xcode in `project.pbxproj`. Diese Änderung kannst du committen.

Im Simulator lässt sich Bewegung über *Features → Location → City Bicycle Ride* testen.

## Annahmen

- **Display an:** `isIdleTimerDisabled` folgt der `scenePhase`. Bei `.active` ist es `true`,
  bei `.inactive` und `.background` ist es `false`. So wird der Wert beim Verlassen der App
  zuverlässig zurückgesetzt.
- **Ungültige Geschwindigkeit und Timeout:** Werte mit `speed < 0` werden ignoriert, wie in
  der Vorgabe. Kommt **3 Sekunden** lang kein gültiger Wert, springt die Anzeige auf 0. Das gilt
  auch, wenn das iPhone im Stand nur noch ungültige Werte oder gar keine Updates mehr liefert.
  Die Dauer steht in `SpeedModel.staleTimeout`.
- **Keine Glättung:** Die Werte von `CLLocation.speed` werden ungefiltert angezeigt.
- **Ortungsparameter:** Zusätzlich zur Vorgabe gelten `distanceFilter = kCLDistanceFilterNone`
  und `activityType = .fitness`.
- **Karte nicht bedienbar:** `isUserInteractionEnabled = false`. Eine versehentliche Berührung
  am Lenker beendet so nicht das Folgen des Standorts. Geht das Folgen trotzdem verloren, wird
  `.follow` im Delegate wieder gesetzt.
- **Zoomstufe:** Die Karte nutzt die Zoomstufe, die MapKit für `.follow` wählt. Die Kacheln
  reichen bis Zoom 19 (`maximumZ = 19`).
- **OSM-Kachelserver:** `tile.openstreetmap.org` ist für den privaten Gebrauch gedacht. Für eine
  veröffentlichte App mit vielen Nutzern verlangt die
  [Tile Usage Policy](https://operations.osmfoundation.org/policies/tiles/) einen eigenen oder
  kommerziellen Kachelanbieter. Die Kacheln lädt `MKTileOverlay` mit dem Standard-User-Agent
  der App. Ein Kachel-Cache über den URL-Cache des Systems hinaus ist nicht eingebaut.
- **Apple-Logo / „Rechtliches“:** MapKit blendet beides trotz OSM-Kacheln weiterhin ein. Das
  lässt sich nicht abschalten.
- **Abgelehnte Berechtigung:** Die App zeigt einen kurzen Hinweis unter „km/h“. Sie öffnet die
  Einstellungen nicht automatisch.
- **Projekt von Hand erstellt:** `Tacho.xcodeproj` ist nicht mit Xcode erzeugt, sondern
  nach dem Muster der Xcode-16-Vorlage geschrieben.
- **App-Icon:** ein einzelnes 1024-px-Bild ohne Transparenz. Xcode leitet daraus alle Größen
  ab. Es gibt keine eigenen Varianten für Dark Mode oder getönte Icons.
- **Nebenläufigkeit:** `SpeedModel` ist `@MainActor`. Die Delegate-Methoden sind `nonisolated`
  und wechseln mit `MainActor.assumeIsolated` auf den Main Actor. Das geht, weil der
  `CLLocationManager` auf dem Main-Thread erzeugt wird. So kompiliert der Code ohne Warnungen
  im Swift-5- und im Swift-6-Sprachmodus.
- **Hintergrund-Tracking:** nicht enthalten, wie vorgegeben. Im Hintergrund stoppt iOS die
  Ortung bei „When In Use“ selbst.

## Lizenz

MIT, siehe [LICENSE](LICENSE). Die Kartendaten stammen von OpenStreetMap und stehen unter der
[ODbL](https://www.openstreetmap.org/copyright).
