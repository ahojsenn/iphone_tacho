import Foundation
import CoreLocation
import UIKit

/// Liefert Geschwindigkeit, Position und Fahrtrichtung aus GPS-Daten
/// und gibt jede Position an die Track-Aufzeichnung weiter.
@MainActor
final class SpeedModel: NSObject, ObservableObject {
    /// Aktuelle Geschwindigkeit in km/h. Startwert 0 (Stillstand).
    @Published private(set) var speedKmh: Double = 0

    /// Letzte bekannte Position.
    @Published private(set) var location: CLLocation?

    /// Fahrtrichtung in Grad (0 = Norden). Bleibt im Stand auf dem letzten Wert.
    @Published private(set) var course: CLLocationDirection?

    /// Kompass: wohin die Oberkante des Bildschirms zeigt (Grad, 0 = Norden), falls verfügbar.
    @Published private(set) var compass: CLLocationDirection?

    /// Aktueller Berechtigungsstatus für Standortdienste.
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined

    let track: TrackRecorder

    private let locationManager = CLLocationManager()

    /// Hält die Ortung im Hintergrund am Leben (blaue Anzeige in der Statusleiste).
    private var backgroundSession: CLBackgroundActivitySession?

    /// Nach dieser Zeit ohne gültige Geschwindigkeit wird 0 angezeigt.
    private let staleTimeout: Duration = .seconds(3)

    /// Läuft nach jedem gültigen Wert neu an und setzt bei Ablauf auf 0.
    private var staleResetTask: Task<Void, Never>?
    /// Positionen der letzten Minute: Fahrtrichtung und Tempo, wenn das GPS ungenau ist (Zug, Auto).
    private var recent: [CLLocation] = []

    init(track: TrackRecorder) {
        self.track = track
        super.init()
        locationManager.delegate = self
        // Höchste Genauigkeit für eine möglichst exakte Geschwindigkeit.
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        // Jede Positionsänderung melden, damit auch Stillstand erkannt wird.
        locationManager.distanceFilter = kCLDistanceFilterNone
        // Hinweis an das System: Nutzung für Sport/Fahrrad.
        locationManager.activityType = .fitness
        // Nicht von selbst pausieren, sonst entstehen Lücken im Track.
        locationManager.pausesLocationUpdatesAutomatically = false
        authorizationStatus = locationManager.authorizationStatus
        // Kompass erst ab 4° Änderung melden, damit die Karte im Stand ruhig bleibt.
        locationManager.headingFilter = 4
        UIDevice.current.beginGeneratingDeviceOrientationNotifications()
        NotificationCenter.default.addObserver(forName: UIDevice.orientationDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.updateHeadingOrientation() }
        }
        updateHeadingOrientation()
    }

    /// Der Kompass soll sich auf die Oberkante des Bildschirms beziehen, auch im Querformat.
    private func updateHeadingOrientation() {
        let o = UIDevice.current.orientation
        guard [.portrait, .portraitUpsideDown, .landscapeLeft, .landscapeRight].contains(o),
              let c = CLDeviceOrientation(rawValue: Int32(o.rawValue)) else { return }
        locationManager.headingOrientation = c
    }

    /// Fragt die Berechtigung an (nur beim ersten Mal sichtbar) und startet die Ortung.
    func start() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            // Die Ortung startet im Delegate, sobald die Erlaubnis erteilt ist.
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            startUpdates()
        default:
            // Abgelehnt oder eingeschränkt: nichts zu tun, die UI zeigt einen Hinweis.
            break
        }
    }

    /// Hintergrundbetrieb folgt dem Aufnahme-Schalter: Ohne Aufnahme braucht es
    /// im Hintergrund kein GPS, das spart Akku.
    func updateBackgroundMode() {
        let background = track.isRecording && isAuthorized
        locationManager.allowsBackgroundLocationUpdates = background
        locationManager.showsBackgroundLocationIndicator = background
        if background, backgroundSession == nil {
            backgroundSession = CLBackgroundActivitySession()
        } else if !background {
            backgroundSession?.invalidate()
            backgroundSession = nil
        }
    }

    /// Die App wechselt in den Hintergrund: ohne Aufnahme die Ortung anhalten.
    func enterBackground() {
        track.save()
        if !track.isRecording { locationManager.stopUpdatingLocation() }
        locationManager.stopUpdatingHeading()
    }

    /// Die App ist wieder vorne.
    func enterForeground() {
        if isAuthorized { startUpdates() }
    }

    private var isAuthorized: Bool {
        [.authorizedWhenInUse, .authorizedAlways].contains(locationManager.authorizationStatus)
    }

    private func startUpdates() {
        updateBackgroundMode()
        locationManager.startUpdatingLocation()
        if CLLocationManager.headingAvailable() { locationManager.startUpdatingHeading() }
    }

    /// Verarbeitet neue Positionen (im Hintergrund kommen sie teils gebündelt).
    private func handle(locations: [CLLocation]) {
        for loc in locations {
            updateCourse(with: loc)
            location = loc
            track.add(loc)
            recent.append(loc)
        }
        guard let latest = locations.last else { return }
        recent.removeAll { latest.timestamp.timeIntervalSince($0.timestamp) > 60 }
        // Negative Werte (z. B. -1) bedeuten „ungültig“: dann aus dem Weg der letzten Minute schätzen.
        if latest.speed >= 0 {
            speedKmh = latest.speed * 3.6
            scheduleStaleReset()
        } else if let old = recent.first(where: { latest.timestamp.timeIntervalSince($0.timestamp) >= 10 }) {
            let d = latest.distance(from: old), dt = latest.timestamp.timeIntervalSince(old.timestamp)
            speedKmh = d > 1.5 * max(latest.horizontalAccuracy, old.horizontalAccuracy) ? d / dt * 3.6 : 0
            scheduleStaleReset()
        }
    }

    /// Fahrtrichtung vom GPS, nur in Fahrt verlässlich; sonst aus den Positionen berechnet.
    private func updateCourse(with loc: CLLocation) {
        if loc.course >= 0, loc.speed > 1 {
            course = loc.course
            return
        }
        // Vom jüngsten früheren Punkt der letzten Minute, der deutlich weiter weg ist als die
        // Messungenauigkeit (im Zug ist das GPS oft ±50 m und mehr).
        let need = max(2 * loc.horizontalAccuracy, 30)
        for prev in recent.reversed() {
            guard loc.timestamp.timeIntervalSince(prev.timestamp) <= 60 else { break }
            if loc.distance(from: prev) > need + prev.horizontalAccuracy {
                course = Self.bearing(from: prev.coordinate, to: loc.coordinate)
                return
            }
        }
    }

    /// Richtung von a nach b in Grad (0 = Norden, im Uhrzeigersinn).
    private static func bearing(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> CLLocationDirection {
        let rad = Double.pi / 180
        let dLon = (b.longitude - a.longitude) * rad
        let y = sin(dLon) * cos(b.latitude * rad)
        let x = cos(a.latitude * rad) * sin(b.latitude * rad) - sin(a.latitude * rad) * cos(b.latitude * rad) * cos(dLon)
        return (atan2(y, x) / rad + 360).truncatingRemainder(dividingBy: 360)
    }

    /// Startet den Timeout neu: Kommt bis zum Ablauf kein gültiger Wert,
    /// steht das Rad vermutlich still, und die Anzeige springt auf 0.
    private func scheduleStaleReset() {
        staleResetTask?.cancel()
        staleResetTask = Task { [weak self, staleTimeout] in
            // Bei Abbruch (neuer gültiger Wert) wirft sleep, dann passiert nichts.
            guard (try? await Task.sleep(for: staleTimeout)) != nil else { return }
            self?.speedKmh = 0
        }
    }

    /// Reagiert auf eine geänderte Berechtigung.
    private func handle(authorization status: CLAuthorizationStatus) {
        authorizationStatus = status
        switch status {
        case .authorizedWhenInUse, .authorizedAlways:
            startUpdates()
        default:
            locationManager.stopUpdatingLocation()
            updateBackgroundMode()
            staleResetTask?.cancel()
            speedKmh = 0
        }
    }
}

// MARK: - CLLocationManagerDelegate

extension SpeedModel: CLLocationManagerDelegate {
    // Der CLLocationManager wurde auf dem Main-Thread erzeugt, daher kommen
    // die Delegate-Aufrufe ebenfalls auf dem Main-Thread an.

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated {
            handle(locations: locations)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        guard newHeading.headingAccuracy >= 0 else { return }
        let deg = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        MainActor.assumeIsolated { compass = deg }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        MainActor.assumeIsolated {
            handle(authorization: status)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Kurzzeitige Fehler (z. B. kein GPS-Empfang) ignorieren;
        // die Ortung läuft weiter und liefert wieder Werte, sobald möglich.
    }
}
