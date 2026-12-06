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
    /// Beim Planen: neue Routen ganz ins Bild holen.
    var fitRoute = false
    /// Freizuhaltender Rand oben/unten (Punkte) für Bedienfelder über der Karte.
    var fitInsets = UIEdgeInsets(top: 220, left: 30, bottom: 320, right: 30)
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
        for g in [pan, pinch, press] as [UIGestureRecognizer] {
            g.delegate = context.coordinator
            mapView.addGestureRecognizer(g)
        }
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        let c = context.coordinator
        c.apply(style: style, to: mapView)
        c.updateTrack(on: mapView, points: track)
        c.onLongPress = onLongPress
        c.updateRoute(on: mapView, route: route, fit: fitRoute, insets: fitInsets)
        c.updateWaypoints(on: mapView, start: start, destination: destination)
        c.follow(on: mapView, center: following ? center : nil, heading: heading)
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        @Binding var following: Bool

        init(following: Binding<Bool>) {
            _following = following
        }

        // MARK: Kamera

        /// Kameraabstand in Metern; der Startwert entspricht etwa Zoomstufe 17.
        /// Wird beim Zoomen durch den Nutzer übernommen.
        private var distance: CLLocationDistance = 900
        private var lastCenter: CLLocationCoordinate2D?
        private var lastHeading: CLLocationDirection = 0
        private var userInteracting = false
        /// Erst nach der ersten Zentrierung gilt der Kameraabstand als gewählter Zoom
        /// (vorher zeigt MapKit eine Übersichtskarte).
        private var hasCentered = false

        func follow(on mapView: MKMapView, center: CLLocationCoordinate2D?, heading: CLLocationDirection) {
            guard let center else {
                lastCenter = nil   // nach dem Wiedereinschalten sofort zentrieren
                return
            }
            guard !userInteracting else { return }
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

        @objc func userPinched(_ g: UIPinchGestureRecognizer) {
            switch g.state {
            case .began:
                userInteracting = true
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

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            // Zoom des Nutzers (auch Doppeltippen) für das Folgen übernehmen.
            if hasCentered { distance = mapView.camera.centerCoordinateDistance }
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

        func updateRoute(on mapView: MKMapView, route: Route?, fit: Bool, insets: UIEdgeInsets) {
            if route?.id != routeID {
                routeID = route?.id
                if let routeLine { mapView.removeOverlay(routeLine) }
                routeLine = nil
                if let route, route.points.count > 1 {
                    let coords = route.points.map(\.coordinate)
                    let line = RouteLine(coordinates: coords, count: coords.count)
                    // Über die Kacheln, unter den Track.
                    if let tileOverlay { mapView.insertOverlay(line, above: tileOverlay) } else { mapView.addOverlay(line, level: .aboveLabels) }
                    routeLine = line
                }
            }
            // Beim Planen jede neue Route einmal ganz ins Bild holen.
            guard fit, let routeLine, let routeID else { fittedKey = nil; return }
            let key = routeID.uuidString
            guard key != fittedKey, mapView.bounds.height > 0 else { return }
            fittedKey = key
            hasCentered = true
            lastCenter = nil
            // Die Kartenansicht reicht ein Drittel der Bildschirmhöhe über den unteren Rand hinaus.
            var padding = insets
            padding.bottom += mapView.bounds.height / 4
            let camera = MKMapCamera(lookingAtCenter: mapView.centerCoordinate, fromDistance: mapView.camera.centerCoordinateDistance, pitch: 0, heading: 0)
            mapView.setCamera(camera, animated: false)
            mapView.setVisibleMapRect(routeLine.boundingMapRect, edgePadding: padding, animated: true)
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

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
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
            if let line = overlay as? RouteLine {
                let r = MKPolylineRenderer(polyline: line)
                r.strokeColor = UIColor(red: 0.45, green: 0.25, blue: 0.9, alpha: 0.75)
                r.lineWidth = 7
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
final class RouteLine: MKPolyline {}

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
