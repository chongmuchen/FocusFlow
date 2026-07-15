import Charts
import SwiftUI

struct TrainingProgressView: View {
    @EnvironmentObject private var store: TrainingStore

    var body: some View {
        ZStack {
            PageBackground()

            ScrollView {
                VStack(spacing: 20) {
                    overview
                    weeklyChart
                    modeSummary
                    recentSessions
                }
                .padding(18)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("训练记录")
    }

    private var overview: some View {
        AdaptiveMetricRow {
            MetricChip(value: "\(store.streak)", label: "连续天数", icon: "flame.fill")
            MetricChip(value: "\(store.totalMinutes)", label: "累计分钟", icon: "clock.fill")
            MetricChip(value: "\(store.completedCount)", label: "完成次数", icon: "checkmark.circle.fill")
        }
        .padding(14)
        .cardStyle()
    }

    private var weeklyChart: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("近 7 天")
                        .font(.headline)
                    Text("每天的一点积累，都算数")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(Int(store.lastSevenDays.reduce(0) { $0 + $1.minutes })) 分钟")
                    .font(.subheadline.bold())
                    .foregroundStyle(AppTheme.indigo)
            }

            Chart(store.lastSevenDays) { item in
                BarMark(
                    x: .value("日期", item.date, unit: .day),
                    y: .value("分钟", item.minutes)
                )
                .foregroundStyle(
                    LinearGradient(colors: [AppTheme.indigo, AppTheme.mint], startPoint: .bottom, endPoint: .top)
                )
                .cornerRadius(5)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { value in
                    AxisValueLabel(format: .dateTime.weekday(.narrow))
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading)
            }
            .frame(height: 180)
            .accessibilityLabel("近七天训练时长图表")
        }
        .padding(18)
        .cardStyle()
    }

    private var modeSummary: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("训练分布")
                .font(.headline)

            ForEach(TrainingType.allCases) { type in
                let count = store.sessions(for: type).filter(\.completed).count
                HStack(spacing: 12) {
                    Image(systemName: type.icon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(AppTheme.gradient(for: type), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    Text(type.title)
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Text("\(count) 次")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(18)
        .cardStyle()
    }

    private var recentSessions: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("最近训练")
                .font(.headline)

            if store.sessions.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.system(size: 30))
                        .foregroundStyle(AppTheme.indigo.opacity(0.65))
                    Text("从第一次训练开始，看见自己的变化")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
            } else {
                ForEach(Array(store.sessions.prefix(12).enumerated()), id: \.element.id) { index, session in
                    SessionRow(session: session)
                    if index < min(store.sessions.count, 12) - 1 {
                        Divider().padding(.leading, 48)
                    }
                }
            }
        }
        .padding(18)
        .cardStyle()
    }
}

private struct SessionRow: View {
    let session: TrainingSession

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: session.type.icon)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(AppTheme.gradient(for: session.type), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(session.type.title)
                    .font(.subheadline.weight(.semibold))
                Text(session.startedAt, format: .dateTime.month().day().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(session.summary)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                Text(durationLabel)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var durationLabel: String {
        if session.duration >= 60 {
            return "\(Int(session.duration / 60)) 分钟"
        }
        return "\(Int(session.duration)) 秒"
    }
}
