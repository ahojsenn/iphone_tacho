import Foundation

/// Kartenstile, wie sie auch bikerouter.de anbietet. Alle frei nutzbar mit Quellenangabe.
enum MapStyle: String, CaseIterable, Identifiable {
    case osm, osmDE, cyclOSM, openTopoMap

    var id: String { rawValue }

    var name: String {
        switch self {
        case .osm: "OpenStreetMap"
        case .osmDE: "OpenStreetMap.de"
        case .cyclOSM: "CyclOSM (Fahrrad)"
        case .openTopoMap: "OpenTopoMap (Höhenlinien)"
        }
    }

    var shortName: String {
        switch self {
        case .osm: "OSM"
        case .osmDE: "OSM.de"
        case .cyclOSM: "CyclOSM"
        case .openTopoMap: "Topo"
        }
    }

    var urlTemplate: String {
        switch self {
        case .osm: "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
        case .osmDE: "https://tile.openstreetmap.de/{z}/{x}/{y}.png"
        case .cyclOSM: "https://a.tile-cyclosm.openstreetmap.fr/cyclosm/{z}/{x}/{y}.png"
        case .openTopoMap: "https://a.tile.opentopomap.org/{z}/{x}/{y}.png"
        }
    }

    /// Höchste Zoomstufe, für die der Server Kacheln liefert (darüber wird vergrößert).
    var maximumZ: Int {
        switch self {
        case .osm, .osmDE: 19
        case .cyclOSM: 20
        case .openTopoMap: 17
        }
    }

    var attribution: String {
        switch self {
        case .osm, .osmDE: "© OpenStreetMap contributors"
        case .cyclOSM: "© OpenStreetMap contributors · Stil: CyclOSM"
        case .openTopoMap: "© OpenStreetMap contributors, SRTM · Stil: © OpenTopoMap (CC-BY-SA)"
        }
    }
}
