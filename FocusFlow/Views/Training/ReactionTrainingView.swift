import SwiftUI
import UIKit

struct ReactionTrainingView: View {
    private enum Phase: Equatable {
        case idle, waiting, showing, paused, completed
    }

    private enum Difficulty: String, CaseIterable, Identifiable {
        case steady, quick
        var id: String { rawValue }

        var title: String { self == .steady ? "稳定" : "敏捷" }
        var trialCount: Int { self == .steady ? 15 : 25 }
        var displayNanoseconds: UInt64 { self == .steady ? 1_100_000_000 : 720_000_000 }
        var delayRange: ClosedRange<Double> { self == .steady ? 0.9...2.2 : 0.55...1.55 }
    }

    @EnvironmentObject private var store: TrainingStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    @State private var phase: Phase = .idle
    @State private var difficulty: Difficulty = .steady
    @State private var trialIndex = 0
    @State private var signalIsTarget = false
    @State private var signalStartedAt: TimeInterval = 0
    @State private var sessionStartedAt: Date?
    @State private var activeStartedAt: TimeInterval?
    @State private var accumulatedActiveDuration: TimeInterval = 0
    @State private var targetsShown = 0
    @State private var hits = 0
    @State private var misses = 0
    @State private var correctRejections = 0
    @State private var falseAlarms = 0
    @State private var prematureTaps = 0
    @State private var responseTimes: [TimeInterval] = []
    @State private var pendingTask: Task<Void, Never>?
    @State private var recorded = false
    @State private var inputEnabledAt: TimeInterval = 0

    var body: some View {
        ZStack {
            PageBackground()

            if phase == .completed {
                CompletionView(
                    type: .reaction,
                    title: "反应训练完成",
                    value: averageReaction > 0 ? "\(Int(averageReaction * 1000)) ms" : "已完成",
                    detail: "命中 \(hits)/\(targetsShown)，误触 \(falseAlarms + prematureTaps) 次。等待也是训练的一部分。",
                    restart: start
                )
            } else {
                ScrollView {
                    VStack(spacing: 24) {
                        TrainingIntro(
                            type: .reaction,
                            title: phase == .idle ? "看到绿色，再点击" : phase == .paused ? "训练已暂停" : instructionTitle,
                            message: phase == .paused ? "当前信号已作废，继续后会重新开始等待。" : "绿色是目标；红色是干扰。等待时提前点击也会被记录。"
                        )

                        if phase == .idle {
                            configuration
                            PrimaryActionButton(title: "开始训练", icon: "play.fill", action: start)
                        } else if phase == .paused {
                            progressHeader
                            VStack(spacing: 14) {
                                Image(systemName: "pause.circle.fill")
                                    .font(.system(size: 48))
                                    .foregroundStyle(AppTheme.indigo)
                                Text("准备好后继续")
                                    .font(.headline)
                                PrimaryActionButton(title: "继续训练", icon: "play.fill", action: resume)
                            }
                            .padding(20)
                            .cardStyle()
                        } else {
                            progressHeader
                            reactionPad
                            Button("结束并重新开始", role: .destructive) { start() }
                                .font(.subheadline.weight(.semibold))
                                .frame(height: 44)
                        }
                    }
                    .padding(20)
                    .padding(.bottom, 24)
                }
            }
        }
        .navigationTitle("节奏反应")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { pendingTask?.cancel() }
        .onChange(of: scenePhase) { newPhase in
            if newPhase != .active { pauseForBackground() }
        }
    }

    private var configuration: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("训练节奏")
                .font(.subheadline.weight(.semibold))
            Picker("训练节奏", selection: $difficulty) {
                ForEach(Difficulty.allCases) { option in
                    Text("\(option.title) · \(option.trialCount) 次").tag(option)
                }
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 10) {
                Label("绿点：立即点击", systemImage: "circle.fill")
                    .foregroundStyle(AppTheme.mint)
                Label("红点：不要点击", systemImage: "circle.fill")
                    .foregroundStyle(AppTheme.coral)
            }
            .font(.footnote.weight(.medium))
        }
        .padding(18)
        .cardStyle()
    }

    private var progressHeader: some View {
        AdaptiveMetricRow {
            MetricChip(value: "\(trialIndex)/\(difficulty.trialCount)", label: "信号", icon: "dot.radiowaves.left.and.right")
            MetricChip(value: "\(hits)", label: "命中", icon: "scope")
            MetricChip(value: "\(falseAlarms + prematureTaps)", label: "误触", icon: "hand.raised.fill")
        }
        .padding(12)
        .cardStyle()
    }

    private var reactionPad: some View {
        Button(action: handleTap) {
            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(signalColor.opacity(0.13))
                        .frame(width: 180, height: 180)
                    Circle()
                        .fill(signalColor)
                        .frame(width: phase == .showing ? 112 : 36, height: phase == .showing ? 112 : 36)
                        .shadow(color: signalColor.opacity(0.38), radius: phase == .showing ? 22 : 4)
                }
                .animation(.easeOut(duration: reduceMotion ? 0 : 0.16), value: phase == .showing)

                Text(padMessage)
                    .font(.title3.bold())
                    .foregroundStyle(.primary)
                Text(phase == .waiting ? "保持手指放松" : signalIsTarget ? "现在点击" : "克制点击")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 350)
            .padding(20)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(signalColor.opacity(phase == .showing ? 0.5 : 0.12), lineWidth: 2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityPadLabel)
        .accessibilityHint("双击表示点击当前信号")
    }

    private var instructionTitle: String {
        if phase == .waiting { return "等待信号…" }
        return signalIsTarget ? "点击！" : "不要点击"
    }

    private var signalColor: Color {
        guard phase == .showing else { return Color.secondary.opacity(0.35) }
        return signalIsTarget ? AppTheme.mint : AppTheme.coral
    }

    private var padMessage: String {
        guard phase == .showing else { return "等待" }
        return signalIsTarget ? "绿色目标" : "红色干扰"
    }

    private var accessibilityPadLabel: String {
        guard phase == .showing else { return "等待信号" }
        return signalIsTarget ? "绿色目标，请点击" : "红色干扰，请不要点击"
    }

    private var averageReaction: Double {
        guard !responseTimes.isEmpty else { return 0 }
        return responseTimes.reduce(0, +) / Double(responseTimes.count)
    }

    private var accuracy: Double {
        let denominator = max(1, trialIndex + prematureTaps)
        return Double(hits + correctRejections) / Double(denominator)
    }

    private func start() {
        pendingTask?.cancel()
        trialIndex = 0
        targetsShown = 0
        hits = 0
        misses = 0
        correctRejections = 0
        falseAlarms = 0
        prematureTaps = 0
        responseTimes = []
        recorded = false
        sessionStartedAt = Date()
        accumulatedActiveDuration = 0
        activeStartedAt = ProcessInfo.processInfo.systemUptime
        inputEnabledAt = ProcessInfo.processInfo.systemUptime + 0.45
        scheduleNext()
        Haptics.selection(enabled: store.hapticsEnabled)
    }

    private func scheduleNext() {
        pendingTask?.cancel()
        if trialIndex >= difficulty.trialCount {
            finish()
            return
        }
        phase = .waiting
        let delay = Double.random(in: difficulty.delayRange)
        pendingTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled, phase == .waiting else { return }
            showSignal()
            let displayDuration = voiceOverEnabled ? UInt64(3_000_000_000) : difficulty.displayNanoseconds
            try? await Task.sleep(nanoseconds: displayDuration)
            guard !Task.isCancelled, phase == .showing else { return }
            if signalIsTarget {
                misses += 1
            } else {
                correctRejections += 1
            }
            scheduleNext()
        }
    }

    private func showSignal() {
        trialIndex += 1
        signalIsTarget = Double.random(in: 0...1) < 0.68
        if signalIsTarget { targetsShown += 1 }
        signalStartedAt = ProcessInfo.processInfo.systemUptime
        phase = .showing
        if voiceOverEnabled {
            UIAccessibility.post(
                notification: .announcement,
                argument: signalIsTarget ? "绿色目标，请点击" : "红色干扰，请不要点击"
            )
        }
    }

    private func handleTap() {
        guard ProcessInfo.processInfo.systemUptime >= inputEnabledAt else { return }
        switch phase {
        case .waiting:
            prematureTaps += 1
            Haptics.error(enabled: store.hapticsEnabled)
            scheduleNext()
        case .showing:
            pendingTask?.cancel()
            if signalIsTarget {
                hits += 1
                responseTimes.append(max(0, ProcessInfo.processInfo.systemUptime - signalStartedAt))
                Haptics.selection(enabled: store.hapticsEnabled)
            } else {
                falseAlarms += 1
                Haptics.error(enabled: store.hapticsEnabled)
            }
            scheduleNext()
        case .idle, .paused, .completed:
            break
        }
    }

    private func finish() {
        guard !recorded else { return }
        recorded = true
        pendingTask?.cancel()
        captureActiveDuration()
        let duration = accumulatedActiveDuration
        let summary = averageReaction > 0 ? "平均 \(Int(averageReaction * 1000)) ms" : "完成训练"
        store.add(TrainingSession(
            type: .reaction,
            startedAt: sessionStartedAt ?? Date(),
            duration: duration,
            score: averageReaction,
            accuracy: accuracy,
            summary: summary
        ))
        phase = .completed
        Haptics.success(enabled: store.hapticsEnabled)
    }

    private func pauseForBackground() {
        guard phase == .waiting || phase == .showing else { return }
        pendingTask?.cancel()
        if phase == .showing {
            trialIndex = max(0, trialIndex - 1)
            if signalIsTarget { targetsShown = max(0, targetsShown - 1) }
        }
        captureActiveDuration()
        phase = .paused
    }

    private func resume() {
        activeStartedAt = ProcessInfo.processInfo.systemUptime
        inputEnabledAt = ProcessInfo.processInfo.systemUptime + 0.25
        scheduleNext()
        Haptics.selection(enabled: store.hapticsEnabled)
    }

    private func captureActiveDuration() {
        if let activeStartedAt {
            accumulatedActiveDuration += max(0, ProcessInfo.processInfo.systemUptime - activeStartedAt)
            self.activeStartedAt = nil
        }
    }
}
