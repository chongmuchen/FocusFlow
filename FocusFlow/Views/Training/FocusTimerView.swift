import Combine
import SwiftUI

struct FocusTimerView: View {
    private enum TimerState: Equatable {
        case idle, running, paused, completed
    }

    @EnvironmentObject private var store: TrainingStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dismiss) private var dismiss

    @State private var selectedMinutes: Int
    @State private var remaining: TimeInterval
    @State private var state: TimerState = .idle
    @State private var endDate: Date?
    @State private var startedAt: Date?
    @State private var target = ""
    @State private var pauseCount = 0
    @State private var hasRecorded = false
    @State private var showStopConfirmation = false
    @State private var shouldDismissAfterStop = false

    private let options = [5, 15, 25, 45]
    private let ticker = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    init(initialMinutes: Int = 25) {
        let minutes = [5, 15, 25, 45].contains(initialMinutes) ? initialMinutes : 25
        _selectedMinutes = State(initialValue: minutes)
        _remaining = State(initialValue: TimeInterval(minutes * 60))
    }

    var body: some View {
        ZStack {
            PageBackground()

            if state == .completed {
                CompletionView(
                    type: .deepFocus,
                    title: "专注完成",
                    value: "\(selectedMinutes) 分钟",
                    detail: target.isEmpty ? "你为自己留出了一段不被打扰的时间。" : "「\(target)」已完成一次专注投入。",
                    restart: reset
                )
            } else {
                ScrollView {
                    VStack(spacing: 26) {
                        TrainingIntro(
                            type: .deepFocus,
                            title: "此刻，只做一件事",
                            message: state == .idle ? "选择时长，写下本次唯一目标。" : statusMessage
                        )

                        timerRing

                        if state == .idle {
                            configuration
                        } else {
                            runningMetrics
                        }

                        controls
                    }
                    .padding(20)
                    .padding(.bottom, 24)
                }
            }
        }
        .navigationTitle("深度专注")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isSessionActive)
        .toolbar {
            if isSessionActive {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        shouldDismissAfterStop = true
                        showStopConfirmation = true
                    } label: {
                        Label("专注岛", systemImage: "chevron.left")
                    }
                    .accessibilityLabel("返回专注岛")
                }
            }
        }
        .onReceive(ticker) { now in
            guard state == .running else { return }
            updateRemaining(now: now)
        }
        .onChange(of: selectedMinutes) { value in
            guard state == .idle else { return }
            remaining = TimeInterval(value * 60)
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active, state == .running {
                updateRemaining(now: Date())
            }
        }
        .confirmationDialog("结束本次专注？", isPresented: $showStopConfirmation, titleVisibility: .visible) {
            Button("结束且不计入完成", role: .destructive) {
                let shouldDismiss = shouldDismissAfterStop
                stopEarly()
                shouldDismissAfterStop = false
                if shouldDismiss { dismiss() }
            }
            Button("继续专注", role: .cancel) { shouldDismissAfterStop = false }
        } message: {
            Text("本次未完成记录会保留，但不会计入累计专注时长。")
        }
    }

    private var timerRing: some View {
        ZStack {
            CircularProgressView(progress: elapsedProgress, lineWidth: 13, tint: AppTheme.indigo)
                .frame(width: 230, height: 230)
            VStack(spacing: 6) {
                Text(clockString(remaining))
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
                Text(state == .paused ? "已暂停" : state == .running ? "保持专注" : "准备开始")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("专注倒计时")
        .accessibilityValue(accessibleTime)
    }

    private var configuration: some View {
        VStack(spacing: 18) {
            Picker("专注时长", selection: $selectedMinutes) {
                ForEach(options, id: \.self) { minutes in
                    Text("\(minutes)分").tag(minutes)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("选择专注时长")

            TextField("本次目标，例如：读完一章", text: $target)
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .padding(.horizontal, 16)
                .frame(height: 52)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityLabel("本次专注目标，可选")
        }
        .padding(18)
        .cardStyle()
    }

    private var runningMetrics: some View {
        AdaptiveMetricRow {
            MetricChip(value: "\(selectedMinutes) 分", label: "计划时长", icon: "target")
            MetricChip(value: "\(pauseCount)", label: "暂停次数", icon: "pause.fill")
            MetricChip(value: target.isEmpty ? "单任务" : "已设定", label: "专注目标", icon: "checklist")
        }
        .padding(12)
        .cardStyle()
    }

    @ViewBuilder
    private var controls: some View {
        switch state {
        case .idle:
            PrimaryActionButton(title: "开始专注", icon: "play.fill", action: start)
        case .running:
            HStack(spacing: 12) {
                Button(action: pause) {
                    Label("暂停", systemImage: "pause.fill")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                }
                Button {
                    shouldDismissAfterStop = false
                    showStopConfirmation = true
                } label: {
                    Label("结束", systemImage: "stop.fill")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .foregroundStyle(.white)
                        .background(AppTheme.indigo, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
                }
            }
        case .paused:
            VStack(spacing: 10) {
                PrimaryActionButton(title: "继续专注", icon: "play.fill", action: resume)
                Button("结束本次专注", role: .destructive) {
                    shouldDismissAfterStop = false
                    showStopConfirmation = true
                }
                    .frame(height: 44)
            }
        case .completed:
            EmptyView()
        }
    }

    private var elapsedProgress: Double {
        let total = TimeInterval(selectedMinutes * 60)
        return total > 0 ? (total - remaining) / total : 0
    }

    private var isSessionActive: Bool {
        state == .running || state == .paused
    }

    private var statusMessage: String {
        if state == .paused { return "休息一下，准备好后再回来。" }
        if target.isEmpty { return "保持节奏，不必追求完美。" }
        return "正在专注：\(target)"
    }

    private var accessibleTime: String {
        let seconds = max(0, Int(ceil(remaining)))
        return "剩余 \(seconds / 60) 分 \(seconds % 60) 秒"
    }

    private func start() {
        startedAt = Date()
        remaining = TimeInterval(selectedMinutes * 60)
        endDate = Date().addingTimeInterval(remaining)
        pauseCount = 0
        hasRecorded = false
        state = .running
        Haptics.selection(enabled: store.hapticsEnabled)
    }

    private func pause() {
        updateRemaining(now: Date())
        guard state == .running else { return }
        endDate = nil
        pauseCount += 1
        state = .paused
        Haptics.selection(enabled: store.hapticsEnabled)
    }

    private func resume() {
        endDate = Date().addingTimeInterval(remaining)
        state = .running
        Haptics.selection(enabled: store.hapticsEnabled)
    }

    private func updateRemaining(now: Date) {
        guard let endDate else { return }
        remaining = max(0, endDate.timeIntervalSince(now))
        if remaining <= 0.01 {
            complete()
        }
    }

    private func complete() {
        guard !hasRecorded else { return }
        hasRecorded = true
        remaining = 0
        endDate = nil
        showStopConfirmation = false
        state = .completed
        let summary = target.isEmpty ? "完成 \(selectedMinutes) 分钟" : target
        store.add(TrainingSession(
            type: .deepFocus,
            startedAt: startedAt ?? Date(),
            duration: TimeInterval(selectedMinutes * 60),
            summary: summary
        ))
        Haptics.success(enabled: store.hapticsEnabled)
    }

    private func stopEarly() {
        guard !hasRecorded, state == .running || state == .paused else { return }
        let total = TimeInterval(selectedMinutes * 60)
        let elapsed = max(0, total - remaining)
        if elapsed >= 1 {
            store.add(TrainingSession(
                type: .deepFocus,
                startedAt: startedAt ?? Date(),
                duration: elapsed,
                completed: false,
                summary: "未完成"
            ))
        }
        reset()
    }

    private func reset() {
        state = .idle
        remaining = TimeInterval(selectedMinutes * 60)
        endDate = nil
        startedAt = nil
        pauseCount = 0
        hasRecorded = false
    }
}
