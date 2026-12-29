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

    static let defaultGridColumns = 5
    static let minGridColumns = 2
    static let maxGridColumns = 8
}
