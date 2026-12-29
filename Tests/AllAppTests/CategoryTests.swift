import Foundation
import Testing
@testable import AllApp

private func makeApp(_ path: String, bundleId: String = "") -> AppInfo {
    AppInfo(
        id: path,
        name: URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent,
        url: URL(fileURLWithPath: path),
        bundleId: bundleId
    )
}

@Test func defaultCategoriesSeededOnFirstLaunch() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    #expect(store.categories.count == 9)
    #expect(store.categories.map(\.id) == [
        AppClassifier.dev, AppClassifier.utilities, AppClassifier.work, AppClassifier.media,
        AppClassifier.games, AppClassifier.social, AppClassifier.education, AppClassifier.health,
        AppClassifier.system,
    ])
    #expect(store.categories.first { $0.id == AppClassifier.dev }?.name == "Разработка")
}

@Test func categoriesAndAssignmentsRoundTrip() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    store.addCategory(name: "Загрузки")
    let custom = store.categories.first { $0.name == "Загрузки" }!
    let app = makeApp("/Applications/Steam.app", bundleId: "com.valvesoftware.steam")
    store.setManualCategory(custom.id, for: app)

    let reopened = CategoryStore(defaults: defaults)
    #expect(reopened.categories.contains { $0.name == "Загрузки" })
    #expect(reopened.manualAssignment(for: app) == custom.id)
    #expect(reopened.resolvedCategory(for: app)?.id == custom.id)
}

@Test func emptyCategoryListDoesNotReseed() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    for category in store.categories {
        store.removeCategory(id: category.id)
    }
    #expect(store.categories.isEmpty)

    // Пустой список — осознанное состояние, а не «первый запуск»: не засееваем заново.
    let reopened = CategoryStore(defaults: defaults)
    #expect(reopened.categories.isEmpty)
}

@Test func spotlightCategoryMapsToDefault() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    let vlc = makeApp("/Applications/VLC.app", bundleId: "org.videolan.vlc")
    store.updateSpotlightCategories(["org.videolan.vlc": "public.app-category.video"])
    #expect(store.resolvedCategory(for: vlc)?.id == AppClassifier.media)
}

@Test func manualAssignmentWinsOverSpotlight() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    let app = makeApp("/Applications/Google Chrome.app", bundleId: "com.google.Chrome")
    store.updateSpotlightCategories(["com.google.Chrome": "public.app-category.utilities"])
    #expect(store.resolvedCategory(for: app)?.id == AppClassifier.utilities)

    store.setManualCategory(AppClassifier.games, for: app)
    #expect(store.resolvedCategory(for: app)?.id == AppClassifier.games)

    store.setManualCategory(nil, for: app)
    #expect(store.resolvedCategory(for: app)?.id == AppClassifier.utilities)
}

@Test func unknownSpotlightCategoryFallsBack() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    let calculator = makeApp("/System/Applications/Calculator.app", bundleId: "com.apple.calculator")
    // Категория spotlight нам не знакома — вступает в силу запасной признак.
    store.updateSpotlightCategories(["com.apple.calculator": "public.app-category.mars"])
    #expect(store.resolvedCategory(for: calculator)?.id == AppClassifier.system)
}

@Test func removedTargetCategoryMeansUncategorized() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    let mail = makeApp("/System/Applications/Mail.app", bundleId: "com.apple.mail")
    store.updateSpotlightCategories(["com.apple.mail": "public.app-category.productivity"])
    #expect(store.resolvedCategory(for: mail)?.id == AppClassifier.work)

    // Целевую категорию удалили: приложение остаётся «Без категории» —
    // удаление должно уважаться, фолбэк не подтягивает.
    store.removeCategory(id: AppClassifier.work)
    #expect(store.resolvedCategory(for: mail) == nil)
}

@Test func utilitiesFolderFallback() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    let diskUtility = makeApp("/System/Applications/Utilities/Disk Utility.app", bundleId: "com.apple.DiskUtility")
    #expect(store.resolvedCategory(for: diskUtility)?.id == AppClassifier.utilities)

    let legacy = makeApp("/Applications/Utilities/Audio MIDI Setup.app", bundleId: "com.apple.audio")
    #expect(store.resolvedCategory(for: legacy)?.id == AppClassifier.utilities)
}

@Test func unrecognizedAppHasNoCategory() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    let steam = makeApp("/Applications/Steam.app", bundleId: "com.valvesoftware.steam")
    #expect(store.resolvedCategory(for: steam) == nil)
}

@Test func removedCategoryClearsManualAssignments() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    let steam = makeApp("/Applications/Steam.app", bundleId: "com.valvesoftware.steam")
    store.setManualCategory(AppClassifier.games, for: steam)
    store.removeCategory(id: AppClassifier.games)
    #expect(store.manualAssignment(for: steam) == nil)
    #expect(store.resolvedCategory(for: steam) == nil)
}

@Test func renameKeepsAssignmentsWorking() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    let app = makeApp("/System/Applications/Calculator.app", bundleId: "com.apple.calculator")
    store.renameCategory(id: AppClassifier.system, name: "Системные инструменты")
    store.setManualCategory(AppClassifier.system, for: app)
    #expect(store.resolvedCategory(for: app)?.name == "Системные инструменты")

    // Привязки хранятся по id категории: переименование их не рвёт.
    let reopened = CategoryStore(defaults: defaults)
    #expect(reopened.resolvedCategory(for: app)?.name == "Системные инструменты")
}

@Test func appWithoutBundleIdCannotBeAssignedManually() {
    let suiteName = "CategoryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    let store = CategoryStore(defaults: defaults)
    let app = makeApp("/Applications/HomeLabTest.app")
    store.setManualCategory(AppClassifier.games, for: app)
    #expect(store.manualAssignment(for: app) == nil)
    #expect(store.resolvedCategory(for: app) == nil)
}
