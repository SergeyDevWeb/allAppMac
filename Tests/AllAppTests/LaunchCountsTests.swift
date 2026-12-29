import Foundation
import Testing
@testable import AllApp

private func makeApp(_ name: String) -> AppInfo {
    AppInfo(id: "/Applications/\(name).app", name: name, url: URL(fileURLWithPath: "/Applications/\(name).app"))
}

@Test func topAppsSortsByLaunchCountDesc() {
    let apps = [makeApp("Safari"), makeApp("Calculator"), makeApp("Chess")]
    let counts = [
        makeApp("Safari").id: 5,
        makeApp("Calculator").id: 9,
        makeApp("Chess").id: 1,
    ]
    let top = LaunchCounts.topApps(apps: apps, counts: counts, limit: 10)
    #expect(top.map(\.name) == ["Calculator", "Safari", "Chess"])
}

@Test func topAppsBreaksTiesByName() {
    let apps = [makeApp("Zeta"), makeApp("Alpha"), makeApp("Beta")]
    let counts = [
        makeApp("Zeta").id: 3,
        makeApp("Alpha").id: 3,
        makeApp("Beta").id: 3,
    ]
    let top = LaunchCounts.topApps(apps: apps, counts: counts, limit: 10)
    #expect(top.map(\.name) == ["Alpha", "Beta", "Zeta"])
}

@Test func topAppsSkipsZeroCountsAndUninstalled() {
    // Safari запускался, но удалён из сканированного списка; Chess — ноль запусков.
    let apps = [makeApp("Safari"), makeApp("Calculator")]
    let counts = [
        makeApp("Chess").id: 4,
        makeApp("Calculator").id: 2,
    ]
    let top = LaunchCounts.topApps(apps: apps, counts: counts, limit: 10)
    #expect(top.map(\.name) == ["Calculator"])
}

@Test func topAppsRespectsLimit() {
    let apps = (1...20).map { makeApp("App\($0)") }
    let counts = Dictionary(uniqueKeysWithValues: apps.map { ($0.id, 1) })
    let top = LaunchCounts.topApps(apps: apps, counts: counts, limit: 7)
    #expect(top.count == 7)
}

@Test func countsRoundTripThroughUserDefaults() {
    let suiteName = "LaunchCountsTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }

    #expect(LaunchCounts.load(from: defaults).isEmpty)
    let counts = ["/Applications/Safari.app": 3, "/Applications/Chess.app": 1]
    LaunchCounts.save(counts, to: defaults)
    #expect(LaunchCounts.load(from: defaults) == counts)
}