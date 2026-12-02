import Foundation

/// Driving licence category. Sections 1–39 are common; each category adds
/// four sections of its own.
enum LicenseCategory: String, CaseIterable, Identifiable, Codable {
    case a = "A", b = "B", c = "C", d = "D", e = "E", t = "T"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .a: return "A1, A"
        case .b: return "B1, B"
        case .c: return "C1, C"
        case .d: return "D1, D"
        case .e: return "BE, C1E, CE, D1E, DE"
        case .t: return "T"
        }
    }

    var subtitle: String {
        switch self {
        case .a: return "Мотоцикли, мопеди"
        case .b: return "Легкові автомобілі"
        case .c: return "Вантажівки"
        case .d: return "Автобуси"
        case .e: return "З причепом"
        case .t: return "Трамваї, тролейбуси"
        }
    }

    var symbol: String {
        switch self {
        case .a: return "bicycle"
        case .b: return "car.fill"
        case .c: return "truck.box.fill"
        case .d: return "bus.fill"
        case .e: return "car.side.rear.and.collision.and.car.side.front"
        case .t: return "tram.fill"
        }
    }

    var extraSections: ClosedRange<Int> {
        switch self {
        case .a: return 40...43
        case .b: return 44...47
        case .c: return 48...51
        case .d: return 52...55
        case .e: return 56...59
        case .t: return 60...63
        }
    }

    func includes(major: Int) -> Bool {
        (1...39).contains(major) || extraSections.contains(major)
    }
}
