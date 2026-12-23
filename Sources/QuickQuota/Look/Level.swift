import SwiftUI

/// How much is left, as a colour. The number always stands next to it, so the colour is never the only sign.
enum Level {
    case calm, low, critical

    init(percentLeft: Double) {
        // Goes by the number that people see.
        switch Int(percentLeft.rounded()) {
        case ..<10: self = .critical
        case ..<30: self = .low
        default: self = .calm
        }
    }

    var color: Color {
        switch self {
        case .calm: Color(red: 0.14, green: 0.80, blue: 0.56)
        case .low: Color(red: 0.98, green: 0.72, blue: 0.24)
        case .critical: Color(red: 1.00, green: 0.42, blue: 0.40)
        }
    }
}
