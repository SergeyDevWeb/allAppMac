import Combine
import Foundation

/// Категория приложений. Категории ссылаются по стабильному идентификатору `id`:
/// переименование категории не рвёт привязки приложений к ней.
struct AppCategory: Identifiable, Codable, Hashable {
    let id: String
    var name: String
}

/// Отнесение приложений к категориям: сначала категория App Store из Spotlight
/// (kMDItemAppStoreCategoryType), затем запасные признаки — место установки
/// и идентификатор бандла.
enum AppClassifier {
    /// Идентификаторы категорий по умолчанию.
    static let dev = "dev"
    static let utilities = "utilities"
    static let work = "work"
    static let media = "media"
    static let games = "games"
    static let social = "social"
    static let education = "education"
    static let health = "health"
    static let system = "system"

    /// Соответствие категорий App Store (public.app-category.*)
    /// идентификаторам категорий по умолчанию.
    static let appStoreCategoryMap: [String: String] = [
        "public.app-category.developer-tools": dev,
        "public.app-category.utilities": utilities,
        "public.app-category.productivity": work,
        "public.app-category.business": work,
        "public.app-category.finance": work,
        "public.app-category.video": media,
        "public.app-category.music": media,
        "public.app-category.photography": media,
        "public.app-category.entertainment": media,
        "public.app-category.games": games,
        "public.app-category.board-games": games,
        "public.app-category.social-networking": social,
        "public.app-category.news": social,
        "public.app-category.education": education,
        "public.app-category.reference": education,
        "public.app-category.books": education,
        "public.app-category.healthcare-fitness": health,
        "public.app-category.medical": health,
        "public.app-category.lifestyle": health,
    ]

    /// Запасная классификация без данных Spotlight: папка Utilities —
    /// утилиты, системное приложение Apple — системные. Если категория
    /// распознать не удалось — nil (приложение останется «Без категории»).
    static func fallback(app: AppInfo) -> String? {
        if app.url.path.contains("/Applications/Utilities/") {
            return utilities
        }
        if app.bundleId.hasPrefix("com.apple.") {
            return system
        }
        return nil
    }
}

/// Хранилище категорий и ручных привязок приложений к категориям
/// (UserDefaults). Порядок определения категории приложения:
/// ручная привязка → категория Spotlight → запасные признаки.
/// Если ничего не подошло, категория отсутствует («Без категории»).
final class CategoryStore: ObservableObject {
    /// Набор категорий по умолчанию при первом запуске.
    static let defaultCategories: [AppCategory] = [
        AppCategory(id: AppClassifier.dev, name: "Разработка"),
        AppCategory(id: AppClassifier.utilities, name: "Утилиты"),
        AppCategory(id: AppClassifier.work, name: "Работа"),
        AppCategory(id: AppClassifier.media, name: "Медиа"),
        AppCategory(id: AppClassifier.games, name: "Игры"),
        AppCategory(id: AppClassifier.social, name: "Общение"),
        AppCategory(id: AppClassifier.education, name: "Обучение"),
        AppCategory(id: AppClassifier.health, name: "Здоровье"),
        AppCategory(id: AppClassifier.system, name: "Системные"),
    ]

    @Published private(set) var categories: [AppCategory]
    /// Ручные привязки: идентификатор бандла → идентификатор категории.
    /// Перекрывают автоматическую классификацию.
    @Published private(set) var manualAssignments: [String: String]
    /// Категории App Store из Spotlight: идентификатор бандла →
    /// public.app-category.*. Заполняются в рантайме, не сохраняются.
    @Published private(set) var spotlightCategories: [String: String] = [:]

    private let defaults: UserDefaults
    private var spotlightFetched = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: AppSettings.categoriesKey),
           let saved = try? JSONDecoder().decode([AppCategory].self, from: data) {
            categories = saved
        } else {
            categories = Self.defaultCategories
        }
        if let data = defaults.data(forKey: AppSettings.categoryAssignmentsKey),
           let saved = try? JSONDecoder().decode([String: String].self, from: data) {
            manualAssignments = saved
        } else {
            manualAssignments = [:]
        }
        // При первом запуске сохраняем набор по умолчанию, чтобы намеренно
        // пустой список категорий не считался «данных нет» и не засевался заново.
        if defaults.data(forKey: AppSettings.categoriesKey) == nil {
            saveCategories()
        }
    }

    /// Категория по идентификатору.
    func category(id: String) -> AppCategory? {
        categories.first { $0.id == id }
    }

    /// Ручная привязка приложения (по идентификатору бандла).
    func manualAssignment(for app: AppInfo) -> String? {
        guard !app.bundleId.isEmpty else { return nil }
        return manualAssignments[app.bundleId]
    }

    /// Итоговая категория приложения: ручная привязка важнее автоматической.
    func resolvedCategory(for app: AppInfo) -> AppCategory? {
        if let id = manualAssignment(for: app), let category = category(id: id) {
            return category
        }
        if !app.bundleId.isEmpty, let raw = spotlightCategories[app.bundleId] {
            if let id = AppClassifier.appStoreCategoryMap[raw] {
                // Категория App Store известна: если целевую категорию удалили,
                // приложение остаётся «Без категории», фолбэк не помогает.
                return category(id: id)
            }
            // Категория App Store нам не знакома — пробуем запасные признаки.
        }
        if let id = AppClassifier.fallback(app: app), let category = category(id: id) {
            return category
        }
        return nil
    }

    /// Ставит ручную привязку; nil снимает её и возвращает приложение
    /// к автоматической классификации.
    func setManualCategory(_ categoryId: String?, for app: AppInfo) {
        guard !app.bundleId.isEmpty else { return }
        if let categoryId {
            manualAssignments[app.bundleId] = categoryId
        } else {
            manualAssignments.removeValue(forKey: app.bundleId)
        }
        saveAssignments()
    }

    func addCategory(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        categories.append(AppCategory(id: UUID().uuidString, name: trimmed))
        saveCategories()
    }

    func renameCategory(id: String, name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = categories.firstIndex(where: { $0.id == id }),
              categories[index].name != trimmed else { return }
        categories[index].name = trimmed
        saveCategories()
    }

    /// Удаляет категорию вместе с ручными привязками к ней: приложения
    /// возвращаются к автоматической классификации или «Без категории».
    func removeCategory(id: String) {
        categories.removeAll { $0.id == id }
        manualAssignments = manualAssignments.filter { $0.value != id }
        saveCategories()
        saveAssignments()
    }

    /// Обновляет кэш категорий Spotlight (доставляется в главной очереди).
    func updateSpotlightCategories(_ map: [String: String]) {
        spotlightCategories = map
    }

    /// Запускает чтение категорий App Store из Spotlight. Выполняется
    /// один раз за запуск; результат применяется через @Published.
    func refreshSpotlightCategories() {
        guard !spotlightFetched else { return }
        spotlightFetched = true
        SpotlightCategories.fetch { [weak self] result in
            self?.updateSpotlightCategories(result)
        }
    }

    private func saveCategories() {
        if let data = try? JSONEncoder().encode(categories) {
            defaults.set(data, forKey: AppSettings.categoriesKey)
        }
    }

    private func saveAssignments() {
        if let data = try? JSONEncoder().encode(manualAssignments) {
            defaults.set(data, forKey: AppSettings.categoryAssignmentsKey)
        }
    }
}
