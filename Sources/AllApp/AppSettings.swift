import Foundation

/// Режим отображения приложений в окне лончера.
enum ViewMode: String, CaseIterable {
    case list
    case grid
}

/// Ключи UserDefaults и значения по умолчанию настроек.
enum AppSettings {
    static let viewModeKey = "viewMode"
    static let gridColumnsKey = "gridColumns"
    /// Список категорий и ручные привязки приложений к категориям
    /// (JSON в UserDefaults).
    static let categoriesKey = "categories"
    static let categoryAssignmentsKey = "categoryAssignments"
    /// Имя автосохранения кадра окна: последний размер и позиция восстанавливаются
    /// после перезапуска (механизм setFrameAutosaveName у NSWindow).
    static let windowFrameKey = "AllAppMainWindowFrame"

    static let defaultGridColumns = 5
    static let minGridColumns = 2
    static let maxGridColumns = 8
}
