import AppKit
import SwiftUI

@main
struct AllAppApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AllAppDelegate

    var body: some Scene {
        WindowGroup("AllApp") {
            ContentView()
        }
        // Горизонтальная панель лаунчера: шире прежних 720×600.
        .defaultSize(width: 960, height: 640)
        // Без системной шапки: содержимое уходит под верхнюю кромку окна,
        // оформление (стекло, скругления, скрытые светофоры) настраивается
        // в WindowCapture.
        .windowStyle(.hiddenTitleBar)
        // Один запуск — одно окно: убираем «Файл → Новое окно» и Cmd+N,
        // чтобы повторное открытие не создавало дубликаты. Клик по иконке
        // в Dock поднимает существующее окно, а после его закрытия
        // система открывает одно новое.
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        Window("О программе AllApp", id: "about") {
            AboutView()
        }
        .windowResizability(.contentSize)
        .commandsRemoved()
    }
}

final class AllAppDelegate: NSObject, NSApplicationDelegate {
    /// Слабая ссылка на окно панели: нужно, чтобы клик по иконке в Dock
    /// разворачивал свёрнутое окно, а SwiftUI не создавал второе.
    static weak var mainWindow: NSWindow?

    /// Клик по иконке в Dock: если панель свёрнута — разворачиваем то же
    /// окно и выводим его на передний план (SwiftUI сама свёрнутое окно
    /// не возвращает). Если окна нет — позволяем системе создать окно.
    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows: Bool
    ) -> Bool {
        guard let window = Self.mainWindow else { return true }
        guard window.isMiniaturized else { return hasVisibleWindows }
        // Dock-клик уже активирует приложение; нам осталось развернуть окно.
        window.deminiaturize(nil)
        window.makeKeyAndOrderFront(nil)
        return false
    }

    /// Закрытие последнего окна (⌘W) завершает приложение. Иначе SwiftUI
    /// держит процесс в строке меню без окон, и клик по Dock окно не
    /// возвращает. С новым запуском панель гарантированно появляется —
    /// одно окно с пустым поиском (сценарий T9).
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Клик вне приложения сворачивает панель в Dock — так же, как после
        // запуска приложения; разворачивает клик по иконке Dock.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidResignActive),
            name: NSApplication.didResignActiveNotification,
            object: nil
        )

        guard #available(macOS 26, *),
              let iconURL = Bundle.main.url(forResource: "AllApp", withExtension: "icns"),
              let icon = NSImage(contentsOf: iconURL) else { return }

        // Рисуем исходную иконку без автоматического блика Dock.
        let tile = NSApplication.shared.dockTile
        let imageView = NSImageView(frame: NSRect(origin: .zero, size: tile.size))
        imageView.image = icon
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.autoresizingMask = [.width, .height]
        tile.contentView = imageView
        tile.display()
    }

    /// Когда приложение теряет фокус (клик вне окна), панель сворачивается
    /// в Dock. Если панель уже свёрнута или окно не видно — ничего не делаем.
    @objc private func appDidResignActive() {
        guard let window = Self.mainWindow, window.isVisible, !window.isMiniaturized else { return }
        window.miniaturize(nil)
    }
}
