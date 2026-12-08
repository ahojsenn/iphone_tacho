import SwiftUI
import CoreLocation
import UniformTypeIdentifiers

/// Hauptansicht: Karte im Hintergrund. Fahren: Tacho oben links, Track-Knöpfe oben rechts,
/// Höhe und Route unten. Planen: Start/Ziel oben, Routen-Übersicht unten.
struct ContentView: View {
    @EnvironmentObject private var speedModel: SpeedModel
    @EnvironmentObject private var track: TrackRecorder
    @EnvironmentObject private var planner: RoutePlanner

    /// Fahren (Tacho) oder Planen (Route). Bleibt über App-Starts erhalten.
    @AppStorage("mode") private var mode: AppMode = .ride
    @State private var searchRole: WaypointRole?
    @State private var pendingPoint: PendingPoint?
    @State private var focus: FocusRequest?
    /// Angetippter Zwischenhalt (Menü zum Löschen).
    @State private var selectedVia: Int?
    @State private var importingGPX = false
    /// Lage der Bedienfelder auf dem Bildschirm, um die Route in den freien Bereich einzupassen.
    @State private var frames: [String: CGRect] = [:]

    /// Karte in Fahrtrichtung drehen (sonst Norden oben). Bleibt über App-Starts erhalten.
    @AppStorage("headsUp") private var headsUp = false
    /// Gewählter Kartenstil. Bleibt über App-Starts erhalten.
    @AppStorage("mapStyle") private var mapStyle: MapStyle = .osm
    /// Karte folgt der eigenen Position; Verschieben schaltet das ab.
    @State private var following = true

    @State private var shareItem: ShareItem?
    @State private var confirmReset = false
    @State private var exportError: String?

    private let orange = Color(red: 1, green: 0.54, blue: 0.12)

    /// Drehung der Karte: Norden oben, oder Fahrtrichtung oben (im Stand die Kompassrichtung).
    private var mapHeading: CLLocationDirection {
        guard mode == .ride && headsUp else { return 0 }
        // In Fahrt nie den Kompass: in Zug, Auto oder am Lenker zeigt er oft daneben.
        if speedModel.speedKmh > 5 { return speedModel.course ?? 0 }
        return speedModel.compass ?? speedModel.course ?? 0
    }

    var body: some View {
        ZStack {
            // Karte über den ganzen Bildschirm: 4/3 der Höhe, oben bündig. So liegt die
            // eigene Position (Kartenmitte) bei zwei Dritteln der Bildschirmhöhe.
            GeometryReader { geo in
                OSMMapView(center: speedModel.location?.coordinate, heading: mapHeading,
                           track: track.points, style: mapStyle, following: $following,
                           route: planner.rough ? nil : planner.route, start: planner.start, destination: planner.destination,
                           alternatives: planner.rough ? [] : planner.comparisons.values
                               .filter { $0.profile != planner.route?.profile }
                               .sorted { $0.profile.rawValue < $1.profile.rawValue },
                           pending: planner.pending,
                           roughPoints: planner.rough ? planner.points(currentLocation: here).map(\.coordinate) : [],
                           vias: planner.vias,
                           onTapMap: mode == .plan && planner.rough && planner.destination != nil ? { c in
                               planner.addVia(Waypoint(name: "Zwischenhalt", coordinate: c), currentLocation: here)
                               nameLastChangedVia(at: c)
                           } : nil,
                           onMoveVia: { i, c in
                               planner.moveVia(at: i, to: Waypoint(name: "Zwischenhalt", coordinate: c), currentLocation: here)
                               nameLastChangedVia(at: c)
                           },
                           onSelectVia: { selectedVia = $0 },
                           onSelectProfile: { planner.profile = $0 },
                           stageEnds: planner.rough ? [] : (planner.route?.stages(km: planner.stageKm) ?? []).dropLast().map(\.to.coordinate),
                           probe: mode == .plan && !planner.rough ? planner.probe : nil,
                           onProbe: mode == .plan && !planner.rough ? { planner.probe = $0 } : nil,
                           selection: mode == .plan && !planner.rough
                               ? planner.selection.flatMap { s in planner.route?.coordinates(in: s) } ?? [] : [],
                           focus: focus,
                           fitRoute: mode == .plan,
                           autoFit: planner.autoFit,
                           fitAreas: fitAreas,
                           onLongPress: mode == .plan ? { pendingPoint = PendingPoint(coordinate: $0) } : nil)
                    .frame(width: geo.size.width, height: geo.size.height * 4 / 3)
                    .position(x: geo.size.width / 2, y: geo.size.height * 2 / 3)
            }
            .ignoresSafeArea()
            .readFrame { frames["screen"] = $0 }

            // Bedienelemente innerhalb der sicheren Ränder (Kamera-Aussparung, Home-Leiste).
            GeometryReader { geo in
              ZStack(alignment: .bottomTrailing) {
                VStack(spacing: 8) {
                    HStack(alignment: .top) {
                        if mode == .ride {
                            speedDisplay(size: geo.size)
                        } else {
                            PlanPanel(currentLocation: here,
                                      onImportGPX: { importingGPX = true },
                                      onExportGPX: exportPlanGPX) { searchRole = $0 }
                                .readFrame { frames["plan"] = $0 }
                        }
                        Spacer(minLength: 8)
                        // Rechts oben: Menü (Fahren/Planen, Tour, Karte, Track) und beim Fahren der Kompass.
                        VStack(spacing: 8) {
                            mainMenu
                            if mode == .ride { orientationButton }
                        }
                        .readFrame { frames["corner"] = $0 }
                    }
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom) {
                        if mode == .ride {
                            RideInfoPanel()
                        } else if planner.rough && planner.destination != nil {
                            RoughPanel(currentLocation: here, onSearchVia: { searchRole = .via($0) }) {
                                planner.leaveRough(currentLocation: here)
                            }
                            .readFrame { frames["panel"] = $0 }
                        } else if planner.route != nil || planner.isCalculating || planner.errorText != nil {
                            RouteSummaryPanel(onRetry: recalculate,
                                              onFocus: { focus = FocusRequest(id: (focus?.id ?? 0) + 1, coordinates: $0) }) { st in
                                let pts = planner.route?.points.filter { $0.dist >= st.from.dist && $0.dist <= st.to.dist } ?? []
                                focus = FocusRequest(id: (focus?.id ?? 0) + 1, coordinates: pts.map(\.coordinate))
                            }
                            .readFrame { frames["panel"] = $0 }
                        }
                        Spacer(minLength: 8)
                        if mode == .ride && !following {
                            Button {
                                following = true
                            } label: {
                                Label("Zur Position", systemImage: "location.fill")
                            }
                            .buttonStyle(OverlayButtonStyle())
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.top, 10)
                // Platz für die Quellenangabe nur, wenn unten kein sicherer Rand (Home-Leiste) ist.
                .padding(.bottom, geo.safeAreaInsets.bottom >= 14 ? 2 : 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // Quellenangabe klein in der Ecke unten rechts (in der Home-Leiste, falls vorhanden).
                Text(mapStyle.attribution)
                    .font(.system(size: 9))
                    .lineLimit(1)
                    .foregroundStyle(.black.opacity(0.75))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(.white.opacity(0.6), in: UnevenRoundedRectangle(topLeadingRadius: 6))
                    .offset(x: geo.safeAreaInsets.trailing, y: geo.safeAreaInsets.bottom)
              }
            }
        }
        .background(Color(red: 0.87, green: 0.89, blue: 0.9))
        .onAppear {
            speedModel.start()
            following = mode == .ride
        }
        .onChange(of: track.isRecording) { speedModel.updateBackgroundMode() }
        .onChange(of: mode) { following = mode == .ride }
        // Neue Route, sobald Start, Ziel oder Profil sich ändern.
        .onChange(of: planner.start) { planner.checkRough(currentLocation: here); recalculate() }
        .onChange(of: planner.destination) { planner.checkRough(currentLocation: here); recalculate() }
        // Grobplanung beginnt: alle Punkte ins Bild.
        .onChange(of: planner.rough) { if planner.rough { focusOnPoints() } }
        .onChange(of: planner.profile) { recalculate() }
        .fileImporter(isPresented: $importingGPX,
                      allowedContentTypes: [UTType(filenameExtension: "gpx") ?? .xml, .xml, .data]) { result in
            importGPX(result)
        }
        .sheet(item: $shareItem) { item in
            ActivityView(items: [item.url])
        }
        .sheet(item: $searchRole) { role in
            PlaceSearchSheet(role: role, near: searchNear(role)) { wp in
                switch role {
                case .start: planner.start = wp
                case .destination: planner.destination = wp
                case .via(let k):
                    if let wp {
                        planner.addVia(wp, at: k, currentLocation: here)
                        focusOnPoints()
                    }
                }
            }
        }
        .confirmationDialog("Punkt setzen", isPresented: Binding(get: { pendingPoint != nil }, set: { if !$0 { pendingPoint = nil } }), titleVisibility: .visible,
                            presenting: pendingPoint) { p in
            Button("Als Start") { planner.start = Waypoint(name: p.name, coordinate: p.coordinate); pendingPoint = nil }
            Button("Als Ziel") { planner.destination = Waypoint(name: p.name, coordinate: p.coordinate); pendingPoint = nil }
            if planner.destination != nil {
                Button("Als Zwischenhalt") {
                    planner.addVia(Waypoint(name: "Zwischenhalt", coordinate: p.coordinate), currentLocation: here)
                    nameLastChangedVia(at: p.coordinate)
                    pendingPoint = nil
                }
            }
            Button("Abbrechen", role: .cancel) { pendingPoint = nil }
        }
        .confirmationDialog(selectedVia.flatMap { i in planner.vias.indices.contains(i) ? "Zwischenhalt \(i + 1): \(planner.vias[i].name)" : nil } ?? "Zwischenhalt",
                            isPresented: Binding(get: { selectedVia != nil }, set: { if !$0 { selectedVia = nil } }),
                            titleVisibility: .visible, presenting: selectedVia) { i in
            Button("Zwischenhalt löschen", role: .destructive) {
                planner.removeVia(at: i, currentLocation: here)
                selectedVia = nil
            }
            Button("Abbrechen", role: .cancel) { selectedVia = nil }
        }
        .confirmationDialog("Aktuellen Track löschen und neu beginnen?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Track löschen", role: .destructive) { track.reset() }
        } message: {
            Text("Vorher ggf. als GPX sichern.")
        }
        .alert("GPX", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
            Button("OK") { exportError = nil }
        } message: {
            Text(exportError ?? "")
        }
    }

    private func recalculate() {
        planner.calculate(currentLocation: speedModel.location?.coordinate)
    }

    private var here: CLLocationCoordinate2D? { speedModel.location?.coordinate }

    /// Freie Bereiche der Karte (Ränder in Bildschirmpunkten): (a) zwischen den Feldern oben und unten,
    /// (b) rechts neben den Feldern links (iPad, Querformat).
    private var fitAreas: [UIEdgeInsets] {
        guard let screen = frames["screen"], screen.height > 0 else { return [] }
        let W = screen.width, H = screen.height
        let plan = frames["plan"], style = frames["corner"], panel = frames["panel"]
        let lowest = H - 14   // Quellenangabe
        var areas = [UIEdgeInsets(top: max(plan?.maxY ?? 0, style?.maxY ?? 0) + 14, left: 20,
                                  bottom: H - min(panel?.minY ?? H, lowest) + 14, right: 20)]
        let besideX = max(plan?.maxX ?? 0, panel?.maxX ?? 0)
        if besideX < W - 220 {
            areas.append(UIEdgeInsets(top: (style?.maxY ?? 0) + 14, left: besideX + 14, bottom: H - lowest + 14, right: 20))
        }
        return areas
    }

    private func importGPX(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let g = try GPXFile.parse(try Data(contentsOf: url))
            try planner.importGPX(g, fileName: url.deletingPathExtension().lastPathComponent)
            if planner.rough { focusOnPoints() }
            else if let r = planner.route {
                focus = FocusRequest(id: (focus?.id ?? 0) + 1, coordinates: r.points.map(\.coordinate))
            }
        } catch {
            exportError = error.localizedDescription
        }
    }

    private func exportPlanGPX() {
        do {
            shareItem = ShareItem(url: try planner.exportGPX(currentLocation: here))
        } catch {
            exportError = error.localizedDescription
        }
    }

    /// Geplante Route (bzw. in der Grobplanung die Punkte) ins Bild holen.
    private func focusOnTour() {
        if !planner.rough, let r = planner.route {
            focus = FocusRequest(id: (focus?.id ?? 0) + 1, coordinates: r.points.map(\.coordinate))
        } else {
            focusOnPoints()
        }
    }

    /// Start, Zwischenhalte und Ziel ins Bild holen.
    private func focusOnPoints() {
        let pts = planner.points(currentLocation: here).map(\.coordinate)
        guard pts.count > 1 else { return }
        focus = FocusRequest(id: (focus?.id ?? 0) + 1, coordinates: pts)
    }

    /// Suchen nahe der eigenen Position bzw. beim Zwischenhalt nahe dem betreffenden Abschnitt.
    private func searchNear(_ role: WaypointRole) -> CLLocationCoordinate2D? {
        if case .via(let k) = role {
            let pts = planner.points(currentLocation: here).map(\.coordinate)
            if let k, pts.indices.contains(k + 1) {
                return .init(latitude: (pts[k].latitude + pts[k + 1].latitude) / 2,
                             longitude: (pts[k].longitude + pts[k + 1].longitude) / 2)
            }
        }
        return here
    }

    /// Ortsnamen für einen per Tipp gesetzten oder verschobenen Zwischenhalt nachtragen.
    private func nameLastChangedVia(at c: CLLocationCoordinate2D) {
        Task {
            let loc = CLLocation(latitude: c.latitude, longitude: c.longitude)
            guard let mark = try? await CLGeocoder().reverseGeocodeLocation(loc).first,
                  let name = mark.locality ?? mark.subAdministrativeArea ?? mark.name,
                  let i = planner.vias.firstIndex(where: { $0.lat == c.latitude && $0.lon == c.longitude }) else { return }
            planner.renameVia(at: i, to: name)
        }
    }

    // MARK: - Tacho

    /// Zahl plus Einheit auf halbtransparentem, abgerundetem Hintergrund.
    private func speedDisplay(size: CGSize) -> some View {
        let fontSize = min(size.height * 0.3, size.width * 0.28, 220)
        return VStack(spacing: 0) {
            Text(String(format: "%.0f", speedModel.speedKmh))
                .font(.system(size: fontSize, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.3)
                .lineLimit(1)

            Text("km/h")
                .font(.system(size: fontSize * 0.2, weight: .semibold, design: .rounded))
                .lineLimit(1)

            if let hint = statusText {
                Text(hint)
                    .font(.footnote)
                    .foregroundStyle(Color(red: 1, green: 0.85, blue: 0.69))
                    .padding(.top, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
        .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 20))
    }

    private var statusText: String? {
        switch speedModel.authorizationStatus {
        case .denied, .restricted:
            return "Standortzugriff in den Einstellungen erlauben"
        default:
            break
        }
        guard let loc = speedModel.location else { return "Warte auf GPS …" }
        if loc.horizontalAccuracy > 50 { return "GPS ungenau (±\(Int(loc.horizontalAccuracy)) m)" }
        return nil
    }

    // MARK: - Ausrichtung

    /// Schalter Norden oben / Fahrtrichtung oben. Die Nadel zeigt, wo Norden auf dem Bildschirm liegt.
    private var orientationButton: some View {
        Button {
            headsUp.toggle()
            // Fahrtrichtung oben dreht nur, wenn die Karte der Position folgt.
            if headsUp { following = true }
        } label: {
            Image(systemName: "location.north.circle.fill")
                .font(.title2)
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, headsUp ? orange : .red)
                .rotationEffect(.degrees(-mapHeading))
                .animation(.linear(duration: 0.6), value: mapHeading)
        }
        .buttonStyle(RoundButtonStyle())
        .accessibilityLabel(headsUp ? "Fahrtrichtung oben" : "Norden oben")
    }

    // MARK: - Menü

    /// Menü rechts oben: Fahren/Planen, Tour zeigen, Kartenstil, Track.
    private var mainMenu: some View {
        Menu {
            Picker("Modus", selection: $mode) {
                Label("Fahren", systemImage: "bicycle").tag(AppMode.ride)
                Label("Planen", systemImage: "map").tag(AppMode.plan)
            }
            if mode == .plan {
                Button(action: focusOnTour) {
                    Label("Tour zeigen", systemImage: "arrow.up.left.and.arrow.down.right")
                }
                .disabled(planner.route == nil && planner.points(currentLocation: here).count < 2)
            }
            Menu {
                Picker("Karte", selection: $mapStyle) {
                    ForEach(MapStyle.allCases) { Text($0.name).tag($0) }
                }
            } label: {
                Label("Karte: \(mapStyle.shortName)", systemImage: "map.fill")
            }
            Section("Track · \(trackKm)") {
                Button {
                    track.isRecording.toggle()
                } label: {
                    Label(track.isRecording ? "Aufnahme anhalten" : "Aufnahme fortsetzen",
                          systemImage: track.isRecording ? "pause.circle" : "record.circle")
                }
                Button(action: exportGPX) {
                    Label("Track als GPX sichern", systemImage: "square.and.arrow.up")
                }
                .disabled(track.points.count < 2)
                Button(role: .destructive) {
                    confirmReset = true
                } label: {
                    Label("Neuer Track", systemImage: "trash")
                }
                .disabled(track.points.isEmpty)
            }
        } label: {
            Image(systemName: "line.3.horizontal")
                .font(.title3.weight(.semibold))
                .overlay(alignment: .topTrailing) {
                    // Roter Punkt: es wird aufgezeichnet.
                    if track.isRecording {
                        Circle().fill(.red).frame(width: 8, height: 8).offset(x: 9, y: -7)
                    }
                }
        }
        .buttonStyle(RoundButtonStyle())
    }

    private var trackKm: String {
        guard track.points.count >= 2 else { return "noch leer" }
        return (track.distance / 1000).formatted(.number.precision(.fractionLength(1))) + " km"
    }

    // MARK: - Track

    private func exportGPX() {
        do {
            shareItem = ShareItem(url: try track.exportGPX())
        } catch {
            exportError = error.localizedDescription
        }
    }
}

enum AppMode: String {
    case ride, plan
}

/// Per langem Drücken gewählter Punkt, bis er als Start oder Ziel übernommen wird.
private struct PendingPoint {
    let coordinate: CLLocationCoordinate2D
    var name: String {
        String(format: "Punkt %.4f, %.4f", coordinate.latitude, coordinate.longitude)
    }
}

/// Dunkle, halbtransparente Knöpfe über der Karte.
struct OverlayButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.black.opacity(configuration.isPressed ? 0.75 : 0.55), in: RoundedRectangle(cornerRadius: 12))
            .opacity(isEnabled ? 1 : 0.6)
    }
}

/// Runde (quadratische) Knöpfe über der Karte, z. B. Menü und Kompass.
struct RoundButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(.black.opacity(configuration.isPressed ? 0.75 : 0.55), in: RoundedRectangle(cornerRadius: 12))
    }
}

/// Datei für das Teilen-Menü.
private struct ShareItem: Identifiable {
    let url: URL
    var id: URL { url }
}

/// Teilen-Menü (z. B. „In Dateien sichern“, AirDrop, Mail).
private struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

#Preview {
    let track = TrackRecorder()
    return ContentView()
        .environmentObject(SpeedModel(track: track))
        .environmentObject(track)
        .environmentObject(RoutePlanner())
}

extension View {
    /// Lage der Ansicht auf dem Bildschirm melden (beim Verschwinden: nil).
    func readFrame(_ set: @escaping (CGRect?) -> Void) -> some View {
        background(GeometryReader { g in
            Color.clear
                .onAppear { set(g.frame(in: .global)) }
                .onChange(of: g.frame(in: .global)) { _, f in set(f) }
                .onDisappear { set(nil) }
        })
    }
}
