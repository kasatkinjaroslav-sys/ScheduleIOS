import SwiftUI
import WidgetKit

@main
struct ScheduleApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
        .onChange(of: scenePhase) { _, phase in
            // Аналог onResume() в MainActivity: обновляем виджет при возврате в приложение.
            if phase == .active {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }
}
