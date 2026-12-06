import Foundation
import CoreLocation

/// Start, Ziel und berechnete Route. Bleibt über App-Starts erhalten.
@MainActor
final class RoutePlanner: ObservableObject {
    /// Startpunkt; `nil` heißt: aktuelle Position.
    @Published var start: Waypoint? { didSet { save() } }
    @Published var destination: Waypoint? { didSet { save() } }
    @Published var profile: RouteProfile = .trekking { didSet { save() } }
    /// Etappenlänge in km (0 = keine Etappen).
    @Published var stageKm = 0 { didSet { save() } }
    /// Während einer Berechnung in Teilstücken: (aktuelles, Anzahl).
    @Published private(set) var progress: (Int, Int)?
    /// Hinweis, falls der Leitweg über openrouteservice nicht geklappt hat.
    @Published private(set) var guideWarning: String?

    @Published private(set) var route: Route?
    @Published private(set) var isCalculating = false
    /// Während einer Berechnung: Start und Ziel, damit die Karte schon dorthin springen kann.
    @Published private(set) var pending: (from: CLLocationCoordinate2D, to: CLLocationCoordinate2D)?
    @Published var errorText: String?

    /// Bereits berechnete Routen je Profil für dieselben Start- und Zielpunkte.
    @Published private(set) var comparisons: [RouteProfile: Route] = [:]
    @Published private(set) var isComparing = false
    /// Profile, die beim Vergleich nicht berechnet werden konnten, mit Fehlermeldung.
    @Published private(set) var compareErrors: [RouteProfile: String] = [:]
    private var comparisonKey: String?
    private var compareTask: Task<Void, Never>?

    private struct Stored: Codable {
        var start: Waypoint?
        var destination: Waypoint?
        var profile: RouteProfile
        var route: Route?
        var stageKm: Int?
    }

    private let storeURL = URL.applicationSupportDirectory.appending(path: "route.json")
    private var loading = false
    private var task: Task<Void, Never>?

    init() {
        loading = true
        if let data = try? Data(contentsOf: storeURL),
           let s = try? JSONDecoder().decode(Stored.self, from: data) {
            start = s.start
            destination = s.destination
            profile = s.profile
            route = s.route
            stageKm = s.stageKm ?? 0
        }
        loading = false
    }

    /// Berechnet die Route neu, sobald Start (oder eigene Position) und Ziel bekannt sind.
    func calculate(currentLocation: CLLocationCoordinate2D?) {
        guard let destination else { return }
        guard let from = start?.coordinate ?? currentLocation else {
            errorText = "Eigene Position noch unbekannt. Start bitte selbst wählen."
            return
        }
        task?.cancel()
        errorText = nil
        prepareComparisons(from: from, to: destination.coordinate)
        // Schon für dieses Profil berechnet: ohne neue Anfrage übernehmen.
        if let cached = comparisons[profile] {
            isCalculating = false
            pending = nil
            route = cached
            save()
            return
        }
        isCalculating = true
        guideWarning = nil
        pending = (from, destination.coordinate)
        let profile = profile
        task = Task {
            defer { if !Task.isCancelled { isCalculating = false; pending = nil; progress = nil } }
            do {
                let r = try await BRouter.route(from: from, to: destination.coordinate, profile: profile,
                                                guide: comparisons.values.first) { [weak self] i, n in
                    Task { @MainActor in
                        guard let self, !Task.isCancelled, self.isCalculating else { return }
                        self.progress = (i, n)
                    }
                } onGuideError: { [weak self] msg in
                    Task { @MainActor in self?.guideWarning = msg }
                }
                guard !Task.isCancelled else { return }
                comparisons[profile] = r
                route = r
                save()
            } catch {
                guard !Task.isCancelled else { return }
                errorText = error.localizedDescription
            }
        }
    }

    /// Vergleich gilt nur für dieselben Punkte (auf etwa 10 m genau).
    private func prepareComparisons(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D) {
        let key = String(format: "%.4f,%.4f>%.4f,%.4f", from.latitude, from.longitude, to.latitude, to.longitude)
        if key != comparisonKey {
            compareTask?.cancel()
            isComparing = false
            comparisons = [:]
            compareErrors = [:]
            comparisonKey = key
        }
    }

    /// Berechnet die übrigen Profile nacheinander, mit Pausen, damit der öffentliche Server nicht bremst.
    /// Die gewählte Route bleibt dabei unverändert.
    func compareAll(currentLocation: CLLocationCoordinate2D?) {
        guard let destination, let from = start?.coordinate ?? currentLocation, !isComparing else { return }
        prepareComparisons(from: from, to: destination.coordinate)
        isComparing = true
        compareErrors = [:]
        compareTask = Task {
            defer { if !Task.isCancelled { isComparing = false } }
            for p in RouteProfile.allCases where comparisons[p] == nil {
                // Warten, bis die gerade laufende Berechnung fertig ist.
                while isCalculating { try? await Task.sleep(for: .milliseconds(300)) }
                guard !Task.isCancelled else { return }
                if comparisons[p] != nil { continue }
                do {
                    comparisons[p] = try await BRouter.route(from: from, to: destination.coordinate, profile: p,
                                                             guide: route ?? comparisons.values.first)
                } catch {
                    guard !Task.isCancelled else { return }
                    compareErrors[p] = error.localizedDescription
                }
                try? await Task.sleep(for: .seconds(2.5))
                guard !Task.isCancelled else { return }
            }
        }
    }

    /// Start und Ziel tauschen. Ist der Start die eigene Position, wird sie als fester Punkt übernommen.
    func swap(currentLocation: CLLocationCoordinate2D?) {
        let newStart = destination
        let newDest = start ?? currentLocation.map { Waypoint(name: "Meine Position", coordinate: $0) }
        start = newStart
        destination = newDest
    }

    func clear() {
        task?.cancel()
        compareTask?.cancel()
        isComparing = false
        comparisons = [:]
        compareErrors = [:]
        comparisonKey = nil
        isCalculating = false
        pending = nil
        destination = nil
        start = nil
        route = nil
        errorText = nil
        save()
    }

    private func save() {
        guard !loading else { return }
        let s = Stored(start: start, destination: destination, profile: profile, route: route, stageKm: stageKm)
        try? FileManager.default.createDirectory(at: storeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(s).write(to: storeURL, options: .atomic)
    }
}
