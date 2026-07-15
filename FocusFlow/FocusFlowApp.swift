import SwiftUI

@main
struct FocusFlowApp: App {
    @StateObject private var store = TrainingStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(AppTheme.indigo)
                .preferredColorScheme(store.preferredColorScheme)
        }
    }
}
