import SwiftUI
import UIKit

/// Einstiegspunkt der App.
@main
struct TachoApp: App {
    // Das Modell lebt so lange wie die App.
    @StateObject private var speedModel = SpeedModel()

    // Lebenszyklus der Szene, um den Ruhemodus passend zu steuern.
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(speedModel)
        }
        .onChange(of: scenePhase, initial: true) { _, newPhase in
            // Display bleibt an, solange die App im Vordergrund aktiv ist.
            // Beim Verlassen wird der Idle-Timer wieder freigegeben.
            UIApplication.shared.isIdleTimerDisabled = (newPhase == .active)
        }
    }
}
