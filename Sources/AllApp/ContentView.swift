import SwiftUI
import AppKit

struct ContentView: View {
    @State private var apps: [AppInfo] = []
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private var filtered: [AppInfo] {
        FuzzySearch.rank(apps: apps, query: query)
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Поиск приложений…", text: $query)
                .textFieldStyle(.roundedBorder)
                .padding(10)
                .focused($searchFocused)

            Divider()

            List(filtered) { app in
                AppRow(app: app)
                    .contentShape(Rectangle())
                    .onTapGesture { launch(app) }
            }
            .listStyle(.plain)
        }
        .onAppear {
            apps = AppScanner.scan()
            searchFocused = true
        }
    }

    private func launch(_ app: AppInfo) {
        NSWorkspace.shared.openApplication(
            at: app.url,
            configuration: NSWorkspace.OpenConfiguration()
        ) { _, error in
            if let error {
                NSLog("AllApp: запуск \(app.name) не удался: \(error.localizedDescription)")
            }
        }
    }
}

struct AppRow: View {
    let app: AppInfo

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                .resizable()
                .frame(width: 28, height: 28)
            Text(app.name)
            Spacer()
        }
        .padding(.vertical, 2)
    }
}
