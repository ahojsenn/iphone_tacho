# Tacho – Fahrrad-Tacho für iOS

Große km/h-Anzeige über einer OpenStreetMap-Karte. SwiftUI, iOS 17+, keine Abhängigkeiten.

## Dateien

```
Tacho/
├── TachoApp.swift     App-Einstieg, Display-an über scenePhase
├── ContentView.swift  Karte + Geschwindigkeitsanzeige + Attribution
├── SpeedModel.swift   CLLocationManager-Delegate, liefert km/h
└── OSMMapView.swift   MKMapView mit OSM-Kacheln (UIViewRepresentable)
```

## In Xcode einrichten

1. **Projekt anlegen:** Xcode → *File → New → Project… → iOS → App*.
   - Product Name: `Tacho`
   - Interface: **SwiftUI**, Language: **Swift**
   - Testing / Storage: keine
   - Speicherort: dieser Ordner (oder beliebig).
2. **Dateien ersetzen:** Die von Xcode erzeugten `TachoApp.swift` und `ContentView.swift` löschen
   (*Move to Trash*). Dann die vier Dateien aus `Tacho/` per Drag & Drop in die Projektgruppe
   `Tacho` ziehen. Im Dialog **„Copy items if needed“** und das Target **Tacho** anhaken.
3. **Deployment Target:** Target *Tacho* → *General → Minimum Deployments* → **iOS 17.0**.
4. **Standort-Berechtigungstext:** Target *Tacho* → Tab **Info** → unter *Custom iOS Target
   Properties* mit „+“ einen Eintrag hinzufügen:
   - Key: `Privacy - Location When In Use Usage Description`
     (`NSLocationWhenInUseUsageDescription`)
   - Value: `Die Geschwindigkeit wird über GPS ermittelt.`

   (Alternativ unter *Build Settings* die Einstellung
   `INFOPLIST_KEY_NSLocationWhenInUseUsageDescription` setzen. Kein eigenes `Info.plist`
   anlegen, sonst kollidiert es mit dem generierten.)
5. **Nur Querformat:** Target *Tacho* → *General → Deployment Info → iPhone Orientation*:
   - ☐ Portrait, ☐ Upside Down, ☑ **Landscape Left**, ☑ **Landscape Right**
   - Auf dem iPad genauso, falls das Gerät mit angeboten wird.
     Sonst unter *Supported Destinations* das iPad entfernen.
6. **Signing:** Target *Tacho* → *Signing & Capabilities*:
   - ☑ *Automatically manage signing*
   - *Team*: eigene Apple-ID wählen (ggf. über *Add an Account…* in Xcode anmelden).
   - Falls die Bundle-ID schon vergeben ist, eine eindeutige wählen, z. B. `de.<name>.tacho`.
7. **Auf dem iPhone starten:** iPhone per Kabel verbinden, als Ziel wählen und ▶ drücken.
   - Beim ersten Mal auf dem iPhone den **Entwicklermodus** aktivieren
     (*Einstellungen → Datenschutz & Sicherheit → Entwicklermodus*).
   - Dem Entwicklerzertifikat vertrauen
     (*Einstellungen → Allgemein → VPN & Geräteverwaltung*).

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
- **Nebenläufigkeit:** `SpeedModel` ist `@MainActor`. Die Delegate-Methoden sind `nonisolated`
  und wechseln mit `MainActor.assumeIsolated` auf den Main Actor. Das geht, weil der
  `CLLocationManager` auf dem Main-Thread erzeugt wird. So kompiliert der Code ohne Warnungen
  im Swift-5- und im Swift-6-Sprachmodus.
- **Hintergrund-Tracking:** nicht enthalten, wie vorgegeben. Im Hintergrund stoppt iOS die
  Ortung bei „When In Use“ selbst.
