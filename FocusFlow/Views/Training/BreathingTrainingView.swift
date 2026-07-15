import Combine
import SwiftUI
import UIKit

struct BreathingTrainingView: View {
    private enum SessionState: Equatable {
        case idle, running, paused, completed
    }

    private enum BreathStage: String {
        case inhale = "吸气"
        case hold = "停留"
        case exhale = "缓缓呼气"
        case rest = "安静停留"
    }

    private struct BreathSegment {
        let stage: BreathStage
        let duration: TimeInterval
    }

    private enum BreathPace: String, CaseIterable, Identifiable {
        case balanced
        case relaxing
        case box

        var id: String { rawValue }

        var title: String {
            switch self {
            case .balanced: "平衡"
            case .relaxing: "放松"
            case .box: "方形"
            }
        }

        var pattern: String {
            switch self {
            case .balanced: "吸 4 · 呼 4"
            case .relaxing: "吸 4 · 呼 6"
            case .box: "吸 4 · 停 4 · 呼 4 · 停 4"
            }
        }

        var segments: [BreathSegment] {
            switch self {
            case .balanced:
                [BreathSegment(stage: .inhale, duration: 4), BreathSegment(stage: .exhale, duration: 4)]
            case .relaxing:
                [BreathSegment(stage: .inhale, duration: 4), BreathSegment(stage: .exhale, duration: 6)]
            case .box:
                [
                    BreathSegment(stage: .inhale, duration: 4),
                    BreathSegment(stage: .hold, duration: 4),
                    BreathSegment(stage: .exhale, duration: 4),
                    BreathSegment(stage: .rest, duration: 4)
                ]
            }
        }
    }

    @EnvironmentObject private var store: TrainingStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled

    @State private var state: SessionState = .idle
    @State private var pace: BreathPace = .relaxing
    @State private var selectedMinutes = 3
    @State private var elapsed: TimeInterval = 0
    @State private var accumulated: TimeInterval = 0
    @State private var runStartedAt: Date?
    @State private var sessionStartedAt: Date?
    @State private var recorded = false
    @State private var lastAnnouncedStage: BreathStage?

    private let minuteOptions = [1, 3, 5]
    private let ticker = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            PageBackground()

            if state == .completed {
                CompletionView(
                    type: .breathing,
                    title: "呼吸练习完成",
                    value: "\(selectedMinutes) 分钟",
                    detail: "现在，带着这份平静继续前进。",
                    restart: reset
                )
            } else {
                ScrollView {
                    VStack(spacing: 26) {
                        TrainingIntro(
                            type: .breathing,
                            title: state == .idle ? "跟随圆圈，慢慢呼吸" : stage.stage.rawValue,
                            message: state == .idle ? "不用刻意用力，只需留意每一次呼吸。" : sessionMessage
                        )

                        breathingOrb

                        if state == .idle {
                            configuration
                        } else {
                            sessionStats
                        }

                        controls
                    }
                    .padding(20)
                    .padding(.bottom, 24)
                }
            }
        }
        .navigationTitle("呼吸专注")
        .navigationBarTitleDisplayMode(.inline)
        .onReceive(ticker) { now in
            guard state == .running, let runStartedAt else { return }
            elapsed = accumulated + now.timeIntervalSince(runStartedAt)
            if elapsed >= totalDuration {
                finish()
            } else {
                announceStageIfNeeded()
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase != .active, state == .running {
                pause(feedback: false)
            }
        }
    }

    private var breathingOrb: some View {
        ZStack {
            Circle()
                .fill(AppTheme.mint.opacity(0.10))
                .frame(width: 260, height: 260)
            Circle()
                .fill(AppTheme.mint.opacity(0.15))
                .frame(width: 210, height: 210)
                .scaleEffect(reduceMotion ? 1 : orbScale * 1.08)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color.white.opacity(0.95), AppTheme.mint.opacity(0.8), AppTheme.sky.opacity(0.72)],
                        center: .topLeading,
                        startRadius: 5,
                        endRadius: 110
                    )
                )
                .frame(width: 170, height: 170)
                .scaleEffect(reduceMotion ? 0.9 : orbScale)
                .shadow(color: AppTheme.mint.opacity(0.28), radius: 25)

            VStack(spacing: 5) {
                Text(state == .idle ? "准备" : stage.stage.rawValue)
                    .font(.title2.bold())
                    .foregroundStyle(Color(red: 0.12, green: 0.31, blue: 0.34))
                if state != .idle {
                    Text("\(Int(ceil(stage.remaining)))")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(Color(red: 0.18, green: 0.39, blue: 0.40).opacity(0.78))
                }
            }
        }
        .frame(height: 280)
        .animation(.linear(duration: reduceMotion ? 0 : 0.12), value: orbScale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("呼吸引导")
        .accessibilityValue(state == .idle ? "尚未开始" : "\(stage.stage.rawValue)，剩余 \(Int(ceil(stage.remaining))) 秒")
    }

    private var configuration: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("呼吸节奏")
                .font(.subheadline.weight(.semibold))
            Picker("呼吸节奏", selection: $pace) {
                ForEach(BreathPace.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)

            HStack {
                Label(pace.pattern, systemImage: "waveform.path.ecg")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
            }

            Text("练习时长")
                .font(.subheadline.weight(.semibold))
            Picker("练习时长", selection: $selectedMinutes) {
                ForEach(minuteOptions, id: \.self) { minute in
                    Text("\(minute) 分钟").tag(minute)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding(18)
        .cardStyle()
    }

    private var sessionStats: some View {
        AdaptiveMetricRow {
            MetricChip(value: clockString(max(0, totalDuration - elapsed)), label: "剩余", icon: "hourglass")
            MetricChip(value: "\(completedCycles)", label: "呼吸轮数", icon: "arrow.triangle.2.circlepath")
            MetricChip(value: pace.title, label: "当前节奏", icon: "wind")
        }
        .padding(12)
        .cardStyle()
    }

    @ViewBuilder
    private var controls: some View {
        switch state {
        case .idle:
            PrimaryActionButton(title: "开始练习", icon: "play.fill", action: start)
        case .running:
            PrimaryActionButton(title: "暂停", icon: "pause.fill", action: { pause(feedback: true) })
        case .paused:
            VStack(spacing: 10) {
                PrimaryActionButton(title: "继续呼吸", icon: "play.fill", action: resume)
                Button("重新开始", role: .destructive) { reset() }
                    .frame(height: 44)
            }
        case .completed:
            EmptyView()
        }
    }

    private var totalDuration: TimeInterval { TimeInterval(selectedMinutes * 60) }

    private var cycleDuration: TimeInterval {
        pace.segments.reduce(0) { $0 + $1.duration }
    }

    private var completedCycles: Int {
        guard cycleDuration > 0 else { return 0 }
        return Int(elapsed / cycleDuration)
    }

    private var stage: (stage: BreathStage, progress: Double, remaining: TimeInterval) {
        guard state != .idle, cycleDuration > 0 else { return (.inhale, 0, 4) }
        var cursor = elapsed.truncatingRemainder(dividingBy: cycleDuration)
        for segment in pace.segments {
            if cursor < segment.duration {
                return (segment.stage, cursor / segment.duration, segment.duration - cursor)
            }
            cursor -= segment.duration
        }
        return (.inhale, 0, 4)
    }

    private var orbScale: CGFloat {
        switch stage.stage {
        case .inhale:
            0.68 + CGFloat(stage.progress) * 0.32
        case .hold:
            1.0
        case .exhale:
            1.0 - CGFloat(stage.progress) * 0.32
        case .rest:
            0.68
        }
    }

    private var sessionMessage: String {
        if state == .paused { return "练习已暂停，准备好后继续。" }
        return pace.pattern
    }

    private func start() {
        elapsed = 0
        accumulated = 0
        runStartedAt = Date()
        sessionStartedAt = Date()
        recorded = false
        lastAnnouncedStage = nil
        state = .running
        announceStageIfNeeded()
        Haptics.selection(enabled: store.hapticsEnabled)
    }

    private func pause(feedback: Bool) {
        guard state == .running else { return }
        if let runStartedAt {
            accumulated += Date().timeIntervalSince(runStartedAt)
        }
        elapsed = accumulated
        self.runStartedAt = nil
        if elapsed >= totalDuration {
            finish()
            return
        }
        state = .paused
        if feedback { Haptics.selection(enabled: store.hapticsEnabled) }
    }

    private func resume() {
        runStartedAt = Date()
        state = .running
        announceStageIfNeeded()
        Haptics.selection(enabled: store.hapticsEnabled)
    }

    private func finish() {
        guard !recorded else { return }
        recorded = true
        elapsed = totalDuration
        runStartedAt = nil
        store.add(TrainingSession(
            type: .breathing,
            startedAt: sessionStartedAt ?? Date(),
            duration: totalDuration,
            score: Double(completedCycles),
            summary: "\(completedCycles) 轮呼吸"
        ))
        state = .completed
        Haptics.success(enabled: store.hapticsEnabled)
    }

    private func reset() {
        state = .idle
        elapsed = 0
        accumulated = 0
        runStartedAt = nil
        sessionStartedAt = nil
        recorded = false
        lastAnnouncedStage = nil
    }

    private func announceStageIfNeeded() {
        guard voiceOverEnabled else { return }
        let currentStage = stage.stage
        guard currentStage != lastAnnouncedStage else { return }
        lastAnnouncedStage = currentStage
        UIAccessibility.post(notification: .announcement, argument: currentStage.rawValue)
    }
}
