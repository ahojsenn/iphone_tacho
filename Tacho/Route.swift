import Foundation
import CoreLocation
import SwiftUI
import UIKit

/// Wegbeschaffenheit, grob zusammengefasst aus den OSM-Angaben `surface`, `highway` und `tracktype`.
enum Surface: String, Codable, CaseIterable {
    case asphalt, cobbles, gravel, unpaved, unknown

    var name: String {
        switch self {
        case .asphalt: "Asphalt"
        case .cobbles: "Pflaster"
        case .gravel: "Schotter"
        case .unpaved: "Unbefestigt"
        case .unknown: "Unbekannt"
        }
    }

    var color: Color {
        switch self {
        case .asphalt: Color(red: 0.35, green: 0.38, blue: 0.42)
        case .cobbles: Color(red: 0.62, green: 0.45, blue: 0.75)
        case .gravel: Color(red: 0.85, green: 0.65, blue: 0.25)
        case .unpaved: Color(red: 0.55, green: 0.38, blue: 0.2)
        case .unknown: Color(red: 0.78, green: 0.78, blue: 0.78)
        }
    }

    /// Ordnet die Weg-Angaben eines BRouter-Abschnitts ein, z. B. "highway=track surface=gravel".
    static func classify(wayTags: String) -> Surface {
        let tags = parseTags(wayTags)
        switch tags["surface"] {
        case "asphalt", "concrete", "concrete:plates", "concrete:lanes", "paved", "chipseal", "metal", "wood":
            return .asphalt
        case "paving_stones", "sett", "cobblestone", "unhewn_cobblestone", "bricks", "grass_paver":
            return .cobbles
        case "compacted", "fine_gravel", "gravel", "pebblestone", "rock":
            return .gravel
        case "ground", "dirt", "earth", "grass", "sand", "mud", "unpaved", "woodchips":
            return .unpaved
        default:
            break
        }
        // Ohne surface-Angabe: aus der Wegart schließen.
        switch tags["highway"] {
        case "track":
            switch tags["tracktype"] {
            case "grade1": return .asphalt
            case "grade2": return .gravel
            case "grade3", "grade4", "grade5": return .unpaved
            default: return .unknown
            }
        case "path", "footway", "bridleway", "steps", nil:
            return .unknown
        default:
            // Straßen und Radwege sind ohne Angabe in aller Regel asphaltiert.
            return .asphalt
        }
    }
}

/// "highway=track surface=gravel" → ["highway": "track", "surface": "gravel"]
func parseTags(_ wayTags: String) -> [String: String] {
    var tags: [String: String] = [:]
    for pair in wayTags.split(separator: " ") {
        let kv = pair.split(separator: "=", maxSplits: 1)
        if kv.count == 2 { tags[String(kv[0])] = String(kv[1]) }
    }
    return tags
}

/// Grobe Verkehrsprognose: Kraftfahrzeuge pro Minute auf einem Weg, tagsüber.
/// Grundlage ist BRouters `estimated_traffic_class` (1–7, aus dem Straßennetz geschätzt),
/// sonst die Straßenart. Faustformel: Kfz pro Tag ÷ 1000 ≈ Kfz pro Minute tagsüber
/// (rund 6 % des Tagesverkehrs je Stunde). Taugt zum Vergleichen, nicht als Zählung.
enum Traffic {
    static func carsPerMinute(wayTags: String) -> Double {
        let tags = parseTags(wayTags)
        let highway = tags["highway"] ?? ""
        // Wege ohne Autoverkehr.
        if ["cycleway", "footway", "path", "track", "pedestrian", "bridleway", "steps"].contains(highway) {
            return 0
        }
        // Fahrradstraßen: Autos nur als Anlieger.
        if tags["bicycle_road"] == "yes" || tags["cyclestreet"] == "yes" { return 0.3 }
        if let c = tags["estimated_traffic_class"].flatMap(Int.init) {
            return [1: 0.2, 2: 0.5, 3: 1.5, 4: 3, 5: 6, 6: 12, 7: 25][min(max(c, 1), 7)]!
        }
        switch highway.replacingOccurrences(of: "_link", with: "") {
        case "living_street", "service": return 0.2
        case "residential": return 0.5
        case "unclassified": return 0.8
        case "tertiary": return 3
        case "secondary": return 8
        case "primary": return 15
        case "trunk", "motorway": return 25
        default: return 0.5
        }
    }
}

/// Verkehrsstufe für die Anzeige.
enum TrafficLevel: Int, CaseIterable, Comparable {
    case none, low, medium, high

    init(carsPerMinute v: Double) {
        self = v < 0.3 ? .none : v < 2 ? .low : v < 6 ? .medium : .high
    }

    static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }

    var name: String {
        switch self {
        case .none: "autofrei"
        case .low: "autoarm"
        case .medium: "mäßig Verkehr"
        case .high: "autoreich"
        }
    }

    var color: Color {
        switch self {
        case .none: Color(red: 0.2, green: 0.7, blue: 0.35)
        case .low: Color(red: 0.6, green: 0.8, blue: 0.3)
        case .medium: Color(red: 0.95, green: 0.65, blue: 0.2)
        case .high: Color(red: 0.9, green: 0.25, blue: 0.2)
        }
    }
}

/// Fahrradprofile des öffentlichen BRouter-Servers.
enum RouteProfile: String, CaseIterable, Identifiable, Codable {
    case trekking, fastbike, lowtraffic = "fastbike-lowtraffic", safety, gravel
    var id: String { rawValue }
    var name: String {
        switch self {
        case .trekking: "Trekking"
        case .fastbike: "Schnell (Rennrad)"
        case .lowtraffic: "Schnell & autoarm"
        case .safety: "Ruhig & sicher"
        case .gravel: "Gravel"
        }
    }

    /// Linienfarbe auf der Karte, damit sich verglichene Routen unterscheiden (wie in der Web-App).
    var uiColor: UIColor {
        switch self {
        case .trekking: UIColor(red: 0.45, green: 0.25, blue: 0.90, alpha: 1)
        case .fastbike: UIColor(red: 0.12, green: 0.44, blue: 0.82, alpha: 1)
        case .lowtraffic: UIColor(red: 0.06, green: 0.62, blue: 0.53, alpha: 1)
        case .safety: UIColor(red: 0.84, green: 0.20, blue: 0.52, alpha: 1)
        case .gravel: UIColor(red: 0.60, green: 0.36, blue: 0.12, alpha: 1)
        }
    }
    var color: Color { Color(uiColor: uiColor) }
}

/// Ein benannter Punkt (Start oder Ziel).
struct Waypoint: Codable, Equatable {
    var name: String
    var lat: Double
    var lon: Double
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }

    init(name: String, coordinate: CLLocationCoordinate2D) {
        self.name = name
        lat = coordinate.latitude
        lon = coordinate.longitude
    }
}

/// Eine berechnete Route mit Höhen und Wegbeschaffenheit.
struct Route: Codable, Identifiable {
    struct Point: Codable {
        let lat: Double
        let lon: Double
        let ele: Double?
        /// Strecke vom Start bis hier (Meter).
        let dist: Double
        /// Höhenmeter bergauf vom Start bis hier (geglättet).
        let ascent: Double
        var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
    }

    /// Abschnitt mit einheitlicher Beschaffenheit, als Strecke vom Start gemessen.
    struct Segment: Codable {
        let from: Double
        let to: Double
        let surface: Surface
        /// Geschätzte Kfz pro Minute (fehlt bei Routen aus älteren App-Versionen).
        var traffic: Double?
    }

    var id = UUID()
    let profile: RouteProfile
    let points: [Point]
    let segments: [Segment]
    /// Fahrzeit laut BRouter (Sekunden).
    let duration: Double
    /// In so vielen Teilstücken berechnet (lange Strecken); `nil` = am Stück.
    var legs: Int? = nil
    /// Anzahl der Abschnitte zwischen selbst gesetzten Zwischenhalten; `nil` = einer.
    var sections: Int? = nil
    /// Aus einer GPX-Datei geladen (Name); dann ohne Belag und Verkehr.
    var importedName: String? = nil

    var length: Double { points.last?.dist ?? 0 }
    var ascent: Double { points.last?.ascent ?? 0 }

    /// Meter je Beschaffenheit.
    var surfaceShares: [(surface: Surface, meters: Double)] {
        var sums: [Surface: Double] = [:]
        for s in segments { sums[s.surface, default: 0] += s.to - s.from }
        return Surface.allCases.compactMap { s in sums[s].map { (s, $0) } }.filter { $0.meters > 0 }
    }

    /// Durchschnittlich geschätzte Kfz pro Minute über die ganze Strecke.
    var carsPerMinute: Double {
        let sum = segments.reduce(0) { $0 + ($1.to - $1.from) * ($1.traffic ?? 0) }
        return length > 0 ? sum / length : 0
    }

    var trafficLevel: TrafficLevel { TrafficLevel(carsPerMinute: carsPerMinute) }

    /// Meter je Verkehrsstufe.
    var trafficShares: [(level: TrafficLevel, meters: Double)] {
        var sums: [TrafficLevel: Double] = [:]
        for s in segments { sums[TrafficLevel(carsPerMinute: s.traffic ?? 0), default: 0] += s.to - s.from }
        return TrafficLevel.allCases.compactMap { l in sums[l].map { (l, $0) } }.filter { $0.meters > 0 }
    }

    func traffic(at distance: Double) -> Double? {
        segments.first { distance >= $0.from && distance <= $0.to }?.traffic
    }

    func surface(at distance: Double) -> Surface {
        segments.first { distance >= $0.from && distance <= $0.to }?.surface ?? .unknown
    }

    /// Eine Etappe: Abschnitt der Route mit Länge, Höhenmetern und Fahrzeit.
    struct Stage: Identifiable {
        let number: Int
        let from: Point
        let to: Point
        let duration: Double
        var id: Int { number }
        var length: Double { to.dist - from.dist }
        var ascent: Double { to.ascent - from.ascent }
    }

    /// Route in Etappen von etwa `km` aufteilen; leer, wenn sie kaum länger als eine Etappe ist.
    func stages(km: Int) -> [Stage] {
        guard km > 0, let last = points.last, let first = points.first else { return [] }
        let step = Double(km) * 1000
        guard length > step * 1.33 else { return [] }
        let n = max(2, Int((length / step).rounded()))
        var out: [Stage] = []
        var prev = first
        for i in 1...n {
            let d = length * Double(i) / Double(n)
            let end = i == n ? last : (points.first { $0.dist >= d } ?? last)
            out.append(Stage(number: i, from: prev, to: end, duration: duration * (end.dist - prev.dist) / length))
            prev = end
        }
        return out
    }

    /// Nächster Punkt der Route zu einer Position: Strecke ab Start und Abstand zur Route.
    func locate(_ coordinate: CLLocationCoordinate2D) -> (distance: Double, offRoute: Double, index: Int)? {
        let here = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        var best: (Double, Int)?
        for (i, p) in points.enumerated() {
            let d = here.distance(from: CLLocation(latitude: p.lat, longitude: p.lon))
            if best == nil || d < best!.0 { best = (d, i) }
        }
        guard let (off, i) = best else { return nil }
        return (points[i].dist, off, i)
    }
}

// MARK: - openrouteservice (Leitweg für lange Strecken)

/// Weg über Land (Fähren gemieden) von openrouteservice, nur als Vorlage für die Zwischenpunkte.
/// Braucht einen eigenen, kostenlosen Schlüssel von HeiGIT (openrouteservice.org).
enum OpenRouteService {
    static let keyDefaultsName = "orsKey"
    static var key: String? {
        let k = UserDefaults.standard.string(forKey: keyDefaultsName)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return k.isEmpty ? nil : k
    }

    static func guide(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D,
                      profile: RouteProfile, key: String) async throws -> Route {
        let ors: String
        switch profile {
        case .fastbike, .lowtraffic: ors = "cycling-road"
        case .gravel: ors = "cycling-mountain"
        default: ors = "cycling-regular"
        }
        var request = URLRequest(url: URL(string: "https://api.heigit.org/openrouteservice/v2/directions/\(ors)/geojson")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue(key, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "coordinates": [[a.longitude, a.latitude], [b.longitude, b.latitude]],
            "options": ["avoid_features": ["ferries"]],
            "instructions": false,
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard status == 200,
              let feature = (json?["features"] as? [[String: Any]])?.first,
              let coords = (feature["geometry"] as? [String: Any])?["coordinates"] as? [[Double]] else {
            switch status {
            case 401, 403: throw BRouter.Failure(message: "openrouteservice: Schlüssel ungültig.")
            case 429: throw BRouter.Failure(message: "openrouteservice: Tageskontingent erschöpft.")
            default:
                let err = json?["error"]
                let msg = (err as? [String: Any])?["message"] as? String ?? err as? String ?? "Fehler \(status)"
                throw BRouter.Failure(message: "openrouteservice: \(msg)")
            }
        }
        var points: [Route.Point] = []
        var dist = 0.0
        for c in coords where c.count >= 2 {
            if let p = points.last {
                dist += CLLocation(latitude: p.lat, longitude: p.lon).distance(from: CLLocation(latitude: c[1], longitude: c[0]))
            }
            points.append(.init(lat: c[1], lon: c[0], ele: nil, dist: dist, ascent: 0))
        }
        return Route(profile: profile, points: points, segments: [], duration: 0)
    }
}

// MARK: - BRouter

enum BRouter {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
        var isTooLong: Bool { message.contains("zu lang") }
        var isBusy: Bool { message.contains("ausgelastet") }
        var isUnroutable: Bool { message.contains("Keine Route") || message.contains("außerhalb") }
    }

    @MainActor private static var lastRequest = Date.distantPast
    static let legKm = 80.0          // Teilstücke von höchstens etwa so viel Luftlinie
    static let directMaxKm = 120.0   // bis hierhin erst am Stück versuchen

    /// Berechnet eine Route über brouter.de. Lange Strecken rechnet der öffentliche Server nicht
    /// in 7 s: dann in Teilstücken von etwa `legKm` Luftlinie, nacheinander, und zusammengesetzt.
    /// Die Zwischenpunkte liegen auf einer schon bekannten Route (`guide`), sonst auf der Luftlinie.
    /// `progress(0, 0)`: Leitweg über Land wird gesucht; `progress(i, n)`: Teilstück i von n.
    /// `onGuideError`: Der Leitweg über openrouteservice hat nicht geklappt (es geht ohne weiter).
    static func route(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D, profile: RouteProfile,
                      guide: Route? = nil, progress: ((Int, Int) -> Void)? = nil,
                      onGuideError: ((String) -> Void)? = nil) async throws -> Route {
        var guide = guide
        let km = CLLocation(latitude: a.latitude, longitude: a.longitude)
            .distance(from: CLLocation(latitude: b.latitude, longitude: b.longitude)) / 1000
        if km <= directMaxKm {
            do { return try await leg(from: a, to: b, profile: profile) }
            catch let f as Failure where f.isTooLong {}
        }
        // Ohne bekannte Route: Leitweg über Land holen, falls ein Schlüssel hinterlegt ist.
        if guide == nil, let key = OpenRouteService.key {
            progress?(0, 0)
            do { guide = try await OpenRouteService.guide(from: a, to: b, profile: profile, key: key) }
            catch { onGuideError?(error.localizedDescription) }
        }
        // Auf dem Leitweg in Stücke von etwa `legKm` Wegstrecke, sonst nach Luftlinie.
        let n = max(2, Int(((guide.map { $0.length / 1000 * 0.8 } ?? km) / legKm).rounded(.up)))
        var vias = [a]
        for i in 1..<n {
            let t = Double(i) / Double(n)
            if let guide, let last = guide.points.last {
                let p = guide.points.first { $0.dist >= guide.length * t } ?? last
                vias.append(p.coordinate)
            } else {
                vias.append(.init(latitude: a.latitude + (b.latitude - a.latitude) * t,
                                  longitude: a.longitude + (b.longitude - a.longitude) * t))
            }
        }
        vias.append(b)

        var legs: [Route] = []
        var current = a
        for i in 0..<n {
            progress?(i + 1, n)
            let (part, end) = try await span(from: current, to: vias[i + 1], fixedEnd: i == n - 1, profile: profile, depth: 0)
            legs += part
            current = end
        }
        return join(legs, profile: profile)
    }

    static let nudgeKm: [Double] = [3, -3, 8, -8, 15, -15, 30, -30, 60, -60, 100, -100, 150, -150]

    /// Punkt `b` quer zur Richtung a→b um `km` versetzen.
    private static func offsetAcross(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D, km: Double) -> CLLocationCoordinate2D {
        let k = cos(a.latitude * .pi / 180)
        let dx = (b.longitude - a.longitude) * k, dy = b.latitude - a.latitude
        let len = max(hypot(dx, dy), 1e-9), deg = km / 111
        return .init(latitude: b.latitude + dx / len * deg, longitude: b.longitude - dy / len * deg / k)
    }

    /// Strecke a→b, notfalls in Stücken: Ist sie dem Server zu lang, wird sie halbiert (bis zu 4-mal);
    /// findet er b nicht (Meer, Sperrgebiet) und darf b sich bewegen, wird b seitlich versetzt.
    /// Liefert die Teilstücke und den tatsächlich erreichten Endpunkt.
    private static func span(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D, fixedEnd: Bool,
                             profile: RouteProfile, depth: Int) async throws -> ([Route], CLLocationCoordinate2D) {
        let candidates = [b] + (fixedEnd ? [] : nudgeKm.map { offsetAcross(a, b, km: $0) })
        for (ci, c) in candidates.enumerated() {
            do {
                return ([try await leg(from: a, to: c, profile: profile)], c)
            } catch let f as Failure {
                if f.isUnroutable && ci < candidates.count - 1 { continue }
                guard f.isTooLong && depth < 4 else {
                    if f.isUnroutable && !fixedEnd {
                        throw Failure(message: "Keine Route gefunden: Ein automatischer Zwischenpunkt liegt ungünstig (z. B. im Meer)."
                                      + (OpenRouteService.key == nil ? " Mit einem Schlüssel für openrouteservice (Profil-Menü) folgen die Zwischenpunkte einem Weg über Land." : ""))
                    }
                    throw f
                }
                let mid = CLLocationCoordinate2D(latitude: (a.latitude + c.latitude) / 2, longitude: (a.longitude + c.longitude) / 2)
                let (left, end) = try await span(from: a, to: mid, fixedEnd: false, profile: profile, depth: depth + 1)
                let (right, end2) = try await span(from: end, to: c, fixedEnd: fixedEnd, profile: profile, depth: depth + 1)
                return (left + right, end2)
            }
        }
        throw Failure(message: "Keine Route gefunden.")
    }

    /// Teilstücke zu einer Route zusammensetzen. Stichfahrten an den Zwischenpunkten
    /// (hin und auf demselben Weg zurück, z. B. in ein Sackgassental) werden herausgeschnitten.
    /// Wie weit (Meter) vor bzw. nach einem Übergang eine Stichfahrt herausgeschnitten werden darf.
    struct SpikeLimit {
        var back = 150_000.0
        var fwd = 150_000.0
    }

    static func join(_ legs: [Route], profile: RouteProfile, cutSpikes: Bool = true) -> Route {
        join(legs, profile: profile, limits: legs.map { _ in cutSpikes ? SpikeLimit() : nil })
    }

    /// Teilstücke verbinden; `limits[i]`: Stichfahrt am Übergang vor Teilstück `i` (nil = nicht schneiden).
    static func join(_ legs: [Route], profile: RouteProfile, limits: [SpikeLimit?]) -> Route {
        var points: [Route.Point] = [], segments: [Route.Segment] = []
        var rawLength = 0.0, rawDuration = 0.0
        for (li, leg) in legs.enumerated() {
            rawLength += leg.length
            rawDuration += leg.duration
            var skip = 0
            if li > 0, li < limits.count, let limit = limits[li],
               let cut = spike(points, leg.points, back: limit.back, fwd: limit.fwd) {
                points.removeSubrange((cut.a + 1)...)
                let end = points[cut.a].dist
                while let last = segments.last, last.from >= end { segments.removeLast() }
                if let last = segments.last {
                    segments[segments.count - 1] = .init(from: last.from, to: min(last.to, end), surface: last.surface, traffic: last.traffic)
                    if min(last.to, end) - last.from < 20 { segments.removeLast() }
                }
                skip = cut.b
            }
            guard !leg.points.isEmpty else { continue }
            let base = leg.points[skip]
            let dist0 = points.last?.dist ?? 0, asc0 = points.last?.ascent ?? 0
            for (i, q) in leg.points.enumerated() where i > skip || (li == 0 && i == skip) {
                points.append(.init(lat: q.lat, lon: q.lon, ele: q.ele,
                                    dist: dist0 + q.dist - base.dist, ascent: asc0 + q.ascent - base.ascent))
            }
            for g in leg.segments where g.to > base.dist {
                let from = dist0 + max(0, g.from - base.dist), to = dist0 + g.to - base.dist
                if let last = segments.last, last.surface == g.surface, last.traffic == g.traffic {
                    segments[segments.count - 1] = .init(from: last.from, to: to, surface: g.surface, traffic: g.traffic)
                } else {
                    segments.append(.init(from: from, to: to, surface: g.surface, traffic: g.traffic))
                }
            }
        }
        let length = points.last?.dist ?? 0
        // Fahrzeit anteilig kürzen, wenn Stichfahrten herausgeschnitten wurden.
        let duration = rawLength > 0 ? rawDuration * length / rawLength : rawDuration
        return Route(profile: profile, points: points, segments: segments, duration: duration, legs: legs.count)
    }

    /// Stichfahrt am Übergang: Punkt `a` am Ende des Bisherigen und `b` am Anfang des neuen Teilstücks
    /// an derselben Stelle (≈ 50 m); gewählt wird das Paar, das am meisten Hin-und-zurück entfernt.
    private static func spike(_ prev: [Route.Point], _ next: [Route.Point],
                              back: Double = 150_000, fwd: Double = 150_000) -> (a: Int, b: Int)? {
        guard prev.count > 1, next.count > 1, let endDist = prev.last?.dist else { return nil }
        struct Cell: Hashable { let x: Int, y: Int }
        func cell(_ q: Route.Point) -> Cell { Cell(x: Int((q.lat * 2000).rounded()), y: Int((q.lon * 1300).rounded())) }
        var seen: [Cell: Int] = [:]
        var i = prev.count - 1
        while i >= 0 && endDist - prev[i].dist <= back { seen[cell(prev[i])] = i; i -= 1 }   // früheste gewinnt
        var best: (a: Int, b: Int, removed: Double)?
        for j in 1..<next.count where next[j].dist - next[0].dist <= fwd {
            guard let a = seen[cell(next[j])] else { continue }
            let d = CLLocation(latitude: prev[a].lat, longitude: prev[a].lon)
                .distance(from: CLLocation(latitude: next[j].lat, longitude: next[j].lon))
            guard d <= 60 else { continue }
            let removed = (endDist - prev[a].dist) + next[j].dist
            if removed > 1000 && removed > (best?.removed ?? 0) { best = (a, j, removed) }
        }
        return best.map { ($0.a, $0.b) }
    }

    /// Wie `legOnce`; ist der Server ausgelastet, nach 4, 8, 16 s erneut versuchen.
    /// Auf dem Main Actor, damit der Mindestabstand zwischen Anfragen sicher gezählt wird.
    @MainActor static func leg(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D,
                    profile: RouteProfile) async throws -> Route {
        var wait = 4.0
        while true {
            // Mindestens 2 s zwischen zwei Anfragen, damit der öffentliche Server nicht bremst.
            let gap = lastRequest.addingTimeInterval(2).timeIntervalSinceNow
            if gap > 0 { try await Task.sleep(for: .seconds(gap)) }
            lastRequest = .now
            do { return try await legOnce(from: a, to: b, profile: profile) }
            catch let f as Failure where f.isBusy && wait <= 16 {}
            try await Task.sleep(for: .seconds(wait))
            wait *= 2
        }
    }

    /// Eine Anfrage an brouter.de.
    static func legOnce(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D,
                        profile: RouteProfile) async throws -> Route {
        var c = URLComponents(string: "https://brouter.de/brouter")!
        c.queryItems = [
            .init(name: "lonlats", value: "\(a.longitude),\(a.latitude)|\(b.longitude),\(b.latitude)"),
            .init(name: "profile", value: profile.rawValue),
            .init(name: "alternativeidx", value: "0"),
            .init(name: "format", value: "geojson"),
        ]
        var request = URLRequest(url: c.url!)
        request.setValue("Tacho/1.0 (iOS; github.com/ahojsenn/iphone_tacho)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 60

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let feature = (json["features"] as? [[String: Any]])?.first,
              let geometry = feature["geometry"] as? [String: Any],
              let coords = geometry["coordinates"] as? [[Double]],
              let props = feature["properties"] as? [String: Any] else {
            // BRouter meldet Fehler als Klartext, z. B. "no track found at pass=0".
            let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let message: String
            if text.contains("no track found") {
                message = "Keine Route gefunden. Liegen Start und Ziel an befahrbaren Wegen?"
            } else if text.contains("watchdog") || text.contains("killed") {
                message = "Die Strecke ist für den öffentlichen Routenserver zu lang (Rechenzeit über 7 s). Kürzere Teilstrecken planen oder ein anderes Profil wählen."
            } else if text.localizedCaseInsensitiveContains("retry later") {
                message = "Der Routenserver ist gerade ausgelastet. Bitte in ein paar Sekunden erneut versuchen."
            } else if text.contains("not mapped") || text.contains("operating outside") {
                message = "Start oder Ziel liegt außerhalb des Gebiets, das der Routenserver kennt."
            } else {
                message = text.isEmpty ? "Keine Antwort vom Routenserver." : text
            }
            throw Failure(message: message)
        }

        // Punkte mit Strecke und geglätteten Höhenmetern.
        var points: [Route.Point] = []
        var dist = 0.0, ascent = 0.0
        var anchor: Double?
        for (i, c) in coords.enumerated() where c.count >= 2 {
            if i > 0 {
                let p = points[points.count - 1]
                dist += CLLocation(latitude: p.lat, longitude: p.lon).distance(from: CLLocation(latitude: c[1], longitude: c[0]))
            }
            let ele = c.count > 2 ? c[2] : nil
            if let ele {
                (ascent, anchor) = Self.climb(ascent: ascent, anchor: anchor, elevation: ele)
            }
            points.append(.init(lat: c[1], lon: c[0], ele: ele, dist: dist, ascent: ascent))
        }

        // Abschnitte: Jede Meldung beschreibt den Weg bis zu ihrem Endpunkt (Koordinaten in Millionstel Grad).
        var segments: [Route.Segment] = []
        if let messages = props["messages"] as? [[String]], let header = messages.first,
           let lonCol = header.firstIndex(of: "Longitude"), let latCol = header.firstIndex(of: "Latitude"),
           let tagCol = header.firstIndex(of: "WayTags") {
            var from = 0.0, searchStart = 0
            for row in messages.dropFirst() where row.count > tagCol {
                guard let lon = Double(row[lonCol]), let lat = Double(row[latCol]) else { continue }
                let end = points[searchStart...].firstIndex {
                    abs($0.lon * 1e6 - lon) < 1.5 && abs($0.lat * 1e6 - lat) < 1.5
                } ?? points.count - 1
                let to = points[end].dist
                let surface = Surface.classify(wayTags: row[tagCol])
                let traffic = Traffic.carsPerMinute(wayTags: row[tagCol])
                if let last = segments.last, last.surface == surface, last.traffic == traffic {
                    segments[segments.count - 1] = .init(from: last.from, to: to, surface: surface, traffic: traffic)
                } else if to > from {
                    segments.append(.init(from: from, to: to, surface: surface, traffic: traffic))
                }
                from = to
                searchStart = end
            }
        }

        let duration = Double(props["total-time"] as? String ?? "") ?? 0
        return Route(profile: profile, points: points, segments: segments, duration: duration)
    }

    /// Höhenmeter mit Schwelle: kleine Schwankungen (Messrauschen) zählen nicht.
    static func climb(ascent: Double, anchor: Double?, elevation: Double, threshold: Double = 3) -> (Double, Double) {
        guard let anchor else { return (ascent, elevation) }
        if elevation > anchor + threshold { return (ascent + elevation - anchor, elevation) }
        if elevation < anchor - threshold { return (ascent, elevation) }
        return (ascent, anchor)
    }
}

extension Route {
    /// Punkt der Route bei `d` Metern ab Start (zwischen zwei Routenpunkten eingepasst), mit Höhe.
    func point(atDistance d: Double) -> (coordinate: CLLocationCoordinate2D, ele: Double?)? {
        guard let first = points.first else { return nil }
        guard points.count > 1 else { return (first.coordinate, first.ele) }
        var lo = 0, hi = points.count - 1
        while hi - lo > 1 {
            let m = (lo + hi) / 2
            if points[m].dist < d { lo = m } else { hi = m }
        }
        let a = points[lo], b = points[hi]
        let t = b.dist > a.dist ? min(1, max(0, (d - a.dist) / (b.dist - a.dist))) : 0
        var ele: Double? = a.ele ?? b.ele
        if let ea = a.ele, let eb = b.ele { ele = ea + (eb - ea) * t }
        return (CLLocationCoordinate2D(latitude: a.lat + (b.lat - a.lat) * t, longitude: a.lon + (b.lon - a.lon) * t), ele)
    }
}

extension Route {
    /// Abschnitt (Belag, Verkehr) bei `d` Metern ab Start.
    func segment(atDistance d: Double) -> Segment? {
        segments.first { d >= $0.from && d <= $0.to }
    }

    /// Steigung in Prozent um die Stelle `d` (über etwa 100 m gemittelt); `nil` ohne Höhen.
    func grade(atDistance d: Double) -> Double? {
        let a = max(0, d - 50), b = min(length, d + 50)
        guard b - a >= 20, let ea = point(atDistance: a)?.ele, let eb = point(atDistance: b)?.ele else { return nil }
        return (eb - ea) / (b - a) * 100
    }
}

extension Route {
    /// Stück zwischen zwei Punkt-Indizes, Strecken ab 0, Abschnitte zugeschnitten.
    func slice(_ i0: Int, _ i1: Int) -> Route {
        let d0 = points[i0].dist, d1 = points[i1].dist, a0 = points[i0].ascent
        let pts = points[i0...i1].map { Point(lat: $0.lat, lon: $0.lon, ele: $0.ele, dist: $0.dist - d0, ascent: $0.ascent - a0) }
        let segs = segments.filter { $0.to > d0 && $0.from < d1 }
            .map { Segment(from: max($0.from, d0) - d0, to: min($0.to, d1) - d0, surface: $0.surface, traffic: $0.traffic) }
        return Route(profile: profile, points: pts, segments: segs, duration: duration * (d1 - d0) / max(length, 1))
    }

    /// Index des Routenpunkts, der `c` am nächsten liegt (zwischen i0 und i1).
    func nearestIndex(to c: CLLocationCoordinate2D, in range: ClosedRange<Int>) -> Int {
        let k = cos(c.latitude * .pi / 180)
        var best = Double.infinity, bi = range.lowerBound
        for i in range {
            let dx = (points[i].lon - c.longitude) * k, dy = points[i].lat - c.latitude
            let d = dx * dx + dy * dy
            if d < best { best = d; bi = i }
        }
        return bi
    }
}

/// Steigungsstufen fürs Höhenprofil (bergauf in Fahrtrichtung).
enum SteepLevel: Int, CaseIterable {
    case moderate, steep, verySteep
    var minPercent: Double { [4, 7, 10][rawValue] }
    var name: String { ["4–7 %", "7–10 %", "über 10 %"][rawValue] }
}

extension Route {
    /// Steile Stücke: die Route in gleich lange Stücke (mindestens 250 m) geteilt, je Stück die mittlere
    /// Steigung, damit Ausreißer der Höhendaten kein Streifenmuster ergeben.
    func steepRanges() -> [(from: Double, to: Double, level: SteepLevel)] {
        let L = length
        guard L >= 250, points.contains(where: { $0.ele != nil }) else { return [] }
        let n = max(1, Int((L / max(250, L / 300)).rounded())), step = L / Double(n)
        var out: [(from: Double, to: Double, level: SteepLevel)] = []
        var prevEle = point(atDistance: 0)?.ele
        for i in 0..<n {
            let from = Double(i) * step, to = Double(i + 1) * step
            let ele = point(atDistance: to)?.ele
            defer { prevEle = ele }
            guard let e1 = prevEle, let e2 = ele else { continue }
            let g = (e2 - e1) / step * 100
            guard let level = SteepLevel.allCases.last(where: { g >= $0.minPercent }) else { continue }
            if let last = out.last, last.level == level, from - last.to < 1 {
                out[out.count - 1].to = to
            } else {
                out.append((from, to, level))
            }
        }
        return out
    }
}

extension Route {
    /// Höhenmeter bergauf vom Start bis `d` (linear eingepasst).
    func ascent(atDistance d: Double) -> Double {
        guard points.count > 1 else { return 0 }
        var lo = 0, hi = points.count - 1
        while hi - lo > 1 {
            let m = (lo + hi) / 2
            if points[m].dist < d { lo = m } else { hi = m }
        }
        let a = points[lo], b = points[hi]
        let t = b.dist > a.dist ? min(1, max(0, (d - a.dist) / (b.dist - a.dist))) : 0
        return a.ascent + (b.ascent - a.ascent) * t
    }

    /// Werte einer Teilstrecke: Länge, bergauf, bergab, mittlere Steigung (%), Fahrzeit.
    struct Section {
        let length: Double, up: Double, down: Double?, grade: Double?, duration: Double
    }

    func section(_ r: ClosedRange<Double>) -> Section {
        let len = max(r.upperBound - r.lowerBound, 1)
        let up = max(0, ascent(atDistance: r.upperBound) - ascent(atDistance: r.lowerBound))
        var down: Double?, grade: Double?
        if let e0 = point(atDistance: r.lowerBound)?.ele, let e1 = point(atDistance: r.upperBound)?.ele {
            down = max(0, up - (e1 - e0))
            grade = (e1 - e0) / len * 100
        }
        return Section(length: len, up: up, down: down, grade: grade, duration: duration * len / max(length, 1))
    }

    /// Koordinaten der Teilstrecke, mit genauen Enden.
    func coordinates(in r: ClosedRange<Double>) -> [CLLocationCoordinate2D] {
        var out: [CLLocationCoordinate2D] = []
        if let a = point(atDistance: r.lowerBound) { out.append(a.coordinate) }
        out += points.filter { $0.dist > r.lowerBound && $0.dist < r.upperBound }.map(\.coordinate)
        if let b = point(atDistance: r.upperBound) { out.append(b.coordinate) }
        return out
    }
}
