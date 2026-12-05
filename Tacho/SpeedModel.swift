import Foundation
import CoreLocation

/// Liefert die aktuelle Geschwindigkeit aus GPS-Daten.
/// Die UI liest `speedKmh` und `authorizationStatus`.
@MainActor
final class SpeedModel: NSObject, ObservableObject {
    /// Aktuelle Geschwindigkeit in km/h. Startwert 0 (Stillstand).
    @Published private(set) var speedKmh: Double = 0

    /// Aktueller Berechtigungsstatus für Standortdienste.
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined

    private let locationManager = CLLocationManager()

    /// Nach dieser Zeit ohne gültige Geschwindigkeit wird 0 angezeigt.
    private let staleTimeout: Duration = .seconds(3)

    /// Läuft nach jedem gültigen Wert neu an und setzt bei Ablauf auf 0.
    private var staleResetTask: Task<Void, Never>?

    override init() {
        super.init()
        locationManager.delegate = self
        // Höchste Genauigkeit für eine möglichst exakte Geschwindigkeit.
        locationManager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        // Jede Positionsänderung melden, damit auch Stillstand erkannt wird.
        locationManager.distanceFilter = kCLDistanceFilterNone
        // Hinweis an das System: Nutzung für Sport/Fahrrad.
        locationManager.activityType = .fitness
        authorizationStatus = locationManager.authorizationStatus
    }

    /// Fragt die Berechtigung an (nur beim ersten Mal sichtbar) und startet die Ortung.
    func start() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            // Die Ortung startet im Delegate, sobald die Erlaubnis erteilt ist.
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            locationManager.startUpdatingLocation()
        default:
            // Abgelehnt oder eingeschränkt: nichts zu tun, die UI zeigt einen Hinweis.
            break
        }
    }

    /// Verarbeitet eine neue Geschwindigkeit in m/s.
    private func handle(speedMetersPerSecond: CLLocationSpeed) {
        // Negative Werte (z. B. -1) bedeuten „ungültig“ und werden ignoriert.
        guard speedMetersPerSecond >= 0 else { return }
        // Umrechnung m/s → km/h.
        speedKmh = speedMetersPerSecond * 3.6
        scheduleStaleReset()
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
            locationManager.startUpdatingLocation()
        default:
            locationManager.stopUpdatingLocation()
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
        // Nur die jüngste Position ist relevant.
        guard let speed = locations.last?.speed else { return }
        MainActor.assumeIsolated {
            handle(speedMetersPerSecond: speed)
        }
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
