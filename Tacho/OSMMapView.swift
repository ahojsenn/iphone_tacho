import SwiftUI
import MapKit
import UIKit

/// OpenStreetMap-Karte als Hintergrund, die dem eigenen Standort folgt.
struct OSMMapView: UIViewRepresentable {

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView(frame: .zero)
        mapView.delegate = context.coordinator

        // OSM-Kacheln ersetzen die Apple-Karte vollständig.
        let overlay = MKTileOverlay(urlTemplate: "https://tile.openstreetmap.org/{z}/{x}/{y}.png")
        overlay.canReplaceMapContent = true
        overlay.maximumZ = 19
        mapView.addOverlay(overlay, level: .aboveLabels)

        // Eigene Position anzeigen und ihr folgen.
        mapView.showsUserLocation = true
        mapView.setUserTrackingMode(.follow, animated: false)

        // Am Lenker soll die Karte nicht versehentlich verschoben werden,
        // sonst würde das Folgen des Standorts beendet.
        mapView.isUserInteractionEnabled = false
        mapView.showsCompass = false
        mapView.showsScale = false

        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        // Falls das Folgen verloren ging (z. B. vor Erteilung der Berechtigung), wieder aktivieren.
        if mapView.userTrackingMode != .follow {
            mapView.setUserTrackingMode(.follow, animated: false)
        }
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, MKMapViewDelegate {

        /// Liefert den Renderer für die OSM-Kacheln.
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tileOverlay = overlay as? MKTileOverlay {
                return MKTileOverlayRenderer(tileOverlay: tileOverlay)
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        /// Stellt das Folgen wieder her, falls MapKit es selbst beendet hat.
        func mapView(_ mapView: MKMapView, didChange mode: MKUserTrackingMode, animated: Bool) {
            if mode != .follow {
                mapView.setUserTrackingMode(.follow, animated: false)
            }
        }
    }
}
