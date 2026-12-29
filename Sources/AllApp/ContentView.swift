import SwiftUI
import AppKit

struct ContentView: View {
    @Environment(\.openWindow) private var openWindow
    @State private var apps: [AppInfo] = []
    @State private var query = ""
    @State private var showSettings = false
    @State private var selection: Int? = nil
    @State private var keyboardMonitor: Any? = nil
    @State private var windowBox = WindowBox()
    @FocusState private var searchFocused: Bool
    @AppStorage(AppSettings.viewModeKey) private var viewMode: ViewMode = .list
    @AppStorage(AppSettings.gridColumnsKey) private var gridColumns: Int = AppSettings.defaultGridColumns
    @State private var launchCounts: [String: Int] = [:]
    @StateObject private var categoryStore = CategoryStore()
    /// Выбранный чип категории; nil означает «Все».
    @State private var selectedCategory: String? = nil

    private var filtered: [AppInfo] {
        // Чипсы категорий фильтруют список только когда поле поиска пусто;
        // при введённом тексте поиск сквозной по всем приложениям.
        let pool: [AppInfo]
        if query.isEmpty, let selected = selectedCategory {
            pool = apps.filter { categoryStore.resolvedCategory(for: $0)?.id == selected }
        } else {
            pool = apps
        }
        return FuzzySearch.rank(apps: pool, query: query)
    }

    /// Приложения для верхней полосы: наиболее часто запускаемые.
    private var frequentApps: [AppInfo] {
        LaunchCounts.topApps(apps: apps, counts: launchCounts, limit: 12)
    }

    /// Ряд чипсов категорий: «Все» и каждая категория. Выбор чипса
    /// фильтрует список, пока поле поиска пусто.
    private var categoryChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                CategoryChip(title: "Все", isSelected: selectedCategory == nil) {
                    selectedCategory = nil
                }
                ForEach(categoryStore.categories) { category in
                    CategoryChip(title: category.name, isSelected: selectedCategory == category.id) {
                        selectedCategory = category.id
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
    }

    var body: some View {
        ZStack {
            // Матовое стекло на всю поверхность окна, включая область приложений.
            WindowGlass()
            // Тонировка поверх размытия: приглушает фон, чтобы текст и иконки
            // читались чётко в светлой и тёмной темах.
            Color(nsColor: .allAppGlassTint)
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                header

                Divider()

                // Чипсы категорий и полоса частых приложений: только
                // когда поле поиска пусто.
                if query.isEmpty {
                    categoryChips
                    if !frequentApps.isEmpty {
                        FrequentAppsRow(apps: frequentApps, onTap: launch)
                    }
                    Divider()
                }

                switch viewMode {
                case .list:
                    ScrollViewReader { proxy in
                        List {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { index, app in
                                AppRow(
                                    app: app,
                                    isSelected: index == selection,
                                    categoryName: query.isEmpty ? nil : categoryStore.resolvedCategory(for: app)?.name,
                                    store: categoryStore
                                )
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        selection = index
                                        launch(app)
                                    }
                            }
                        }
                        .listStyle(.plain)
                        // Прозрачный фон списка: под строками остаётся стекло.
                        .scrollContentBackground(.hidden)
                        .onChange(of: selection) { _, newIndex in
                            if let index = newIndex, filtered.indices.contains(index) {
                                proxy.scrollTo(filtered[index].id)
                            }
                        }
                    }
                case .grid:
                    AppGridView(
                        apps: filtered,
                        columns: gridColumns,
                        selection: $selection,
                        onTap: launch,
                        store: categoryStore,
                        showCategories: !query.isEmpty
                    )
                }
            }
            .onChange(of: query) { _, _ in
                // После изменения запроса выбираем первый элемент отфильтрованного списка.
                selection = filtered.isEmpty ? nil : 0
            }
            .onChange(of: selectedCategory) { _, _ in
                // После смены категории так же выбираем первый элемент.
                selection = filtered.isEmpty ? nil : 0
            }
            .onAppear {
                apps = AppScanner.scan()
                launchCounts = LaunchCounts.load()
                categoryStore.refreshSpotlightCategories()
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
        // Содержимое уходит под верхнюю кромку окна: без системной шапки
        // inset'ов safe area сверху быть не должно.
        .ignoresSafeArea()
        .background(WindowCapture(box: windowBox))
    }

    /// Верхняя строка панели: небольшой значок AllApp слева, крупный поиск без
    /// тяжёлой рамки и кнопка «…» для настроек справа.
    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 22, height: 22)
                .cornerRadius(5)

            TextField("Поиск приложений…", text: $query)
                .textFieldStyle(.plain)
                .font(.title)
                .focused($searchFocused)
                // Начальный фокус на поиске при старте: .defaultFocus срабатывает,
                // когда окно становится key, в отличие от установки @FocusState
                // в onAppear, которая часто теряется до активации окна.
                .defaultFocus($searchFocused, true)

            Button {
                showSettings.toggle()
            } label: {
                Image(systemName: "ellipsis")
                    .font(.title3)
            }
            .buttonStyle(.borderless)
            .help("Настройки")
            .popover(isPresented: $showSettings, arrowEdge: .bottom) {
                SettingsView(store: categoryStore) {
                    showSettings = false
                    openWindow(id: "about")
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func launch(_ app: AppInfo) {
        // Считаем запуск для полосы частых приложений.
        launchCounts[app.id, default: 0] += 1
        LaunchCounts.save(launchCounts)
        NSWorkspace.shared.openApplication(
            at: app.url,
            configuration: NSWorkspace.OpenConfiguration()
        ) { _, error in
            if let error {
                NSLog("AllApp: запуск \(app.name) не удался: \(error.localizedDescription)")
                return
            }
            // Приложение запускается: сворачиваем панель в Dock, чтобы оно
            // было впереди. Клик по иконке AllApp разворачивает то же окно.
            DispatchQueue.main.async {
                windowBox.window?.miniaturize(nil)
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
        let modifiers = event.modifierFlags
        // Светофоры скрыты, поэтому ⌘W — способ закрыть окно.
        if modifiers.contains(.command), event.keyCode == KeyCode.w {
            windowBox.window?.performClose(nil)
            return nil
        }
        // Не перехватываем остальные комбинации с Cmd/Option/Control.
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
    var isSelected: Bool = false
    /// Бейдж названия категории; передаётся только во время поиска.
    var categoryName: String? = nil
    let store: CategoryStore
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            AppIconView(path: app.url.path, size: 28)
            Text(app.name)
            Spacer()
            if let categoryName {
                Text(categoryName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .listRowBackground(rowBackground)
        .onHover { isHovered = $0 }
        .contextMenu {
            CategoryContextMenu(app: app, store: store)
        }
        // Плавное появление и гашение подсветки наведения и выделения.
        .animation(.easeInOut(duration: 0.18), value: isHovered)
        .animation(.easeInOut(duration: 0.18), value: isSelected)
    }

    /// Подсветка строки: выделение — акцентом, наведение — мягкая нейтральная,
    /// читаемая на стекле в обеих темах.
    @ViewBuilder
    private var rowBackground: some View {
        if isSelected {
            Color.accentColor.opacity(0.25)
        } else if isHovered {
            Color.primary.opacity(0.10)
        } else {
            Color.clear
        }
    }
}

/// Чип категории: кнопка-капсула над списком. Выбранное состояние
/// акцентное, невыбранное — мягкая тонировка.
struct CategoryChip: View {
    let title: String
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(title)
                .font(.callout)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.accentColor.opacity(0.85) : Color.primary.opacity(0.08))
                )
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Контекстное меню приложения: ручное назначение категории.
/// Ручная привязка важнее автоматической классификации;
/// «Определить автоматически» снимает привязку и возвращает приложение к авто.
struct CategoryContextMenu: View {
    let app: AppInfo
    let store: CategoryStore

    var body: some View {
        let manual = store.manualAssignment(for: app)
        if manual != nil {
            Button {
                store.setManualCategory(nil, for: app)
            } label: {
                Label("Определить автоматически", systemImage: "wand.and.stars")
            }
            Divider()
        }
        ForEach(store.categories) { category in
            Button {
                store.setManualCategory(category.id, for: app)
            } label: {
                if manual == category.id {
                    Label(category.name, systemImage: "checkmark")
                } else {
                    Text(category.name)
                }
            }
        }
    }
}

/// Верхняя полоса панели: наиболее часто запускаемые приложения.
/// Горизонтальная лента иконок; скрыта, пока введён поисковый запрос.
struct FrequentAppsRow: View {
    let apps: [AppInfo]
    let onTap: (AppInfo) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(apps) { app in
                    FrequentAppIcon(app: app) { onTap(app) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }
}

/// Иконка в полосе частых приложений: мягкая подсветка наведения с плавным
/// затуханием, название приложения — во всплывающей подсказке.
struct FrequentAppIcon: View {
    let app: AppInfo
    let onTap: () -> Void
    @State private var isHovered = false

    var body: some View {
        AppIconView(path: app.url.path, size: 44)
            .frame(width: 56, height: 56)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isHovered ? Color.primary.opacity(0.10) : Color.clear)
            )
            .contentShape(Rectangle())
            .onTapGesture { onTap() }
            .onHover { isHovered = $0 }
            .animation(.easeInOut(duration: 0.18), value: isHovered)
            .help(app.name)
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
    let store: CategoryStore
    /// Показывать категорию на плитках: только во время поиска.
    let showCategories: Bool

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: columns),
                    spacing: 20
                ) {
                    ForEach(Array(apps.enumerated()), id: \.element.id) { index, app in
                        AppTile(
                            app: app,
                            isSelected: index == selection,
                            categoryName: showCategories ? store.resolvedCategory(for: app)?.name : nil,
                            store: store
                        )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                selection = index
                                onTap(app)
                            }
                    }
                }
                .padding(16)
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
    /// Бейдж названия категории; передаётся только во время поиска.
    var categoryName: String? = nil
    let store: CategoryStore
    @State private var isHovered = false

    var body: some View {
        VStack(spacing: 8) {
            AppIconView(path: app.url.path, size: 64)
            // Фиксированная высота подписи в две строки: все плитки одной высоты,
            // иконки выровнены по общей линии. Многоточие в конце — без переноса
            // одиночной последней буквы.
            Text(app.name)
                .font(.callout)
                .fontWeight(.medium)
                .lineLimit(2)
                .truncationMode(.tail)
                .multilineTextAlignment(.center)
                .frame(height: 34)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(tileBackground)
        // Бейдж категории во время поиска: накладка в углу, не влияет
        // на высоту плиток и их выравнивание.
        .overlay(alignment: .topTrailing) {
            if let categoryName {
                Text(categoryName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.primary.opacity(0.12)))
                    .padding(8)
            }
        }
        .contextMenu {
            CategoryContextMenu(app: app, store: store)
        }
        .onHover { isHovered = $0 }
        // Плавное появление и гашение подсветки наведения и выделения.
        .animation(.easeInOut(duration: 0.18), value: isHovered)
        .animation(.easeInOut(duration: 0.18), value: isSelected)
    }

    /// Подсветка плитки на стекле: выделение — акцентом с обводкой,
    /// наведение — мягкая нейтральная тонировка, читаемая в обеих темах.
    @ViewBuilder
    private var tileBackground: some View {
        if isSelected {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.accentColor.opacity(0.32))
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
                }
        } else if isHovered {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.primary.opacity(0.10))
        } else {
            Color.clear
        }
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
    static let w: UInt16 = 13
}

/// Держит слабую ссылку на окно, в котором находится представление, чтобы
/// обработчик клавиатуры реагировал только на события своего окна.
private final class WindowBox {
    weak var window: NSWindow?
}

/// Радиус скругления углов окна панели лаунчера.
private let windowCornerRadius: CGFloat = 24

extension NSColor {
    /// Тонировка матового стекла: плотная в тёмной теме и светлая в светлой,
    /// чтобы содержимое окна оставалось читаемым на любом фоне.
    static let allAppGlassTint = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor.black.withAlphaComponent(0.35)
            : NSColor.white.withAlphaComponent(0.5)
    }
}

/// Матовое стекло на всю поверхность окна: размывает то, что находится за
/// окном, и адаптируется к светлой и тёмной темам системы.
private struct WindowGlass: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// Нулевой NSView, который захватывает окно, в которое его положили, и оформляет
/// панель лаунчера: прозрачный фон со скруглениями, перетаскивание за свободную
/// область, скрытые светофоры и автосохранение последнего размера окна.
private struct WindowCapture: NSViewRepresentable {
    let box: WindowBox

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        configure(view.window)
        // Окно может появиться позже — настраиваем ещё раз в следующем цикле.
        DispatchQueue.main.async {
            configure(view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    private func configure(_ window: NSWindow?) {
        guard let window else { return }
        box.window = window
        // Ссылка для восстановления окна по клику на иконку в Dock.
        AllAppDelegate.mainWindow = window

        // Прозрачное окно: стекло видно целиком, углы скруглены.
        window.isOpaque = false
        window.backgroundColor = .clear
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.styleMask.insert(.fullSizeContentView)
        // Перетаскивание за свободную область, в том числе за шапку панели.
        window.isMovableByWindowBackground = true
        // Светофоры убраны: закрываем окно через ⌘W.
        window.standardWindowButton(.closeButton)?.isHidden = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        // Крупные скругления всей поверхности окна.
        if let content = window.contentView {
            content.wantsLayer = true
            content.layer?.cornerRadius = windowCornerRadius
            content.layer?.masksToBounds = true
        }
        // Последний размер и позиция окна восстанавливаются после перезапуска.
        window.setFrameAutosaveName(AppSettings.windowFrameKey)
        window.setFrameUsingName(AppSettings.windowFrameKey)
    }
}
