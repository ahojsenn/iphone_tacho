import SwiftUI
import UIKit

/// Einstiegspunkt der App.
@main
struct TachoApp: App {
    // Track und Standort leben so lange wie die App.
    @StateObject private var track: TrackRecorder
    @StateObject private var speedModel: SpeedModel
    @StateObject private var planner = RoutePlanner()

    // Lebenszyklus der Szene, um Ruhemodus und Hintergrundbetrieb zu steuern.
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let track = TrackRecorder()
        _track = StateObject(wrappedValue: track)
        _speedModel = StateObject(wrappedValue: SpeedModel(track: track))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(speedModel)
                .environmentObject(track)
                .environmentObject(planner)
        }
        .onChange(of: scenePhase, initial: true) { _, newPhase in
            // Display bleibt an, solange die App im Vordergrund aktiv ist.
            // Beim Verlassen wird der Idle-Timer wieder freigegeben.
            UIApplication.shared.isIdleTimerDisabled = (newPhase == .active)
            switch newPhase {
            case .background: speedModel.enterBackground()
            case .active: speedModel.enterForeground()
            default: break
            }
        }
    }
}
