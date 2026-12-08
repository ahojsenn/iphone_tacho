import MapKit
import UIKit

/// Kachel-Ebene für einen Kartenstil. Ersetzt die Apple-Karte vollständig.
final class TileLayer: NSObject, MKOverlay {
    let style: MapStyle
    init(style: MapStyle) { self.style = style }

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: 0, longitude: 0) }
    var boundingMapRect: MKMapRect { .world }
    var canReplaceMapContent: Bool { true }
}

/// Lädt Kacheln und hält sie vor: im Arbeitsspeicher (schnell) und als Dateien auf dem Gerät
/// (übersteht Neustarts, geht ohne Netz). Gespeicherte Kacheln werden immer gezeigt; ältere als
/// 30 Tage werden danach im Hintergrund erneuert.
final class TileLoader: @unchecked Sendable {
    static let shared = TileLoader()

    private let memory = NSCache<NSString, UIImage>()
    private let session: URLSession
    private var inFlight = Set<String>()
    private let lock = NSLock()
    private let folder = URL.cachesDirectory.appending(path: "tilecache")
    private let disk = DispatchQueue(label: "tiles.disk", qos: .userInitiated, attributes: .concurrent)
    private let maxAge: TimeInterval = 30 * 24 * 3600
    private let maxBytes = 500 * 1024 * 1024

    private init() {
        memory.totalCostLimit = 150 * 1024 * 1024
        let config = URLSessionConfiguration.default
        config.urlCache = nil                       // eigener Speicher, siehe unten
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        // Die Kartenserver verlangen eine erkennbare Anwendung.
        config.httpAdditionalHeaders = ["User-Agent": "Tacho/1.0 (iOS; github.com/ahojsenn/iphone_tacho)"]
        config.httpMaximumConnectionsPerHost = 4
        config.timeoutIntervalForRequest = 20
        session = URLSession(configuration: config)
        // Alten URLCache-Ordner früherer Versionen entfernen, dann aufräumen.
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 10) { [self] in
            try? FileManager.default.removeItem(at: URL.cachesDirectory.appending(path: "tiles"))
            trimDisk()
        }
    }

    private func key(_ style: MapStyle, _ z: Int, _ x: Int, _ y: Int) -> String {
        "\(style.rawValue)/\(z)/\(x)/\(y)"
    }

    private func file(_ k: String) -> URL { folder.appending(path: k + ".tile") }

    func cached(_ style: MapStyle, _ z: Int, _ x: Int, _ y: Int) -> UIImage? {
        memory.object(forKey: key(style, z, x, y) as NSString)
    }

    /// Holt eine Kachel (aus der Datei oder dem Netz, falls nicht schon unterwegs) und meldet sich, wenn sie da ist.
    func load(_ style: MapStyle, _ z: Int, _ x: Int, _ y: Int, done: @escaping @Sendable () -> Void) {
        let k = key(style, z, x, y)
        lock.lock()
        let isNew = inFlight.insert(k).inserted
        lock.unlock()
        guard isNew else { return }

        disk.async { [self] in
            let url = file(k)
            if let data = try? Data(contentsOf: url), let image = decode(data) {
                remember(image, k)
                done()
                let age = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate.map { -$0.timeIntervalSinceNow } ?? 0
                // Alt: im Hintergrund erneuern (die alte bleibt sichtbar, auch wenn das scheitert).
                if age > maxAge { download(style, z, x, y, k, done: done) } else { finish(k) }
                return
            }
            download(style, z, x, y, k, done: done)
        }
    }

    private func download(_ style: MapStyle, _ z: Int, _ x: Int, _ y: Int, _ k: String,
                          done: @escaping @Sendable () -> Void) {
        let url = URL(string: style.urlTemplate
            .replacingOccurrences(of: "{z}", with: "\(z)")
            .replacingOccurrences(of: "{x}", with: "\(x)")
            .replacingOccurrences(of: "{y}", with: "\(y)"))!
        session.dataTask(with: url) { [weak self] data, response, _ in
            guard let self else { return }
            defer { self.finish(k) }
            guard let data, (response as? HTTPURLResponse)?.statusCode == 200,
                  let image = self.decode(data) else { return }
            self.remember(image, k)
            let target = self.file(k)
            try? FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: target, options: .atomic)
            done()
        }.resume()
    }

    private func decode(_ data: Data) -> UIImage? { UIImage(data: data)?.preparingForDisplay() }

    private func remember(_ image: UIImage, _ k: String) {
        let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        memory.setObject(image, forKey: k as NSString, cost: cost)
    }

    private func finish(_ k: String) {
        lock.lock(); inFlight.remove(k); lock.unlock()
    }

    /// Wenn der Speicher zu voll ist: die am längsten nicht erneuerten Kacheln löschen (bis 80 %).
    private func trimDisk() {
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]
        guard let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys) else { return }
        var files: [(URL, Int, Date)] = [], total = 0
        for case let url as URL in walker {
            guard let v = try? url.resourceValues(forKeys: Set(keys)), v.isRegularFile == true else { continue }
            let size = v.fileSize ?? 0
            total += size
            files.append((url, size, v.contentModificationDate ?? .distantPast))
        }
        guard total > maxBytes else { return }
        for (url, size, _) in files.sorted(by: { $0.2 < $1.2 }) {
            try? FileManager.default.removeItem(at: url)
            total -= size
            if total < maxBytes * 8 / 10 { break }
        }
    }
}

extension TileLoader {
    /// Kachelstufe, bei der eine 256er-Kachel 256 Punkte breit ist (begrenzt auf den Stil).
    static func zoomLevel(zoomScale: Double, style: MapStyle) -> Int {
        let wanted = Int(log2(MKMapSize.world.width * zoomScale / 256).rounded())
        return min(max(wanted, 0), style.maximumZ)
    }

    /// Lädt maßvoll vor: einen Ring von `ring` Kacheln um den sichtbaren Bereich in der aktuellen
    /// Stufe, und denselben Bereich eine Stufe gröber. Höchstens `limit` neue Kacheln.
    /// (Die OSM-Regeln verbieten massenhaftes Vorladen; das hier bleibt bewusst klein.)
    func prefetch(_ style: MapStyle, visible: MKMapRect, z: Int, ring: Int = 1, limit: Int = 80) {
        var budget = limit
        for level in [z, z - 1] where level >= 0 {
            let n = 1 << level
            let size = MKMapSize.world.width / Double(n)
            let pad = Double(level == z ? ring : ring + 1) * size
            let area = visible.insetBy(dx: -pad, dy: -pad)
            let x0 = Int(floor(area.minX / size)), x1 = Int(floor((area.maxX - 1) / size))
            let y0 = max(0, Int(floor(area.minY / size))), y1 = min(n - 1, Int(floor((area.maxY - 1) / size)))
            guard x0 <= x1, y0 <= y1 else { continue }
            for x in x0...x1 {
                for y in y0...y1 {
                    let tx = ((x % n) + n) % n
                    guard cached(style, level, tx, y) == nil else { continue }
                    guard budget > 0 else { return }
                    budget -= 1
                    load(style, level, tx, y) {}
                }
            }
        }
    }
}

extension TileLoader {
    /// Lädt beim Fahren die Kacheln um die Punkte voraus (je die Kachel und ihre Nachbarn).
    /// Höchstens `limit` neue; bewusst wenige (OSM-Regeln).
    func prefetch(_ style: MapStyle, along points: [CLLocationCoordinate2D], z: Int, limit: Int = 60) {
        let n = 1 << z
        let size = MKMapSize.world.width / Double(n)
        var seen = Set<Int>(), budget = limit
        for c in points {
            let p = MKMapPoint(c)
            let x = Int(floor(p.x / size)), y = Int(floor(p.y / size))
            for dx in -1...1 {
                for dy in -1...1 {
                    let tx = ((x + dx) % n + n) % n, ty = y + dy
                    guard ty >= 0, ty < n, seen.insert(tx * n + ty).inserted,
                          cached(style, z, tx, ty) == nil else { continue }
                    guard budget > 0 else { return }
                    budget -= 1
                    load(style, z, tx, ty) {}
                }
            }
        }
    }
}

/// Zeichnet die Kacheln. Fehlt eine, wird bis zum Eintreffen eine vorhandene gröbere Kachel
/// vergrößert (bzw. feinere verkleinert) gezeigt; darunter liegt die helle Grundfarbe der Karte.
final class TileRenderer: MKOverlayRenderer {
    private let style: MapStyle
    private let loader = TileLoader.shared
    /// Grundfarbe von OpenStreetMap (Land), damit Lücken nicht auffallen.
    private let background = UIColor(red: 0.95, green: 0.94, blue: 0.91, alpha: 1).cgColor
    /// Bis zu so vielen Stufen gröber wird nach einem Ersatz gesucht.
    private let maxFallback = 8

    init(layer: TileLayer) {
        style = layer.style
        super.init(overlay: layer)
    }

    override func canDraw(_ mapRect: MKMapRect, zoomScale: MKZoomScale) -> Bool { true }

    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        let world = MKMapSize.world.width
        // Über die höchste Stufe des Stils hinaus wird vergrößert.
        let z = TileLoader.zoomLevel(zoomScale: Double(zoomScale), style: style)
        let n = 1 << z
        let size = world / Double(n)

        let x0 = Int(floor(mapRect.minX / size)), x1 = Int(floor((mapRect.maxX - 1) / size))
        let y0 = max(0, Int(floor(mapRect.minY / size))), y1 = min(n - 1, Int(floor((mapRect.maxY - 1) / size)))
        guard x0 <= x1, y0 <= y1 else { return }

        UIGraphicsPushContext(context)
        defer { UIGraphicsPopContext() }
        context.interpolationQuality = .high

        for x in x0...x1 {
            for y in y0...y1 {
                let tileRect = MKMapRect(x: Double(x) * size, y: Double(y) * size, width: size, height: size)
                let tx = ((x % n) + n) % n  // Datumsgrenze
                if let image = loader.cached(style, z, tx, y) {
                    image.draw(in: rect(for: tileRect))
                    continue
                }
                drawPlaceholder(z: z, x: tx, y: y, tileRect: tileRect, in: context)
                loader.load(style, z, tx, y) { [weak self] in
                    DispatchQueue.main.async { self?.setNeedsDisplay(tileRect) }
                }
            }
        }
    }

    /// Ersatz, solange die richtige Kachel fehlt: helle Fläche, darauf die nächstgröbere
    /// vorhandene Kachel vergrößert, darüber vorhandene feinere Kacheln verkleinert.
    private func drawPlaceholder(z: Int, x: Int, y: Int, tileRect: MKMapRect, in context: CGContext) {
        let r = rect(for: tileRect)
        context.setFillColor(background)
        context.fill(r)

        context.saveGState()
        context.clip(to: r)
        for dz in stride(from: 1, through: min(z, maxFallback), by: 1) {
            let az = z - dz, ax = x >> dz, ay = y >> dz
            if let image = loader.cached(style, az, ax, ay) {
                let s = MKMapSize.world.width / Double(1 << az)
                // Gleicher Versatz wie die Zielkachel (wichtig an der Datumsgrenze).
                let originX = tileRect.minX - Double(x - (ax << dz)) * tileRect.size.width
                let originY = tileRect.minY - Double(y - (ay << dz)) * tileRect.size.height
                image.draw(in: rect(for: MKMapRect(x: originX, y: originY, width: s, height: s)))
                break
            }
        }
        context.restoreGState()

        // Beim Herauszoomen: die vier feineren Kacheln, sofern schon geladen.
        guard z < style.maximumZ else { return }
        let half = tileRect.size.width / 2
        for dx in 0...1 {
            for dy in 0...1 {
                if let image = loader.cached(style, z + 1, x * 2 + dx, y * 2 + dy) {
                    let sub = MKMapRect(x: tileRect.minX + Double(dx) * half, y: tileRect.minY + Double(dy) * half,
                                        width: half, height: half)
                    image.draw(in: rect(for: sub))
                }
            }
        }
    }
}
