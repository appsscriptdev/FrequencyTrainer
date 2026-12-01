import SwiftUI

@main
struct FrequencyTrainerApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        #if os(macOS)
        .defaultSize(width: 920, height: 760)
        #endif
    }
}
