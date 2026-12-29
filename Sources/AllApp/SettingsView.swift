import SwiftUI

/// Поповер настроек: режим отображения и число колонок сетки.
struct SettingsView: View {
    @AppStorage(AppSettings.viewModeKey) private var viewMode: ViewMode = .list
    @AppStorage(AppSettings.gridColumnsKey) private var gridColumns: Int = AppSettings.defaultGridColumns

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Настройки")
                .font(.headline)

            Picker("Вид", selection: $viewMode) {
                Text("Список").tag(ViewMode.list)
                Text("Сетка").tag(ViewMode.grid)
            }
            .pickerStyle(.segmented)

            if viewMode == .grid {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Колонок сетки: \(gridColumns)")
                    Slider(
                        value: Binding(
                            get: { Double(gridColumns) },
                            set: { gridColumns = Int($0.rounded()) }
                        ),
                        in: Double(AppSettings.minGridColumns)...Double(AppSettings.maxGridColumns),
                        step: 1
                    )
                }
            }
        }
        .padding(14)
        .frame(width: 280)
    }
}
