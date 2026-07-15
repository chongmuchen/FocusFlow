import XCTest
@testable import FocusFlow

final class TrainingStoreTests: XCTestCase {
    func testSessionsStaySortedAndDuplicateIDsAreIgnored() async {
        await MainActor.run {
            let (defaults, suite) = makeDefaults()
            defer { defaults.removePersistentDomain(forName: suite) }
            let store = TrainingStore(defaults: defaults)
            let id = UUID()
            let older = TrainingSession(
                id: id,
                type: .schulte,
                startedAt: Date(timeIntervalSinceNow: -120),
                completedAt: Date(timeIntervalSinceNow: -100),
                duration: 20,
                summary: "较早"
            )
            let newer = TrainingSession(
                type: .stroop,
                startedAt: Date(timeIntervalSinceNow: -40),
                completedAt: Date(timeIntervalSinceNow: -20),
                duration: 20,
                summary: "较新"
            )

            store.add(newer)
            store.add(older)
            store.add(older)

            XCTAssertEqual(store.sessions.map(\.summary), ["较新", "较早"])
        }
    }

    func testCorruptRecordDoesNotDiscardValidHistory() async throws {
        let valid = TrainingSession(type: .memory, duration: 12, summary: "有效记录")
        let validData = try JSONEncoder().encode(valid)
        let validObject = try JSONSerialization.jsonObject(with: validData)
        let mixedData = try JSONSerialization.data(withJSONObject: [validObject, ["broken": true]])

        await MainActor.run {
            let (defaults, suite) = makeDefaults()
            defer { defaults.removePersistentDomain(forName: suite) }
            defaults.set(mixedData, forKey: "focusFlow.sessions.v1")

            let store = TrainingStore(defaults: defaults)

            XCTAssertEqual(store.sessions.count, 1)
            XCTAssertEqual(store.sessions.first?.summary, "有效记录")
        }
    }

    func testInvalidSettingsFallBackToSafeDefaults() async {
        await MainActor.run {
            let (defaults, suite) = makeDefaults()
            defer { defaults.removePersistentDomain(forName: suite) }
            defaults.set(13, forKey: "focusFlow.dailyGoal")
            defaults.set(9, forKey: "focusFlow.appearance")

            let store = TrainingStore(defaults: defaults)

            XCTAssertEqual(store.dailyGoalMinutes, 25)
            XCTAssertEqual(store.appearance, 0)
        }
    }

    func testStreakUsesCompletionDayAndExcludesIncompleteSessions() async {
        await MainActor.run {
            let (defaults, suite) = makeDefaults()
            defer { defaults.removePersistentDomain(forName: suite) }
            let calendar = Calendar(identifier: .gregorian)
            let store = TrainingStore(defaults: defaults, calendar: calendar)
            let now = Date()
            let yesterday = calendar.date(byAdding: .day, value: -1, to: now)!

            store.add(TrainingSession(
                type: .deepFocus,
                startedAt: calendar.date(byAdding: .hour, value: -2, to: yesterday)!,
                completedAt: yesterday,
                duration: 1_500,
                summary: "昨天"
            ))
            store.add(TrainingSession(
                type: .breathing,
                startedAt: now,
                completedAt: now,
                duration: 180,
                summary: "今天"
            ))
            store.add(TrainingSession(
                type: .deepFocus,
                startedAt: now,
                completedAt: now,
                duration: 60,
                completed: false,
                summary: "未完成"
            ))

            XCTAssertEqual(store.streak, 2)
            XCTAssertEqual(store.completedCount, 2)
        }
    }

    @MainActor
    private func makeDefaults() -> (UserDefaults, String) {
        let suite = "FocusFlowTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return (defaults, suite)
    }
}
