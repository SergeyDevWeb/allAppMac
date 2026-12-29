import AppKit
import SwiftUI

/// Поповер настроек: режим отображения, число колонок сетки
/// и категории приложений.
struct SettingsView: View {
    @ObservedObject var store: CategoryStore
    let showAbout: () -> Void
    @AppStorage(AppSettings.viewModeKey) private var viewMode: ViewMode = .list
    @AppStorage(AppSettings.gridColumnsKey) private var gridColumns: Int = AppSettings.defaultGridColumns
    @State private var newCategoryName = ""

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
            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Категории")
                    .font(.subheadline.weight(.semibold))
                ForEach(store.categories) { category in
                    CategoryEditRow(category: category, store: store)
                }
                HStack(spacing: 6) {
                    TextField("Новая категория", text: $newCategoryName)
                        .textFieldStyle(.plain)
                        .onSubmit(addCategory)
                    Button(action: addCategory) {
                        Image(systemName: "plus.circle.fill")
                    }
                    .buttonStyle(.borderless)
                    .disabled(newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .help("Добавить категорию")
                }
            }
            Divider()

            Button("О программе…", action: showAbout)
        }
        .padding(14)
        .frame(width: 280)
    }

    private func addCategory() {
        let trimmed = newCategoryName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.addCategory(name: trimmed)
        newCategoryName = ""
    }
}

/// Строка категории в настройках: переименование и удаление.
/// Имя сохраняется при каждом непустом изменении; пустое значение
/// по Enter возвращает исходное.
private struct CategoryEditRow: View {
    let category: AppCategory
    @ObservedObject var store: CategoryStore
    @State private var draft: String

    init(category: AppCategory, store: CategoryStore) {
        self.category = category
        self.store = store
        _draft = State(initialValue: category.name)
    }

    var body: some View {
        HStack(spacing: 8) {
            TextField("Название", text: $draft)
                .textFieldStyle(.plain)
                .onChange(of: draft) { _, newValue in
                    let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        store.renameCategory(id: category.id, name: trimmed)
                    }
                }
                .onSubmit {
                    let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                    draft = trimmed.isEmpty ? category.name : trimmed
                }
            Button {
                store.removeCategory(id: category.id)
            } label: {
                Image(systemName: "trash")
                    .font(.caption)
            }
            .buttonStyle(.borderless)
            .help("Удалить категорию")
        }
    }
}

struct AboutView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pose = 0

    private static let portraitFrames: [CGImage] = {
        guard let url = Bundle.main.url(forResource: "StudioPortrait", withExtension: "jpg"),
              let data = try? Data(contentsOf: url),
              let bitmap = NSBitmapImageRep(data: data),
              let image = bitmap.cgImage else { return [] }

        let width = image.width / 2
        let height = image.height / 2
        return (0..<4).compactMap { index in
            image.cropping(to: CGRect(
                x: index % 2 * width, y: index / 2 * height,
                width: width, height: height
            ))
        }
    }()

    var body: some View {
        VStack(spacing: 10) {
            Group {
                if Self.portraitFrames.indices.contains(pose) {
                    Image(decorative: Self.portraitFrames[pose], scale: 1)
                        .resizable()
                } else {
                    Image(nsImage: NSApplication.shared.applicationIconImage)
                        .resizable()
                }
            }
            .scaledToFit()
            .frame(width: 300, height: 300)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .accessibilityHidden(true)
            .task(id: reduceMotion) {
                guard Self.portraitFrames.count == 4 else { return }
                if reduceMotion {
                    pose = 3
                    return
                }

                pose = 0
                do {
                    try await Task.sleep(for: .seconds(1.78))
                    for nextPose in 1...3 {
                        pose = nextPose
                        if nextPose < 3 {
                            try await Task.sleep(for: .milliseconds(120))
                        }
                    }
                } catch {
                    // Закрытие окна или изменение настройки отменяет анимацию.
                }
            }

            Text("AllApp")
                .font(.title2.bold())
            if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String {
                if let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                    Text("Версия \(version) (\(build))")
                        .foregroundStyle(.secondary)
                } else {
                    Text("Версия \(version)")
                        .foregroundStyle(.secondary)
                }
            }
            Text("Сергей Бреславец · Breslavets Studio")

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("История изменений")
                    .font(.headline)
                Text("0.1.0")
                    .font(.subheadline.bold())
                Text("Поиск и запуск приложений с клавиатуры, режимы списка и сетки, панель частых приложений и восстановление окна из Dock.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(20)
        .frame(width: 360)
    }
}
