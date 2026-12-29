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

@Test func transliteratedQueryFindsChrome() {
    let apps = [
        AppInfo(id: "a", name: "Google Chrome", url: URL(fileURLWithPath: "/a")),
        AppInfo(id: "b", name: "Chrome", url: URL(fileURLWithPath: "/b")),
    ]
    let ranked = FuzzySearch.rank(apps: apps, query: "хроме")
    #expect(ranked.first?.name == "Chrome")
    #expect(ranked.count == 2)
    #expect(FuzzySearch.score(name: "Google Chrome", query: "ХРОМЕ") != nil)
}

@Test func multiWordQueryFindsVSCode() {
    let apps = [
        AppInfo(id: "a", name: "Safari", url: URL(fileURLWithPath: "/a")),
        AppInfo(id: "b", name: "Visual Studio Code", url: URL(fileURLWithPath: "/b")),
        AppInfo(id: "c", name: "Steam", url: URL(fileURLWithPath: "/c")),
    ]
    let ranked = FuzzySearch.rank(apps: apps, query: "vs code")
    #expect(ranked.first?.name == "Visual Studio Code")
    #expect(ranked.count == 1)
}

@Test func wordBoundaryBeatsMidWordMatch() {
    // совпадение на границе слова релевантнее того же совпадения внутри слова
    let boundary = FuzzySearch.score(name: "my studio", query: "studio")
    let midWord = FuzzySearch.score(name: "vistudio", query: "studio")
    #expect(boundary != nil)
    #expect(midWord != nil)
    #expect(boundary! > midWord!)
}

@Test func caseMatchAffectsRanking() {
    // регистр влияет только на ранжирование: поиск без учёта регистра сохраняется
    #expect(FuzzySearch.score(name: "Google Chrome", query: "Chrome")!
        > FuzzySearch.score(name: "Google Chrome", query: "chrome")!)
    #expect(FuzzySearch.score(name: "Google Chrome", query: "CHROME") != nil)
}
