import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: TrainingStore
    @State private var showClearConfirmation = false

    var body: some View {
        ZStack {
            PageBackground()

            Form {
                Section("每日目标") {
                    Stepper(value: $store.dailyGoalMinutes, in: 5...120, step: 5) {
                        HStack {
                            Label("专注时长", systemImage: "target")
                            Spacer()
                            Text("\(store.dailyGoalMinutes) 分钟")
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("体验") {
                    Toggle(isOn: $store.hapticsEnabled) {
                        Label("触觉反馈", systemImage: "waveform")
                    }

                    Picker(selection: $store.appearance) {
                        Text("跟随系统").tag(0)
                        Text("浅色").tag(1)
                        Text("深色").tag(2)
                    } label: {
                        Label("外观", systemImage: "circle.lefthalf.filled")
                    }
                }

                Section("数据") {
                    LabeledContent("已完成训练", value: "\(store.completedCount) 次")
                    LabeledContent("累计专注", value: "\(store.totalMinutes) 分钟")
                    Button(role: .destructive) {
                        showClearConfirmation = true
                    } label: {
                        Label("清除训练记录", systemImage: "trash")
                    }
                    .disabled(store.sessions.isEmpty)
                }

                Section("关于") {
                    LabeledContent("应用", value: "专注岛")
                    LabeledContent("版本", value: "1.0")
                    Text("专注岛用于日常注意力练习与习惯养成，不提供医疗诊断或治疗建议。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("我的")
        .confirmationDialog("清除全部训练记录？", isPresented: $showClearConfirmation, titleVisibility: .visible) {
            Button("清除", role: .destructive) { store.clearHistory() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("此操作无法撤销，但不会更改你的目标和外观设置。")
        }
    }
}
