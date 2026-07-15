import Combine
import SwiftUI

struct SchulteGridView: View {
    private enum GameState: Equatable {
        case idle, running, paused, completed
    }

    @EnvironmentObject private var store: TrainingStore
    @Environment(\.scenePhase) private var scenePhase

    @State private var state: GameState = .idle
    @State private var gridSize = 4
    @State private var numbers: [Int] = []
    @State private var nextNumber = 1
    @State private var attempts = 0
    @State private var errors = 0
    @State private var sessionStartedAt: Date?
    @State private var runStartedAt: TimeInterval?
    @State private var accumulated: TimeInterval = 0
    @State private var elapsed: TimeInterval = 0
    @State private var wrongNumber: Int?
    @State private var recorded = false

    private let ticker = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            PageBackground()

            if state == .completed {
                CompletionView(
                    type: .schulte,
                    title: "方格完成",
                    value: String(format: "%.1f 秒", elapsed),
                    detail: errors == 0 ? "全程零失误，扫描节奏很稳定。" : "完成全部数字，出现 \(errors) 次误触。",
                    restart: startGame
                )
            } else {
                ScrollView {
                    VStack(spacing: 22) {
                        TrainingIntro(
                            type: .schulte,
                            title: state == .idle ? "按顺序找到所有数字" : state == .paused ? "训练已暂停" : "寻找数字 \(nextNumber)",
                            message: state == .paused ? "回到前台后，由你决定何时继续。" : "尽量让视线停留在方格中央，用余光快速扫描。"
                        )

                        if state == .idle {
                            configuration
                        } else {
                            gameHeader
                            grid
                        }

                        if state == .idle {
                            PrimaryActionButton(title: "生成方格", icon: "shuffle", action: startGame)
                        } else if state == .paused {
                            PrimaryActionButton(title: "继续训练", icon: "play.fill", action: resume)
                        } else {
                            Button("重新排列") { startGame() }
                                .font(.subheadline.weight(.semibold))
                                .frame(height: 44)
                        }
                    }
                    .padding(20)
                    .padding(.bottom, 24)
                }
            }
        }
        .navigationTitle("舒尔特方格")
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(ticker) { _ in
            guard state == .running else { return }
            updateElapsed()
        }
        .onChange(of: scenePhase) { phase in
            if phase != .active, state == .running {
                pauseForBackground()
            }
        }
    }

    private var configuration: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("方格难度")
                .font(.subheadline.weight(.semibold))
            Picker("方格难度", selection: $gridSize) {
                Text("3 × 3").tag(3)
                Text("4 × 4").tag(4)
                Text("5 × 5").tag(5)
            }
            .pickerStyle(.segmented)
            HStack(spacing: 8) {
                Image(systemName: "info.circle")
                Text(difficultyMessage)
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
        .padding(18)
        .cardStyle()
    }

    private var gameHeader: some View {
        AdaptiveMetricRow {
            MetricChip(value: String(format: "%.1f", elapsed), label: "用时（秒）", icon: "stopwatch")
            MetricChip(value: "\(nextNumber)/\(gridSize * gridSize)", label: "当前目标", icon: "scope")
            MetricChip(value: "\(errors)", label: "误触", icon: "exclamationmark.circle")
        }
        .padding(12)
        .cardStyle()
    }

    private var grid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: gridSize)
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(numbers, id: \.self) { number in
                Button {
                    tap(number)
                } label: {
                    Text("\(number)")
                        .font(.system(size: gridSize == 5 ? 21 : 26, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(number < nextNumber ? Color.secondary.opacity(0.45) : Color.primary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .aspectRatio(1, contentMode: .fit)
                        .background(cellBackground(for: number), in: RoundedRectangle(cornerRadius: gridSize == 5 ? 12 : 16, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: gridSize == 5 ? 12 : 16, style: .continuous)
                                .stroke(cellBorder(for: number), lineWidth: 1.5)
                        }
                }
                .buttonStyle(.plain)
                .disabled(number < nextNumber || state != .running)
                .accessibilityLabel("数字 \(number)")
                .accessibilityHint(number == nextNumber ? "当前应点击的数字" : "请按顺序点击")
            }
        }
        .padding(12)
        .cardStyle()
    }

    private var difficultyMessage: String {
        switch gridSize {
        case 3: "适合第一次练习，完成 1 到 9。"
        case 5: "高强度视觉搜索，完成 1 到 25。"
        default: "标准难度，完成 1 到 16。"
        }
    }

    private func cellBackground(for number: Int) -> Color {
        if wrongNumber == number { return AppTheme.coral.opacity(0.18) }
        if number < nextNumber { return AppTheme.mint.opacity(0.08) }
        return Color.primary.opacity(0.045)
    }

    private func cellBorder(for number: Int) -> Color {
        if wrongNumber == number { return AppTheme.coral.opacity(0.8) }
        if number < nextNumber { return AppTheme.mint.opacity(0.28) }
        return Color.primary.opacity(0.07)
    }

    private func startGame() {
        numbers = Array(1...(gridSize * gridSize)).shuffled()
        nextNumber = 1
        attempts = 0
        errors = 0
        elapsed = 0
        wrongNumber = nil
        recorded = false
        let now = Date()
        sessionStartedAt = now
        runStartedAt = ProcessInfo.processInfo.systemUptime
        accumulated = 0
        state = .running
        Haptics.selection(enabled: store.hapticsEnabled)
    }

    private func tap(_ number: Int) {
        guard state == .running else { return }
        attempts += 1
        if number == nextNumber {
            if number == gridSize * gridSize {
                finish()
            } else {
                nextNumber += 1
                Haptics.selection(enabled: store.hapticsEnabled)
            }
        } else {
            errors += 1
            wrongNumber = number
            Haptics.error(enabled: store.hapticsEnabled)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                if wrongNumber == number { wrongNumber = nil }
            }
        }
    }

    private func finish() {
        guard !recorded else { return }
        recorded = true
        updateElapsed()
        let correct = gridSize * gridSize
        let accuracy = Double(correct) / Double(max(attempts, 1))
        store.add(TrainingSession(
            type: .schulte,
            startedAt: sessionStartedAt ?? Date(),
            duration: elapsed,
            score: elapsed,
            accuracy: accuracy,
            summary: String(format: "%.1f 秒", elapsed)
        ))
        state = .completed
        Haptics.success(enabled: store.hapticsEnabled)
    }

    private func updateElapsed() {
        guard let runStartedAt else { return }
        elapsed = accumulated + max(0, ProcessInfo.processInfo.systemUptime - runStartedAt)
    }

    private func pauseForBackground() {
        updateElapsed()
        accumulated = elapsed
        runStartedAt = nil
        state = .paused
    }

    private func resume() {
        runStartedAt = ProcessInfo.processInfo.systemUptime
        state = .running
        Haptics.selection(enabled: store.hapticsEnabled)
    }
}
