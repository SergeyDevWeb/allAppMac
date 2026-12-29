import SwiftUI
import AppKit

struct ContentView: View {
    @State private var apps: [AppInfo] = []
    @State private var query = ""
    @State private var showSettings = false
    @State private var selection: Int? = nil
    @State private var keyboardMonitor: Any? = nil
    @State private var windowBox = WindowBox()
    @FocusState private var searchFocused: Bool
    @AppStorage(AppSettings.viewModeKey) private var viewMode: ViewMode = .list
    @AppStorage(AppSettings.gridColumnsKey) private var gridColumns: Int = AppSettings.defaultGridColumns

    private var filtered: [AppInfo] {
        FuzzySearch.rank(apps: apps, query: query)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TextField("Поиск приложений…", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .focused($searchFocused)

                Button {
                    showSettings.toggle()
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .help("Настройки")
                .popover(isPresented: $showSettings, arrowEdge: .bottom) {
                    SettingsView()
                }
            }
            .padding(10)

            Divider()

            switch viewMode {
            case .list:
                ScrollViewReader { proxy in
                    List {
                        ForEach(Array(filtered.enumerated()), id: \.element.id) { index, app in
                            AppRow(app: app)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    selection = index
                                    launch(app)
                                }
                                .listRowBackground(
                                    index == selection
                                        ? Color.accentColor.opacity(0.25)
                                        : Color.clear
                                )
                        }
                    }
                    .listStyle(.plain)
                    .onChange(of: selection) { _, newIndex in
                        if let index = newIndex, filtered.indices.contains(index) {
                            proxy.scrollTo(filtered[index].id)
                        }
                    }
                }
            case .grid:
                AppGridView(apps: filtered, columns: gridColumns, selection: $selection, onTap: launch)
            }
        }
        .background(WindowCapture(box: windowBox))
        .onChange(of: query) { _, _ in
            // После изменения запроса выбираем первый элемент отфильтрованного списка.
            selection = filtered.isEmpty ? nil : 0
        }
        .onAppear {
            apps = AppScanner.scan()
            searchFocused = true
            selection = filtered.isEmpty ? nil : 0
            if keyboardMonitor == nil {
                keyboardMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    self.handleKeyDown(event)
                }
            }
        }
        .onDisappear {
            if let monitor = keyboardMonitor {
                NSEvent.removeMonitor(monitor)
                keyboardMonitor = nil
            }
        }
    }

    private func launch(_ app: AppInfo) {
        NSWorkspace.shared.openApplication(
            at: app.url,
            configuration: NSWorkspace.OpenConfiguration()
        ) { _, error in
            if let error {
                NSLog("AllApp: запуск \(app.name) не удался: \(error.localizedDescription)")
            }
        }
    }

    /// Обработка keyDown для навигации. Возвращает nil, если событие поглощено,
    /// и само событие — если передано дальше в responder chain.
    private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        // Реагируем только на события своего окна (окон может быть несколько).
        if let own = windowBox.window, let target = event.window, target !== own {
            return event
        }
        // Не мешаем поповеру настроек: там стрелки должны работать со слайдером.
        guard !showSettings else { return event }
        // Не перехватываем комбинации с Cmd/Option/Control.
        let modifiers = event.modifierFlags
        if modifiers.contains(.command) || modifiers.contains(.option) || modifiers.contains(.control) {
            return event
        }

        switch event.keyCode {
        case KeyCode.upArrow:
            selection = ListSelection.moved(from: selection, by: -1, count: filtered.count)
            return nil
        case KeyCode.downArrow:
            selection = ListSelection.moved(from: selection, by: 1, count: filtered.count)
            return nil
        case KeyCode.returnKey, KeyCode.keypadEnter:
            launchSelected()
            return nil
        case KeyCode.escape:
            query = ""
            return nil
        default:
            return event
        }
    }

    private func launchSelected() {
        guard let index = selection, filtered.indices.contains(index) else { return }
        launch(filtered[index])
    }
}

struct AppRow: View {
    let app: AppInfo

    var body: some View {
        HStack(spacing: 10) {
            AppIconView(path: app.url.path, size: 28)
            Text(app.name)
            Spacer()
        }
        .padding(.vertical, 2)
    }
}

/// Иконка приложения с асинхронной загрузкой и переиспользованием из кэша.
/// `.task(id: path)` гарантирует верную иконку после переиспользования строки:
/// при смене пути старая иконка убирается и загружается новая.
struct AppIconView: View {
    let path: String
    let size: CGFloat
    @State private var image: NSImage?

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
            } else {
                Color.clear
            }
        }
        .frame(width: size, height: size)
        .task(id: path) {
            // Иконка из кэша показывается сразу — без мерцания при прокрутке
            // и фильтрации списка.
            if let cached = IconCache.shared.cachedImage(for: path) {
                image = cached
                return
            }
            // Пока идёт загрузка, не показываем иконку прежнего приложения.
            image = nil
            let loaded = await IconCache.shared.image(for: path)
            // Задачу могли отменить из-за переиспользования строки —
            // не перезаписываем уже показанную иконку.
            if !Task.isCancelled {
                image = loaded
            }
        }
    }
}

/// Режим сетки: плитки с иконкой и названием.
struct AppGridView: View {
    let apps: [AppInfo]
    let columns: Int
    @Binding var selection: Int?
    let onTap: (AppInfo) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns),
                    spacing: 18
                ) {
                    ForEach(Array(apps.enumerated()), id: \.element.id) { index, app in
                        AppTile(app: app, isSelected: index == selection)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                selection = index
                                onTap(app)
                            }
                    }
                }
                .padding(14)
            }
            .onChange(of: selection) { _, newIndex in
                if let index = newIndex, apps.indices.contains(index) {
                    proxy.scrollTo(apps[index].id)
                }
            }
        }
    }
}

struct AppTile: View {
    let app: AppInfo
    var isSelected: Bool = false

    var body: some View {
        VStack(spacing: 6) {
            AppIconView(path: app.url.path, size: 48)
            Text(app.name)
                .font(.caption)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color.accentColor.opacity(0.25) : Color.clear)
        )
    }
}

/// Перемещение выделения по списку стрелками клавиатуры.
enum ListSelection {
    /// Новый индекс выделения после сдвига на `delta` позиций (вниз — положительно,
    /// вверх — отрицательно). Для пустого списка возвращает nil; результат ограничен
    /// границами списка. Если выделения не было, вниз выбирает первый элемент,
    /// вверх — последний.
    static func moved(from selection: Int?, by delta: Int, count: Int) -> Int? {
        guard count > 0 else { return nil }
        let current = selection ?? (delta >= 0 ? -1 : count)
        return min(max(current + delta, 0), count - 1)
    }
}

/// Виртуальные коды клавиш (ANSI) для обрабатываемых клавиш.
private enum KeyCode {
    static let upArrow: UInt16 = 126
    static let downArrow: UInt16 = 125
    static let returnKey: UInt16 = 36
    static let keypadEnter: UInt16 = 76
    static let escape: UInt16 = 53
}

/// Держит слабую ссылку на окно, в котором находится представление, чтобы
/// обработчик клавиатуры реагировал только на события своего окна.
private final class WindowBox {
    weak var window: NSWindow?
}

/// Нулевой NSView, который захватывает окно, в которое его положили.
private struct WindowCapture: NSViewRepresentable {
    let box: WindowBox

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            box.window = view.window
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
