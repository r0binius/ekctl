import ArgumentParser

enum Priority: String, CaseIterable, Codable, ExpressibleByArgument {
    case none, low, medium, high

    // EventKit: 0 = none, 1–4 = high, 5 = medium, 6–9 = low.
    var ekValue: Int {
        switch self {
        case .none: 0
        case .low: 9
        case .medium: 5
        case .high: 1
        }
    }

    init(ekValue: Int) {
        switch ekValue {
        case 1...4: self = .high
        case 5: self = .medium
        case 6...9: self = .low
        default: self = .none
        }
    }
}
