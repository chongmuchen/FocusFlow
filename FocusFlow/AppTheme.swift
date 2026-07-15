import SwiftUI

enum AppTheme {
    static let indigo = Color(red: 0.32, green: 0.30, blue: 0.78)
    static let mint = Color(red: 0.24, green: 0.72, blue: 0.64)
    static let sky = Color(red: 0.31, green: 0.61, blue: 0.90)
    static let coral = Color(red: 0.92, green: 0.47, blue: 0.43)
    static let amber = Color(red: 0.94, green: 0.64, blue: 0.28)
    static let purple = Color(red: 0.62, green: 0.38, blue: 0.82)

    static let pageBackground = LinearGradient(
        colors: [
            Color(red: 0.96, green: 0.97, blue: 1.0),
            Color(red: 0.94, green: 0.98, blue: 0.97)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func gradient(for type: TrainingType) -> LinearGradient {
        switch type {
        case .deepFocus:
            return LinearGradient(colors: [indigo, purple], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .breathing:
            return LinearGradient(colors: [Color(red: 0.10, green: 0.52, blue: 0.47), Color(red: 0.18, green: 0.44, blue: 0.72)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .schulte:
            return LinearGradient(colors: [Color(red: 0.18, green: 0.47, blue: 0.76), indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .stroop:
            return LinearGradient(colors: [Color(red: 0.73, green: 0.24, blue: 0.22), Color(red: 0.76, green: 0.39, blue: 0.10)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .reaction:
            return LinearGradient(colors: [Color(red: 0.08, green: 0.49, blue: 0.40), Color(red: 0.08, green: 0.40, blue: 0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .memory:
            return LinearGradient(colors: [purple, indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

extension View {
    func cardStyle() -> some View {
        self
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(.white.opacity(0.55), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.06), radius: 20, y: 8)
    }
}
