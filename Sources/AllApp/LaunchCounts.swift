import Foundation

/// Счётчики запусков приложений по пути, хранятся в UserDefaults.
/// По ним строится верхняя полоса панели — наиболее часто вызываемые приложения.
enum LaunchCounts {
    static let storageKey = "launchCounts"

    /// Загружает словарь «путь приложения — число запусков».
    /// Значения проходят через NSNumber: словарь, записанный извне (например,
    /// утилитой defaults), не всегда бриджится в [String: Int] напрямую.
    static func load(from defaults: UserDefaults = .standard) -> [String: Int] {
        guard let raw = defaults.dictionary(forKey: storageKey) else { return [:] }
        var counts: [String: Int] = [:]
        for (key, value) in raw {
            if let number = value as? NSNumber {
                counts[key] = number.intValue
            }
        }
        return counts
    }

    /// Сохраняет словарь счётчиков.
    static func save(_ counts: [String: Int], to defaults: UserDefaults = .standard) {
        defaults.set(counts, forKey: storageKey)
    }

    /// Наиболее часто запускаемые приложения: только установленные сейчас,
    /// по убыванию числа запусков; при равенстве — по имени. Не больше `limit`.
    static func topApps(
        apps: [AppInfo],
        counts: [String: Int],
        limit: Int
    ) -> [AppInfo] {
        apps
            .filter { (counts[$0.id] ?? 0) > 0 }
            .sorted { lhs, rhs in
                let left = counts[lhs.id] ?? 0
                let right = counts[rhs.id] ?? 0
                if left != right { return left > right }
                return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
            }
            .prefix(limit)
            .map { $0 }
    }
}