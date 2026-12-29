import Foundation

/// Одноразовое чтение категорий приложений из индекса Spotlight.
/// Используется атрибут kMDItemAppStoreCategoryType — категория App Store
/// вида public.app-category.utilities.
enum SpotlightCategories {
    /// Ищет все .app-бандлы в индексе Spotlight и собирает пары
    /// «идентификатор бандла → категория App Store». Если Spotlight
    /// недоступен, возвращает пустой словарь. Результат доставляется
    /// в главной очереди.
    static func fetch(completion: @escaping ([String: String]) -> Void) {
        let query = NSMetadataQuery()
        query.searchScopes = [NSMetadataQueryLocalComputerScope]
        query.predicate = NSPredicate(format: "kMDItemContentType == %@", "com.apple.application-bundle")

        var finished = false
        var token: NSObjectProtocol?

        func finish() {
            guard !finished else { return }
            finished = true
            if let token {
                NotificationCenter.default.removeObserver(token)
            }
            var result: [String: String] = [:]
            for index in 0..<query.resultCount {
                guard let item = query.result(at: index) as? NSMetadataItem,
                      let bundleId = item.value(forAttribute: "kMDItemCFBundleIdentifier") as? String,
                      !bundleId.isEmpty,
                      let category = item.value(forAttribute: "kMDItemAppStoreCategoryType") as? String
                else { continue }
                result[bundleId] = category
            }
            query.stop()
            completion(result)
        }

        token = NotificationCenter.default.addObserver(
            forName: .NSMetadataQueryDidFinishGathering,
            object: query,
            queue: .main
        ) { _ in
            finish()
        }

        // Страховка: если индекс не ответит, завершаемся с тем, что есть,
        // чтобы интерфейс не ждал вечно.
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
            finish()
        }

        query.start()
    }
}
