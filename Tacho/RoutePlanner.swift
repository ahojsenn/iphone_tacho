import Foundation
import CoreLocation

/// Fortschritt einer Berechnung: Abschnitt `k` von `m` (zwischen Zwischenhalten),
/// darin Teilstück `i` von `n` (lange Abschnitte); `n == 0`: Leitweg über Land wird gesucht,
/// `n < 0`: Abschnitt beginnt.
struct CalcProgress {
    var i = 0, n = 0, k = 1, m = 1
    /// Nur der Teil am geänderten Zwischenhalt wird neu berechnet.
    var patch = false
}

/// Änderung an den Zwischenhalten (Index in `vias`, ggf. alte Lage).
enum ViaChange {
    case add(Int)
    case remove(Int, Waypoint)
    case move(Int, Waypoint)
}

/// Start, Zwischenhalte, Ziel und berechnete Route. Bleibt über App-Starts erhalten.
@MainActor
final class RoutePlanner: ObservableObject {
    /// Ab so viel Luftlinie zwischen Start und Ziel erst grob planen (Zwischenhalte setzen).
    static let roughKm = 75.0
    /// Wegstrecke ist meist etwa ein Viertel länger als die Luftlinie.
    static let detour = 1.25

    /// Startpunkt; `nil` heißt: aktuelle Position.
    @Published var start: Waypoint? { didSet { autoFit = true; save() } }
    @Published var destination: Waypoint? { didSet { autoFit = true; save() } }
    /// Neue Route automatisch ins Bild holen: nach neuem Start/Ziel ja, nach Zwischenhalt oder Profilwechsel nicht.
    @Published private(set) var autoFit = true
    /// Selbst gesetzte Zwischenhalte in Fahrtreihenfolge.
    @Published private(set) var vias: [Waypoint] = [] { didSet { save() } }
    /// Grobplanung: nur Luftlinien und Zwischenhalte, noch keine Route.
    @Published private(set) var rough = false { didSet { save() } }
    @Published var profile: RouteProfile = .trekking { didSet { autoFit = false; save() } }
    /// Etappenlänge in km (0 = keine Etappen).
    @Published var stageKm = 0 { didSet { save() } }
    @Published private(set) var progress: CalcProgress?
    /// Hinweis, falls der Leitweg über openrouteservice nicht geklappt hat.
    @Published private(set) var guideWarning: String?

    @Published private(set) var route: Route? { didSet { if route?.id != oldValue?.id { probe = nil; selection = nil } } }
    /// Ausgewählte Teilstrecke (Meter ab Start), im Höhenprofil per Ziehen gewählt.
    @Published var selection: ClosedRange<Double>?
    /// Angetippte Stelle der Route (Meter ab Start): im Höhenprofil und auf der Karte markiert.
    @Published var probe: Double?
    @Published private(set) var isCalculating = false
    /// Während einer Berechnung: alle Punkte, damit die Karte schon dorthin springen kann.
    @Published private(set) var pending: [CLLocationCoordinate2D]?
    @Published var errorText: String?

    /// Bereits berechnete Routen je Profil für dieselben Punkte.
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
        var vias: [Waypoint]?
        var rough: Bool?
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
            vias = s.vias ?? []
            rough = s.rough ?? false
        }
        loading = false
    }

    // MARK: Punkte und Grobplanung

    /// Start (oder eigene Position), Zwischenhalte und Ziel; leer, solange etwas fehlt.
    func points(currentLocation: CLLocationCoordinate2D?) -> [Waypoint] {
        guard let destination,
              let from = start ?? currentLocation.map({ Waypoint(name: "Meine Position", coordinate: $0) }) else { return [] }
        return [from] + vias + [destination]
    }

    /// Nach neuem Start oder Ziel: lange Strecke ohne Zwischenhalte → erst grob planen.
    func checkRough(currentLocation: CLLocationCoordinate2D?) {
        guard route?.importedName == nil, vias.isEmpty, let destination, let from = start?.coordinate ?? currentLocation else { return }
        if Self.distance(from, destination.coordinate) > Self.roughKm * 1000 {
            route = nil
            rough = true
        }
    }

    /// Zwischenhalt einfügen; ohne `at` dort, wo er den kleinsten Umweg erzeugt.
    func addVia(_ wp: Waypoint, at: Int? = nil, currentLocation: CLLocationCoordinate2D?) {
        let pts = points(currentLocation: currentLocation).map(\.coordinate)
        var index = vias.count
        if let at {
            index = min(max(0, at), vias.count)
        } else if pts.count > 1 {
            var best = Double.infinity
            for k in 1..<pts.count {
                let cost = Self.distance(pts[k - 1], wp.coordinate) + Self.distance(wp.coordinate, pts[k])
                    - Self.distance(pts[k - 1], pts[k])
                if cost < best { best = cost; index = k - 1 }
            }
        }
        vias.insert(wp, at: index)
        viasChanged(.add(index), currentLocation: currentLocation)
    }

    func removeVia(at i: Int, currentLocation: CLLocationCoordinate2D?) {
        guard vias.indices.contains(i) else { return }
        let old = vias.remove(at: i)
        viasChanged(.remove(i, old), currentLocation: currentLocation)
    }

    func moveVia(at i: Int, to wp: Waypoint, currentLocation: CLLocationCoordinate2D?) {
        guard vias.indices.contains(i) else { return }
        let old = vias[i]
        vias[i] = wp
        viasChanged(.move(i, old), currentLocation: currentLocation)
    }

    /// Nur den Namen ändern (z. B. nach der Ortssuche), ohne neu zu rechnen.
    func renameVia(at i: Int, to name: String) {
        guard vias.indices.contains(i) else { return }
        vias[i].name = name
    }

    private func viasChanged(_ change: ViaChange, currentLocation: CLLocationCoordinate2D?) {
        autoFit = false
        if rough {
            route = nil
            save()
            return
        }
        // Mit bestehender Route nur den Teil am Zwischenhalt neu berechnen; die alte bleibt so lange sichtbar.
        if let old = route, old.profile == profile, !isCalculating {
            save()
            patch(old, change, currentLocation: currentLocation)
            return
        }
        route = nil
        save()
        calculate(currentLocation: currentLocation)
    }

    /// Neuer, gelöschter oder verschobener Zwischenhalt: Die übrigen Abschnitte der alten Route bleiben;
    /// neu berechnet werden nur die Abschnitte am Punkt (bei sehr langen nur ein Fenster um den Punkt).
    private func patch(_ old: Route, _ change: ViaChange, currentLocation: CLLocationCoordinate2D?) {
        let pts = points(currentLocation: currentLocation).map(\.coordinate)
        let n = old.points.count
        let k: Int, previous: CLLocationCoordinate2D?
        switch change {
        case .add(let i): k = i; previous = nil
        case .remove(let i, let w): k = i; previous = w.coordinate
        case .move(let i, let w): k = i; previous = w.coordinate
        }
        let isRemove: Bool = { if case .remove = change { return true } else { return false } }()
        let nextIndex = isRemove ? k + 1 : k + 2
        guard n > 1, pts.indices.contains(k), pts.indices.contains(nextIndex) else {
            route = nil
            calculate(currentLocation: currentLocation)
            return
        }
        let prev = pts[k], next = pts[nextIndex]
        let via: CLLocationCoordinate2D? = isRemove ? nil : pts[k + 1]
        let iPrev = k == 0 ? 0 : old.nearestIndex(to: prev, in: 0...(n - 1))
        let iNext = nextIndex == pts.count - 1 ? n - 1 : old.nearestIndex(to: next, in: iPrev...(n - 1))
        let iV = old.nearestIndex(to: previous ?? via!, in: iPrev...max(iPrev, iNext))
        let d = Self.distance
        var off = via.map { d($0, old.points[iV].coordinate) } ?? 0
        if let previous {
            // Umweg der alten Route über den bisherigen Punkt: so weit muss neu gerechnet werden.
            let section = old.points[iNext].dist - old.points[iPrev].dist
            off = max(off, (d(prev, previous) + d(previous, next) - d(prev, next)) / 2, (section - 1.3 * d(prev, next)) / 2)
        }
        // Abschnitt passt in eine Anfrage: die Abschnitte am Punkt ganz neu (genauso gut wie alles neu).
        let window = d(prev, next) <= BRouter.directMaxKm * 1000 ? Double.infinity : min(60_000, max(10_000, 2 * off + 10_000))
        let dV = old.points[iV].dist
        var i1 = iV, i2 = iV
        while i1 > iPrev && old.points[i1].dist > dV - window { i1 -= 1 }
        while i2 < iNext && old.points[i2].dist < dV + window { i2 += 1 }
        let p1 = old.points[i1], p2 = old.points[i2]
        let stops = [p1.coordinate] + (via.map { [$0] } ?? []) + [p2.coordinate]

        task?.cancel()
        isCalculating = true
        errorText = nil
        progress = CalcProgress(patch: true)
        pending = stops
        let profile = profile
        task = Task {
            do {
                var pieces: [Route] = []
                for j in 1..<stops.count where d(stops[j - 1], stops[j]) >= 25 {
                    pieces.append(try await BRouter.route(from: stops[j - 1], to: stops[j], profile: profile))
                    guard !Task.isCancelled else { return }
                }
                // Ohne neues Stück (Stichfahrt zum gelöschten Zwischenhalt): alte Route davor und danach verbinden.
                if pieces.isEmpty && (i1 == 0 || i2 == n - 1) { throw BRouter.Failure(message: "nichts zu berechnen") }
                var legs: [Route] = [], limits: [BRouter.SpikeLimit?] = []
                if i1 > 0 { legs.append(old.slice(0, i1)); limits.append(nil) }
                for (j, q) in pieces.enumerated() {
                    // Stichfahrten nur am Übergang alte Route → neues Stück, nie über feste Punkte hinweg.
                    limits.append(j == 0 && !legs.isEmpty && i1 != iPrev
                                  ? .init(back: p1.dist - old.points[iPrev].dist, fwd: q.length) : nil)
                    legs.append(q)
                }
                if i2 < n - 1 {
                    let back = pieces.last?.length ?? (p1.dist - old.points[iPrev].dist)
                    limits.append(i2 != iNext ? .init(back: back, fwd: old.points[iNext].dist - p2.dist) : nil)
                    legs.append(old.slice(i2, n - 1))
                }
                var r = BRouter.join(legs, profile: profile, limits: limits)
                r.legs = nil
                r.sections = vias.count + 1
                guard !Task.isCancelled else { return }
                prepareComparisons(pts)
                comparisons[profile] = r
                route = r
                isCalculating = false
                pending = nil
                progress = nil
                save()
            } catch {
                guard !Task.isCancelled else { return }
                // Anpassen hat nicht geklappt: ganz normal neu berechnen.
                isCalculating = false
                pending = nil
                progress = nil
                route = nil
                calculate(currentLocation: currentLocation)
            }
        }
    }

    func enterRough() {
        task?.cancel()
        isCalculating = false
        pending = nil
        progress = nil
        errorText = nil
        rough = true
    }

    func leaveRough(currentLocation: CLLocationCoordinate2D?) {
        autoFit = true
        rough = false
        calculate(currentLocation: currentLocation)
    }

    static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude))
    }

    // MARK: Berechnen

    /// Berechnet die Route neu, sobald Start (oder eigene Position) und Ziel bekannt sind.
    /// In der Grobplanung wird nichts berechnet.
    func calculate(currentLocation: CLLocationCoordinate2D?) {
        guard let destination else { return }
        guard let from = start?.coordinate ?? currentLocation else {
            errorText = "Eigene Position noch unbekannt. Start bitte selbst wählen."
            return
        }
        task?.cancel()
        errorText = nil
        guard !rough else {
            isCalculating = false
            pending = nil
            return
        }
        let pts = [from] + vias.map(\.coordinate) + [destination.coordinate]
        prepareComparisons(pts)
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
        pending = pts
        let profile = profile
        task = Task {
            defer { if !Task.isCancelled { isCalculating = false; pending = nil; progress = nil } }
            do {
                let r = try await Self.routeThrough(pts, profile: profile, guide: comparisons.values.first) { [weak self] p in
                    Task { @MainActor in
                        guard let self, !Task.isCancelled, self.isCalculating else { return }
                        self.progress = p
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

    /// Route über alle Punkte: jeden Abschnitt einzeln (lange in Teilstücken), dann zusammengesetzt.
    /// An selbst gesetzten Zwischenhalten wird nichts herausgeschnitten.
    private static func routeThrough(_ pts: [CLLocationCoordinate2D], profile: RouteProfile, guide: Route?,
                                     progress: ((CalcProgress) -> Void)? = nil,
                                     onGuideError: ((String) -> Void)? = nil) async throws -> Route {
        let m = pts.count - 1
        var parts: [Route] = []
        for k in 1...m {
            // Unveränderte Abschnitte kommen aus dem Speicher: Neuer oder gelöschter Zwischenhalt
            // → nur die Abschnitte daneben werden neu berechnet.
            let key = sectionKey(pts[k - 1], pts[k], profile)
            let part: Route
            if let cached = sectionCache[key] {
                part = cached
            } else {
                if m > 1 { progress?(CalcProgress(i: 0, n: -1, k: k, m: m)) }
                part = try await BRouter.route(from: pts[k - 1], to: pts[k], profile: profile, guide: m == 1 ? guide : nil,
                                               progress: { i, n in progress?(CalcProgress(i: i, n: n, k: k, m: m)) },
                                               onGuideError: onGuideError)
            }
            remember(part, key: key)
            parts.append(part)
        }
        if m == 1 { return parts[0] }
        var r = BRouter.join(parts, profile: profile, cutSpikes: false)
        r.legs = parts.reduce(0) { $0 + ($1.legs ?? 1) }
        r.sections = parts.count
        return r
    }

    /// Bereits berechnete Abschnitte (zwischen zwei Punkten, je Profil); zuletzt benutzte zuletzt.
    private static var sectionCache: [String: Route] = [:]
    private static var sectionOrder: [String] = []

    private static func sectionKey(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D, _ profile: RouteProfile) -> String {
        String(format: "%@:%.5f,%.5f>%.5f,%.5f", profile.rawValue, a.latitude, a.longitude, b.latitude, b.longitude)
    }

    private static func remember(_ r: Route, key: String) {
        sectionCache[key] = r
        sectionOrder.removeAll { $0 == key }
        sectionOrder.append(key)
        while sectionOrder.count > 60 { sectionCache[sectionOrder.removeFirst()] = nil }
    }

    /// Vergleich gilt nur für dieselben Punkte (auf etwa 10 m genau).
    private func prepareComparisons(_ pts: [CLLocationCoordinate2D]) {
        let key = pts.map { String(format: "%.4f,%.4f", $0.latitude, $0.longitude) }.joined(separator: ">")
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
        guard !rough, let destination, let from = start?.coordinate ?? currentLocation, !isComparing else { return }
        let pts = [from] + vias.map(\.coordinate) + [destination.coordinate]
        prepareComparisons(pts)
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
                    comparisons[p] = try await Self.routeThrough(pts, profile: p, guide: route ?? comparisons.values.first)
                } catch {
                    guard !Task.isCancelled else { return }
                    compareErrors[p] = error.localizedDescription
                }
                try? await Task.sleep(for: .seconds(2.5))
                guard !Task.isCancelled else { return }
            }
        }
    }

    // MARK: GPX

    /// GPX übernehmen: ein Track wird direkt zur Route, sonst werden die Punkte zur Grobplanung.
    /// Wirft, wenn die Datei keine brauchbaren Punkte enthält.
    func importGPX(_ g: GPXFile, fileName: String) throws {
        let base = g.name?.isEmpty == false ? g.name! : fileName
        task?.cancel()
        compareTask?.cancel()
        isComparing = false
        isCalculating = false
        pending = nil
        progress = nil
        errorText = nil
        comparisons = [:]
        compareErrors = [:]
        comparisonKey = nil
        if g.track.count >= 2, let a = g.track.first, let z = g.track.last {
            let r = Route(track: g.track, profile: profile, name: base)
            route = r
            vias = []
            rough = false
            start = Waypoint(name: "Start (\(base))", coordinate: .init(latitude: a.lat, longitude: a.lon))
            destination = Waypoint(name: "Ziel (\(base))", coordinate: .init(latitude: z.lat, longitude: z.lon))
            // Als berechnet für diese Punkte merken: Eine Neuberechnung übernimmt dann den Track.
            let pts = [CLLocationCoordinate2D(latitude: a.lat, longitude: a.lon), CLLocationCoordinate2D(latitude: z.lat, longitude: z.lon)]
            prepareComparisons(pts)
            comparisons[profile] = r
        } else if g.marks.count >= 2 {
            let m = g.marks.enumerated().map { i, q in
                Waypoint(name: q.name ?? (i == 0 ? "Start" : "Punkt \(i + 1)"), coordinate: .init(latitude: q.lat, longitude: q.lon))
            }
            route = nil
            rough = true
            vias = Array(m.dropFirst().dropLast())
            start = m.first
            destination = m.last
        } else {
            throw BRouter.Failure(message: "In der Datei sind keine Track- oder Routenpunkte.")
        }
        save()
    }

    /// Geplante Route als GPX-Track bzw. in der Grobplanung die Punkte als GPX-Route; als Datei zum Teilen.
    func exportGPX(currentLocation: CLLocationCoordinate2D?) throws -> URL {
        let pts = points(currentLocation: currentLocation)
        let title = pts.count > 1 ? "\(pts[0].name) – \(pts[pts.count - 1].name)" : "Route"
        let text: String
        if !rough, let route { text = route.gpx(title: title) }
        else if pts.count > 1 { text = GPXFile.route(pts, title: title) }
        else { throw BRouter.Failure(message: "Noch keine Route geplant.") }
        let safe = title.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: "-")
        let url = URL.temporaryDirectory.appending(path: "\(safe.isEmpty ? "route" : String(safe.prefix(60))).gpx")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// Start und Ziel tauschen (Zwischenhalte umgekehrt). Ist der Start die eigene Position,
    /// wird sie als fester Punkt übernommen.
    func swap(currentLocation: CLLocationCoordinate2D?) {
        let newStart = destination
        let newDest = start ?? currentLocation.map { Waypoint(name: "Meine Position", coordinate: $0) }
        vias.reverse()
        route = nil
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
        vias = []
        rough = false
        destination = nil
        start = nil
        route = nil
        errorText = nil
        save()
    }

    private func save() {
        guard !loading else { return }
        let s = Stored(start: start, destination: destination, profile: profile, route: route, stageKm: stageKm,
                       vias: vias, rough: rough)
        try? FileManager.default.createDirectory(at: storeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(s).write(to: storeURL, options: .atomic)
    }
}
