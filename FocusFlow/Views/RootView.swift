import Combine
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: TrainingStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection = 0
    private let dateTicker = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView(selection: $selection) {
            NavigationStack {
                HomeView()
            }
            .tabItem { Label("训练", systemImage: "sparkles") }
            .tag(0)

            NavigationStack {
                TrainingProgressView()
            }
            .tabItem { Label("记录", systemImage: "chart.bar.fill") }
            .tag(1)

            NavigationStack {
                SettingsView()
            }
            .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
            .tag(2)
        }
        .onReceive(dateTicker) { _ in store.refreshDate() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { store.refreshDate() }
        }
    }
}
