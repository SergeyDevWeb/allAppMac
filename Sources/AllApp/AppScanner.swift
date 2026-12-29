import Foundation

struct AppInfo: Identifiable, Hashable {
    let id: String      // полный путь к .app
    let name: String
    let url: URL
    /// CFBundleIdentifier из Info.plist бандла; пустая строка, если
    /// идентификатора нет. Ключ ручных привязок к категориям.
    var bundleId: String = ""
}

enum AppScanner {
    /// Каталоги сканирования; порядок задаёт приоритет при дедупликации по имени:
    /// сначала пользовательские, потом системные.
    static func searchDirectories() -> [URL] {
        var dirs: [URL] = [
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Applications", isDirectory: true),
            URL(fileURLWithPath: "/Applications"),
            URL(fileURLWithPath: "/Applications/Utilities"),
            URL(fileURLWithPath: "/System/Applications"),
            URL(fileURLWithPath: "/System/Applications/Utilities"),
        ]
        return dirs
    }

    static func scan() -> [AppInfo] {
        let fm = FileManager.default
        var seenNames = Set<String>()
        var apps: [AppInfo] = []

        for dir in searchDirectories() {
            guard let items = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }

            for item in items where item.pathExtension == "app" {
                let name = item.deletingPathExtension().lastPathComponent
                guard seenNames.insert(name).inserted else { continue }
                let bundleId = Bundle(url: item)?.bundleIdentifier ?? ""
                apps.append(AppInfo(id: item.path, name: name, url: item, bundleId: bundleId))
            }
        }

        return apps.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
