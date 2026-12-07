import Foundation
import CoreLocation

/// Inhalt einer GPX-Datei: Trackpunkte (trkpt) und Routen- bzw. Wegpunkte (rtept, sonst wpt).
struct GPXFile {
    struct Point {
        var lat: Double
        var lon: Double
        var ele: Double?
        var name: String?
    }
    var name: String?
    var track: [Point] = []
    var marks: [Point] = []

    /// Liest GPX. Wirft, wenn die Datei kein lesbares XML ist.
    static func parse(_ data: Data) throws -> GPXFile {
        let reader = Reader()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        guard parser.parse() else {
            throw BRouter.Failure(message: "Die Datei ist kein gültiges GPX.")
        }
        var file = GPXFile(name: reader.title, track: reader.track)
        file.marks = reader.routePoints.count >= 2 ? reader.routePoints : reader.wayPoints
        return file
    }

    /// Einfacher XML-Leser: merkt sich Punkte samt Höhe und Namen.
    private final class Reader: NSObject, XMLParserDelegate {
        var track: [Point] = [], routePoints: [Point] = [], wayPoints: [Point] = []
        var title: String?
        private var current: Point?
        private var currentKind = ""
        private var text = ""
        private var path: [String] = []

        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String] = [:]) {
            let local = name.split(separator: ":").last.map(String.init) ?? name
            path.append(local)
            text = ""
            if ["trkpt", "rtept", "wpt"].contains(local),
               let lat = attributes["lat"].flatMap(Double.init), let lon = attributes["lon"].flatMap(Double.init) {
                current = Point(lat: lat, lon: lon)
                currentKind = local
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
            let local = name.split(separator: ":").last.map(String.init) ?? name
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let parent = path.count >= 2 ? path[path.count - 2] : ""
            switch local {
            case "ele": current?.ele = Double(value)
            case "name":
                if current != nil { current?.name = value }
                else if title == nil, ["trk", "rte", "metadata"].contains(parent) { title = value }
            case "trkpt", "rtept", "wpt":
                if let p = current {
                    switch currentKind {
                    case "trkpt": track.append(p)
                    case "rtept": routePoints.append(p)
                    default: wayPoints.append(p)
                    }
                }
                current = nil
            default: break
            }
            path.removeLast()
            text = ""
        }
    }
}

extension Route {
    /// Route aus einem GPX-Track (Belag und Verkehr sind darin nicht enthalten; Fahrzeit grob mit 18 km/h).
    init(track: [GPXFile.Point], profile: RouteProfile, name: String) {
        var points: [Point] = []
        var dist = 0.0, ascent = 0.0
        var anchor: Double?
        for q in track {
            if let p = points.last {
                dist += CLLocation(latitude: p.lat, longitude: p.lon).distance(from: CLLocation(latitude: q.lat, longitude: q.lon))
            }
            if let ele = q.ele {
                let c = BRouter.climb(ascent: ascent, anchor: anchor, elevation: ele)
                ascent = c.0
                anchor = c.1
            }
            points.append(.init(lat: q.lat, lon: q.lon, ele: q.ele, dist: dist, ascent: ascent))
        }
        self.init(profile: profile, points: points, segments: [], duration: dist / 5)
        importedName = name
    }

    /// Route als GPX-Track mit Höhen.
    func gpx(title: String) -> String {
        var out = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
            + "<gpx version=\"1.1\" creator=\"Tacho\" xmlns=\"http://www.topografix.com/GPX/1/1\">\n"
            + "<trk><name>\(GPXFile.escape(title))</name><trkseg>\n"
        for p in points {
            out += String(format: "<trkpt lat=\"%.6f\" lon=\"%.6f\">", p.lat, p.lon)
            if let ele = p.ele { out += String(format: "<ele>%.1f</ele>", ele) }
            out += "</trkpt>\n"
        }
        return out + "</trkseg></trk>\n</gpx>\n"
    }
}

extension GPXFile {
    /// Punkte (Grobplanung) als GPX-Route.
    static func route(_ points: [Waypoint], title: String) -> String {
        var out = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
            + "<gpx version=\"1.1\" creator=\"Tacho\" xmlns=\"http://www.topografix.com/GPX/1/1\">\n"
            + "<rte><name>\(escape(title))</name>\n"
        for p in points {
            out += String(format: "<rtept lat=\"%.6f\" lon=\"%.6f\">", p.lat, p.lon) + "<name>\(escape(p.name))</name></rtept>\n"
        }
        return out + "</rte>\n</gpx>\n"
    }

    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
    }
}
