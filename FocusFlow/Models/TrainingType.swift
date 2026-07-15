import SwiftUI

enum TrainingType: String, Codable, CaseIterable, Identifiable {
    case deepFocus
    case breathing
    case schulte
    case stroop
    case reaction
    case memory

    var id: String { rawValue }

    var title: String {
        switch self {
        case .deepFocus: "深度专注"
        case .breathing: "呼吸专注"
        case .schulte: "舒尔特方格"
        case .stroop: "色词挑战"
        case .reaction: "节奏反应"
        case .memory: "数字记忆"
        }
    }

    var subtitle: String {
        switch self {
        case .deepFocus: "持续注意 · 5–45 分钟"
        case .breathing: "当下觉察 · 1–5 分钟"
        case .schulte: "视觉搜索 · 约 2 分钟"
        case .stroop: "抗干扰 · 约 3 分钟"
        case .reaction: "反应控制 · 约 2 分钟"
        case .memory: "工作记忆 · 约 3 分钟"
        }
    }

    var shortName: String {
        switch self {
        case .deepFocus: "专注"
        case .breathing: "呼吸"
        case .schulte: "方格"
        case .stroop: "色词"
        case .reaction: "反应"
        case .memory: "记忆"
        }
    }

    var icon: String {
        switch self {
        case .deepFocus: "timer"
        case .breathing: "wind"
        case .schulte: "square.grid.3x3.fill"
        case .stroop: "paintpalette.fill"
        case .reaction: "hand.tap.fill"
        case .memory: "number.square.fill"
        }
    }
}
