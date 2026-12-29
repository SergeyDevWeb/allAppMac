import Foundation

/// Нечёткий поиск: совпадение по подпоследовательности символов с ранжированием.
/// Пример: "хроме" -> Chrome, "vsco" -> VS Code.
enum FuzzySearch {
    /// Возвращает приложения, подходящие под запрос, по убыванию релевантности.
    /// Пустой запрос — исходный порядок без фильтрации.
    static func rank(apps: [AppInfo], query: String) -> [AppInfo] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return apps }

        var scored: [(AppInfo, Int)] = []
        for app in apps {
            if let score = score(name: app.name, query: q) {
                scored.append((app, score))
            }
        }
        return scored
            .sorted { $0.1 > $1.1 }
            .map(\.0)
    }

    /// Оценка совпадения запроса с названием (без учёта регистра).
    /// nil, если запрос не является подпоследовательностью названия.
    static func score(name: String, query: String) -> Int? {
        let nameChars = Array(name.lowercased())
        let queryChars = Array(query.lowercased())
        guard !queryChars.isEmpty else { return 0 }

        var score = 0
        var nameIndex = 0
        var lastIndex = -1

        for q in queryChars {
            var matched = false
            while nameIndex < nameChars.count {
                let c = nameChars[nameIndex]
                nameIndex += 1
                if c == q {
                    if lastIndex == nameIndex - 2 {
                        score += 8            // подряд идущие символы
                    } else if nameIndex - 1 == 0 {
                        score += 15           // начало названия
                    } else {
                        score += 5
                    }
                    lastIndex = nameIndex - 1
                    matched = true
                    break
                }
            }
            if !matched { return nil }
        }

        score -= nameChars.count / 4          // короткие названия предпочтительнее
        return score
    }
}
