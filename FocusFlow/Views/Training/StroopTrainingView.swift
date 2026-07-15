import SwiftUI
import UIKit

struct StroopTrainingView: View {
    private enum GameState: Equatable {
        case idle, running, paused, completed
    }

    private enum Difficulty: String, CaseIterable, Identifiable {
        case easy, standard, hard
        var id: String { rawValue }

        var title: String {
            switch self {
            case .easy: "热身"
            case .standard: "标准"
            case .hard: "困难"
            }
        }

        var conflictProbability: Double {
            switch self {
            case .easy: 0.3
            case .standard: 0.65
            case .hard: 0.85
            }
        }
    }

    private enum ChallengeColor: String, CaseIterable, Identifiable {
        case red, blue, green, orange
        var id: String { rawValue }

        var title: String {
            switch self {
            case .red: "红"
            case .blue: "蓝"
            case .green: "绿"
            case .orange: "橙"
            }
        }

        var color: Color {
            switch self {
            case .red: Color(red: 0.88, green: 0.22, blue: 0.25)
            case .blue: Color(red: 0.15, green: 0.43, blue: 0.90)
            case .green: Color(red: 0.12, green: 0.62, blue: 0.39)
            case .orange: Color(red: 0.94, green: 0.48, blue: 0.12)
            }
        }
    }

    @EnvironmentObject private var store: TrainingStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    @State private var state: GameState = .idle
    @State private var difficulty: Difficulty = .standard
    @State private var questionCount = 20
    @State private var word: ChallengeColor = .blue
    @State private var ink: ChallengeColor = .red
    @State private var answered = 0
    @State private var correct = 0
    @State private var bestStreak = 0
    @State private var currentStreak = 0
    @State private var totalResponseTime: TimeInterval = 0
    @State private var questionStartedAt: TimeInterval = 0
    @State private var sessionStartedAt: Date?
    @State private var activeStartedAt: TimeInterval?
    @State private var accumulatedActiveDuration: TimeInterval = 0
    @State private var feedback: Bool?
    @State private var isLocked = false
    @State private var recorded = false
    @State private var pendingTask: Task<Void, Never>?

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        ZStack {
            PageBackground()

            if state == .completed {
                CompletionView(
                    type: .stroop,
                    title: "挑战完成",
                    value: "\(Int(accuracy * 100))%",
                    detail: "平均反应 \(String(format: "%.2f", averageResponse)) 秒，最长连续答对 \(bestStreak) 题。",
                    restart: startGame
                )
            } else {
                ScrollView {
                    VStack(spacing: 24) {
                        TrainingIntro(
                            type: .stroop,
                            title: state == .idle ? "选择字的颜色，不要读它" : state == .paused ? "挑战已暂停" : "判断字体颜色",
                            message: state == .paused ? "回到前台后再继续，当前题不会计时。" : "文字的含义会制造干扰，请回答它实际显示的颜色。"
                        )

                        if state == .idle {
                            configuration
                            PrimaryActionButton(title: "开始挑战", icon: "play.fill", action: startGame)
                        } else if state == .paused {
                            VStack(spacing: 14) {
                                MetricChip(value: "\(answered)/\(questionCount)", label: "已完成题目", icon: "pause.circle")
                                PrimaryActionButton(title: "继续挑战", icon: "play.fill", action: resume)
                            }
                            .padding(16)
                            .cardStyle()
                        } else {
                            progressHeader
                            questionCard
                            answerGrid
                        }
                    }
                    .padding(20)
                    .padding(.bottom, 24)
                }
            }
        }
        .navigationTitle("色词挑战")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { pendingTask?.cancel() }
        .onChange(of: scenePhase) { phase in
            if phase != .active { pauseForBackground() }
        }
    }

    private var configuration: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("干扰强度")
                .font(.subheadline.weight(.semibold))
            Picker("干扰强度", selection: $difficulty) {
                ForEach(Difficulty.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)

            Text("题目数量")
                .font(.subheadline.weight(.semibold))
            Picker("题目数量", selection: $questionCount) {
                Text("20 题").tag(20)
                Text("40 题").tag(40)
                Text("60 题").tag(60)
            }
            .pickerStyle(.segmented)

            Label("困难模式中，大多数文字与颜色并不一致。", systemImage: "brain.head.profile")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .cardStyle()
    }

    private var progressHeader: some View {
        AdaptiveMetricRow {
            MetricChip(value: "\(displayedQuestion)/\(questionCount)", label: "当前题目", icon: "list.number")
            MetricChip(value: "\(Int(accuracy * 100))%", label: "正确率", icon: "checkmark.circle")
            MetricChip(value: "\(currentStreak)", label: "连续答对", icon: "bolt.fill")
        }
        .padding(12)
        .cardStyle()
    }

    private var questionCard: some View {
        VStack(spacing: 14) {
            Text("字体颜色是？")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(word.title)
                .font(.system(size: 76, weight: .black, design: .rounded))
                .foregroundStyle(ink.color)
                .minimumScaleFactor(0.7)
                .padding(.vertical, 18)
            if let feedback {
                Label(feedback ? "正确" : "再看清颜色", systemImage: feedback ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(feedback ? AppTheme.mint : AppTheme.coral)
                    .transition(.opacity)
            } else {
                Text("相信第一眼，但别被文字带走")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 220)
        .padding(20)
        .cardStyle()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(questionAccessibilityLabel)
    }

    private var answerGrid: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(ChallengeColor.allCases) { option in
                Button {
                    answer(option)
                } label: {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(option.color)
                            .frame(width: 18, height: 18)
                        Text(option.title)
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .foregroundStyle(.primary)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isLocked)
                .accessibilityLabel("\(option.title)色")
            }
        }
    }

    private var accuracy: Double {
        answered > 0 ? Double(correct) / Double(answered) : 0
    }

    private var averageResponse: Double {
        answered > 0 ? totalResponseTime / Double(answered) : 0
    }

    private var questionAccessibilityLabel: String {
        let question = "文字 \(word.title)，字体颜色 \(ink.title)"
        guard let feedback else { return question }
        return "\(feedback ? "回答正确" : "回答错误")。\(question)"
    }

    private var displayedQuestion: Int {
        min(questionCount, answered + (isLocked ? 0 : 1))
    }

    private func startGame() {
        pendingTask?.cancel()
        answered = 0
        correct = 0
        bestStreak = 0
        currentStreak = 0
        totalResponseTime = 0
        feedback = nil
        isLocked = false
        recorded = false
        sessionStartedAt = Date()
        accumulatedActiveDuration = 0
        activeStartedAt = ProcessInfo.processInfo.systemUptime
        state = .running
        makeQuestion()
        Haptics.selection(enabled: store.hapticsEnabled)
    }

    private func makeQuestion() {
        word = ChallengeColor.allCases.randomElement() ?? .blue
        if Double.random(in: 0...1) < difficulty.conflictProbability {
            ink = ChallengeColor.allCases.filter { $0 != word }.randomElement() ?? .red
        } else {
            ink = word
        }
        questionStartedAt = ProcessInfo.processInfo.systemUptime
        feedback = nil
        isLocked = false
    }

    private func answer(_ selection: ChallengeColor) {
        guard state == .running, !isLocked else { return }
        isLocked = true
        totalResponseTime += max(0, ProcessInfo.processInfo.systemUptime - questionStartedAt)
        answered += 1

        let wasCorrect = selection == ink
        feedback = wasCorrect
        if wasCorrect {
            correct += 1
            currentStreak += 1
            bestStreak = max(bestStreak, currentStreak)
            Haptics.selection(enabled: store.hapticsEnabled)
        } else {
            currentStreak = 0
            Haptics.error(enabled: store.hapticsEnabled)
        }
        if voiceOverEnabled {
            UIAccessibility.post(notification: .announcement, argument: wasCorrect ? "回答正确" : "回答错误，正确颜色是\(ink.title)色")
        }

        pendingTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: voiceOverEnabled ? 1_200_000_000 : 650_000_000)
            guard !Task.isCancelled, state == .running else { return }
            if answered >= questionCount {
                finish()
            } else {
                makeQuestion()
            }
        }
    }

    private func finish() {
        guard !recorded else { return }
        recorded = true
        pendingTask?.cancel()
        captureActiveDuration()
        let duration = accumulatedActiveDuration
        store.add(TrainingSession(
            type: .stroop,
            startedAt: sessionStartedAt ?? Date(),
            duration: duration,
            score: averageResponse,
            accuracy: accuracy,
            summary: "正确率 \(Int(accuracy * 100))%"
        ))
        state = .completed
        Haptics.success(enabled: store.hapticsEnabled)
    }

    private func pauseForBackground() {
        guard state == .running else { return }
        pendingTask?.cancel()
        isLocked = true
        captureActiveDuration()
        state = .paused
    }

    private func resume() {
        activeStartedAt = ProcessInfo.processInfo.systemUptime
        state = .running
        if answered >= questionCount {
            finish()
        } else {
            makeQuestion()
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
