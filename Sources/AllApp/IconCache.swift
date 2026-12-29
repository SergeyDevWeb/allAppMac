import Foundation
import AppKit

/// Загружает иконки приложений вне основного потока и кэширует результаты
/// по пути. Благодаря кэшу иконки переиспользуются при прокрутке и фильтрации
/// списка: каждая иконка читается с диска только один раз.
final class IconCache: @unchecked Sendable {
    /// Создаёт иконку для файла по пути. В тестах подменяется.
    typealias Loader = @Sendable (_ path: String) -> NSImage

    /// Общий кэш на всё приложение.
    static let shared = IconCache()

    private let loader: Loader
    private let storage = NSCache<NSString, NSImage>()

    /// Защищает доступ к `loading`.
    private let lock = NSLock()
    /// Пути, которые сейчас загружаются, и ожидающие их результаты.
    private var loading: [String: [CheckedContinuation<NSImage, Never>]] = [:]

    init(loader: @escaping Loader = { NSWorkspace.shared.icon(forFile: $0) }) {
        self.loader = loader
    }

    /// Возвращает уже загруженную иконку из кэша либо nil, если её ещё не было.
    func cachedImage(for path: String) -> NSImage? {
        storage.object(forKey: path as NSString)
    }

    /// Возвращает иконку для пути: берёт её из кэша или загружает вне основного
    /// потока. Одновременные запросы одного пути разделяют одну загрузку.
    func image(for path: String) async -> NSImage {
        if let cached = cachedImage(for: path) {
            return cached
        }

        return await withCheckedContinuation { continuation in
            lock.lock()
            // Пока мы ждали захват блокировки, иконка могла уже загрузиться.
            if let cached = storage.object(forKey: path as NSString) {
                lock.unlock()
                continuation.resume(returning: cached)
                return
            }
            if var waiters = loading[path] {
                // Загрузка этого пути уже идёт — просто станем в очередь.
                waiters.append(continuation)
                loading[path] = waiters
                lock.unlock()
                return
            }
            loading[path] = [continuation]
            lock.unlock()

            let loader = self.loader
            DispatchQueue.global(qos: .userInitiated).async {
                let image = loader(path)
                self.storage.setObject(image, forKey: path as NSString)

                self.lock.lock()
                let finished = self.loading.removeValue(forKey: path) ?? []
                self.lock.unlock()

                for waiter in finished {
                    waiter.resume(returning: image)
                }
            }
        }
    }
}
