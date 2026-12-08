import SwiftUI
import MapKit
import Charts

// MARK: - Adresssuche

/// Ortssuche mit Vorschlägen beim Tippen (Apple-Kartendienst, ohne eigenen Schlüssel).
@MainActor
final class PlaceSearch: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var query = "" { didSet { completer.queryFragment = query } }
    @Published private(set) var results: [MKLocalSearchCompletion] = []

    private let completer = MKLocalSearchCompleter()

    init(near center: CLLocationCoordinate2D?) {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
        if let center {
            completer.region = MKCoordinateRegion(center: center, latitudinalMeters: 100_000, longitudinalMeters: 100_000)
        }
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        MainActor.assumeIsolated { results = completer.results }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {}

    /// Ermittelt die Koordinate zu einem Vorschlag.
    func resolve(_ completion: MKLocalSearchCompletion) async -> Waypoint? {
        guard let item = try? await MKLocalSearch(request: .init(completion: completion)).start().mapItems.first else {
            return nil
        }
        let coordinate: CLLocationCoordinate2D
        if #available(iOS 26, *) {
            coordinate = item.location.coordinate
        } else {
            coordinate = item.placemark.coordinate
        }
        return Waypoint(name: completion.title, coordinate: coordinate)
    }
}

enum WaypointRole: Identifiable, Hashable {
    case start, destination
    /// Zwischenhalt; mit Index: in diesen Abschnitt einfügen (0 = nach dem Start).
    case via(Int?)
    var id: String {
        switch self {
        case .start: "start"
        case .destination: "destination"
        case .via(let k): "via\(k ?? -1)"
        }
    }
    var title: String {
        switch self {
        case .start: "Start"
        case .destination: "Ziel"
        case .via: "Zwischenhalt"
        }
    }
}

/// Suchfenster für Start oder Ziel.
struct PlaceSearchSheet: View {
    let role: WaypointRole
    let near: CLLocationCoordinate2D?
    let onPick: (Waypoint?) -> Void   // nil = eigene Position (nur beim Start)

    @StateObject private var search: PlaceSearch
    @Environment(\.dismiss) private var dismiss
    @State private var resolving = false

    init(role: WaypointRole, near: CLLocationCoordinate2D?, onPick: @escaping (Waypoint?) -> Void) {
        self.role = role
        self.near = near
        self.onPick = onPick
        _search = StateObject(wrappedValue: PlaceSearch(near: near))
    }

    var body: some View {
        NavigationStack {
            List {
                if role == .start {
                    Button {
                        onPick(nil)
                        dismiss()
                    } label: {
                        Label("Meine Position", systemImage: "location.fill")
                    }
                }
                ForEach(search.results, id: \.self) { result in
                    Button {
                        Task {
                            resolving = true
                            if let wp = await search.resolve(result) {
                                onPick(wp)
                                dismiss()
                            }
                            resolving = false
                        }
                    } label: {
                        VStack(alignment: .leading) {
                            Text(result.title).foregroundStyle(.primary)
                            if !result.subtitle.isEmpty {
                                Text(result.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if search.query.isEmpty {
                    Text("Tipp: Punkte lassen sich auch setzen, indem man lange auf die Karte drückt.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .overlay { if resolving { ProgressView() } }
            .searchable(text: $search.query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "\(role.title) suchen")
            .navigationTitle(role.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
            }
        }
    }
}

// MARK: - Planen: Eingabe oben

struct PlanPanel: View {
    @EnvironmentObject private var planner: RoutePlanner
    let currentLocation: CLLocationCoordinate2D?
    let onImportGPX: () -> Void
    let onExportGPX: () -> Void
    let onEdit: (WaypointRole) -> Void
    @AppStorage(OpenRouteService.keyDefaultsName) private var orsKey = ""
    @State private var editingKey = false
    @State private var keyDraft = ""
    /// Start/Ziel aufgeklappt; mit Ziel standardmäßig eingeklappt (eine Zeile, mehr Platz für die Karte).
    @State private var open = false

    private var folded: Bool { !open && planner.destination != nil }

    var body: some View {
        Group {
            if folded {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { open = true }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "circle.fill").foregroundStyle(.green).font(.caption2)
                        Text(planner.start?.name ?? "Meine Position").lineLimit(1)
                        Image(systemName: "arrow.right").font(.caption).opacity(0.6)
                        Text(planner.destination?.name ?? "").lineLimit(1)
                        Image(systemName: "chevron.down").font(.caption).opacity(0.7)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            } else {
                fullPanel
            }
        }
        .onChange(of: planner.destination) { if planner.destination != nil { open = false } }
        .alert("Schlüssel für lange Strecken", isPresented: $editingKey) {
            TextField("API-Key", text: $keyDraft)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Sichern") { orsKey = keyDraft.trimmingCharacters(in: .whitespacesAndNewlines) }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Kostenloser Schlüssel von openrouteservice.org. Damit folgen die Zwischenpunkte langer Strecken einem Weg über Land. Leer lassen zum Entfernen.")
        }
        .foregroundStyle(.white)
        .tint(.white)
        .padding(folded ? 6 : 12)
        .frame(maxWidth: 420, alignment: .leading)
        .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 16))
    }

    private var fullPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            field(icon: "circle.fill", color: .green, text: planner.start?.name ?? "Meine Position", placeholder: false) {
                onEdit(.start)
            }
            field(icon: "flag.checkered", color: .red, text: planner.destination?.name ?? "Ziel suchen …",
                  placeholder: planner.destination == nil) {
                onEdit(.destination)
            }
            HStack(spacing: 8) {
                Menu {
                    ForEach(RouteProfile.allCases) { p in
                        Button {
                            planner.profile = p
                        } label: {
                            if p == planner.profile {
                                Label(p.name, systemImage: "checkmark")
                            } else {
                                Text(p.name)
                            }
                            if let err = planner.compareErrors[p] {
                                Text("⚠︎ " + Format.shortError(err))
                            } else if let r = planner.comparisons[p] {
                                Text("\(r.trafficLevel.name) · ≈ \(Format.cars(r.carsPerMinute)) · \(Format.km(r.length)) · ↑ \(Int(r.ascent.rounded())) m")
                            }
                        }
                    }
                    Divider()
                    Button {
                        planner.compareAll(currentLocation: currentLocation)
                    } label: {
                        Label(planner.isComparing ? "Vergleiche …" : "Alle Profile vergleichen", systemImage: "chart.bar.xaxis")
                    }
                    .disabled(planner.destination == nil || planner.isComparing)
                    Divider()
                    Picker("Etappen", selection: $planner.stageKm) {
                        Text("Keine Etappen").tag(0)
                        Text("Halbtagesetappen (≈ 75 km)").tag(75)
                        Text("Tagesetappen (≈ 150 km)").tag(150)
                    }
                    Divider()
                    Button {
                        keyDraft = orsKey
                        editingKey = true
                    } label: {
                        Label("Schlüssel für lange Strecken …", systemImage: "key")
                        Text(orsKey.isEmpty ? "openrouteservice: kein Schlüssel" : "openrouteservice: hinterlegt")
                    }
                } label: {
                    HStack(spacing: 6) {
                        Label(planner.profile.name, systemImage: "bicycle")
                        if let r = planner.route {
                            Circle().fill(r.trafficLevel.color).frame(width: 9, height: 9)
                        }
                    }
                }
                Button {
                    planner.swap(currentLocation: currentLocation)
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                }
                .disabled(planner.destination == nil)
                Menu {
                    Button(action: onImportGPX) {
                        Label("GPX laden …", systemImage: "square.and.arrow.down")
                        Text("Track → Route; nur Punkte → Grobplanung")
                    }
                    Button(action: onExportGPX) {
                        Label(planner.rough ? "Punkte als GPX teilen" : "Route als GPX teilen", systemImage: "square.and.arrow.up")
                    }
                    .disabled(planner.route == nil && !(planner.rough && planner.destination != nil))
                } label: {
                    Text("GPX")
                }
                Spacer(minLength: 4)
                if planner.destination != nil || planner.start != nil {
                    Button("Löschen", role: .destructive) { planner.clear() }
                }
                if planner.destination != nil {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { open = false }
                    } label: {
                        Image(systemName: "chevron.up")
                    }
                    .accessibilityLabel("Einklappen")
                }
            }
            .font(.subheadline.weight(.semibold))
        }
    }

    private func field(icon: String, color: Color, text: String, placeholder: Bool,
                       action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).foregroundStyle(color).frame(width: 20)
                Text(text)
                    .lineLimit(1)
                    .foregroundStyle(placeholder ? .white.opacity(0.6) : .white)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Planen: Übersicht unten

struct RouteSummaryPanel: View {
    @EnvironmentObject private var planner: RoutePlanner
    let onRetry: () -> Void
    /// Punkte auf der Karte zeigen (z. B. die ausgewählte Teilstrecke).
    var onFocus: (([CLLocationCoordinate2D]) -> Void)? = nil
    /// Etappe antippen: auf der Karte zeigen.
    var onStage: ((Route.Stage) -> Void)? = nil
    /// Details (Höhenprofil, Legenden, Vergleich) ausgeklappt.
    @AppStorage("summaryOpen") private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if planner.isCalculating {
                HStack(spacing: 8) {
                    ProgressView().tint(.white)
                    Text(Self.progressText(planner.progress))
                }
            } else if let error = planner.errorText {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Color(red: 1, green: 0.85, blue: 0.69))
                if planner.destination != nil {
                    Button("Erneut versuchen", action: onRetry)
                        .buttonStyle(OverlayButtonStyle())
                }
            }
            if let route = planner.route, !planner.isCalculating {
                HStack(spacing: 16) {
                    stat(Format.km(route.length), "Strecke")
                    stat("↑ \(Int(route.ascent.rounded())) m", "bergauf")
                    stat(Format.duration(route.duration), "Fahrzeit")
                    Spacer(minLength: 0)
                    Button(open ? "Weniger" : "Details") {
                        withAnimation(.easeInOut(duration: 0.2)) { open.toggle() }
                    }
                    .font(.subheadline.weight(.semibold))
                }
                if let name = route.importedName {
                    Label("Aus GPX: \(name) · Belag und Verkehr unbekannt, Fahrzeit grob (18 km/h)", systemImage: "doc")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.85))
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "car.fill")
                        Text("\(route.trafficLevel.name.capitalizedFirst) · ≈ \(Format.cars(route.carsPerMinute))")
                        Spacer(minLength: 0)
                        Text("grobe Schätzung").font(.caption2).foregroundStyle(.white.opacity(0.6))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(route.trafficLevel.color)
                }
                if let probe = planner.probe {
                    ProbeInfo(route: route, distance: probe)
                }
                if let sel = planner.selection {
                    SelectionInfo(route: route, range: sel,
                                  onFocus: { onFocus?(route.coordinates(in: sel)) },
                                  onClear: { planner.selection = nil })
                }
                if open {
                    ElevationProfile(route: route, position: nil, probe: planner.probe, onProbe: { planner.probe = $0 },
                                     selection: planner.selection, onSelect: { planner.selection = $0 })
                        .frame(height: 90)
                    SteepLegend(route: route)
                }
                if !route.segments.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        SurfaceBar(route: route, showLegend: open, probe: planner.probe, selection: planner.selection)
                        TrafficBar(route: route, showLegend: open, probe: planner.probe, selection: planner.selection)
                    }
                    .overlay {
                        // Mit dem Finger über die Balken: Stelle auf der Karte zeigen; seitwärts ziehen wählt aus.
                        GeometryReader { geo in
                            Rectangle().fill(.clear).contentShape(Rectangle())
                                .gesture(ProfileDrag.gesture(length: route.length,
                                                             toDistance: { x in min(max(0, x / max(geo.size.width, 1)), 1) * route.length },
                                                             onProbe: { planner.probe = $0 }, onSelect: { planner.selection = $0 }))
                        }
                    }
                }
                if planner.comparisons.count + planner.compareErrors.count > 1 || planner.isComparing {
                    if open {
                        ProfileComparison()
                    } else {
                        Text(planner.isComparing ? "Vergleich läuft …"
                             : "Vergleich: \(planner.comparisons.count) von \(planner.comparisons.count + planner.compareErrors.count) Profilen berechnet – unter „Details“")
                            .font(.caption).foregroundStyle(.white.opacity(0.75))
                    }
                }
                let stages = route.stages(km: planner.stageKm)
                if !stages.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(stages.count) \(planner.stageKm < 100 ? "Halbtages" : "Tages")etappen")
                            .font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.7))
                        ForEach(stages) { st in
                            Button { onStage?(st) } label: {
                                HStack(spacing: 10) {
                                    Text("\(st.number)")
                                        .font(.caption.bold())
                                        .frame(width: 20, height: 20)
                                        .background(.white, in: Circle())
                                        .foregroundStyle(.black)
                                    Text(Format.km(st.length))
                                    Spacer(minLength: 4)
                                    Text("↑ \(Int(st.ascent.rounded())) m")
                                    Text(Format.duration(st.duration)).frame(minWidth: 70, alignment: .trailing)
                                }
                                .font(.subheadline.monospacedDigit())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if let legs = route.legs, legs > (route.sections ?? 1) {
                    Text("In \(legs) Teilstücken berechnet (Strecke zu lang für eine Anfrage).")
                        .font(.caption2).foregroundStyle(.white.opacity(0.6))
                }
                if let w = planner.guideWarning {
                    Text("Leitweg: \(w)").font(.caption2).foregroundStyle(Color(red: 1, green: 0.85, blue: 0.69))
                }
                if !planner.vias.isEmpty || route.length > RoutePlanner.roughKm * 1000 {
                    Button {
                        planner.enterRough()
                    } label: {
                        Label(planner.vias.isEmpty ? "Grobplanung bearbeiten"
                              : "Grobplanung bearbeiten (\(planner.vias.count) Zwischenhalt\(planner.vias.count > 1 ? "e" : ""))",
                              systemImage: "pencil")
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(maxWidth: 520)
        .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 16))
    }

    static func progressText(_ p: CalcProgress?) -> String {
        guard let p else { return "Route wird berechnet …" }
        if p.patch { return "Nur der Teil am Zwischenhalt wird neu berechnet …" }
        let section = p.m > 1 ? "Abschnitt \(p.k) von \(p.m)" : ""
        if p.n > 0 { return "\(section.isEmpty ? "Lange Strecke: " : section + ", ")Teilstück \(p.i) von \(p.n) wird berechnet …" }
        if p.n == 0 { return "\(section.isEmpty ? "Lange Strecke" : section): Weg über Land wird gesucht …" }
        return "\(section) wird berechnet …"
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.title3.weight(.bold)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.white.opacity(0.7))
        }
    }
}

// MARK: - Fahren: Anzeige unten

struct RideInfoPanel: View {
    @EnvironmentObject private var speedModel: SpeedModel
    @EnvironmentObject private var track: TrackRecorder
    @EnvironmentObject private var planner: RoutePlanner

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 14) {
                if let alt = altitude {
                    Label("\(Int(alt.rounded())) m", systemImage: "mountain.2.fill")
                }
                Label("\(Int(track.ascent.rounded())) m", systemImage: "arrow.up.right")
            }
            .font(.headline.monospacedDigit())

            if let route = planner.route, let loc = speedModel.location,
               let pos = route.locate(loc.coordinate) {
                if pos.offRoute > 60 {
                    Label("Abseits der Route (\(pos.offRoute < 1000 ? "\(Int(pos.offRoute)) m" : Format.km(pos.offRoute)))", systemImage: "arrow.triangle.turn.up.right.diamond")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color(red: 1, green: 0.85, blue: 0.69))
                } else {
                    let surface = route.surface(at: pos.distance)
                    HStack(spacing: 12) {
                        Text("noch \(Format.km(route.length - pos.distance))")
                        Text("↑ \(Int((route.ascent - route.points[pos.index].ascent).rounded())) m")
                        HStack(spacing: 4) {
                            Circle().fill(surface.color).frame(width: 10, height: 10)
                            Text(surface.name)
                        }
                        if let cars = route.traffic(at: pos.distance) {
                            let level = TrafficLevel(carsPerMinute: cars)
                            HStack(spacing: 4) {
                                Image(systemName: "car.fill").foregroundStyle(level.color)
                                Text(level.name)
                            }
                        }
                    }
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                }
                ElevationProfile(route: route, position: pos.offRoute > 60 ? nil : pos.distance)
                    .frame(width: 260, height: 54)
                SurfaceBar(route: route, showLegend: false)
                    .frame(width: 260)
            }
        }
        .foregroundStyle(.white)
        .padding(10)
        .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
    }

    private var altitude: Double? {
        guard let loc = speedModel.location, (0...30).contains(loc.verticalAccuracy) else { return nil }
        return loc.altitude
    }
}

// MARK: - Höhenprofil und Belag

struct ElevationProfile: View {
    let route: Route
    /// Eigene Position als Strecke ab Start (Meter), wird als Linie markiert.
    let position: Double?
    /// Angetippte Stelle (Meter ab Start); mit `onProbe` lässt sie sich per Finger setzen.
    var probe: Double? = nil
    var onProbe: ((Double) -> Void)? = nil
    /// Ausgewählte Teilstrecke; mit `onSelect` per seitlichem Ziehen wählbar.
    var selection: ClosedRange<Double>? = nil
    var onSelect: ((ClosedRange<Double>?) -> Void)? = nil

    private struct Sample: Identifiable {
        let id: Int
        let km: Double
        let ele: Double
    }

    private var samples: [Sample] {
        let pts = route.points.filter { $0.ele != nil }
        guard !pts.isEmpty else { return [] }
        let step = max(1, pts.count / 300)
        return stride(from: 0, to: pts.count, by: step).map { i in
            Sample(id: i, km: pts[i].dist / 1000, ele: pts[i].ele!)
        }
    }

    private var steep: [(from: Double, to: Double, level: SteepLevel)] { route.steepRanges() }

    /// Punkte (km, Höhe) eines steilen Stücks, mit genauen Rändern.
    private func steepSamples(_ from: Double, _ to: Double) -> [(Double, Double)] {
        var out: [(Double, Double)] = []
        if let e = route.point(atDistance: from)?.ele { out.append((from / 1000, e)) }
        for p in route.points where p.dist > from && p.dist < to { if let e = p.ele { out.append((p.dist / 1000, e)) } }
        if let e = route.point(atDistance: to)?.ele { out.append((to / 1000, e)) }
        return out
    }

    var body: some View {
        let data = samples
        let lo = (data.map(\.ele).min() ?? 0)
        let hi = max((data.map(\.ele).max() ?? 1), lo + 20)
        let floor = lo - (hi - lo) * 0.1
        Chart {
            ForEach(data) { s in
                AreaMark(x: .value("km", s.km), yStart: .value("Boden", floor), yEnd: .value("Höhe", s.ele))
                    .foregroundStyle(.linearGradient(colors: [Color(red: 1, green: 0.54, blue: 0.12).opacity(0.7),
                                                              Color(red: 1, green: 0.54, blue: 0.12).opacity(0.15)],
                                                     startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("km", s.km), y: .value("Höhe", s.ele))
                    .foregroundStyle(Color(red: 1, green: 0.54, blue: 0.12))
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
            }
            // Steile Stücke farbig unter der Linie.
            ForEach(Array(steep.enumerated()), id: \.offset) { idx, q in
                ForEach(steepSamples(q.from, q.to), id: \.0) { km, ele in
                    AreaMark(x: .value("km", km), yStart: .value("Boden", floor), yEnd: .value("Höhe", ele),
                             series: .value("Stück", "steil\(idx)"))
                        .foregroundStyle(q.level.color.opacity(0.85))
                }
            }
            if let position {
                RuleMark(x: .value("Position", position / 1000))
                    .foregroundStyle(.white)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }
            if let selection {
                RectangleMark(xStart: .value("von", selection.lowerBound / 1000), xEnd: .value("bis", selection.upperBound / 1000),
                              yStart: .value("Boden", floor), yEnd: .value("oben", hi))
                    .foregroundStyle(.white.opacity(0.28))
                RuleMark(x: .value("von", selection.lowerBound / 1000)).foregroundStyle(.white).lineStyle(StrokeStyle(lineWidth: 1.5))
                RuleMark(x: .value("bis", selection.upperBound / 1000)).foregroundStyle(.white).lineStyle(StrokeStyle(lineWidth: 1.5))
            }
            if let probe {
                RuleMark(x: .value("Stelle", probe / 1000))
                    .foregroundStyle(.white)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }
        }
        .chartOverlay { proxy in
            if let onProbe {
                GeometryReader { geo in
                    Rectangle().fill(.clear).contentShape(Rectangle())
                        .gesture(ProfileDrag.gesture(length: route.length, toDistance: { x in
                            guard let plot = proxy.plotFrame else { return 0 }
                            let px = x - geo[plot].origin.x
                            let km: Double = proxy.value(atX: min(max(0, px), geo[plot].width)) ?? 0
                            return min(max(0, km * 1000), route.length)
                        }, onProbe: onProbe, onSelect: { onSelect?($0) }))
                }
            }
        }
        .chartXScale(domain: 0...max(route.length / 1000, 0.1))
        .chartYScale(domain: floor...hi)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { v in
                AxisValueLabel { if let km = v.as(Double.self) { Text("\(km, specifier: km == km.rounded() ? "%.0f" : "%.1f") km") } }
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 2)) { v in
                AxisGridLine().foregroundStyle(.white.opacity(0.15))
                AxisValueLabel { if let m = v.as(Double.self) { Text("\(Int(m)) m") } }
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
    }
}

/// Farbstreifen der Wegbeschaffenheit entlang der Route, optional mit Anteilen.
struct SurfaceBar: View {
    let route: Route
    let showLegend: Bool
    /// Markierte Stelle (Meter ab Start).
    var probe: Double? = nil
    var selection: ClosedRange<Double>? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Canvas { ctx, size in
                let total = max(route.length, 1)
                for s in route.segments {
                    let x0 = s.from / total * size.width
                    let x1 = s.to / total * size.width
                    ctx.fill(Path(CGRect(x: x0, y: 0, width: max(x1 - x0, 0.5), height: size.height)),
                             with: .color(s.surface.color))
                }
                drawSelection(selection, total: total, in: &ctx, size: size)
                // Markierte Stelle als weiße Linie.
                if let probe {
                    let x = probe / total * size.width
                    ctx.fill(Path(CGRect(x: x - 2, y: 0, width: 4, height: size.height)), with: .color(.black.opacity(0.45)))
                    ctx.fill(Path(CGRect(x: x - 1, y: 0, width: 2, height: size.height)), with: .color(.white))
                }
            }
            .frame(height: 8)
            .clipShape(Capsule())

            if showLegend {
                let total = max(route.length, 1)
                HStack(spacing: 10) {
                    ForEach(route.surfaceShares, id: \.surface) { share in
                        HStack(spacing: 4) {
                            Circle().fill(share.surface.color).frame(width: 8, height: 8)
                            Text("\(share.surface.name) \(Int((share.meters / total * 100).rounded())) %")
                        }
                    }
                }
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
        }
    }
}

/// Farbstreifen der Verkehrsprognose entlang der Route, optional mit Anteilen.
struct TrafficBar: View {
    let route: Route
    let showLegend: Bool
    /// Markierte Stelle (Meter ab Start).
    var probe: Double? = nil
    var selection: ClosedRange<Double>? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Canvas { ctx, size in
                let total = max(route.length, 1)
                for s in route.segments {
                    let x0 = s.from / total * size.width
                    let x1 = s.to / total * size.width
                    ctx.fill(Path(CGRect(x: x0, y: 0, width: max(x1 - x0, 0.5), height: size.height)),
                             with: .color(TrafficLevel(carsPerMinute: s.traffic ?? 0).color))
                }
                drawSelection(selection, total: total, in: &ctx, size: size)
                // Markierte Stelle als weiße Linie.
                if let probe {
                    let x = probe / total * size.width
                    ctx.fill(Path(CGRect(x: x - 2, y: 0, width: 4, height: size.height)), with: .color(.black.opacity(0.45)))
                    ctx.fill(Path(CGRect(x: x - 1, y: 0, width: 2, height: size.height)), with: .color(.white))
                }
            }
            .frame(height: 8)
            .clipShape(Capsule())

            if showLegend {
                let total = max(route.length, 1)
                HStack(spacing: 10) {
                    ForEach(route.trafficShares, id: \.level) { share in
                        HStack(spacing: 4) {
                            Circle().fill(share.level.color).frame(width: 8, height: 8)
                            Text("\(share.level.name) \(Int((share.meters / total * 100).rounded())) %")
                        }
                    }
                }
                .font(.caption)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
        }
    }
}

/// Übersicht der bereits berechneten Profile; Antippen wählt das Profil.
struct ProfileComparison: View {
    @EnvironmentObject private var planner: RoutePlanner

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Vergleich").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.7))
                if planner.isComparing { ProgressView().controlSize(.mini).tint(.white) }
            }
            ForEach(RouteProfile.allCases) { p in
                if let err = planner.compareErrors[p] {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle").foregroundStyle(.orange)
                        Text(p.name).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(Format.shortError(err)).foregroundStyle(Color(red: 1, green: 0.85, blue: 0.69))
                    }
                    .font(.caption)
                } else if let r = planner.comparisons[p] {
                    Button {
                        planner.profile = p
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: p == planner.profile ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(p == planner.profile ? Color(red: 1, green: 0.54, blue: 0.12) : .white.opacity(0.5))
                            Capsule().fill(p.color).frame(width: 16, height: 4)
                            Text(p.name).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(Format.km(r.length))
                            Text("↑ \(Int(r.ascent.rounded()))")
                            HStack(spacing: 3) {
                                Circle().fill(r.trafficLevel.color).frame(width: 8, height: 8)
                                Text(Format.cars(r.carsPerMinute))
                            }
                            .frame(minWidth: 86, alignment: .trailing)
                        }
                        .font(.caption.monospacedDigit())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

enum Format {
    /// Kurzform einer Fehlermeldung für Listen.
    static func shortError(_ message: String) -> String {
        if message.contains("zu lang") { return "zu lang für den Server" }
        if message.contains("ausgelastet") { return "Server ausgelastet" }
        if message.contains("Keine Route") { return "keine Route" }
        return "Fehler"
    }

    static func cars(_ perMinute: Double) -> String {
        perMinute.formatted(.number.precision(.fractionLength(perMinute < 10 ? 1 : 0))) + " Kfz/min"
    }

    static func km(_ meters: Double) -> String {
        let km = meters / 1000
        return (km < 10 ? km.formatted(.number.precision(.fractionLength(1)))
                        : km.formatted(.number.precision(.fractionLength(0)))) + " km"
    }

    static func duration(_ seconds: Double) -> String {
        let minutes = Int((seconds / 60).rounded())
        return minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(String(format: "%02d", minutes % 60)) min"
    }
}

// MARK: - Grobplanung

/// Grobplanung langer Strecken: Abschnitte mit Luftlinie, lange Abschnitte mit Nachfrage
/// nach einem Zwischenhalt, Zwischenhalte jederzeit löschbar.
struct RoughPanel: View {
    @EnvironmentObject private var planner: RoutePlanner
    let currentLocation: CLLocationCoordinate2D?
    /// Ort für einen Zwischenhalt im Abschnitt `k` suchen.
    let onSearchVia: (Int) -> Void
    let onCalculate: () -> Void

    private let orange = Color(red: 1, green: 0.54, blue: 0.12)
    private let blue = Color(red: 0.17, green: 0.44, blue: 0.84)

    var body: some View {
        let pts = planner.points(currentLocation: currentLocation)
        VStack(alignment: .leading, spacing: 8) {
            if pts.count < 2 {
                Text("Eigene Position noch unbekannt. Start bitte selbst wählen.")
            } else {
                let legs = (1..<pts.count).map { RoutePlanner.distance(pts[$0 - 1].coordinate, pts[$0].coordinate) }
                let total = legs.reduce(0, +), road = total * RoutePlanner.detour
                Label("Grobplanung", systemImage: "map").font(.headline)
                HStack(spacing: 16) {
                    stat(Format.km(total), "Luftlinie")
                    stat("≈ " + Format.km(road), "Weg (geschätzt)")
                    if planner.stageKm > 0 {
                        stat("≈ \(max(1, Int((road / 1000 / Double(planner.stageKm)).rounded())))",
                             planner.stageKm < 100 ? "Halbtage" : "Tage")
                    }
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        point(pts[0].name, mark: "S", color: .green)
                        ForEach(1..<pts.count, id: \.self) { k in
                            leg(legs[k - 1], section: k - 1)
                            if k < pts.count - 1 {
                                HStack {
                                    point(pts[k].name, mark: "\(k)", color: blue)
                                    Spacer(minLength: 4)
                                    Button {
                                        planner.removeVia(at: k - 1, currentLocation: currentLocation)
                                    } label: {
                                        Image(systemName: "xmark").foregroundStyle(Color(red: 1, green: 0.56, blue: 0.53))
                                    }
                                    .accessibilityLabel("Zwischenhalt löschen")
                                }
                            }
                        }
                        point(pts[pts.count - 1].name, mark: "Z", color: .red)
                    }
                }
                .frame(maxHeight: 260)
                .fixedSize(horizontal: false, vertical: true)
                Text("Auf die Karte tippen setzt einen Zwischenhalt (er wird passend eingereiht). "
                     + "Zwischenhalte lassen sich verschieben, antippen und löschen.")
                    .font(.caption).foregroundStyle(.white.opacity(0.75))
                Button(action: onCalculate) {
                    Label(planner.vias.isEmpty ? "Route berechnen"
                          : "Route berechnen über \(planner.vias.count) Zwischenhalt\(planner.vias.count > 1 ? "e" : "")",
                          systemImage: "bicycle")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(orange, in: RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(Color(red: 0.04, green: 0.08, blue: 0.13))
                }
                .buttonStyle(.plain)
            }
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(maxWidth: 520)
        .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 16))
    }

    private func point(_ name: String, mark: String, color: Color) -> some View {
        HStack(spacing: 10) {
            Text(mark)
                .font(.caption.bold())
                .frame(width: 22, height: 22)
                .background(color, in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 2))
            Text(name).lineLimit(1)
        }
        .font(.subheadline)
    }

    private func leg(_ meters: Double, section: Int) -> some View {
        let long = meters > RoutePlanner.roughKm * 1000
        return HStack(spacing: 10) {
            Rectangle().fill(long ? orange : .white.opacity(0.35)).frame(width: 2, height: 22).padding(.leading, 10)
            Text(Format.km(meters)).monospacedDigit()
            if long {
                Text("Zwischenhalt?")
                Spacer(minLength: 4)
                Button {
                    onSearchVia(section)
                } label: {
                    Label("Ort suchen", systemImage: "magnifyingglass").font(.caption.weight(.semibold))
                }
                .buttonStyle(OverlayButtonStyle())
            }
        }
        .font(.caption.weight(long ? .semibold : .regular))
        .foregroundStyle(long ? orange : .white.opacity(0.8))
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.title3.weight(.bold)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.white.opacity(0.7))
        }
    }
}

/// Werte an der markierten Stelle: Strecke, Höhe, Steigung, Untergrund, Verkehr.
struct ProbeInfo: View {
    let route: Route
    let distance: Double

    var body: some View {
        let seg = route.segment(atDistance: distance)
        let ele = route.point(atDistance: distance)?.ele
        let grade = route.grade(atDistance: distance)
        FlowRow {
            item(Text(Format.km(distance)), icon: "mappin")
            if let ele { item(Text("\(Int(ele.rounded())) m"), icon: "mountain.2") }
            if let grade {
                item(Text(abs(grade).formatted(.number.precision(.fractionLength(1))) + " %"),
                     icon: grade > 0.5 ? "arrow.up.right" : grade < -0.5 ? "arrow.down.right" : "arrow.right")
            }
            if let seg {
                HStack(spacing: 4) {
                    Circle().fill(seg.surface.color).frame(width: 9, height: 9)
                    Text(seg.surface.name)
                }
                if let cars = seg.traffic {
                    HStack(spacing: 4) {
                        Circle().fill(TrafficLevel(carsPerMinute: cars).color).frame(width: 9, height: 9)
                        Image(systemName: "car.fill")
                        Text(Format.cars(cars))
                    }
                }
            }
        }
        .font(.subheadline.weight(.semibold).monospacedDigit())
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
    }

    private func item(_ text: Text, icon: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.caption)
            text
        }
    }
}

/// Ausgewählte Teilstrecke im Balken: hell überdeckt, außen abgedunkelt.
private func drawSelection(_ sel: ClosedRange<Double>?, total: Double, in ctx: inout GraphicsContext, size: CGSize) {
    guard let sel else { return }
    let x0 = sel.lowerBound / total * size.width, x1 = sel.upperBound / total * size.width
    ctx.fill(Path(CGRect(x: 0, y: 0, width: x0, height: size.height)), with: .color(.black.opacity(0.45)))
    ctx.fill(Path(CGRect(x: x1, y: 0, width: size.width - x1, height: size.height)), with: .color(.black.opacity(0.45)))
}

/// Finger auf Höhenprofil oder Balken: Tippen markiert eine Stelle (und hebt die Auswahl auf),
/// seitwärts Ziehen wählt die Teilstrecke zwischen Anfang und Finger aus.
enum ProfileDrag {
    static func gesture(length: Double, toDistance: @escaping (CGFloat) -> Double,
                        onProbe: @escaping (Double) -> Void,
                        onSelect: @escaping (ClosedRange<Double>?) -> Void) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { g in
                let d = toDistance(g.location.x)
                onProbe(d)
                if abs(g.translation.width) > 8 {
                    let d0 = toDistance(g.startLocation.x)
                    onSelect(min(d0, d)...max(d0, d))
                }
            }
            .onEnded { g in
                if abs(g.translation.width) <= 8 { onSelect(nil) }
            }
    }
}

/// Werte der ausgewählten Teilstrecke, mit „auf der Karte zeigen“ und „aufheben“.
struct SelectionInfo: View {
    let route: Route
    let range: ClosedRange<Double>
    let onFocus: () -> Void
    let onClear: () -> Void

    var body: some View {
        let s = route.section(range)
        HStack(alignment: .top, spacing: 8) {
            FlowRow {
                item("scissors", "\(Format.km(range.lowerBound)) – \(Format.km(range.upperBound))")
                item("arrow.left.and.right", Format.km(s.length))
                item("arrow.up.right", "\(Int(s.up.rounded())) m")
                if let down = s.down { item("arrow.down.right", "\(Int(down.rounded())) m") }
                if let g = s.grade {
                    item("angle", (abs(g) < 0.05 ? 0 : g).formatted(.number.precision(.fractionLength(1))) + " %")
                }
                item("clock", Format.duration(s.duration))
            }
            Spacer(minLength: 0)
            Button(action: onFocus) { Image(systemName: "magnifyingglass") }
            Button(action: onClear) { Image(systemName: "xmark") }
        }
        .font(.subheadline.weight(.semibold).monospacedDigit())
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 1, green: 0.54, blue: 0.12).opacity(0.25), in: RoundedRectangle(cornerRadius: 8))
    }

    private func item(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.caption)
            Text(text)
        }
    }
}

/// Einfache Zeile, die bei Platzmangel umbricht.
struct FlowRow: Layout {
    var spacing: CGFloat = 12
    var lineSpacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let w = rows.map { $0.width }.max() ?? 0
        let h = rows.reduce(0) { $0 + $1.height } + lineSpacing * CGFloat(max(0, rows.count - 1))
        return CGSize(width: proposal.width ?? w, height: h)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for i in row.items {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: .unspecified)
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [(items: [Int], width: CGFloat, height: CGFloat)] {
        var rows: [(items: [Int], width: CGFloat, height: CGFloat)] = []
        var cur: [Int] = [], w: CGFloat = 0, h: CGFloat = 0
        for (i, v) in subviews.enumerated() {
            let size = v.sizeThatFits(.unspecified)
            if !cur.isEmpty, w + spacing + size.width > width {
                rows.append((cur, w, h))
                cur = []; w = 0; h = 0
            }
            w += (cur.isEmpty ? 0 : spacing) + size.width
            h = max(h, size.height)
            cur.append(i)
        }
        if !cur.isEmpty { rows.append((cur, w, h)) }
        return rows
    }
}

extension SteepLevel {
    var color: Color {
        switch self {
        case .moderate: Color(red: 0.96, green: 0.77, blue: 0.09)
        case .steep: Color(red: 0.91, green: 0.28, blue: 0.18)
        case .verySteep: Color(red: 0.64, green: 0.14, blue: 0.62)
        }
    }
}

/// Legende der Steigungsfarben (nur die vorkommenden Stufen).
struct SteepLegend: View {
    let route: Route

    var body: some View {
        let used = Set(route.steepRanges().map(\.level))
        if !used.isEmpty {
            FlowRow(spacing: 10) {
                Text("Steigung:")
                ForEach(SteepLevel.allCases.filter { used.contains($0) }, id: \.self) { l in
                    HStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: 2).fill(l.color).frame(width: 10, height: 10)
                        Text(l.name)
                    }
                }
            }
            .font(.caption)
            .foregroundStyle(.white.opacity(0.85))
        }
    }
}
