import SwiftUI

@MainActor
final class TrainingStore: ObservableObject {
    @Published private(set) var sessions: [TrainingSession] = [] {
        didSet { saveSessions() }
    }
    @Published var dailyGoalMinutes: Int {
        didSet { defaults.set(dailyGoalMinutes, forKey: Keys.dailyGoal) }
    }
    @Published var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.haptics) }
    }
    @Published var appearance: Int {
        didSet { defaults.set(appearance, forKey: Keys.appearance) }
    }
    @Published private(set) var referenceDate = Date()

    private let defaults: UserDefaults
    private let calendar: Calendar

    private enum Keys {
        static let sessions = "focusFlow.sessions.v1"
        static let dailyGoal = "focusFlow.dailyGoal"
        static let haptics = "focusFlow.haptics"
        static let appearance = "focusFlow.appearance"
    }

    init(defaults: UserDefaults = .standard, calendar: Calendar = .autoupdatingCurrent) {
        self.defaults = defaults
        self.calendar = calendar
        let storedGoal = defaults.integer(forKey: Keys.dailyGoal)
        dailyGoalMinutes = (5...120).contains(storedGoal) && storedGoal.isMultiple(of: 5) ? storedGoal : 25
        hapticsEnabled = defaults.object(forKey: Keys.haptics) as? Bool ?? true
        let storedAppearance = defaults.integer(forKey: Keys.appearance)
        appearance = (0...2).contains(storedAppearance) ? storedAppearance : 0

        guard
            let data = defaults.data(forKey: Keys.sessions),
            let decoded = Self.decodeSessions(from: data)
        else { return }
        sessions = decoded.sorted { $0.completedAt > $1.completedAt }
    }

    var preferredColorScheme: ColorScheme? {
        switch appearance {
        case 1: .light
        case 2: .dark
        default: nil
        }
    }

    var todayMinutes: Double {
        duration(on: referenceDate) / 60
    }

    var todayProgress: Double {
        min(todayMinutes / Double(max(dailyGoalMinutes, 1)), 1)
    }

    var totalMinutes: Int {
        Int(sessions.filter(\.completed).reduce(0) { $0 + $1.duration } / 60)
    }

    var completedCount: Int {
        sessions.filter(\.completed).count
    }

    var streak: Int {
        let activeDays = Set(sessions.filter(\.completed).map { calendar.startOfDay(for: $0.completedAt) })
        guard !activeDays.isEmpty else { return 0 }

        var cursor = calendar.startOfDay(for: referenceDate)
        if !activeDays.contains(cursor), let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) {
            cursor = yesterday
        }

        var value = 0
        while activeDays.contains(cursor) {
            value += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return value
    }

    var lastSevenDays: [DailyTraining] {
        let today = calendar.startOfDay(for: referenceDate)
        return (0..<7).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return DailyTraining(date: day, minutes: duration(on: day) / 60)
        }
    }

    func add(_ session: TrainingSession) {
        guard !sessions.contains(where: { $0.id == session.id }) else { return }
        sessions.append(session)
        sessions.sort { $0.completedAt > $1.completedAt }
        if sessions.count > 2_000 {
            sessions.removeLast(sessions.count - 2_000)
        }
    }

    func refreshDate() {
        referenceDate = Date()
    }

    func clearHistory() {
        sessions.removeAll()
    }

    func sessions(for type: TrainingType) -> [TrainingSession] {
        sessions.filter { $0.type == type }
    }

    private func duration(on day: Date) -> TimeInterval {
        sessions
            .filter { $0.completed && calendar.isDate($0.completedAt, inSameDayAs: day) }
            .reduce(0) { $0 + $1.duration }
    }

    private func saveSessions() {
        guard let data = try? JSONEncoder().encode(sessions) else { return }
        defaults.set(data, forKey: Keys.sessions)
    }

    private static func decodeSessions(from data: Data) -> [TrainingSession]? {
        let decoder = JSONDecoder()
        if let sessions = try? decoder.decode([TrainingSession].self, from: data) {
            return sessions
        }

        guard let rawItems = try? JSONSerialization.jsonObject(with: data) as? [Any] else {
            return nil
        }
        let recovered = rawItems.compactMap { item -> TrainingSession? in
            guard
                JSONSerialization.isValidJSONObject(item),
                let itemData = try? JSONSerialization.data(withJSONObject: item)
            else { return nil }
            return try? decoder.decode(TrainingSession.self, from: itemData)
        }
        return recovered.isEmpty && !rawItems.isEmpty ? nil : recovered
    }
}
