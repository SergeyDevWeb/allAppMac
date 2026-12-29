import AppKit
import Foundation
import Testing
@testable import AllApp

/// Фейковый загрузчик: считает обращения к «диску» и возвращает новый образ
/// на каждый вызов.
private final class FakeIconLoader: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    func load(_ path: String) -> NSImage {
        lock.lock()
        count += 1
        lock.unlock()
        // Небольшая задержка, чтобы одновременные запросы точно пересеклись.
        Thread.sleep(forTimeInterval: 0.05)
        return NSImage(size: NSSize(width: 32, height: 32))
    }

    var loadCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }
}

@Test func loadedIconGoesToCacheAndIsReused() async {
    let loader = FakeIconLoader()
    let cache = IconCache(loader: { path in loader.load(path) })

    #expect(cache.cachedImage(for: "/Applications/Test.app") == nil)

    let first = await cache.image(for: "/Applications/Test.app")
    #expect(cache.cachedImage(for: "/Applications/Test.app") === first)

    // Повторный запрос отдаёт ту же иконку из кэша, без новой загрузки.
    let second = await cache.image(for: "/Applications/Test.app")
    #expect(second === first)
    #expect(loader.loadCount == 1)
}

@Test func differentPathsAreCachedSeparately() async {
    let loader = FakeIconLoader()
    let cache = IconCache(loader: { path in loader.load(path) })

    let first = await cache.image(for: "/Applications/A.app")
    let second = await cache.image(for: "/Applications/B.app")

    #expect(first !== second)
    #expect(cache.cachedImage(for: "/Applications/A.app") === first)
    #expect(cache.cachedImage(for: "/Applications/B.app") === second)
}

@Test func concurrentRequestsShareOneLoad() async {
    let loader = FakeIconLoader()
    let cache = IconCache(loader: { path in loader.load(path) })

    await withTaskGroup(of: Void.self) { group in
        for _ in 0..<5 {
            group.addTask {
                _ = await cache.image(for: "/Applications/Test.app")
            }
        }
    }

    // Все пять запросов обслужены одной загрузкой.
    #expect(loader.loadCount == 1)
}
