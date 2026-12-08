import SwiftUI
import MapKit
import UIKit

/// Karte als Hintergrund. Solange `following` an ist, folgt sie der eigenen Position
/// (Kartenmitte) und dreht sich nach `heading`. Zoomen geht jederzeit und bleibt beim Folgen erhalten;
/// Verschieben beendet das Folgen.
/// Die ContentView macht diese Ansicht höher als den Bildschirm, sodass die Mitte bei zwei Dritteln
/// der Bildschirmhöhe sitzt.
struct OSMMapView: UIViewRepresentable {
    var center: CLLocationCoordinate2D?
    /// Drehung der Karte in Grad: 0 = Norden oben, sonst die Fahrtrichtung oben.
    var heading: CLLocationDirection
    var track: [TrackPoint]
    var style: MapStyle
    @Binding var following: Bool
    var route: Route? = nil
    var start: Waypoint? = nil
    var destination: Waypoint? = nil
    /// Beim Planen: weitere verglichene Routen, dünner unter der gewählten.
    var alternatives: [Route] = []
    /// Während der Berechnung: Luftlinie Start–Ziel; die Karte zeigt sofort dieses Gebiet.
    var pending: [CLLocationCoordinate2D]? = nil
    /// Grobplanung: Luftlinien über diese Punkte (Start, Zwischenhalte, Ziel).
    var roughPoints: [CLLocationCoordinate2D] = []
    /// Selbst gesetzte Zwischenhalte: nummeriert, verschiebbar, antippbar.
    var vias: [Waypoint] = []
    /// Tipp auf die Karte (Grobplanung: Zwischenhalt setzen).
    var onTapMap: ((CLLocationCoordinate2D) -> Void)? = nil
    /// Zwischenhalt verschoben bzw. angetippt.
    var onMoveVia: ((Int, CLLocationCoordinate2D) -> Void)? = nil
    var onSelectVia: ((Int) -> Void)? = nil
    /// Tipp auf eine verglichene Route.
    var onSelectProfile: ((RouteProfile) -> Void)? = nil
    /// Etappenziele (ohne das Ziel selbst), nummeriert ab 1.
    var stageEnds: [CLLocationCoordinate2D] = []
    /// Markierte Stelle der Route (aus dem Höhenprofil) und Tipp auf die Route.
    var probe: Double? = nil
    var onProbe: ((Double?) -> Void)? = nil
    /// Ausgewählte Teilstrecke (aus dem Höhenprofil), hervorgehoben.
    var selection: [CLLocationCoordinate2D] = []
    /// Diese Punkte ins Bild holen (z. B. eine angetippte Etappe); neue `id` = neuer Auftrag.
    var focus: FocusRequest? = nil
    /// Beim Planen: neue Routen ganz ins Bild holen.
    var fitRoute = false
    /// Neue Route bzw. laufende Berechnung automatisch einpassen (nur nach neuem Start/Ziel, und nur wenn nötig).
    var autoFit = true
    /// Freizuhaltender Rand oben/unten (Punkte) für Bedienfelder über der Karte.
    var fitInsets = UIEdgeInsets(top: 220, left: 30, bottom: 320, right: 30)
    /// Gemessene freie Bereiche (Ränder in Bildschirmpunkten); eingepasst wird in den, der die Route am größten zeigt.
    var fitAreas: [UIEdgeInsets] = []
    /// Langes Drücken auf die Karte.
    var onLongPress: ((CLLocationCoordinate2D) -> Void)? = nil

    func makeCoordinator() -> Coordinator {
        Coordinator(following: $following)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator
        // Helle Darstellung, auch im Dunkelmodus: passt zu den Kartenkacheln.
        mapView.overrideUserInterfaceStyle = .light

        // Eigene Position als blauer Punkt; die Kamera steuern wir selbst.
        mapView.showsUserLocation = true
        mapView.userTrackingMode = .none

        // Zoomen und Verschieben ja; Drehen und Kippen steuert die App.
        mapView.isZoomEnabled = true
        mapView.isScrollEnabled = true
        mapView.isRotateEnabled = false
        mapView.isPitchEnabled = false
        mapView.showsCompass = false
        mapView.showsScale = false
        mapView.pointOfInterestFilter = .excludingAll

        // Eigene Gesten-Erkenner, nur um mitzubekommen, was der Nutzer tut.
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.userPanned(_:)))
        pan.maximumNumberOfTouches = 1
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.userPinched(_:)))
        let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.longPressed(_:)))
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
        // Scrollen mit zwei Fingern auf dem Trackpad (bzw. Mausrad) zoomt, wie in der Web-App.
        let scroll = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.scrolled(_:)))
        scroll.allowedScrollTypesMask = .all
        scroll.allowedTouchTypes = []
        for g in [pan, pinch, press, tap, scroll] as [UIGestureRecognizer] {
            g.delegate = context.coordinator
            mapView.addGestureRecognizer(g)
        }
        context.coordinator.scrollRecognizer = scroll
        Coordinator.disableScrollPanning(in: mapView, except: [pan, scroll])
        DispatchQueue.main.async { Coordinator.disableScrollPanning(in: mapView, except: [pan, scroll]) }
        // Einfacher Tipp erst, wenn es kein Doppeltipp (Zoomen) ist.
        for v in [mapView] + mapView.subviews + mapView.subviews.flatMap(\.subviews) {
            for r in v.gestureRecognizers ?? [] where (r as? UITapGestureRecognizer)?.numberOfTapsRequired == 2 {
                tap.require(toFail: r)
            }
        }
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        let c = context.coordinator
        c.apply(style: style, to: mapView)
        c.updateTrack(on: mapView, points: track)
        c.onLongPress = onLongPress
        c.onSelectProfile = onSelectProfile
        c.onTapMap = onTapMap
        c.fitAreas = fitAreas
        c.onMoveVia = onMoveVia
        c.onSelectVia = onSelectVia
        c.updateRough(on: mapView, points: fitRoute ? roughPoints : [])
        c.updateVias(on: mapView, vias: fitRoute ? vias : [])
        c.updateAlternatives(on: mapView, routes: fitRoute ? alternatives : [])
        c.updatePending(on: mapView, pending: fitRoute ? pending : nil, autoFit: autoFit, insets: fitInsets)
        c.updateRoute(on: mapView, route: route, fit: fitRoute, autoFit: autoFit, insets: fitInsets)
        c.updateWaypoints(on: mapView, start: start, destination: destination)
        c.updateStages(on: mapView, ends: fitRoute ? stageEnds : [])
        c.onProbe = onProbe
        c.updateSelection(on: mapView, coordinates: fitRoute ? selection : [])
        c.updateProbe(on: mapView, route: fitRoute ? route : nil, probe: probe)
        c.updateFocus(on: mapView, focus: fitRoute ? focus : nil, insets: fitInsets)
        c.aheadRoute = fitRoute ? nil : route
        c.follow(on: mapView, center: following ? center : nil, heading: heading)
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        @Binding var following: Bool

        init(following: Binding<Bool>) {
            _following = following
        }

        // MARK: Kamera

        /// Kameraabstand in Metern beim Folgen; wird aus `rideWidth` bestimmt.
        private var distance: CLLocationDistance = 3000
        /// Kartenbreite beim Fahren (Meter); eigenes Zoomen beim Folgen ändert sie und wird gemerkt.
        private var rideWidth: Double = UserDefaults.standard.object(forKey: "rideWidth") as? Double ?? 2000
        /// Beim nächsten Folgen den Fahr-Zoom herstellen (nach dem Planen, nach „Zur Position“).
        private var needsZoom = true
        /// Der Nutzer zoomt gerade selbst (Finger, Doppeltipp, Trackpad).
        private var userZooming = false
        private var lastCenter: CLLocationCoordinate2D?
        private var lastHeading: CLLocationDirection = 0
        private var userInteracting = false
        /// Erst nach der ersten Zentrierung gilt der Kameraabstand als gewählter Zoom
        /// (vorher zeigt MapKit eine Übersichtskarte).
        private var hasCentered = false

        func follow(on mapView: MKMapView, center: CLLocationCoordinate2D?, heading: CLLocationDirection) {
            guard let center else {
                lastCenter = nil   // nach dem Wiedereinschalten sofort zentrieren
                needsZoom = true   // … und mit dem Fahr-Zoom
                return
            }
            guard !userInteracting else { return }
            if needsZoom {
                // Abstand so wählen, dass die Kartenbreite `rideWidth` zeigt (aus dem aktuellen Verhältnis).
                let w = visibleWidth(mapView)
                if w > 20, w < 200_000 {
                    distance = max(150, mapView.camera.centerCoordinateDistance * rideWidth / w)
                    needsZoom = false
                } else {
                    distance = rideWidth * 1.5   // grobe Schätzung; beim nächsten Update genau
                }
                lastCenter = nil
            }
            // Nur bei echter Änderung neu ausrichten, sonst stockt die Animation.
            if let last = lastCenter,
               abs(last.latitude - center.latitude) < 1e-7, abs(last.longitude - center.longitude) < 1e-7,
               abs(lastHeading - heading) < 0.5 {
                return
            }
            let first = !hasCentered
            hasCentered = true
            lastCenter = center
            lastHeading = heading
            let camera = MKMapCamera(lookingAtCenter: center, fromDistance: distance, pitch: 0, heading: heading)
            mapView.setCamera(camera, animated: !first)
            prefetchAhead(mapView, center: center)
        }

        // MARK: Vorausladen

        /// Route, auf der beim Fahren vorausgeladen wird.
        var aheadRoute: Route?
        private var prefetchedAt: CLLocation?

        /// Beim Fahren alle 150 m die Kacheln der nächsten ~3 km laden: entlang der Route, wenn man
        /// auf ihr ist, sonst geradeaus in Bewegungsrichtung. So ist die Karte da, bevor man hinkommt,
        /// auch wenn das Netz unterwegs kurz weg ist.
        private func prefetchAhead(_ mapView: MKMapView, center: CLLocationCoordinate2D) {
            guard let style, mapView.bounds.width > 0, mapView.visibleMapRect.size.width > 0 else { return }
            let here = CLLocation(latitude: center.latitude, longitude: center.longitude)
            let last = prefetchedAt
            if let last, here.distance(from: last) < 150 { return }
            prefetchedAt = here
            let zoomScale = Double(mapView.bounds.width) / mapView.visibleMapRect.size.width
            let z = TileLoader.zoomLevel(zoomScale: zoomScale, style: style)
            guard z >= 10 else { return }
            var ahead: [CLLocationCoordinate2D] = []
            if let route = aheadRoute, let pos = route.locate(center), pos.offRoute < 100 {
                for d in stride(from: 250.0, through: 3000, by: 250) {
                    if let q = route.point(atDistance: pos.distance + d) { ahead.append(q.coordinate) }
                }
            } else if let last {
                // Richtung aus der letzten Strecke (nicht der Kompass: der zeigt im Stand irgendwohin).
                let a = MKMapPoint(last.coordinate), b = MKMapPoint(center)
                let len = hypot(b.x - a.x, b.y - a.y)
                guard len > 0 else { return }
                let perMeter = MKMapPointsPerMeterAtLatitude(center.latitude)
                for d in stride(from: 250.0, through: 2000, by: 250) {
                    let k = d * perMeter / len
                    ahead.append(MKMapPoint(x: b.x + (b.x - a.x) * k, y: b.y + (b.y - a.y) * k).coordinate)
                }
            }
            TileLoader.shared.prefetch(style, along: ahead, z: z)
        }

        /// Breite der Karte in Metern, quer durch die Mitte.
        func visibleWidth(_ mapView: MKMapView) -> Double {
            let b = mapView.bounds
            guard b.width > 0 else { return 0 }
            let a = mapView.convert(CGPoint(x: 0, y: b.midY), toCoordinateFrom: mapView)
            let z = mapView.convert(CGPoint(x: b.width, y: b.midY), toCoordinateFrom: mapView)
            guard CLLocationCoordinate2DIsValid(a), CLLocationCoordinate2DIsValid(z) else { return 0 }
            return CLLocation(latitude: a.latitude, longitude: a.longitude)
                .distance(from: CLLocation(latitude: z.latitude, longitude: z.longitude))
        }

        @objc func userPanned(_ g: UIPanGestureRecognizer) {
            switch g.state {
            case .began:
                userInteracting = true
                if following { following = false }
            case .ended, .cancelled, .failed:
                userInteracting = false
            default: break
            }
        }

        weak var scrollRecognizer: UIPanGestureRecognizer?
        private var lastScroll: CGPoint = .zero

        /// Die Karte selbst soll beim Trackpad-Scrollen nicht verschieben (das übernimmt `scrolled` als Zoom).
        static func disableScrollPanning(in view: UIView, except own: [UIGestureRecognizer]) {
            for r in view.gestureRecognizers ?? [] where !own.contains(r) {
                (r as? UIPanGestureRecognizer)?.allowedScrollTypesMask = []
            }
            for v in view.subviews { disableScrollPanning(in: v, except: own) }
        }

        /// Trackpad-Scrollen: nach oben/unten zoomen, um die Stelle unter dem Zeiger
        /// (beim Folgen um die Mitte, damit die eigene Position bleibt).
        @objc func scrolled(_ g: UIPanGestureRecognizer) {
            guard let mapView = g.view as? MKMapView else { return }
            switch g.state {
            case .began:
                userInteracting = true
                userZooming = true
                lastScroll = .zero
            case .changed:
                let t = g.translation(in: mapView)
                let dy = t.y - lastScroll.y
                lastScroll = t
                guard dy != 0 else { return }
                let factor = pow(2, dy / 150)
                let rect = mapView.visibleMapRect
                let at = following ? CGPoint(x: mapView.bounds.midX, y: mapView.bounds.midY) : g.location(in: mapView)
                let p = MKMapPoint(mapView.convert(at, toCoordinateFrom: mapView))
                // Nicht weiter hinein als etwa Zoomstufe 19, nicht weiter hinaus als die ganze Welt.
                let width = min(max(rect.width / factor, 300), MKMapRect.world.width)
                let k = width / rect.width
                let newRect = MKMapRect(x: p.x - (p.x - rect.origin.x) * k, y: p.y - (p.y - rect.origin.y) * k,
                                        width: width, height: rect.height * k)
                mapView.setVisibleMapRect(newRect, animated: false)
            case .ended, .cancelled, .failed:
                userInteracting = false
                lastCenter = nil
            default: break
            }
        }

        @objc func userPinched(_ g: UIPinchGestureRecognizer) {
            switch g.state {
            case .began:
                userInteracting = true
                userZooming = true
            case .ended, .cancelled, .failed:
                userInteracting = false
                lastCenter = nil   // beim nächsten Update mit neuem Zoom wieder auf die Position
            default: break
            }
        }

        func gestureRecognizer(_ g: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }

        func mapView(_ mapView: MKMapView, regionWillChangeAnimated animated: Bool) {
            // Doppeltippen und andere MapKit-eigene Gesten erkennen.
            let gestures = ([mapView] + mapView.subviews).flatMap { $0.gestureRecognizers ?? [] }
            if gestures.contains(where: { [.began, .changed, .ended].contains($0.state) && !($0 is UIPanGestureRecognizer && $0.numberOfTouches < 2) }) {
                userZooming = true
            }
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            // Selbst gezoomt (auch Doppeltippen) beim Folgen: als Fahr-Zoom übernehmen und merken.
            // Kamerafahrten der App (z. B. Einpassen beim Planen) zählen nicht.
            if userZooming, !userInteracting {
                userZooming = false
                if following, hasCentered {
                    distance = mapView.camera.centerCoordinateDistance
                    let w = visibleWidth(mapView)
                    if w > 20 { rideWidth = w; UserDefaults.standard.set(w, forKey: "rideWidth") }
                }
            }
            // Kacheln rund um den sichtbaren Bereich vorladen.
            if let style, mapView.bounds.width > 0, mapView.visibleMapRect.size.width > 0 {
                let zoomScale = Double(mapView.bounds.width) / mapView.visibleMapRect.size.width
                let z = TileLoader.zoomLevel(zoomScale: zoomScale, style: style)
                TileLoader.shared.prefetch(style, visible: mapView.visibleMapRect, z: z)
            }
        }

        // MARK: Route und Wegpunkte

        var onLongPress: ((CLLocationCoordinate2D) -> Void)?

        @objc func longPressed(_ g: UILongPressGestureRecognizer) {
            guard g.state == .began, let mapView = g.view as? MKMapView else { return }
            onLongPress?(mapView.convert(g.location(in: mapView), toCoordinateFrom: mapView))
        }

        private var routeLine: RouteLine?
        private var routeID: UUID?
        private var fittedKey: String?
        var onSelectProfile: ((RouteProfile) -> Void)?

        // MARK: Verglichene Routen

        private var altLines: [RouteLine] = []

        func updateAlternatives(on mapView: MKMapView, routes: [Route]) {
            guard routes.map(\.id) != altLines.map(\.routeID) else { return }
            mapView.removeOverlays(altLines)
            altLines = routes.filter { $0.points.count > 1 }.map { r in
                let coords = r.points.map(\.coordinate)
                let line = RouteLine(coordinates: coords, count: coords.count)
                line.profile = r.profile
                line.routeID = r.id
                line.isAlternative = true
                return line
            }
            // Unter der gewählten Route: direkt über die Kacheln.
            for line in altLines {
                if let tileOverlay { mapView.insertOverlay(line, above: tileOverlay) } else { mapView.addOverlay(line, level: .aboveLabels) }
            }
        }

        var onTapMap: ((CLLocationCoordinate2D) -> Void)?

        /// Tipp nahe einer verglichenen Route wählt deren Profil; sonst Tipp auf die Karte.
        @objc func tapped(_ g: UITapGestureRecognizer) {
            guard let mapView = g.view as? MKMapView else { return }
            let p = g.location(in: mapView)
            // Tipp auf eine Markierung zählt nicht als Tipp auf die Karte.
            if let hit = mapView.hitTest(p, with: nil),
               sequence(first: hit, next: { $0.superview }).contains(where: { $0 is MKAnnotationView }) { return }
            if let onSelectProfile, let profile = nearestAlternative(to: p, in: mapView) {
                onSelectProfile(profile)
                return
            }
            // Tipp auf die geplante Route: Stelle im Höhenprofil zeigen; daneben: wieder ausblenden.
            if let onProbe, let route = probeRoute {
                var best: (Double, CGFloat)?
                for q in route.points {
                    let s = mapView.convert(q.coordinate, toPointTo: mapView)
                    let d = hypot(s.x - p.x, s.y - p.y)
                    if d < (best?.1 ?? 24) { best = (q.dist, d) }
                }
                if let best { onProbe(best.0); return }
                if probeAnnotation != nil { onProbe(nil) }
            }
            onTapMap?(mapView.convert(p, toCoordinateFrom: mapView))
        }

        private func nearestAlternative(to p: CGPoint, in mapView: MKMapView) -> RouteProfile? {
            var best: (RouteProfile, CGFloat)?
            for line in altLines {
                let pts = line.points()
                var prev: CGPoint?
                for i in stride(from: 0, to: line.pointCount, by: 1) {
                    let q = mapView.convert(pts[i].coordinate, toPointTo: mapView)
                    if let a = prev {
                        let d = Self.distance(p, a, q)
                        if d < (best?.1 ?? 22) { best = (line.profile, d) }
                    }
                    prev = q
                }
            }
            return best?.0
        }

        // MARK: Markierte Stelle

        var onProbe: ((Double?) -> Void)?
        private var probeRoute: Route?
        private var probeAnnotation: ProbeAnnotation?

        func updateProbe(on mapView: MKMapView, route: Route?, probe: Double?) {
            probeRoute = route
            guard let route, let probe, let q = route.point(atDistance: probe) else {
                if let probeAnnotation { mapView.removeAnnotation(probeAnnotation) }
                probeAnnotation = nil
                return
            }
            let label = Format.km(probe) + (q.ele.map { " · \(Int($0.rounded())) m" } ?? "")
            if let a = probeAnnotation, a.label == label { return }
            if let probeAnnotation { mapView.removeAnnotation(probeAnnotation) }
            let a = ProbeAnnotation(coordinate: q.coordinate, label: label)
            mapView.addAnnotation(a)
            probeAnnotation = a
        }

        // MARK: Ausgewählte Teilstrecke

        private var selectionLines: [SelectionLine] = []
        private var selectionKey = ""

        func updateSelection(on mapView: MKMapView, coordinates: [CLLocationCoordinate2D]) {
            let key = coordinates.isEmpty ? "" : "\(coordinates.count);\(coordinates[0].latitude);\(coordinates[0].longitude);\(coordinates[coordinates.count - 1].latitude);\(coordinates[coordinates.count - 1].longitude)"
            guard key != selectionKey else { return }
            selectionKey = key
            mapView.removeOverlays(selectionLines)
            selectionLines = []
            guard coordinates.count > 1 else { return }
            for casing in [true, false] {
                let line = SelectionLine(coordinates: coordinates, count: coordinates.count)
                line.isCasing = casing
                selectionLines.append(line)
            }
            mapView.addOverlays(selectionLines, level: .aboveRoads)
        }

        // MARK: Grobplanung

        private var roughLines: [RoughLine] = []
        private var roughKey = ""

        func updateRough(on mapView: MKMapView, points: [CLLocationCoordinate2D]) {
            let key = points.map { String(format: "%.5f,%.5f", $0.latitude, $0.longitude) }.joined(separator: ";")
            guard key != roughKey else { return }
            roughKey = key
            mapView.removeOverlays(roughLines)
            roughLines = []
            guard points.count > 1 else { return }
            for k in 1..<points.count {
                var coords = [points[k - 1], points[k]]
                let line = RoughLine(coordinates: &coords, count: 2)
                line.isLong = RoutePlanner.distance(points[k - 1], points[k]) > RoutePlanner.roughKm * 1000
                roughLines.append(line)
            }
            mapView.addOverlays(roughLines, level: .aboveLabels)
        }

        var onMoveVia: ((Int, CLLocationCoordinate2D) -> Void)?
        var onSelectVia: ((Int) -> Void)?
        private var viaAnnotations: [ViaAnnotation] = []

        func updateVias(on mapView: MKMapView, vias: [Waypoint]) {
            let same = vias.count == viaAnnotations.count && zip(vias, viaAnnotations).allSatisfy {
                $0.0.lat == $0.1.coordinate.latitude && $0.0.lon == $0.1.coordinate.longitude && $0.0.name == $0.1.name
            }
            guard !same else { return }
            mapView.removeAnnotations(viaAnnotations)
            viaAnnotations = vias.enumerated().map { ViaAnnotation(index: $0.offset, waypoint: $0.element) }
            mapView.addAnnotations(viaAnnotations)
        }

        func mapView(_ mapView: MKMapView, annotationView view: MKAnnotationView,
                     didChange newState: MKAnnotationView.DragState, fromOldState oldState: MKAnnotationView.DragState) {
            switch newState {
            case .starting:
                view.dragState = .dragging
            case .ending, .canceling:
                view.dragState = .none
                if newState == .ending, let via = view.annotation as? ViaAnnotation {
                    onMoveVia?(via.index, via.coordinate)
                }
            default:
                break
            }
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let via = view.annotation as? ViaAnnotation else { return }
            mapView.deselectAnnotation(via, animated: false)
            onSelectVia?(via.index)
        }

        /// Abstand eines Punkts von einer Strecke (Bildschirmpunkte).
        private static func distance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
            let dx = b.x - a.x, dy = b.y - a.y
            let len2 = dx * dx + dy * dy
            let t = len2 > 0 ? max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2)) : 0
            return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
        }

        // MARK: Laufende Berechnung

        private var pendingLine: PendingLine?
        private var pendingKey: String?

        func updatePending(on mapView: MKMapView, pending: [CLLocationCoordinate2D]?, autoFit: Bool, insets: UIEdgeInsets) {
            let key = pending.map { $0.map { String(format: "%.5f,%.5f", $0.latitude, $0.longitude) }.joined(separator: ">") }
            guard key != pendingKey else { return }
            pendingKey = key
            if let pendingLine { mapView.removeOverlay(pendingLine) }
            pendingLine = nil
            guard var coords = pending, coords.count > 1 else { return }
            let line = PendingLine(coordinates: &coords, count: coords.count)
            mapView.addOverlay(line, level: .aboveLabels)
            pendingLine = line
            // Gleich das Gebiet zwischen Start und Ziel zeigen, nicht erst nach der Antwort des Servers.
            if autoFit { fit(mapView, rect: line.boundingMapRect, insets: insets, minSize: 3000) }
        }

        /// Rechteck ins Bild holen, frei von den Bedienfeldern; Norden oben.
        var fitAreas: [UIEdgeInsets] = []

        /// Unter den gemessenen freien Bereichen den nehmen, in dem `rect` am größten erscheint.
        private func bestArea(for rect: MKMapRect, in mapView: MKMapView, fallback: UIEdgeInsets) -> UIEdgeInsets {
            // Sichtbar ist nur das obere Dreiviertel der (4/3 Bildschirm hohen) Kartenansicht.
            let w = mapView.bounds.width, h = mapView.bounds.height * 3 / 4
            let a = mapView.convert(MKMapPoint(x: rect.minX, y: rect.minY).coordinate, toPointTo: mapView)
            let b = mapView.convert(MKMapPoint(x: rect.maxX, y: rect.maxY).coordinate, toPointTo: mapView)
            let rw = max(abs(b.x - a.x), 1), rh = max(abs(b.y - a.y), 1)
            func scale(_ e: UIEdgeInsets) -> CGFloat { min((w - e.left - e.right) / rw, (h - e.top - e.bottom) / rh) }
            let usable = fitAreas.filter { w - $0.left - $0.right > 80 && h - $0.top - $0.bottom > 80 }
            return usable.max { scale($0) < scale($1) } ?? fallback
        }

        private func fit(_ mapView: MKMapView, rect: MKMapRect, insets: UIEdgeInsets, minSize: Double = 0, ifNeeded: Bool = false) {
            guard mapView.bounds.height > 0 else { return }
            let insets = bestArea(for: rect, in: mapView, fallback: insets)
            // Automatisch nur, wenn etwas außerhalb des freien Bereichs liegt: kein unnötiges Heraus- oder Hineinzoomen.
            if ifNeeded {
                let free = mapView.bounds.inset(by: insets)
                let corners = [MKMapPoint(x: rect.minX, y: rect.minY), MKMapPoint(x: rect.maxX, y: rect.maxY)]
                if corners.allSatisfy({ free.contains(mapView.convert($0.coordinate, toPointTo: mapView)) }) { return }
            }
            hasCentered = true
            lastCenter = nil
            var rect = rect
            // Sehr nahe Punkte nicht bis zur stärksten Vergrößerung zoomen.
            let pts = minSize * MKMapPointsPerMeterAtLatitude(rect.origin.coordinate.latitude)
            if rect.width < pts || rect.height < pts {
                rect = rect.insetBy(dx: -max(0, pts - rect.width) / 2, dy: -max(0, pts - rect.height) / 2)
            }
            // Die Kartenansicht reicht ein Drittel der Bildschirmhöhe über den unteren Rand hinaus.
            var padding = insets
            padding.bottom += mapView.bounds.height / 4
            let camera = MKMapCamera(lookingAtCenter: mapView.centerCoordinate, fromDistance: mapView.camera.centerCoordinateDistance, pitch: 0, heading: 0)
            mapView.setCamera(camera, animated: false)
            mapView.setVisibleMapRect(rect, edgePadding: padding, animated: true)
        }

        func updateRoute(on mapView: MKMapView, route: Route?, fit: Bool, autoFit: Bool, insets: UIEdgeInsets) {
            if route?.id != routeID {
                routeID = route?.id
                if let routeLine { mapView.removeOverlay(routeLine) }
                routeLine = nil
                if let route, route.points.count > 1 {
                    let coords = route.points.map(\.coordinate)
                    let line = RouteLine(coordinates: coords, count: coords.count)
                    line.profile = route.profile
                    line.routeID = route.id
                    // Über die Kacheln und die verglichenen Routen, unter den Track.
                    if let last = altLines.last { mapView.insertOverlay(line, above: last) } else
                    if let tileOverlay { mapView.insertOverlay(line, above: tileOverlay) } else { mapView.addOverlay(line, level: .aboveLabels) }
                    routeLine = line
                }
            }
            // Beim Planen jede neue Route einmal ganz ins Bild holen.
            guard fit, let routeLine, let routeID else { fittedKey = nil; return }
            let key = routeID.uuidString
            guard key != fittedKey, mapView.bounds.height > 0 else { return }
            fittedKey = key
            guard autoFit else { return }
            // Samt den verglichenen Routen, damit alle Varianten zu sehen sind.
            let rect = altLines.reduce(routeLine.boundingMapRect) { $0.union($1.boundingMapRect) }
            self.fit(mapView, rect: rect, insets: insets)
        }

        private var waypointAnnotations: [WaypointAnnotation] = []

        func updateWaypoints(on mapView: MKMapView, start: Waypoint?, destination: Waypoint?) {
            let wanted = [start.map { ($0, true) }, destination.map { ($0, false) }].compactMap { $0 }
            let same = wanted.count == waypointAnnotations.count && zip(wanted, waypointAnnotations).allSatisfy {
                $0.0.0 == $0.1.waypoint && $0.0.1 == $0.1.isStart
            }
            guard !same else { return }
            mapView.removeAnnotations(waypointAnnotations)
            waypointAnnotations = wanted.map { WaypointAnnotation(waypoint: $0.0, isStart: $0.1) }
            mapView.addAnnotations(waypointAnnotations)
        }

        // MARK: Etappen

        private var stageAnnotations: [StageAnnotation] = []
        private var focusID: Int?

        func updateStages(on mapView: MKMapView, ends: [CLLocationCoordinate2D]) {
            let same = ends.count == stageAnnotations.count && zip(ends, stageAnnotations).allSatisfy {
                $0.0.latitude == $0.1.coordinate.latitude && $0.0.longitude == $0.1.coordinate.longitude
            }
            guard !same else { return }
            mapView.removeAnnotations(stageAnnotations)
            stageAnnotations = ends.enumerated().map { StageAnnotation(number: $0.offset + 1, coordinate: $0.element) }
            mapView.addAnnotations(stageAnnotations)
        }

        func updateFocus(on mapView: MKMapView, focus: FocusRequest?, insets: UIEdgeInsets) {
            guard let focus, focus.id != focusID, focus.coordinates.count > 1 else { return }
            focusID = focus.id
            var coords = focus.coordinates
            let line = MKPolyline(coordinates: &coords, count: coords.count)
            fit(mapView, rect: line.boundingMapRect, insets: insets, minSize: 2000)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if let probe = annotation as? ProbeAnnotation {
                let view = MKAnnotationView(annotation: probe, reuseIdentifier: nil)
                let dot = UIView(frame: CGRect(x: 0, y: 0, width: 16, height: 16))
                dot.backgroundColor = .white
                dot.layer.cornerRadius = 8
                dot.layer.borderWidth = 3
                dot.layer.borderColor = UIColor(red: 1, green: 0.54, blue: 0.12, alpha: 1).cgColor
                let label = UILabel()
                label.text = "  \(probe.label)  "
                label.font = .systemFont(ofSize: 12, weight: .semibold)
                label.textColor = .white
                label.backgroundColor = UIColor(white: 0, alpha: 0.75)
                label.layer.cornerRadius = 6
                label.clipsToBounds = true
                label.sizeToFit()
                let w = max(label.bounds.width, 16)
                view.frame = CGRect(x: 0, y: 0, width: w, height: 16 + 4 + label.bounds.height)
                dot.frame.origin = CGPoint(x: (w - 16) / 2, y: 0)
                label.frame.origin = CGPoint(x: (w - label.bounds.width) / 2, y: 20)
                view.addSubview(dot)
                view.addSubview(label)
                // Punkt genau auf der Route, Beschriftung darunter.
                view.centerOffset = CGPoint(x: 0, y: view.frame.height / 2 - 8)
                view.isUserInteractionEnabled = false
                view.displayPriority = .required
                view.zPriority = .max
                return view
            }
            if let via = annotation as? ViaAnnotation {
                let view = MKAnnotationView(annotation: via, reuseIdentifier: nil)
                let label = UILabel(frame: CGRect(x: 0, y: 0, width: 28, height: 28))
                label.text = "\(via.index + 1)"
                label.font = .boldSystemFont(ofSize: 14)
                label.textAlignment = .center
                label.textColor = .white
                label.backgroundColor = UIColor(red: 0.17, green: 0.44, blue: 0.84, alpha: 1)
                label.layer.cornerRadius = 14
                label.layer.borderWidth = 2
                label.layer.borderColor = UIColor.white.cgColor
                label.clipsToBounds = true
                view.addSubview(label)
                view.frame = label.frame
                view.isDraggable = true
                view.canShowCallout = false
                view.displayPriority = .required
                return view
            }
            if let st = annotation as? StageAnnotation {
                let view = MKAnnotationView(annotation: st, reuseIdentifier: nil)
                let label = UILabel(frame: CGRect(x: 0, y: 0, width: 24, height: 24))
                label.text = "\(st.number)"
                label.font = .boldSystemFont(ofSize: 13)
                label.textAlignment = .center
                label.textColor = .black
                label.backgroundColor = .white
                label.layer.cornerRadius = 12
                label.layer.borderWidth = 2
                label.layer.borderColor = UIColor.darkGray.cgColor
                label.clipsToBounds = true
                view.addSubview(label)
                view.frame = label.frame
                view.displayPriority = .required
                return view
            }
            guard let wp = annotation as? WaypointAnnotation else { return nil }
            let view = MKMarkerAnnotationView(annotation: wp, reuseIdentifier: "wp")
            view.markerTintColor = wp.isStart ? .systemGreen : .systemRed
            view.glyphImage = UIImage(systemName: wp.isStart ? "bicycle" : "flag.checkered")
            view.displayPriority = .required
            return view
        }

        // MARK: Kartenstil

        private var style: MapStyle?
        private var tileOverlay: TileLayer?

        func apply(style newStyle: MapStyle, to mapView: MKMapView) {
            guard newStyle != style else { return }
            style = newStyle
            if let tileOverlay { mapView.removeOverlay(tileOverlay) }
            let overlay = TileLayer(style: newStyle)
            // Unter den Track legen.
            mapView.insertOverlay(overlay, at: 0, level: .aboveLabels)
            tileOverlay = overlay
            // Über die höchste Kachelstufe hinaus wird vergrößert; ganz nah ist aber Schluss.
            mapView.cameraZoomRange = MKMapView.CameraZoomRange(minCenterCoordinateDistance: 80)
        }

        // MARK: Track

        /// Der Track wird in Stücken gezeichnet: fertige Stücke bleiben liegen,
        /// nur das letzte wird bei neuen Punkten ersetzt. So bleibt es auch bei langen Fahrten flüssig.
        private let chunkSize = 200
        private var frozen: [MKPolyline] = []
        private var live: MKPolyline?
        private var drawnCount = 0

        func updateTrack(on mapView: MKMapView, points: [TrackPoint]) {
            if points.count < drawnCount {
                // Neuer Track: alles entfernen.
                mapView.removeOverlays(frozen)
                if let live { mapView.removeOverlay(live) }
                frozen = []
                live = nil
                drawnCount = 0
            }
            guard points.count != drawnCount else { return }

            // Beginn des laufenden Stücks (überlappt um einen Punkt, damit die Linie durchgeht).
            var start = frozen.count * chunkSize
            while points.count - start > chunkSize {
                let coords = points[start...(start + chunkSize)].map(\.coordinate)
                let line = MKPolyline(coordinates: coords, count: coords.count)
                frozen.append(line)
                mapView.addOverlay(line, level: .aboveLabels)
                start += chunkSize
            }
            if let live { mapView.removeOverlay(live) }
            let coords = points[start...].map(\.coordinate)
            live = coords.count > 1 ? MKPolyline(coordinates: coords, count: coords.count) : nil
            if let live { mapView.addOverlay(live, level: .aboveLabels) }
            drawnCount = points.count
        }

        /// Liefert die Renderer für Kartenkacheln und Track.
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let layer = overlay as? TileLayer {
                return TileRenderer(layer: layer)
            }
            if let line = overlay as? RoughLine {
                let r = MKPolylineRenderer(polyline: line)
                r.strokeColor = line.isLong ? UIColor(red: 1, green: 0.54, blue: 0.12, alpha: 1)
                                            : UIColor(red: 0.17, green: 0.44, blue: 0.84, alpha: 1)
                r.lineWidth = 4
                r.lineDashPattern = [8, 6]
                return r
            }
            if let line = overlay as? PendingLine {
                let r = MKPolylineRenderer(polyline: line)
                r.strokeColor = UIColor(white: 0.2, alpha: 0.6)
                r.lineWidth = 3
                r.lineDashPattern = [6, 6]
                return r
            }
            if let line = overlay as? SelectionLine {
                let r = MKPolylineRenderer(polyline: line)
                r.strokeColor = line.isCasing ? .white : UIColor(red: 1, green: 0.54, blue: 0.12, alpha: 1)
                r.lineWidth = line.isCasing ? 12 : 6
                r.lineCap = .round
                r.lineJoin = .round
                return r
            }
            if let line = overlay as? RouteLine {
                let r = MKPolylineRenderer(polyline: line)
                r.strokeColor = line.profile.uiColor.withAlphaComponent(line.isAlternative ? 0.6 : 0.8)
                r.lineWidth = line.isAlternative ? 4 : 7
                r.lineCap = .round
                r.lineJoin = .round
                return r
            }
            if let line = overlay as? MKPolyline {
                let r = MKPolylineRenderer(polyline: line)
                r.strokeColor = UIColor(red: 1, green: 0.54, blue: 0.12, alpha: 0.85)
                r.lineWidth = 5
                r.lineCap = .round
                r.lineJoin = .round
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}


/// Linie der geplanten Route (zur Unterscheidung vom gefahrenen Track).
final class RouteLine: MKPolyline {
    var profile: RouteProfile = .trekking
    var routeID: UUID?
    /// Verglichene, nicht gewählte Route: dünner.
    var isAlternative = false
}

/// Auftrag an die Karte, Punkte ins Bild zu holen.
struct FocusRequest {
    let id: Int
    let coordinates: [CLLocationCoordinate2D]
}

/// Nummerierter Punkt am Ende einer Etappe.
final class StageAnnotation: NSObject, MKAnnotation {
    let number: Int
    let coordinate: CLLocationCoordinate2D
    var title: String? { "Ende Etappe \(number)" }
    init(number: Int, coordinate: CLLocationCoordinate2D) {
        self.number = number
        self.coordinate = coordinate
    }
}

/// Markierte Stelle der Route mit Strecke und Höhe.
final class ProbeAnnotation: NSObject, MKAnnotation {
    let coordinate: CLLocationCoordinate2D
    let label: String
    init(coordinate: CLLocationCoordinate2D, label: String) {
        self.coordinate = coordinate
        self.label = label
    }
}

/// Luftlinie zwischen zwei Punkten der Grobplanung; lang = über `RoutePlanner.roughKm`.
final class RoughLine: MKPolyline {
    var isLong = false
}

/// Zwischenhalt auf der Karte; verschiebbar.
final class ViaAnnotation: NSObject, MKAnnotation {
    let index: Int
    let name: String
    @objc dynamic var coordinate: CLLocationCoordinate2D
    var title: String? { name }
    init(index: Int, waypoint: Waypoint) {
        self.index = index
        self.name = waypoint.name
        self.coordinate = waypoint.coordinate
    }
}

/// Ausgewählte Teilstrecke: weißer Rand (`isCasing`) und orange Linie darüber.
final class SelectionLine: MKPolyline {
    var isCasing = false
}

/// Gestrichelte Luftlinie Start–Ziel, solange die Route berechnet wird.
final class PendingLine: MKPolyline {}

/// Markierung für Start oder Ziel.
final class WaypointAnnotation: NSObject, MKAnnotation {
    let waypoint: Waypoint
    let isStart: Bool
    init(waypoint: Waypoint, isStart: Bool) {
        self.waypoint = waypoint
        self.isStart = isStart
    }
    var coordinate: CLLocationCoordinate2D { waypoint.coordinate }
    var title: String? { waypoint.name }
}
