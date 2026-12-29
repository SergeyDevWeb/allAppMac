import SwiftUI

@main
struct AllAppApp: App {
    var body: some Scene {
        WindowGroup("AllApp") {
            ContentView()
        }
        .defaultSize(width: 460, height: 540)
        .windowResizability(.contentSize)
    }
}
