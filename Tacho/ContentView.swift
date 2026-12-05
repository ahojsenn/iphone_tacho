import SwiftUI
import CoreLocation

/// Hauptansicht: Karte im Hintergrund, große Geschwindigkeitsanzeige darüber.
struct ContentView: View {
    @EnvironmentObject private var speedModel: SpeedModel

    var body: some View {
        ZStack {
            // Hintergrund: OpenStreetMap-Karte, randlos.
            OSMMapView()
                .ignoresSafeArea()

            // Vordergrund: Geschwindigkeit, Größe abhängig von der Bildschirmhöhe.
            GeometryReader { geometry in
                speedDisplay(height: geometry.size.height)
                    .frame(width: geometry.size.width, height: geometry.size.height)
            }

            // Dauerhaft sichtbare Quellenangabe unten im Bild.
            VStack {
                Spacer()
                Text("© OpenStreetMap contributors")
                    .font(.caption2)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.black.opacity(0.5), in: Capsule())
                    .padding(.bottom, 4)
            }
        }
        .onAppear {
            speedModel.start()
        }
    }

    /// Zahl plus Einheit auf halbtransparentem, abgerundetem Hintergrund.
    @ViewBuilder
    private func speedDisplay(height: CGFloat) -> some View {
        VStack(spacing: 0) {
            Text(String(format: "%.0f", speedModel.speedKmh))
                // Schriftgröße folgt der verfügbaren Höhe.
                .font(.system(size: height * 0.6, weight: .bold, design: .rounded))
                .monospacedDigit()
                // Passt die Zahl bei Bedarf in die Breite ein.
                .minimumScaleFactor(0.2)
                .lineLimit(1)

            Text("km/h")
                .font(.system(size: height * 0.08, weight: .semibold, design: .rounded))
                .lineLimit(1)

            // Hinweis, falls der Standortzugriff verweigert wurde.
            if speedModel.authorizationStatus == .denied || speedModel.authorizationStatus == .restricted {
                Text("Standortzugriff in den Einstellungen erlauben")
                    .font(.footnote)
                    .padding(.top, 4)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 32)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(.black.opacity(0.5))
        )
        .padding(16)
    }
}

#Preview {
    ContentView()
        .environmentObject(SpeedModel())
}
