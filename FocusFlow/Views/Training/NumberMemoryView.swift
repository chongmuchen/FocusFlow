import SwiftUI
import UIKit

struct NumberMemoryView: View {
    private enum Phase: Equatable {
        case idle, showing, input, feedback, paused, completed
    }

    private enum RecallMode: String, CaseIterable, Identifiable {
        case forward, reverse
        var id: String { rawValue }
        var title: String { self == .forward ? "正序" : "倒序" }
        var instruction: String { self == .forward ? "按原顺序输入" : "按相反顺序输入" }
    }

    @EnvironmentObject private var store: TrainingStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @FocusState private var inputFocused: Bool

    @State private var phase: Phase = .idle
    @State private var mode: RecallMode = .forward
    @State private var roundLimit = 8
    @State private var round = 0
    @State private var level = 3
    @State private var highestLevel = 3
    @State private var correctRounds = 0
    @State private var digits: [Int] = []
    @State private var input = ""
    @State private var lastAnswerCorrect = false
    @State private var sessionStartedAt: Date?
    @State private var activeStartedAt: TimeInterval?
    @State private var accumulatedActiveDuration: TimeInterval = 0
    @State private var pendingTask: Task<Void, Never>?
    @State private var recorded = false
    @State private var resumeAdvancesRound = false

    var body: some View {
        ZStack {
            PageBackground()

            if phase == .completed {
                CompletionView(
                    type: .memory,
                    title: "记忆训练完成",
                    value: "\(highestLevel) 位",
                    detail: "答对 \(correctRounds)/\(roundLimit) 轮。注意力稳定时，记忆会自然变得清晰。",
                    restart: start
                )
            } else {
                ScrollView {
                    VStack(spacing: 24) {
                        TrainingIntro(
                            type: .memory,
                            title: phase == .idle ? "记住接下来出现的数字" : phaseTitle,
                            message: phase == .idle ? "数字隐藏后，再按要求输入；连续答对会自动升级。" : phase == .paused ? "当前题已暂停，继续后会重新展示一组数字。" : mode.instruction
                        )

                        if phase == .idle {
                            configuration
                            PrimaryActionButton(title: "开始记忆", icon: "play.fill", action: start)
                        } else {
                            progressHeader
                            memoryCard
                        }
                    }
                    .padding(20)
                    .padding(.bottom, 24)
                }
            }
        }
        .navigationTitle("数字记忆")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { pendingTask?.cancel() }
        .onChange(of: scenePhase) { newPhase in
            if newPhase != .active { pauseForBackground() }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("确认") { submit() }
                    .disabled(phase != .input || input.count != level)
            }
        }
    }

    private var configuration: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("回忆方式")
                .font(.subheadline.weight(.semibold))
            Picker("回忆方式", selection: $mode) {
                ForEach(RecallMode.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)

            Text("训练轮数")
                .font(.subheadline.weight(.semibold))
            Picker("训练轮数", selection: $roundLimit) {
                Text("6 轮").tag(6)
                Text("8 轮").tag(8)
                Text("10 轮").tag(10)
            }
            .pickerStyle(.segmented)

            Label(mode == .forward ? "从 3 位开始，记住原始顺序。" : "从 3 位开始，输入时将顺序反转。", systemImage: "brain")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .cardStyle()
    }

    private var progressHeader: some View {
        AdaptiveMetricRow {
            MetricChip(value: "\(round)/\(roundLimit)", label: "当前轮次", icon: "repeat")
            MetricChip(value: "\(level) 位", label: "当前难度", icon: "number")
            MetricChip(value: "\(correctRounds)", label: "答对", icon: "checkmark.circle")
        }
        .padding(12)
        .cardStyle()
    }

    @ViewBuilder
    private var memoryCard: some View {
        VStack(spacing: 22) {
            switch phase {
            case .showing:
                Text(digits.map(String.init).joined(separator: " "))
                    .font(.system(size: level >= 7 ? 38 : 48, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.55)
                    .lineLimit(1)
                    .accessibilityLabel("要记住的数字是 \(digits.map(String.init).joined(separator: "，"))")
                SwiftUI.ProgressView()
                    .tint(AppTheme.indigo)
                Text("保持注意，不必默念得太快")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

            case .input:
                TextField("输入数字", text: $input)
                    .keyboardType(.numberPad)
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .monospacedDigit()
                    .focused($inputFocused)
                    .onChange(of: input) { value in
                        input = String(value.filter(\.isNumber).prefix(level))
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 68)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                    .accessibilityLabel("输入记住的数字")
                Text("需要输入 \(level) 位")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                PrimaryActionButton(title: "确认答案", icon: "checkmark", isEnabled: input.count == level, action: submit)

            case .feedback:
                Image(systemName: lastAnswerCorrect ? "checkmark.circle.fill" : "arrow.counterclockwise.circle.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(lastAnswerCorrect ? AppTheme.mint : AppTheme.coral)
                Text(lastAnswerCorrect ? "记住了！" : "正确答案")
                    .font(.title2.bold())
                if !lastAnswerCorrect {
                    Text(expectedAnswer)
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                Text(lastAnswerCorrect ? "下一轮会增加一位" : "下一轮降低一位，重新找到节奏")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

            case .paused:
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 52))
                    .foregroundStyle(AppTheme.indigo)
                Text("训练已暂停")
                    .font(.title2.bold())
                Text("继续后会重新展示当前轮次")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                PrimaryActionButton(title: "继续训练", icon: "play.fill", action: resume)

            case .idle, .completed:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, minHeight: 285)
        .padding(24)
        .cardStyle()
    }

    private var phaseTitle: String {
        switch phase {
        case .showing: "记住这些数字"
        case .input: mode.instruction
        case .feedback: lastAnswerCorrect ? "回答正确" : "没关系，再来一轮"
        case .paused: "训练已暂停"
        case .idle, .completed: "数字记忆"
        }
    }

    private var expectedAnswer: String {
        let values = mode == .forward ? digits : Array(digits.reversed())
        return values.map(String.init).joined()
    }

    private func start() {
        pendingTask?.cancel()
        round = 0
        level = 3
        highestLevel = 3
        correctRounds = 0
        recorded = false
        sessionStartedAt = Date()
        accumulatedActiveDuration = 0
        activeStartedAt = ProcessInfo.processInfo.systemUptime
        resumeAdvancesRound = false
        beginRound()
        Haptics.selection(enabled: store.hapticsEnabled)
    }

    private func beginRound() {
        guard round < roundLimit else {
            finish()
            return
        }
        round += 1
        presentRound()
    }

    private func presentRound() {
        input = ""
        digits = makeDigits(count: level)
        phase = .showing
        inputFocused = false
        if voiceOverEnabled {
            UIAccessibility.post(
                notification: .announcement,
                argument: "请记住：\(digits.map(String.init).joined(separator: "，"))"
            )
        }
        let displayTime = voiceOverEnabled ? max(3.5, 0.9 * Double(level)) : max(1.4, 0.48 * Double(level))
        pendingTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(displayTime * 1_000_000_000))
            guard !Task.isCancelled, phase == .showing else { return }
            phase = .input
            inputFocused = true
            if voiceOverEnabled {
                UIAccessibility.post(notification: .announcement, argument: mode.instruction)
            }
        }
    }

    private func submit() {
        guard phase == .input, input.count == level else { return }
        inputFocused = false
        lastAnswerCorrect = input == expectedAnswer
        if lastAnswerCorrect {
            correctRounds += 1
            highestLevel = max(highestLevel, level)
            level = min(9, level + 1)
            Haptics.selection(enabled: store.hapticsEnabled)
        } else {
            level = max(3, level - 1)
            Haptics.error(enabled: store.hapticsEnabled)
        }
        phase = .feedback

        if round >= roundLimit {
            recordSession()
        }

        pendingTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: voiceOverEnabled ? 2_200_000_000 : 1_600_000_000)
            guard !Task.isCancelled, phase == .feedback else { return }
            if round >= roundLimit { showCompletion() } else { beginRound() }
        }
    }

    private func makeDigits(count: Int) -> [Int] {
        guard count > 0 else { return [] }
        return [Int.random(in: 1...9)] + (1..<count).map { _ in Int.random(in: 0...9) }
    }

    private func finish() {
        recordSession()
        showCompletion()
    }

    private func recordSession() {
        guard !recorded else { return }
        recorded = true
        captureActiveDuration()
        pendingTask?.cancel()
        let accuracy = Double(correctRounds) / Double(max(roundLimit, 1))
        store.add(TrainingSession(
            type: .memory,
            startedAt: sessionStartedAt ?? Date(),
            duration: accumulatedActiveDuration,
            score: Double(highestLevel),
            accuracy: accuracy,
            summary: "最高 \(highestLevel) 位"
        ))
    }

    private func showCompletion() {
        phase = .completed
        Haptics.success(enabled: store.hapticsEnabled)
    }

    private func pauseForBackground() {
        guard phase == .showing || phase == .input || phase == .feedback else { return }
        resumeAdvancesRound = phase == .feedback
        pendingTask?.cancel()
        inputFocused = false
        captureActiveDuration()
        phase = .paused
    }

    private func resume() {
        if resumeAdvancesRound {
            resumeAdvancesRound = false
            if round >= roundLimit {
                showCompletion()
                return
            }
            activeStartedAt = ProcessInfo.processInfo.systemUptime
            beginRound()
        } else {
            activeStartedAt = ProcessInfo.processInfo.systemUptime
            presentRound()
        }
        Haptics.selection(enabled: store.hapticsEnabled)
    }

    private func captureActiveDuration() {
        if let activeStartedAt {
            accumulatedActiveDuration += max(0, ProcessInfo.processInfo.systemUptime - activeStartedAt)
            self.activeStartedAt = nil
        }
    }
}
