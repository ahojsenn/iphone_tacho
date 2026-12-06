import Foundation
import CoreLocation
import SwiftUI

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

// MARK: - BRouter

enum BRouter {
    struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    /// Berechnet eine Route über den öffentlichen Server brouter.de.
    static func route(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D,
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
