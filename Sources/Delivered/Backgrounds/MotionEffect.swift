import Foundation

/// The live looks. All motion is drawn locally with Canvas — no video files,
/// no network, no assets — and every effect targets 60 fps with a handful of
/// batched draws per frame.
enum MotionEffect: String, CaseIterable, Codable, Identifiable, Hashable {
    case snowfall
    case starfield
    case aurora
    case rain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .snowfall: return "Snowfall"
        case .starfield: return "Starfield"
        case .aurora: return "Aurora"
        case .rain: return "Rain"
        }
    }

    /// A gentle nudge in the picker: seasonal looks float to the top and get
    /// an "In season" note. Nothing is ever hidden.
    static func seasonal(on date: Date = Date(), calendar: Calendar = .current) -> [MotionEffect] {
        switch calendar.component(.month, from: date) {
        case 12, 1, 2:
            return [.snowfall]
        case 9, 10, 11:
            return [.rain]
        default:
            return []
        }
    }

    static func ordered(on date: Date = Date(), calendar: Calendar = .current) -> [MotionEffect] {
        let seasonal = seasonal(on: date, calendar: calendar)
        return seasonal + allCases.filter { !seasonal.contains($0) }
    }

    static func isInSeason(_ effect: MotionEffect, on date: Date = Date(), calendar: Calendar = .current) -> Bool {
        seasonal(on: date, calendar: calendar).contains(effect)
    }
}
