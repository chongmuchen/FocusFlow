import Foundation

struct TrainingSession: Identifiable, Codable, Equatable {
    let id: UUID
    let type: TrainingType
    let startedAt: Date
    let completedAt: Date
    let duration: TimeInterval
    let completed: Bool
    let score: Double?
    let accuracy: Double?
    let summary: String

    init(
        id: UUID = UUID(),
        type: TrainingType,
        startedAt: Date = Date(),
        completedAt: Date = Date(),
        duration: TimeInterval,
        completed: Bool = true,
        score: Double? = nil,
        accuracy: Double? = nil,
        summary: String
    ) {
        self.id = id
        self.type = type
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.duration = max(0, duration)
        self.completed = completed
        self.score = score
        self.accuracy = accuracy.map { min(max($0, 0), 1) }
        self.summary = summary
    }

    private enum CodingKeys: String, CodingKey {
        case id, type, startedAt, completedAt, duration, completed, score, accuracy, summary
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        type = try container.decode(TrainingType.self, forKey: .type)
        startedAt = try container.decode(Date.self, forKey: .startedAt)
        let decodedDuration = try container.decodeIfPresent(TimeInterval.self, forKey: .duration) ?? 0
        duration = max(0, decodedDuration)
        completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)
            ?? startedAt.addingTimeInterval(duration)
        completed = try container.decodeIfPresent(Bool.self, forKey: .completed) ?? true
        score = try container.decodeIfPresent(Double.self, forKey: .score)
        accuracy = try container.decodeIfPresent(Double.self, forKey: .accuracy)
            .map { min(max($0, 0), 1) }
        summary = try container.decodeIfPresent(String.self, forKey: .summary) ?? type.title
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(type, forKey: .type)
        try container.encode(startedAt, forKey: .startedAt)
        try container.encode(completedAt, forKey: .completedAt)
        try container.encode(duration, forKey: .duration)
        try container.encode(completed, forKey: .completed)
        try container.encodeIfPresent(score, forKey: .score)
        try container.encodeIfPresent(accuracy, forKey: .accuracy)
        try container.encode(summary, forKey: .summary)
    }
}

struct DailyTraining: Identifiable {
    let date: Date
    let minutes: Double

    var id: Date { date }
}
