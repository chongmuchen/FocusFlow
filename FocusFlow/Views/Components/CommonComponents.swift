import SwiftUI

struct CircularProgressView: View {
    let progress: Double
    let lineWidth: CGFloat
    var tint: Color = AppTheme.mint
    var trackTint: Color = Color.primary.opacity(0.10)

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackTint, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 0.35), value: progress)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("完成进度")
        .accessibilityValue("\(Int(min(max(progress, 0), 1) * 100))%")
    }
}

struct TrainingCard: View {
    let type: TrainingType
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        NavigationLink {
            TrainingDestination(type: type)
        } label: {
            cardContent
                .frame(maxWidth: .infinity, minHeight: dynamicTypeSize.isAccessibilitySize ? 108 : 154, alignment: .leading)
                .padding(18)
                .background(AppTheme.gradient(for: type), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: AppTheme.indigo.opacity(0.12), radius: 14, y: 7)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(type.title)，\(type.subtitle)")
        .accessibilityHint("双击打开训练")
    }

    @ViewBuilder
    private var cardContent: some View {
        if dynamicTypeSize.isAccessibilitySize {
            HStack(alignment: .top, spacing: 16) {
                cardIcon
                VStack(alignment: .leading, spacing: 8) {
                    Text(type.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(type.subtitle)
                        .font(.caption)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                cardIcon
                Spacer(minLength: 2)
                Text(type.title)
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(type.subtitle)
                    .font(.caption)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var cardIcon: some View {
                Image(systemName: type.icon)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct PrimaryActionButton: View {
    let title: String
    var icon: String? = nil
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon {
                    Image(systemName: icon)
                }
                Text(title)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .foregroundStyle(.white)
            .background(
                isEnabled ? AnyShapeStyle(AppTheme.indigo) : AnyShapeStyle(Color.secondary.opacity(0.35)),
                in: RoundedRectangle(cornerRadius: 17, style: .continuous)
            )
        }
        .disabled(!isEnabled)
    }
}

struct TrainingIntro: View {
    let type: TrainingType
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: type.icon)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(AppTheme.gradient(for: type), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            Text(title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }
}

struct CompletionView: View {
    let type: TrainingType
    let title: String
    let value: String
    let detail: String
    let restart: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(AppTheme.gradient(for: type))
                        .frame(width: 88, height: 88)
                    Image(systemName: "checkmark")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(spacing: 7) {
                    Text(title)
                        .font(.title2.bold())
                    Text(value)
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundStyle(AppTheme.indigo)
                        .minimumScaleFactor(0.7)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 10) {
                    PrimaryActionButton(title: "再来一次", icon: "arrow.clockwise", action: restart)
                    Button("返回训练首页") { dismiss() }
                        .font(.subheadline.weight(.semibold))
                        .frame(height: 44)
                }
            }
            .padding(26)
            .cardStyle()
            .padding(20)
            .accessibilityElement(children: .contain)
        }
        .scrollIndicators(.hidden)
    }
}

struct MetricChip: View {
    let value: String
    let label: String
    var icon: String? = nil

    var body: some View {
        VStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.indigo)
            }
            Text(value)
                .font(.headline.monospacedDigit())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct AdaptiveMetricRow<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 10))
        layout { content }
    }
}

struct PageBackground: View {
    var body: some View {
        Color(uiColor: .systemGroupedBackground)
            .ignoresSafeArea()
    }
}

func clockString(_ seconds: TimeInterval) -> String {
    let safe = max(0, Int(ceil(seconds)))
    return String(format: "%02d:%02d", safe / 60, safe % 60)
}
