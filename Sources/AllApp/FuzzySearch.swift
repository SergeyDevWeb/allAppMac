import Foundation

/// Нечёткий поиск: совпадение по подпоследовательности символов с ранжированием.
/// Поиск без учёта регистра; кириллические запросы транслитерируются
/// ("хроме" -> "hrome" -> Chrome). Бонусы релевантности: начало названия,
/// граница слова, подряд идущие символы, совпадение регистра; короткие
/// названия предпочтительнее. Пример: "vs code" -> Visual Studio Code.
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
    /// nil, если запрос не является подпоследовательностью названия
    /// (после транслитерации).
    static func score(name: String, query: String) -> Int? {
        let nameT = transliterate(name)
        let queryT = transliterate(query)
        let nameChars = Array(nameT.lowercased())
        let queryChars = Array(queryT.lowercased())
        guard !queryChars.isEmpty else { return 0 }

        // Исходный регистр используется только для ранжирования и только
        // если приведение к нижнему регистру не изменило число символов
        let nameCase = Array(nameT)
        let queryCase = Array(queryT)
        let caseAware = nameCase.count == nameChars.count
            && queryCase.count == queryChars.count

        var score = 0
        var nameIndex = 0
        var lastIndex = -1
        var caseMatches = 0

        for (j, q) in queryChars.enumerated() {
            var matched = false
            while nameIndex < nameChars.count {
                let c = nameChars[nameIndex]
                nameIndex += 1
                if c == q {
                    let i = nameIndex - 1
                    if i == 0 {
                        score += 15           // начало названия
                    } else if lastIndex == i - 1 {
                        score += 8            // подряд идущие символы
                    } else if isSeparator(nameChars[i - 1]) {
                        score += 10           // граница слова
                    } else {
                        score += 5
                    }
                    if caseAware, queryCase[j].isLetter, queryCase[j] == nameCase[i] {
                        caseMatches += 1
                    }
                    lastIndex = i
                    matched = true
                    break
                }
            }
            if !matched { return nil }
        }

        score += caseMatches * 2              // регистр запроса совпал с регистром названия
        score -= nameChars.count / 4          // короткие названия предпочтительнее
        return score
    }

    // MARK: - Вспомогательные

    private static func isSeparator(_ c: Character) -> Bool {
        c.isWhitespace || c == "-" || c == "_"
    }

    /// Распространённая транслитерация кириллицы в латиницу с сохранением
    /// регистра. Символы вне таблицы проходят без изменений.
    private static func transliterate(_ s: String) -> String {
        var out = ""
        for ch in s {
            guard let lower = ch.lowercased().first,
                  let rep = cyrillicToLatin[lower] else {
                out.append(ch)
                continue
            }
            out += ch.isUppercase ? rep.uppercased() : rep
        }
        return out
    }

    private static let cyrillicToLatin: [Character: String] = [
        "а": "a", "б": "b", "в": "v", "г": "g", "д": "d", "е": "e", "ё": "yo",
        "ж": "zh", "з": "z", "и": "i", "й": "i", "к": "k", "л": "l", "м": "m",
        "н": "n", "о": "o", "п": "p", "р": "r", "с": "s", "т": "t", "у": "u",
        "ф": "f", "х": "h", "ц": "ts", "ч": "ch", "ш": "sh", "щ": "sch",
        "ъ": "", "ы": "y", "ь": "", "э": "e", "ю": "yu", "я": "ya",
    ]
}
