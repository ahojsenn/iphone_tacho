import Foundation
import CoreLocation

/// Ein aufgezeichneter Punkt.
struct TrackPoint: Codable, Equatable {
    let lat: Double
    let lon: Double
    let time: Date
    let ele: Double?

    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
    var location: CLLocation { CLLocation(latitude: lat, longitude: lon) }
}

/// Zeichnet die gefahrene Strecke auf, speichert sie zwischen und exportiert sie als GPX.
@MainActor
final class TrackRecorder: ObservableObject {
    /// Alle Punkte des aktuellen Tracks.
    @Published private(set) var points: [TrackPoint] = []
    /// Gefahrene Strecke in Metern (ohne Sprünge über lange Pausen).
    @Published private(set) var distance: Double = 0
    /// Gefahrene Höhenmeter bergauf (geglättet).
    @Published private(set) var ascent: Double = 0
    /// Bezugshöhe für die Glättung der Höhenmeter.
    private var ascentAnchor: Double?
    /// Aufnahme an oder pausiert. Bleibt über App-Starts erhalten.
    @Published var isRecording: Bool = UserDefaults.standard.object(forKey: "recording") as? Bool ?? true {
        didSet { UserDefaults.standard.set(isRecording, forKey: "recording") }
    }

    /// Ungenauere Punkte werden verworfen (Meter).
    private let maxAccuracy: CLLocationAccuracy = 30
    /// Mindestabstand zwischen zwei Punkten (Meter), filtert Zittern im Stand.
    private let minStep: CLLocationDistance = 3
    /// Längere Pause: neues Segment im GPX, zählt nicht zur Strecke.
    static let segmentGap: TimeInterval = 5 * 60

    private var saveTask: Task<Void, Never>?

    /// Zwischenspeicher, damit der Track einen Neustart der App übersteht.
    private let storeURL = URL.applicationSupportDirectory.appending(path: "track.json")

    init() {
        if let data = try? Data(contentsOf: storeURL),
           let saved = try? JSONDecoder().decode([TrackPoint].self, from: data) {
            points = saved
            distance = Self.distance(of: saved)
            for p in saved { addAscent(p.ele) }
        }
    }

    /// Nimmt eine neue Position auf, sofern sie genau genug ist und sich genug bewegt hat.
    func add(_ location: CLLocation) {
        guard isRecording,
              location.horizontalAccuracy >= 0, location.horizontalAccuracy <= maxAccuracy else { return }
        let point = TrackPoint(
            lat: (location.coordinate.latitude * 1e6).rounded() / 1e6,
            lon: (location.coordinate.longitude * 1e6).rounded() / 1e6,
            time: location.timestamp,
            // GPS-Höhe nur, wenn sie halbwegs genau ist.
            ele: (0...20).contains(location.verticalAccuracy) ? (location.altitude * 10).rounded() / 10 : nil
        )
        if let last = points.last {
            let dt = point.time.timeIntervalSince(last.time)
            guard dt >= 1 else { return }
            let d = location.distance(from: last.location)
            guard d >= minStep else { return }
            if dt < Self.segmentGap { distance += d }
        }
        points.append(point)
        addAscent(point.ele)
        scheduleSave()
    }

    /// Verwirft den aktuellen Track.
    func reset() {
        points = []
        distance = 0
        ascent = 0
        ascentAnchor = nil
        save()
    }

    /// Speichert spätestens nach einigen Sekunden, nicht bei jedem Punkt.
    private func scheduleSave() {
        guard saveTask == nil else { return }
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            self?.save()
        }
    }

    /// Schreibt den Track sofort in den Zwischenspeicher.
    func save() {
        saveTask?.cancel()
        saveTask = nil
        do {
            try FileManager.default.createDirectory(at: storeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(points).write(to: storeURL, options: .atomic)
        } catch {
            // Speichern ist ein Komfort; die Aufzeichnung läuft auch ohne weiter.
        }
    }

    /// Schreibt den Track als GPX-Datei in den Dokumente-Ordner (sichtbar in der Dateien-App).
    func exportGPX() throws -> URL {
        let start = points.first?.time ?? .now
        let iso = ISO8601DateFormatter()
        let nameFormat = DateFormatter()
        nameFormat.locale = Locale(identifier: "en_US_POSIX")
        nameFormat.dateFormat = "yyyy-MM-dd-HHmm"
        let title = start.formatted(date: .numeric, time: .shortened)

        var gpx = """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="Tacho" xmlns="http://www.topografix.com/GPX/1/1">
        <metadata><time>\(iso.string(from: start))</time></metadata>
        <trk><name>Tacho \(title)</name>
        <trkseg>

        """
        for (i, p) in points.enumerated() {
            if i > 0, p.time.timeIntervalSince(points[i - 1].time) >= Self.segmentGap {
                gpx += "</trkseg>\n<trkseg>\n"
            }
            gpx += "<trkpt lat=\"\(p.lat)\" lon=\"\(p.lon)\">"
            if let ele = p.ele { gpx += "<ele>\(ele)</ele>" }
            gpx += "<time>\(iso.string(from: p.time))</time></trkpt>\n"
        }
        gpx += "</trkseg>\n</trk>\n</gpx>\n"

        let url = URL.documentsDirectory.appending(path: "tacho-\(nameFormat.string(from: start)).gpx")
        try gpx.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func addAscent(_ ele: Double?) {
        guard let ele else { return }
        // GPS-Höhe rauscht stärker als die Höhendaten der Route, daher eine größere Schwelle.
        (ascent, ascentAnchor) = BRouter.climb(ascent: ascent, anchor: ascentAnchor, elevation: ele, threshold: 5)
    }

    private static func distance(of points: [TrackPoint]) -> Double {
        zip(points, points.dropFirst()).reduce(0) { sum, pair in
            pair.1.time.timeIntervalSince(pair.0.time) < segmentGap ? sum + pair.1.location.distance(from: pair.0.location) : sum
        }
    }
}
