import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: TrainingStore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize {
            return [GridItem(.flexible())]
        }
        return [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]
    }

    var body: some View {
        ZStack {
            PageBackground()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    greeting
                    todayCard
                    quickStart
                    trainingGrid
                    encouragement
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
        }
        .navigationTitle("专注岛")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(greetingText)
                .font(.largeTitle.bold())
            Text("准备好，把注意力带回此刻了吗？")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .dynamicTypeSize(.xSmall ... .accessibility2)
        .accessibilityElement(children: .combine)
    }

    private var todayCard: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                accessibleTodayCard
            } else {
                standardTodayCard
            }
        }
    }

    private var standardTodayCard: some View {
        HStack(spacing: 20) {
            ZStack {
                CircularProgressView(progress: store.todayProgress, lineWidth: 9, trackTint: .white.opacity(0.22))
                    .frame(width: 88, height: 88)
                VStack(spacing: 0) {
                    Text("\(Int(store.todayMinutes))")
                        .font(.title2.bold().monospacedDigit())
                    Text("分钟")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.72))
                }
                .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 9) {
                Text("今日专注")
                    .font(.headline)
                Text("目标 \(store.dailyGoalMinutes) 分钟")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.76))
                Label("连续 \(store.streak) 天", systemImage: "flame.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color(red: 1, green: 0.82, blue: 0.42))
            }
            .foregroundStyle(.white)

            Spacer(minLength: 0)
        }
        .padding(20)
        .background(
            LinearGradient(colors: [Color(red: 0.17, green: 0.18, blue: 0.39), AppTheme.indigo], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .shadow(color: AppTheme.indigo.opacity(0.2), radius: 18, y: 9)
    }

    private var accessibleTodayCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("今日专注")
                .font(.headline)
            Text("\(Int(store.todayMinutes)) / \(store.dailyGoalMinutes) 分钟")
                .font(.title.bold().monospacedDigit())
            SwiftUI.ProgressView(value: store.todayProgress)
                .tint(AppTheme.mint)
                .scaleEffect(x: 1, y: 1.8, anchor: .center)
            Label("连续 \(store.streak) 天", systemImage: "flame.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(red: 1, green: 0.82, blue: 0.42))
        }
        .foregroundStyle(.white)
        .padding(22)
        .background(
            LinearGradient(colors: [Color(red: 0.17, green: 0.18, blue: 0.39), AppTheme.indigo], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .shadow(color: AppTheme.indigo.opacity(0.2), radius: 18, y: 9)
        .accessibilityElement(children: .combine)
    }

    private var quickStart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("快速开始")
                .font(.title3.bold())

            NavigationLink {
                FocusTimerView(initialMinutes: 25)
                    .toolbar(.hidden, for: .tabBar)
            } label: {
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 12) {
                            quickStartTitle
                            Text("此刻，只做一件事")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        HStack(spacing: 15) {
                            quickStartTitle
                            VStack(alignment: .leading, spacing: 4) {
                                Text("深度专注 · 25 分钟")
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text("此刻，只做一件事")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.bold())
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
                .padding(16)
                .cardStyle()
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder
    private var quickStartTitle: some View {
        if dynamicTypeSize.isAccessibilitySize {
            HStack(alignment: .top, spacing: 12) {
                quickStartIcon
                Text("深度专注 · 25 分钟")
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            quickStartIcon
        }
    }

    private var quickStartIcon: some View {
        Image(systemName: "play.fill")
            .font(.title3)
            .foregroundStyle(.white)
            .frame(width: 48, height: 48)
            .background(AppTheme.indigo, in: Circle())
    }

    private var trainingGrid: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("全部训练")
                .font(.title3.bold())
            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(TrainingType.allCases) { type in
                    TrainingCard(type: type)
                }
            }
        }
    }

    private var encouragement: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "quote.opening")
                .foregroundStyle(AppTheme.mint)
            Text("专注不是从不分心，而是每次分心后，温柔地把注意力带回来。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private var greetingText: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: "早上好"
        case 12..<18: "下午好"
        default: "晚上好"
        }
    }
}

struct TrainingDestination: View {
    let type: TrainingType

    @ViewBuilder
    var body: some View {
        Group {
            switch type {
            case .deepFocus:
                FocusTimerView()
            case .breathing:
                BreathingTrainingView()
            case .schulte:
                SchulteGridView()
            case .stroop:
                StroopTrainingView()
            case .reaction:
                ReactionTrainingView()
            case .memory:
                NumberMemoryView()
            }
        }
        .toolbar(.hidden, for: .tabBar)
    }
}
