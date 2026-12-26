import Foundation

/// The living backgrounds. All motion is drawn locally with Canvas —
/// no video files, no network, no assets.
enum MotionEffect: String, CaseIterable, Codable, Identifiable, Hashable {
    case snowfall
    case embers
    case fireflies
    case starfield
    case aurora
    case petals
    case bokeh
    case rain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .snowfall: return "Snowfall"
        case .embers: return "Embers"
        case .fireflies: return "Fireflies"
        case .starfield: return "Starfield"
        case .aurora: return "Aurora"
        case .petals: return "Petals"
        case .bokeh: return "Bokeh"
        case .rain: return "Rain"
        }
    }

    /// A gentle nudge in the picker: seasonal effects float to the top
    /// and get a small "In season" badge. Nothing is ever hidden.
    static func seasonal(on date: Date = Date(), calendar: Calendar = .current) -> [MotionEffect] {
        switch calendar.component(.month, from: date) {
        case 12, 1, 2:
            return [.snowfall, .embers]
        case 3, 4, 5:
            return [.petals]
        case 6, 7, 8:
            return [.fireflies]
        default:
            return [.rain]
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
