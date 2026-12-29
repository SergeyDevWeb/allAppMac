# AllApp

Простой нативный лончер для macOS: все установленные приложения одним списком,
сверху строка быстрого нечёткого поиска. Без лишних функций.

## Требования

- macOS 14+
- Xcode 15+ (или только Command Line Tools c Swift 5.9+)

## Запуск и сборка

```bash
make run     # запустить в режиме разработки (swift run)
make app     # собрать dist/AllApp.app (release + ad-hoc подпись)
make test    # юнит-тесты
make clean   # убрать .build и dist
```

Готовый бандл: `dist/AllApp.app` — его можно перетащить в `/Applications`.

## Структура

```
Sources/AllApp/
  AllAppApp.swift     — точка входа, окно
  ContentView.swift   — поиск + список приложений
  AppScanner.swift    — скан папок с приложениями
  FuzzySearch.swift   — нечёткий поиск и ранжирование
Tests/AllAppTests/    — юнит-тесты
scripts/build_app.sh  — упаковка в .app
TASKS.md              — план задач
```

## Как работает поиск

Нечёткое совпадение по подпоследовательности без учёта регистра:
`chrome` → Google Chrome, `gchrm` → Google Chrome, `vsco` → VS Code.
Ранжируются: совпадения с начала названия, подряд идущие символы, короткие имена.
Поиск пока только по латинице (имена приложений); кириллица — в планах (T7).
