import Foundation
import Testing
@testable import AllApp

@Test func subsequenceMatches() {
    #expect(FuzzySearch.score(name: "Google Chrome", query: "chrome") != nil)
    #expect(FuzzySearch.score(name: "Google Chrome", query: "gchrm") != nil)
    #expect(FuzzySearch.score(name: "Google Chrome", query: "zzz") == nil)
}

@Test func rankingPrefersStrongerMatch() {
    let apps = [
        AppInfo(id: "a", name: "Google Chrome", url: URL(fileURLWithPath: "/a")),
        AppInfo(id: "b", name: "Chrome", url: URL(fileURLWithPath: "/b")),
    ]
    let ranked = FuzzySearch.rank(apps: apps, query: "chrome")
    #expect(ranked.first?.name == "Chrome")
}

@Test func emptyQueryReturnsAll() {
    let apps = [
        AppInfo(id: "a", name: "Safari", url: URL(fileURLWithPath: "/a")),
        AppInfo(id: "b", name: "Steam", url: URL(fileURLWithPath: "/b")),
    ]
    #expect(FuzzySearch.rank(apps: apps, query: "  ").count == 2)
}
